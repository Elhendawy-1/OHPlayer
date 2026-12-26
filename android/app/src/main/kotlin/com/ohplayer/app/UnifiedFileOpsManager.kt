package com.ohplayer.app

import android.content.ContentUris
import android.content.ContentValues
import android.content.Context
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.DocumentsContract
import android.provider.MediaStore
import androidx.documentfile.provider.DocumentFile
import java.io.BufferedInputStream
import java.io.BufferedOutputStream
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.io.IOException
import java.io.InputStream
import java.io.OutputStream
import java.util.Locale
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean

data class FileBatchOutcome(
    val success: Boolean,
    val succeededCount: Int,
    val failedCount: Int,
    val skippedCount: Int,
    val cancelled: Boolean = false,
    val migratedUriMap: Map<String, String> = emptyMap(),
    val migratedPathMap: Map<String, String> = emptyMap(),
    val conflicts: List<Map<String, Any>> = emptyList(),
    val pendingConsentUris: List<Uri> = emptyList(),
    val pendingConsentItems: List<Map<String, String>> = emptyList(),
    val errorCode: String? = null,
    val errorMessage: String? = null
) {
    fun toMap(): Map<String, Any?> = mapOf(
        "success" to success,
        "succeededCount" to succeededCount,
        "failedCount" to failedCount,
        "skippedCount" to skippedCount,
        "cancelled" to cancelled,
        "movedUriMap" to migratedUriMap,
        "migratedUriMap" to migratedUriMap,
        "migratedPathMap" to migratedPathMap,
        "conflicts" to conflicts,
        "pendingConsentUris" to pendingConsentUris.map { it.toString() },
        "errorCode" to errorCode,
        "errorMessage" to errorMessage
    )
}

/**
 * Unified, deep file & folder operations manager supporting BOTH:
 * - Internal storage & MediaStore (any permitted user directory, not limited to Movies/DCIM/Download)
 * - External storage via SAF DocumentFile (SD Card, USB OTG, External HDD/SSD, MTP)
 *
 * Supports nested folder creation, real on-disk/MediaStore/SAF file & folder rename,
 * pre-flight conflict detection, recursive copy & move preserving nested trees + sidecars,
 * byte-count verification, progress reporting, and cooperative cancellation.
 */
class UnifiedFileOpsManager(
    private val context: Context,
    private val volumeRegistry: StorageVolumeRegistry = StorageVolumeRegistry(context)
) {

    /**
     * Lists user target folders across internal storage (MediaStore + standard roots).
     */
    fun getTargetFolders(): List<Map<String, Any>> {
        val folderCounts = linkedMapOf<String, Int>()
        val storageRoot = Environment.getExternalStorageDirectory().absolutePath.trimEnd('/')

        fun addFolder(path: String, inc: Int) {
            val clean = path.trimEnd('/')
            if (clean.isEmpty() || UriSafetyGuard.isInsideAppPrivateDir(context, clean)) return
            folderCounts[clean] = (folderCounts[clean] ?: 0) + inc
        }

        for (sub in listOf("Movies", "Download", "DCIM", "Music", "Videos")) {
            val dir = File(storageRoot, sub)
            if (dir.exists() || sub == "Movies") {
                addFolder(dir.absolutePath, 0)
            }
        }

        val collections = listOf(
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                MediaStore.Video.Media.getContentUri(MediaStore.VOLUME_EXTERNAL)
            } else {
                MediaStore.Video.Media.EXTERNAL_CONTENT_URI
            },
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL)
            } else {
                MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
            }
        )

        for (collection in collections) {
            runCatching {
                @Suppress("DEPRECATION")
                val projection = arrayOf(MediaStore.MediaColumns.DATA)
                context.contentResolver.query(collection, projection, null, null, null)?.use { cursor ->
                    @Suppress("DEPRECATION")
                    val dataCol = cursor.getColumnIndex(MediaStore.MediaColumns.DATA)
                    if (dataCol >= 0) {
                        while (cursor.moveToNext()) {
                            val filePath = cursor.getString(dataCol) ?: continue
                            if (filePath.contains("/.recycle_bin/")) continue
                            val parent = File(filePath).parent ?: continue
                            addFolder(parent, 1)
                        }
                    }
                }
            }
        }

        return folderCounts.entries
            .map { (path, count) ->
                val dir = File(path)
                val rel = if (path.startsWith("$storageRoot/")) {
                    path.removePrefix("$storageRoot/")
                } else {
                    dir.name
                }
                mapOf<String, Any>(
                    "path" to path,
                    "displayName" to dir.name.ifBlank { "Storage" },
                    "relativePath" to rel,
                    "videoCount" to count
                )
            }
            .sortedBy { (it["displayName"] as String).lowercase(Locale.ROOT) }
    }

    /**
     * Creates a new root or nested folder on internal storage or inside a SAF DocumentFile tree.
     * Verifies actual creation (never returns phantom folder records).
     */
    fun createFolder(
        parentPath: String,
        rawFolderName: String,
        parentTreeUri: String? = null,
        parentDocumentId: String? = null
    ): Map<String, Any?> {
        val cleanName = UriSafetyGuard.sanitizeFolderName(rawFolderName)
        if (cleanName.isEmpty()) {
            return mapOf(
                "success" to false,
                "errorCode" to "invalid_name",
                "errorMessage" to "Invalid folder name"
            )
        }
        if (UriSafetyGuard.hasTraversalSegment(parentPath)) {
            return mapOf(
                "success" to false,
                "errorCode" to "invalid_path",
                "errorMessage" to "Path traversal is not allowed"
            )
        }

        // Branch 1: SAF DocumentFile tree
        if (!parentTreeUri.isNullOrBlank()) {
            return createSafFolder(parentTreeUri, parentDocumentId, parentPath, cleanName)
        }

        // Branch 2: Direct filesystem (any non-private, non-system user directory)
        val storageRoot = Environment.getExternalStorageDirectory().absolutePath.trimEnd('/')
        val baseParent = parentPath.trim().ifEmpty { "$storageRoot/Movies" }
        if (!UriSafetyGuard.isSafeExternalFilePath(context, baseParent) ||
            isForbiddenSystemPath(baseParent, storageRoot)
        ) {
            return mapOf(
                "success" to false,
                "errorCode" to "not_allowed",
                "errorMessage" to "Parent directory is not allowed"
            )
        }

        val targetDir = File(baseParent, cleanName)
        if (!UriSafetyGuard.isSafeExternalFilePath(context, targetDir.absolutePath)) {
            return mapOf(
                "success" to false,
                "errorCode" to "not_allowed",
                "errorMessage" to "Target directory is not allowed"
            )
        }

        // Case-insensitive duplicate check
        val parentFile = File(baseParent)
        val existingMatch = parentFile.listFiles()?.firstOrNull {
            it.name.equals(cleanName, ignoreCase = true)
        }
        if (existingMatch != null) {
            return mapOf(
                "success" to false,
                "errorCode" to "already_exists",
                "errorMessage" to "A folder or file with that name already exists"
            )
        }

        val created = runCatching { targetDir.mkdirs() && targetDir.exists() && targetDir.isDirectory }
            .getOrDefault(false)
        if (!created) {
            return mapOf(
                "success" to false,
                "errorCode" to "create_failed",
                "errorMessage" to "Could not create folder on storage"
            )
        }

        val absPath = targetDir.absolutePath
        val rel = if (absPath.startsWith("$storageRoot/")) {
            absPath.removePrefix("$storageRoot/")
        } else {
            targetDir.name
        }
        return mapOf(
            "success" to true,
            "path" to absPath,
            "treeUri" to "",
            "documentUri" to Uri.fromFile(targetDir).toString(),
            "displayName" to targetDir.name,
            "relativePath" to rel,
            "videoCount" to 0,
            "errorCode" to null,
            "errorMessage" to null
        )
    }

    private fun createSafFolder(
        parentTreeUri: String,
        parentDocumentId: String?,
        relativeParentPath: String,
        cleanName: String
    ): Map<String, Any?> {
        if (!UriSafetyGuard.isPlayableOrReadableUri(context, parentTreeUri)) {
            return mapOf("success" to false, "errorCode" to "invalid_uri", "errorMessage" to "Invalid tree URI")
        }
        val parentDir = resolveSafDirectory(parentTreeUri, parentDocumentId, relativeParentPath)
            ?: return mapOf(
                "success" to false,
                "errorCode" to "permission_expired",
                "errorMessage" to "External storage folder is not accessible"
            )
        if (!parentDir.canWrite()) {
            return mapOf(
                "success" to false,
                "errorCode" to "not_writable",
                "errorMessage" to "External storage folder is read-only"
            )
        }
        val dup = parentDir.listFiles().firstOrNull { it.name.equals(cleanName, ignoreCase = true) }
        if (dup != null) {
            return mapOf(
                "success" to false,
                "errorCode" to "already_exists",
                "errorMessage" to "A folder with that name already exists"
            )
        }
        val created = runCatching { parentDir.createDirectory(cleanName) }.getOrNull()
        if (created == null || !created.exists()) {
            return mapOf(
                "success" to false,
                "errorCode" to "create_failed",
                "errorMessage" to "Failed to create folder on external storage"
            )
        }
        val docId = runCatching { DocumentsContract.getDocumentId(created.uri) }.getOrDefault("")
        return mapOf(
            "success" to true,
            "path" to docId,
            "treeUri" to parentTreeUri,
            "documentId" to docId,
            "documentUri" to created.uri.toString(),
            "displayName" to (created.name ?: cleanName),
            "relativePath" to cleanName,
            "videoCount" to 0,
            "errorCode" to null,
            "errorMessage" to null
        )
    }

    /**
     * Real on-disk / MediaStore / SAF single-file rename, preserving extension.
     */
    fun renameFile(
        contentUri: String,
        filePath: String,
        rawNewName: String,
        treeUri: String? = null
    ): Map<String, Any?> {
        val currentName = when {
            filePath.isNotBlank() -> File(filePath).name
            contentUri.isNotBlank() -> resolveDisplayNameFromUri(contentUri).ifBlank { "media" }
            else -> ""
        }
        val targetDisplayName = buildTargetFileNamePreservingExt(rawNewName, currentName)
        if (targetDisplayName.isEmpty()) {
            return mapOf(
                "success" to false,
                "errorCode" to "invalid_name",
                "errorMessage" to "Invalid file name"
            )
        }

        // Branch 1: SAF Document URI
        val parsedUri = if (contentUri.isNotBlank()) runCatching { Uri.parse(contentUri) }.getOrNull() else null
        if (!treeUri.isNullOrBlank() || (parsedUri != null && isSafDocumentUri(parsedUri))) {
            val docUri = parsedUri
                ?: return mapOf("success" to false, "errorCode" to "invalid_uri", "errorMessage" to "Missing document URI")
            if (!UriSafetyGuard.isPlayableOrReadableUri(context, docUri.toString())) {
                return mapOf("success" to false, "errorCode" to "invalid_uri", "errorMessage" to "Blocked URI")
            }
            val renamedUri = runCatching {
                DocumentsContract.renameDocument(context.contentResolver, docUri, targetDisplayName)
            }.getOrElse { err ->
                return mapOf(
                    "success" to false,
                    "errorCode" to "rename_failed",
                    "errorMessage" to (err.message ?: "SAF rename failed")
                )
            }
            if (renamedUri == null) {
                return mapOf(
                    "success" to false,
                    "errorCode" to "rename_failed",
                    "errorMessage" to "External storage provider refused rename"
                )
            }
            val newDocId = runCatching { DocumentsContract.getDocumentId(renamedUri) }.getOrDefault("")
            return mapOf(
                "success" to true,
                "newUri" to renamedUri.toString(),
                "newPath" to newDocId,
                "newDisplayName" to targetDisplayName,
                "pendingConsentUris" to emptyList<String>(),
                "errorCode" to null,
                "errorMessage" to null
            )
        }

        // Conflict pre-check for direct path
        if (filePath.isNotBlank() && UriSafetyGuard.isSafeExternalFilePath(context, filePath)) {
            val src = File(filePath)
            val parent = src.parentFile
            if (parent != null && parent.exists()) {
                val conflict = parent.listFiles()?.firstOrNull {
                    it.name.equals(targetDisplayName, ignoreCase = true) &&
                        !it.absolutePath.equals(src.absolutePath, ignoreCase = true)
                }
                if (conflict != null) {
                    return mapOf(
                        "success" to false,
                        "errorCode" to "conflict_exists",
                        "errorMessage" to "A file with this name already exists"
                    )
                }
            }
        }

        // Branch 2: MediaStore API 29+ DISPLAY_NAME update
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
            parsedUri != null &&
            parsedUri.scheme.equals("content", ignoreCase = true) &&
            isMediaStoreUri(parsedUri)
        ) {
            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, targetDisplayName)
            }
            try {
                val updated = context.contentResolver.update(parsedUri, values, null, null)
                if (updated > 0) {
                    val newPath = queryMediaStoreDataPath(parsedUri)
                        ?: if (filePath.isNotBlank()) File(File(filePath).parentFile, targetDisplayName).absolutePath else ""
                    return mapOf(
                        "success" to true,
                        "newUri" to parsedUri.toString(),
                        "newPath" to newPath,
                        "newDisplayName" to targetDisplayName,
                        "pendingConsentUris" to emptyList<String>(),
                        "errorCode" to null,
                        "errorMessage" to null
                    )
                }
            } catch (se: SecurityException) {
                val consentUri = resolveMediaStoreConsentUri(parsedUri, filePath)
                if (consentUri != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    return mapOf(
                        "success" to false,
                        "pendingConsentUris" to listOf(consentUri.toString()),
                        "errorCode" to "needs_consent",
                        "errorMessage" to se.message
                    )
                }
            } catch (_: Throwable) {
                // Fall through to direct File rename fallback
            }
        }

        // Branch 3: Direct POSIX File rename + MediaScanner re-index
        if (filePath.isNotBlank() && UriSafetyGuard.isSafeExternalFilePath(context, filePath)) {
            val src = File(filePath)
            val parent = src.parentFile
            if (src.exists() && src.isFile && parent != null) {
                val dest = File(parent, targetDisplayName)
                if (dest.exists() && !dest.absolutePath.equals(src.absolutePath, ignoreCase = true)) {
                    return mapOf(
                        "success" to false,
                        "errorCode" to "conflict_exists",
                        "errorMessage" to "A file with this name already exists"
                    )
                }
                val renamed = runCatching { src.renameTo(dest) }.getOrDefault(false)
                if (renamed) {
                    scanPathAsync(src.absolutePath)
                    val newUri = scanPathBlocking(dest.absolutePath) ?: Uri.fromFile(dest).toString()
                    return mapOf(
                        "success" to true,
                        "newUri" to newUri,
                        "newPath" to dest.absolutePath,
                        "newDisplayName" to dest.name,
                        "pendingConsentUris" to emptyList<String>(),
                        "errorCode" to null,
                        "errorMessage" to null
                    )
                }
            }
        }

        // If direct rename failed on Android 11+ because file isn't app-owned, request MediaStore write consent
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val consentUri = parsedUri?.let { resolveMediaStoreConsentUri(it, filePath) }
                ?: resolveMediaStoreConsentUriByPath(filePath)
            if (consentUri != null) {
                return mapOf(
                    "success" to false,
                    "pendingConsentUris" to listOf(consentUri.toString()),
                    "errorCode" to "needs_consent",
                    "errorMessage" to "Write permission required"
                )
            }
        }

        return mapOf(
            "success" to false,
            "errorCode" to "rename_failed",
            "errorMessage" to "Could not rename file"
        )
    }

    /**
     * Real on-disk / MediaStore / SAF folder rename preserving nested structure and returning migrated URIs.
     */
    fun renameFolder(
        folderPath: String,
        rawNewName: String,
        childItems: List<Map<String, String>> = emptyList(),
        treeUri: String? = null,
        folderDocumentUri: String? = null
    ): Map<String, Any?> {
        val cleanName = UriSafetyGuard.sanitizeFolderName(rawNewName)
        if (cleanName.isEmpty()) {
            return mapOf("success" to false, "errorCode" to "invalid_name", "errorMessage" to "Invalid folder name")
        }

        // Branch 1: SAF folder rename
        if (!treeUri.isNullOrBlank() && !folderDocumentUri.isNullOrBlank()) {
            if (!UriSafetyGuard.isPlayableOrReadableUri(context, folderDocumentUri)) {
                return mapOf("success" to false, "errorCode" to "invalid_uri", "errorMessage" to "Blocked folder URI")
            }
            val renamedUri = runCatching {
                DocumentsContract.renameDocument(context.contentResolver, Uri.parse(folderDocumentUri), cleanName)
            }.getOrElse { err ->
                return mapOf(
                    "success" to false,
                    "errorCode" to "rename_failed",
                    "errorMessage" to (err.message ?: "SAF folder rename failed")
                )
            } ?: return mapOf(
                "success" to false,
                "errorCode" to "rename_failed",
                "errorMessage" to "External storage provider refused folder rename"
            )
            val newDocId = runCatching { DocumentsContract.getDocumentId(renamedUri) }.getOrDefault("")
            return mapOf(
                "success" to true,
                "newFolderPath" to newDocId,
                "newUri" to renamedUri.toString(),
                "newFolderName" to cleanName,
                "migratedUris" to emptyMap<String, String>(),
                "pendingConsentUris" to emptyList<String>(),
                "errorCode" to null,
                "errorMessage" to null
            )
        }

        // Branch 2: Direct filesystem folder rename
        if (folderPath.isBlank() ||
            !UriSafetyGuard.isSafeExternalFilePath(context, folderPath) ||
            UriSafetyGuard.isProtectedStorageRoot(folderPath)
        ) {
            return mapOf(
                "success" to false,
                "errorCode" to "not_allowed",
                "errorMessage" to "Protected or invalid folder path"
            )
        }

        val srcDir = File(folderPath)
        val parentDir = srcDir.parentFile
            ?: return mapOf("success" to false, "errorCode" to "invalid_path", "errorMessage" to "Missing parent folder")
        val destDir = File(parentDir, cleanName)
        if (destDir.absolutePath.equals(srcDir.absolutePath, ignoreCase = true)) {
            return mapOf(
                "success" to true,
                "newFolderPath" to srcDir.absolutePath,
                "newFolderName" to srcDir.name,
                "migratedUris" to emptyMap<String, String>(),
                "pendingConsentUris" to emptyList<String>()
            )
        }
        val dup = parentDir.listFiles()?.firstOrNull {
            it.name.equals(cleanName, ignoreCase = true) &&
                !it.absolutePath.equals(srcDir.absolutePath, ignoreCase = true)
        }
        if (dup != null) {
            return mapOf(
                "success" to false,
                "errorCode" to "conflict_exists",
                "errorMessage" to "A folder with that name already exists"
            )
        }

        if (srcDir.exists() && srcDir.isDirectory && runCatching { srcDir.renameTo(destDir) }.getOrDefault(false)) {
            val migratedUris = linkedMapOf<String, String>()
            val oldPrefix = srcDir.absolutePath.replace('\\', '/').trimEnd('/')
            val newPrefix = destDir.absolutePath.replace('\\', '/').trimEnd('/')
            for (item in childItems) {
                val oldUri = item["contentUri"].orEmpty()
                val oldFilePath = item["filePath"].orEmpty().replace('\\', '/')
                if (oldFilePath.startsWith("$oldPrefix/", ignoreCase = true)) {
                    val rel = oldFilePath.substring(oldPrefix.length + 1)
                    val newFilePath = "$newPrefix/$rel"
                    scanPathAsync(oldFilePath)
                    val newUri = scanPathBlocking(newFilePath)
                    if (oldUri.isNotEmpty() && !newUri.isNullOrBlank()) {
                        migratedUris[oldUri] = newUri
                    }
                }
            }
            // Also scan any unindexed files in destDir
            scanDirectoryAsync(destDir)
            return mapOf(
                "success" to true,
                "newFolderPath" to destDir.absolutePath,
                "newFolderName" to destDir.name,
                "migratedUris" to migratedUris,
                "pendingConsentUris" to emptyList<String>(),
                "errorCode" to null,
                "errorMessage" to null
            )
        }

        // Branch 3: Android 10+ Scoped Storage MediaStore RELATIVE_PATH rename preserving nested subfolders
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q && childItems.isNotEmpty()) {
            val storageRoot = Environment.getExternalStorageDirectory().absolutePath.trimEnd('/')
            val oldPrefix = srcDir.absolutePath.replace('\\', '/').trimEnd('/')
            val newPrefix = destDir.absolutePath.replace('\\', '/').trimEnd('/')
            if (newPrefix.startsWith("$storageRoot/", ignoreCase = true)) {
                runCatching { destDir.mkdirs() }
                val consentUris = mutableListOf<Uri>()
                val migratedUris = linkedMapOf<String, String>()
                var failed = 0

                for (item in childItems) {
                    val uriStr = item["contentUri"].orEmpty()
                    val oldPath = item["filePath"].orEmpty().replace('\\', '/')
                    if (uriStr.isBlank()) {
                        failed++
                        continue
                    }
                    val parsed = runCatching { Uri.parse(uriStr) }.getOrNull() ?: continue
                    val subDirRel = if (oldPath.startsWith("$oldPrefix/", ignoreCase = true)) {
                        val relFile = oldPath.substring(oldPrefix.length + 1)
                        val relParent = relFile.substringBeforeLast('/', "")
                        val destParentAbs = if (relParent.isEmpty()) newPrefix else "$newPrefix/$relParent"
                        destParentAbs.removePrefix("$storageRoot/").trimEnd('/') + "/"
                    } else {
                        newPrefix.removePrefix("$storageRoot/").trimEnd('/') + "/"
                    }

                    val values = ContentValues().apply {
                        put(MediaStore.MediaColumns.RELATIVE_PATH, subDirRel)
                    }
                    try {
                        val updated = context.contentResolver.update(parsed, values, null, null)
                        if (updated > 0) {
                            migratedUris[uriStr] = uriStr
                        } else {
                            failed++
                        }
                    } catch (se: SecurityException) {
                        val consentUri = resolveMediaStoreConsentUri(parsed, oldPath)
                        if (consentUri != null) {
                            consentUris.add(consentUri)
                        } else {
                            failed++
                        }
                    } catch (_: Throwable) {
                        failed++
                    }
                }

                if (consentUris.isNotEmpty() && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    return mapOf(
                        "success" to false,
                        "newFolderPath" to destDir.absolutePath,
                        "newFolderName" to cleanName,
                        "migratedUris" to migratedUris,
                        "pendingConsentUris" to consentUris.map { it.toString() },
                        "errorCode" to "needs_consent",
                        "errorMessage" to "Write permission required to rename folder items"
                    )
                }
                if (failed == 0) {
                    deleteEmptyDirectoriesBottomUp(srcDir)
                    return mapOf(
                        "success" to true,
                        "newFolderPath" to destDir.absolutePath,
                        "newFolderName" to cleanName,
                        "migratedUris" to migratedUris,
                        "pendingConsentUris" to emptyList<String>(),
                        "errorCode" to null,
                        "errorMessage" to null
                    )
                }
            }
        }

        return mapOf(
            "success" to false,
            "errorCode" to "rename_failed",
            "errorMessage" to "Could not rename folder"
        )
    }

    /**
     * Pre-flight case-insensitive duplicate-name conflict check before copy/move/restore.
     */
    fun checkConflicts(
        items: List<Map<String, String>>,
        targetDirPath: String,
        targetTreeUri: String? = null,
        targetDocumentId: String? = null
    ): Map<String, Any> {
        val existingByLower = readExistingNamesLower(targetDirPath, targetTreeUri, targetDocumentId)
        val conflicts = ArrayList<Map<String, Any>>()
        val targetNorm = targetDirPath.replace('\\', '/').trimEnd('/').lowercase(Locale.ROOT)

        for (item in items) {
            val uri = item["contentUri"].orEmpty()
            val path = item["filePath"].orEmpty()
            val isDir = item["isDirectory"].equals("true", ignoreCase = true)
            val displayName = item["displayName"].orEmpty().ifBlank {
                File(path).name.ifBlank { resolveDisplayNameFromUri(uri) }
            }
            if (displayName.isBlank()) continue

            // Same-directory self check (not a duplicate collision — handled as no-op)
            if (targetTreeUri.isNullOrBlank() && path.isNotBlank()) {
                val srcParent = File(path).parent?.replace('\\', '/')?.trimEnd('/')?.lowercase(Locale.ROOT)
                if (srcParent == targetNorm) continue
            }

            val existing = existingByLower[displayName.lowercase(Locale.ROOT)]
            if (existing != null) {
                conflicts.add(
                    mapOf(
                        "sourceUri" to uri,
                        "sourcePath" to path,
                        "displayName" to displayName,
                        "isDirectory" to isDir,
                        "existingPath" to existing
                    )
                )
            }
        }

        return mapOf(
            "hasConflicts" to conflicts.isNotEmpty(),
            "conflicts" to conflicts
        )
    }

    /**
     * Copies single files, multiple files, or recursive folder trees across any storage pair
     * (Internal↔Internal, External↔Internal, Internal↔External, External↔External) with
     * byte-count verification, conflict policy handling, progress updates, and cancellation.
     */
    fun copyItems(
        items: List<Map<String, String>>,
        targetDirPath: String,
        targetTreeUri: String? = null,
        targetDocumentId: String? = null,
        conflictPolicy: String = "keepBoth",
        includeSidecars: Boolean = true,
        progressCb: ((completed: Int, total: Int, bytesCopied: Long, totalBytes: Long, currentName: String) -> Unit)? = null,
        cancelFlag: AtomicBoolean? = null
    ): FileBatchOutcome {
        return executeBatchTransfer(
            items = items,
            targetDirPath = targetDirPath,
            targetTreeUri = targetTreeUri,
            targetDocumentId = targetDocumentId,
            isMove = false,
            conflictPolicy = conflictPolicy,
            includeSidecars = includeSidecars,
            progressCb = progressCb,
            cancelFlag = cancelFlag
        )
    }

    /**
     * Moves single files, multiple files, or recursive folder trees across internal or external storage,
     * preserving nested folder trees and sibling sidecar subtitles, with pre-flight safety guards,
     * MediaStore consent tracking (exact consent-item mapping — zero double-counting), and rollback safety.
     */
    fun moveItems(
        items: List<Map<String, String>>,
        targetDirPath: String,
        targetTreeUri: String? = null,
        targetDocumentId: String? = null,
        conflictPolicy: String = "keepBoth",
        includeSidecars: Boolean = true,
        progressCb: ((completed: Int, total: Int, bytesCopied: Long, totalBytes: Long, currentName: String) -> Unit)? = null,
        cancelFlag: AtomicBoolean? = null
    ): FileBatchOutcome {
        return executeBatchTransfer(
            items = items,
            targetDirPath = targetDirPath,
            targetTreeUri = targetTreeUri,
            targetDocumentId = targetDocumentId,
            isMove = true,
            conflictPolicy = conflictPolicy,
            includeSidecars = includeSidecars,
            progressCb = progressCb,
            cancelFlag = cancelFlag
        )
    }

    private fun executeBatchTransfer(
        items: List<Map<String, String>>,
        targetDirPath: String,
        targetTreeUri: String?,
        targetDocumentId: String?,
        isMove: Boolean,
        conflictPolicy: String,
        includeSidecars: Boolean,
        progressCb: ((completed: Int, total: Int, bytesCopied: Long, totalBytes: Long, currentName: String) -> Unit)?,
        cancelFlag: AtomicBoolean?
    ): FileBatchOutcome {
        if (items.isEmpty()) {
            return FileBatchOutcome(success = true, succeededCount = 0, failedCount = 0, skippedCount = 0)
        }
        val toSaf = !targetTreeUri.isNullOrBlank()
        val storageRoot = Environment.getExternalStorageDirectory().absolutePath.trimEnd('/')

        var targetSafDir: DocumentFile? = null
        var targetPosixDir: File? = null

        if (toSaf) {
            targetSafDir = resolveSafDirectory(targetTreeUri, targetDocumentId, targetDirPath)
            if (targetSafDir == null || !targetSafDir.exists()) {
                return FileBatchOutcome(
                    success = false,
                    succeededCount = 0,
                    failedCount = items.size,
                    skippedCount = 0,
                    errorCode = "volume_disconnected",
                    errorMessage = "Target external storage is not accessible"
                )
            }
            if (!targetSafDir.canWrite()) {
                return FileBatchOutcome(
                    success = false,
                    succeededCount = 0,
                    failedCount = items.size,
                    skippedCount = 0,
                    errorCode = "not_writable",
                    errorMessage = "Target external storage is read-only"
                )
            }
        } else {
            if (targetDirPath.isBlank() ||
                !UriSafetyGuard.isSafeExternalFilePath(context, targetDirPath) ||
                isForbiddenSystemPath(targetDirPath, storageRoot)
            ) {
                return FileBatchOutcome(
                    success = false,
                    succeededCount = 0,
                    failedCount = items.size,
                    skippedCount = 0,
                    errorCode = "not_allowed",
                    errorMessage = "Target directory is not allowed"
                )
            }
            targetPosixDir = File(targetDirPath)
            runCatching { if (!targetPosixDir.exists()) targetPosixDir.mkdirs() }
        }

        var succeeded = 0
        var failed = 0
        var skipped = 0
        var cancelled = false
        val migratedUris = linkedMapOf<String, String>()
        val migratedPaths = linkedMapOf<String, String>()
        val conflicts = mutableListOf<Map<String, Any>>()
        val consentUris = mutableListOf<Uri>()
        val consentItems = mutableListOf<Map<String, String>>()
        var lastError: String? = null
        val totalBytes = estimateTotalBytes(items)
        var cumulativeBytes = 0L

        for ((idx, item) in items.withIndex()) {
            if (cancelFlag?.get() == true) {
                cancelled = true
                break
            }
            val uriStr = item["contentUri"].orEmpty()
            val filePath = item["filePath"].orEmpty()
            val isDir = item["isDirectory"].equals("true", ignoreCase = true)
            val srcTreeUri = item["treeUri"].orEmpty()
            val rawRelSubDir = item["relativeSubDir"].orEmpty().trim().trim('/')
            val displayName = UriSafetyGuard.sanitizeFileName(
                item["displayName"].orEmpty().ifBlank {
                    File(filePath).name.ifBlank { resolveDisplayNameFromUri(uriStr).ifBlank { "media" } }
                }
            )
            if (displayName.isEmpty()) {
                failed++
                continue
            }

            // Anti-recursion check for folders
            if (isDir) {
                val res = transferFolderRecursive(
                    item = item,
                    folderName = displayName,
                    targetPosixRoot = targetPosixDir,
                    targetSafRoot = targetSafDir,
                    targetTreeUri = targetTreeUri,
                    isMove = isMove,
                    conflictPolicy = conflictPolicy,
                    progressCb = { _, _, bytesDelta, name ->
                        cumulativeBytes += bytesDelta
                        progressCb?.invoke(idx, items.size, cumulativeBytes, totalBytes, name)
                    },
                    cancelFlag = cancelFlag
                )
                succeeded += res.succeededCount
                failed += res.failedCount
                skipped += res.skippedCount
                migratedUris.putAll(res.migratedUriMap)
                migratedPaths.putAll(res.migratedPathMap)
                conflicts.addAll(res.conflicts)
                consentUris.addAll(res.pendingConsentUris)
                consentItems.addAll(res.pendingConsentItems)
                if (res.cancelled) {
                    cancelled = true
                    break
                }
                if (res.errorMessage != null) lastError = res.errorMessage
                continue
            }

            // Resolve nested target subdir (preserves folder hierarchy instead of flattening!)
            val effectivePosixDir = if (!toSaf) {
                resolveNestedPosixDir(targetPosixDir!!, rawRelSubDir)
            } else null
            val effectiveSafDir = if (toSaf) {
                resolveOrCreateNestedSafDir(targetSafDir!!, rawRelSubDir)
            } else null

            if (toSaf && effectiveSafDir == null) {
                failed++
                lastError = "Could not create nested subfolder on external storage"
                continue
            }

            // No-op check when moving to same directory
            if (isMove && !toSaf && filePath.isNotBlank() && effectivePosixDir != null) {
                val srcParent = File(filePath).parent?.replace('\\', '/')?.trimEnd('/')
                val dstNorm = effectivePosixDir.absolutePath.replace('\\', '/').trimEnd('/')
                if (srcParent != null && srcParent.equals(dstNorm, ignoreCase = true)) {
                    succeeded++
                    if (uriStr.isNotEmpty()) migratedUris[uriStr] = uriStr
                    continue
                }
            }

            // Conflict check
            val existingMap = if (toSaf) {
                readExistingNamesLowerSaf(effectiveSafDir!!)
            } else {
                readExistingNamesLowerPosix(effectivePosixDir!!)
            }
            val hasCollision = existingMap.containsKey(displayName.lowercase(Locale.ROOT))
            var resolvedName = displayName

            if (hasCollision) {
                when (conflictPolicy.lowercase(Locale.ROOT)) {
                    "ask" -> {
                        conflicts.add(
                            mapOf(
                                "sourceUri" to uriStr,
                                "sourcePath" to filePath,
                                "displayName" to displayName,
                                "isDirectory" to false,
                                "existingPath" to (existingMap[displayName.lowercase(Locale.ROOT)] ?: "")
                            )
                        )
                        continue
                    }
                    "skip" -> {
                        skipped++
                        continue
                    }
                    "cancel" -> {
                        cancelled = true
                        break
                    }
                    "keepboth" -> {
                        resolvedName = resolveUniqueFileName(displayName, existingMap.keys)
                    }
                    "replace" -> {
                        resolvedName = displayName
                    }
                    else -> {
                        resolvedName = resolveUniqueFileName(displayName, existingMap.keys)
                    }
                }
            }

            val shouldReplace = hasCollision && conflictPolicy.equals("replace", ignoreCase = true)

            // Fast Path 1: Internal MediaStore RELATIVE_PATH move (no collision, API 29+, same primary volume)
            if (isMove && !toSaf && !hasCollision &&
                Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
                uriStr.startsWith("content://", ignoreCase = true) &&
                effectivePosixDir != null &&
                effectivePosixDir.absolutePath.startsWith("$storageRoot/")
            ) {
                val parsed = runCatching { Uri.parse(uriStr) }.getOrNull()
                if (parsed != null && isMediaStoreUri(parsed)) {
                    val relPath = effectivePosixDir.absolutePath.removePrefix("$storageRoot/").trimEnd('/') + "/"
                    val values = ContentValues().apply {
                        put(MediaStore.MediaColumns.RELATIVE_PATH, relPath)
                        if (resolvedName != displayName) {
                            put(MediaStore.MediaColumns.DISPLAY_NAME, resolvedName)
                        }
                    }
                    val updated = try {
                        context.contentResolver.update(parsed, values, null, null) > 0
                    } catch (se: SecurityException) {
                        val consentUri = resolveMediaStoreConsentUri(parsed, filePath)
                        if (consentUri != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                            consentUris.add(consentUri)
                            consentItems.add(item)
                        } else {
                            failed++
                        }
                        lastError = se.message
                        continue
                    } catch (e: Throwable) {
                        lastError = e.message
                        false
                    }
                    if (updated) {
                        val newPath = queryMediaStoreDataPath(parsed)
                            ?: File(effectivePosixDir, resolvedName).absolutePath
                        if (includeSidecars && filePath.isNotBlank()) {
                            transferSiblingSidecarsPosix(File(filePath), effectivePosixDir, isMove = true)
                        }
                        succeeded++
                        migratedUris[uriStr] = uriStr
                        if (filePath.isNotBlank()) migratedPaths[filePath] = newPath
                        progressCb?.invoke(idx + 1, items.size, cumulativeBytes, totalBytes, resolvedName)
                        continue
                    }
                }
            }

            // Fast Path 2: Same POSIX volume atomic rename (when moving & no replace conflict)
            if (isMove && !toSaf && !shouldReplace &&
                filePath.isNotBlank() &&
                UriSafetyGuard.isSafeExternalFilePath(context, filePath) &&
                effectivePosixDir != null
            ) {
                val src = File(filePath)
                val dest = File(effectivePosixDir, resolvedName)
                if (src.exists() && src.isFile && runCatching { src.renameTo(dest) }.getOrDefault(false)) {
                    if (includeSidecars) {
                        transferSiblingSidecarsPosix(src, effectivePosixDir, isMove = true)
                    }
                    scanPathAsync(src.absolutePath)
                    val scannedUri = scanPathBlocking(dest.absolutePath) ?: Uri.fromFile(dest).toString()
                    succeeded++
                    if (uriStr.isNotEmpty()) migratedUris[uriStr] = scannedUri
                    migratedPaths[filePath] = dest.absolutePath
                    progressCb?.invoke(idx + 1, items.size, cumulativeBytes, totalBytes, resolvedName)
                    continue
                }
            }

            // Universal Safe Streaming Path: Copy + Verify Exact Byte Count (+ Delete Source if Move)
            val transferResult = streamTransferSingleFile(
                sourceUri = uriStr,
                sourcePath = filePath,
                targetName = resolvedName,
                targetPosixDir = effectivePosixDir,
                targetSafDir = effectiveSafDir,
                replaceExisting = shouldReplace,
                cancelFlag = cancelFlag,
                onBytes = { delta ->
                    cumulativeBytes += delta
                    progressCb?.invoke(idx, items.size, cumulativeBytes, totalBytes, resolvedName)
                }
            )

            if (transferResult.cancelled) {
                cancelled = true
                break
            }
            if (!transferResult.ok) {
                failed++
                lastError = transferResult.errorMessage
                continue
            }

            if (includeSidecars && !toSaf && filePath.isNotBlank() && effectivePosixDir != null) {
                transferSiblingSidecarsPosix(File(filePath), effectivePosixDir, isMove = isMove)
            }

            // If Move, delete source ONLY AFTER verified destination write succeeded!
            if (isMove) {
                val deletedSource = deleteSourceAfterVerifiedMove(uriStr, filePath, srcTreeUri)
                if (deletedSource.needsConsent && deletedSource.consentUri != null) {
                    // Destination copy is verified; ask OS consent to remove original source
                    consentUris.add(deletedSource.consentUri)
                    consentItems.add(
                        item + mapOf(
                            "_verifiedDestUri" to transferResult.destUri,
                            "_verifiedDestPath" to transferResult.destPath
                        )
                    )
                    continue
                }
                if (!deletedSource.deleted) {
                    // Rollback verified copy so we don't leave unexpected duplicates if move source couldn't be removed
                    rollbackDestFile(transferResult.destUri, transferResult.destPath, toSaf)
                    failed++
                    lastError = deletedSource.errorMessage ?: "Could not remove source file after copy"
                    continue
                }
            }

            succeeded++
            if (uriStr.isNotEmpty() && transferResult.destUri.isNotEmpty()) {
                migratedUris[uriStr] = transferResult.destUri
            }
            if (filePath.isNotBlank() && transferResult.destPath.isNotEmpty()) {
                migratedPaths[filePath] = transferResult.destPath
            }
            progressCb?.invoke(idx + 1, items.size, cumulativeBytes, totalBytes, resolvedName)
        }

        return FileBatchOutcome(
            success = !cancelled && failed == 0 && conflicts.isEmpty() && consentUris.isEmpty(),
            succeededCount = succeeded,
            failedCount = failed,
            skippedCount = skipped,
            cancelled = cancelled,
            migratedUriMap = migratedUris,
            migratedPathMap = migratedPaths,
            conflicts = conflicts,
            pendingConsentUris = consentUris,
            pendingConsentItems = consentItems,
            errorCode = when {
                cancelled -> "cancelled"
                conflicts.isNotEmpty() -> "conflict_exists"
                consentUris.isNotEmpty() -> "needs_consent"
                failed > 0 -> "partial_failure"
                else -> null
            },
            errorMessage = lastError
        )
    }

    private fun transferFolderRecursive(
        item: Map<String, String>,
        folderName: String,
        targetPosixRoot: File?,
        targetSafRoot: DocumentFile?,
        targetTreeUri: String?,
        isMove: Boolean,
        conflictPolicy: String,
        progressCb: (completed: Int, total: Int, bytesDelta: Long, name: String) -> Unit,
        cancelFlag: AtomicBoolean?
    ): FileBatchOutcome {
        val srcPath = item["filePath"].orEmpty()
        val srcTreeUri = item["treeUri"].orEmpty()
        val srcDocId = item["documentId"].orEmpty()
        val toSaf = targetSafRoot != null

        // Prevent moving/copying a folder into itself or into a descendant
        if (!toSaf && srcPath.isNotBlank() && targetPosixRoot != null) {
            val cSrc = UriSafetyGuard.canonicalOrNull(srcPath)
            val cDst = UriSafetyGuard.canonicalOrNull(File(targetPosixRoot, folderName).absolutePath)
            if (cSrc != null && cDst != null &&
                (cDst.equals(cSrc, ignoreCase = true) || cDst.startsWith("$cSrc/", ignoreCase = true))
            ) {
                return FileBatchOutcome(
                    success = false,
                    succeededCount = 0,
                    failedCount = 1,
                    skippedCount = 0,
                    errorCode = "invalid_target",
                    errorMessage = "Cannot transfer a folder into itself"
                )
            }
        }

        // Fast POSIX same-volume folder rename when moving directly
        if (isMove && !toSaf && srcPath.isNotBlank() && targetPosixRoot != null &&
            UriSafetyGuard.isSafeExternalFilePath(context, srcPath)
        ) {
            val srcDir = File(srcPath)
            val destDir = File(targetPosixRoot, folderName)
            if (srcDir.exists() && srcDir.isDirectory && !destDir.exists()) {
                if (runCatching { srcDir.renameTo(destDir) }.getOrDefault(false)) {
                    scanDirectoryAsync(destDir)
                    return FileBatchOutcome(
                        success = true,
                        succeededCount = 1,
                        failedCount = 0,
                        skippedCount = 0,
                        migratedPathMap = mapOf(srcPath to destDir.absolutePath)
                    )
                }
            }
        }

        // Collect all descendant files preserving relativeSubDir
        val childPayloads = ArrayList<Map<String, String>>()
        if (srcTreeUri.isNotBlank()) {
            val srcSafDir = resolveSafDirectory(srcTreeUri, srcDocId, srcPath)
            if (srcSafDir == null || !srcSafDir.exists()) {
                return FileBatchOutcome(
                    success = false,
                    succeededCount = 0,
                    failedCount = 1,
                    skippedCount = 0,
                    errorCode = "volume_disconnected",
                    errorMessage = "Source external folder is not accessible"
                )
            }
            collectSafTreeRecursive(srcSafDir, srcTreeUri, folderName, childPayloads)
        } else if (srcPath.isNotBlank() && UriSafetyGuard.isSafeExternalFilePath(context, srcPath)) {
            val srcDir = File(srcPath)
            if (!srcDir.exists() || !srcDir.isDirectory) {
                return FileBatchOutcome(
                    success = false,
                    succeededCount = 0,
                    failedCount = 1,
                    skippedCount = 0,
                    errorCode = "not_found",
                    errorMessage = "Source folder does not exist"
                )
            }
            collectPosixTreeRecursive(srcDir, folderName, childPayloads)
        }

        // Create empty destination root folder even if folder has 0 files
        if (toSaf) {
            resolveOrCreateNestedSafDir(targetSafRoot, folderName)
        } else {
            val destRoot = File(targetPosixRoot!!, folderName)
            runCatching { if (!destRoot.exists()) destRoot.mkdirs() }
        }

        if (childPayloads.isEmpty()) {
            if (isMove) {
                if (srcTreeUri.isNotBlank()) {
                    runCatching { resolveSafDirectory(srcTreeUri, srcDocId, srcPath)?.delete() }
                } else if (srcPath.isNotBlank()) {
                    deleteEmptyDirectoriesBottomUp(File(srcPath))
                }
            }
            return FileBatchOutcome(success = true, succeededCount = 1, failedCount = 0, skippedCount = 0)
        }

        var prevBytes = 0L
        val subOutcome = executeBatchTransfer(
            items = childPayloads,
            targetDirPath = targetPosixRoot?.absolutePath.orEmpty(),
            targetTreeUri = targetTreeUri,
            targetDocumentId = targetSafRoot?.let { runCatching { DocumentsContract.getDocumentId(it.uri) }.getOrNull() },
            isMove = isMove,
            conflictPolicy = conflictPolicy,
            includeSidecars = false, // Already enumerated all files including sidecars
            progressCb = { done, total, bytes, _, name ->
                val delta = (bytes - prevBytes).coerceAtLeast(0L)
                prevBytes = bytes
                progressCb(done, total, delta, name)
            },
            cancelFlag = cancelFlag
        )

        if (isMove && subOutcome.success && subOutcome.failedCount == 0 && subOutcome.pendingConsentUris.isEmpty()) {
            if (srcTreeUri.isNotBlank()) {
                runCatching { resolveSafDirectory(srcTreeUri, srcDocId, srcPath)?.delete() }
            } else if (srcPath.isNotBlank() && !UriSafetyGuard.isProtectedStorageRoot(srcPath)) {
                deleteEmptyDirectoriesBottomUp(File(srcPath))
            }
        }
        return subOutcome
    }

    /**
     * Computes non-blocking folder stats on background executor.
     */
    fun getFolderStats(folderPath: String, treeUri: String? = null, documentId: String? = null): Map<String, Any> {
        var videoCount = 0
        var audioCount = 0
        var subfolderCount = 0
        var totalSize = 0L
        var latestModSec = 0L

        if (!treeUri.isNullOrBlank()) {
            val dir = resolveSafDirectory(treeUri, documentId, folderPath)
            if (dir != null && dir.exists()) {
                fun walkSaf(node: DocumentFile, depth: Int) {
                    if (depth > 8) return
                    for (c in node.listFiles()) {
                        val name = c.name ?: continue
                        if (name.startsWith(".")) continue
                        val mod = c.lastModified() / 1000L
                        if (mod > latestModSec) latestModSec = mod
                        if (c.isDirectory) {
                            subfolderCount++
                            walkSaf(c, depth + 1)
                        } else {
                            val ext = name.substringAfterLast('.', "").lowercase(Locale.ROOT)
                            if (ext in LocalMediaScanner.ALL_VIDEO_EXTENSIONS) {
                                videoCount++
                                totalSize += c.length().coerceAtLeast(0L)
                            } else if (ext in LocalMediaScanner.ALL_AUDIO_EXTENSIONS) {
                                audioCount++
                                totalSize += c.length().coerceAtLeast(0L)
                            }
                        }
                    }
                }
                runCatching { walkSaf(dir, 0) }
            }
        } else if (folderPath.isNotBlank() && UriSafetyGuard.isSafeExternalFilePath(context, folderPath)) {
            val root = File(folderPath)
            if (root.exists() && root.isDirectory) {
                fun walkFile(node: File, depth: Int) {
                    if (depth > 8) return
                    val children = runCatching { node.listFiles() }.getOrNull().orEmpty()
                    for (c in children) {
                        if (c.name.startsWith(".")) continue
                        val mod = c.lastModified() / 1000L
                        if (mod > latestModSec) latestModSec = mod
                        if (c.isDirectory) {
                            subfolderCount++
                            walkFile(c, depth + 1)
                        } else {
                            val ext = c.extension.lowercase(Locale.ROOT)
                            if (ext in LocalMediaScanner.ALL_VIDEO_EXTENSIONS) {
                                videoCount++
                                totalSize += c.length().coerceAtLeast(0L)
                            } else if (ext in LocalMediaScanner.ALL_AUDIO_EXTENSIONS) {
                                audioCount++
                                totalSize += c.length().coerceAtLeast(0L)
                            }
                        }
                    }
                }
                runCatching { walkFile(root, 0) }
            }
        }

        return mapOf(
            "videoCount" to videoCount,
            "audioCount" to audioCount,
            "subfolderCount" to subfolderCount,
            "totalSizeBytes" to totalSize,
            "modifiedAtSec" to latestModSec
        )
    }

    // --- Internal Streaming & Verification Helpers ---

    private data class SingleTransferResult(
        val ok: Boolean,
        val destUri: String = "",
        val destPath: String = "",
        val bytesCopied: Long = 0L,
        val cancelled: Boolean = false,
        val errorMessage: String? = null
    )

    private fun streamTransferSingleFile(
        sourceUri: String,
        sourcePath: String,
        targetName: String,
        targetPosixDir: File?,
        targetSafDir: DocumentFile?,
        replaceExisting: Boolean,
        cancelFlag: AtomicBoolean?,
        onBytes: (Long) -> Unit
    ): SingleTransferResult {
        val expectedSize = probeSourceByteSize(sourceUri, sourcePath)
        val input = openSourceInputStream(sourceUri, sourcePath)
            ?: return SingleTransferResult(ok = false, errorMessage = "Source file is unreadable or disconnected")

        if (targetSafDir != null) {
            val mime = LocalMediaScanner.guessMediaMime(targetName)
            val tempName = if (replaceExisting) ".oh_tmp_${System.currentTimeMillis()}_$targetName" else targetName
            val destDoc = runCatching { targetSafDir.createFile(mime, tempName) }.getOrNull()
                ?: run {
                    runCatching { input.close() }
                    return SingleTransferResult(ok = false, errorMessage = "Failed to create file on external storage")
                }

            val output = runCatching { context.contentResolver.openOutputStream(destDoc.uri) }.getOrNull()
                ?: run {
                    runCatching { input.close() }
                    runCatching { destDoc.delete() }
                    return SingleTransferResult(ok = false, errorMessage = "Failed to open external output stream")
                }

            val copyRes = copyStreamChecked(input, output, expectedSize, cancelFlag, onBytes)
            if (!copyRes.ok) {
                runCatching { destDoc.delete() }
                return SingleTransferResult(
                    ok = false,
                    cancelled = copyRes.cancelled,
                    errorMessage = copyRes.errorMessage
                )
            }

            var finalUri = destDoc.uri
            if (replaceExisting) {
                val existing = targetSafDir.listFiles().firstOrNull {
                    it.name.equals(targetName, ignoreCase = true) && it.uri != destDoc.uri
                }
                runCatching { existing?.delete() }
                val renamed = runCatching {
                    DocumentsContract.renameDocument(context.contentResolver, destDoc.uri, targetName)
                }.getOrNull()
                if (renamed != null) finalUri = renamed
            }
            val docId = runCatching { DocumentsContract.getDocumentId(finalUri) }.getOrDefault("")
            return SingleTransferResult(
                ok = true,
                destUri = finalUri.toString(),
                destPath = docId,
                bytesCopied = copyRes.bytesCopied
            )
        }

        // POSIX target directory
        val dir = targetPosixDir
            ?: run {
                runCatching { input.close() }
                return SingleTransferResult(ok = false, errorMessage = "Missing destination folder")
            }
        runCatching { if (!dir.exists()) dir.mkdirs() }
        val finalFile = File(dir, targetName)
        val tempFile = File(dir, ".oh_tmp_${System.currentTimeMillis()}_$targetName")

        val output = runCatching { FileOutputStream(tempFile) }.getOrNull()
            ?: run {
                runCatching { input.close() }
                return SingleTransferResult(ok = false, errorMessage = "Cannot write to target folder")
            }

        val copyRes = copyStreamChecked(input, output, expectedSize, cancelFlag, onBytes)
        if (!copyRes.ok) {
            runCatching { if (tempFile.exists()) tempFile.delete() }
            return SingleTransferResult(
                ok = false,
                cancelled = copyRes.cancelled,
                errorMessage = copyRes.errorMessage
            )
        }

        val swapped = runCatching {
            if (replaceExisting && finalFile.exists()) {
                finalFile.delete()
            }
            tempFile.renameTo(finalFile)
        }.getOrDefault(false)

        if (!swapped || !finalFile.exists() || (expectedSize >= 0L && finalFile.length() != expectedSize)) {
            runCatching { if (tempFile.exists()) tempFile.delete() }
            return SingleTransferResult(ok = false, errorMessage = "Failed to finalize copied file")
        }

        val scannedUri = scanPathBlocking(finalFile.absolutePath) ?: Uri.fromFile(finalFile).toString()
        return SingleTransferResult(
            ok = true,
            destUri = scannedUri,
            destPath = finalFile.absolutePath,
            bytesCopied = copyRes.bytesCopied
        )
    }

    private data class StreamCopyResult(
        val ok: Boolean,
        val bytesCopied: Long = 0L,
        val cancelled: Boolean = false,
        val errorMessage: String? = null
    )

    private fun copyStreamChecked(
        input: InputStream,
        output: OutputStream,
        expectedBytes: Long,
        cancelFlag: AtomicBoolean?,
        onBytes: (Long) -> Unit
    ): StreamCopyResult {
        var copied = 0L
        return try {
            BufferedInputStream(input, 64 * 1024).use { bis ->
                BufferedOutputStream(output, 64 * 1024).use { bos ->
                    val buf = ByteArray(64 * 1024)
                    while (true) {
                        if (cancelFlag?.get() == true) {
                            return StreamCopyResult(ok = false, bytesCopied = copied, cancelled = true, errorMessage = "Cancelled")
                        }
                        val n = bis.read(buf)
                        if (n <= 0) break
                        bos.write(buf, 0, n)
                        copied += n
                        onBytes(n.toLong())
                    }
                    bos.flush()
                }
            }
            if (expectedBytes >= 0L && copied != expectedBytes) {
                StreamCopyResult(
                    ok = false,
                    bytesCopied = copied,
                    errorMessage = "Byte verification mismatch ($copied != $expectedBytes)"
                )
            } else {
                StreamCopyResult(ok = true, bytesCopied = copied)
            }
        } catch (ioe: IOException) {
            StreamCopyResult(ok = false, bytesCopied = copied, errorMessage = ioe.message ?: "I/O error (device disconnected?)")
        } catch (t: Throwable) {
            StreamCopyResult(ok = false, bytesCopied = copied, errorMessage = t.message ?: t.javaClass.simpleName)
        }
    }

    private data class SourceDeleteOutcome(
        val deleted: Boolean,
        val needsConsent: Boolean = false,
        val consentUri: Uri? = null,
        val errorMessage: String? = null
    )

    private fun deleteSourceAfterVerifiedMove(
        sourceUri: String,
        sourcePath: String,
        sourceTreeUri: String
    ): SourceDeleteOutcome {
        val parsed = if (sourceUri.isNotBlank()) runCatching { Uri.parse(sourceUri) }.getOrNull() else null

        if (sourceTreeUri.isNotBlank() || (parsed != null && isSafDocumentUri(parsed))) {
            val ok = parsed != null && runCatching {
                DocumentsContract.deleteDocument(context.contentResolver, parsed)
            }.getOrDefault(false)
            return SourceDeleteOutcome(deleted = ok, errorMessage = if (ok) null else "SAF source delete failed")
        }

        if (parsed != null && parsed.scheme.equals("content", ignoreCase = true)) {
            try {
                if (context.contentResolver.delete(parsed, null, null) > 0) {
                    return SourceDeleteOutcome(deleted = true)
                }
            } catch (se: SecurityException) {
                val consentUri = resolveMediaStoreConsentUri(parsed, sourcePath)
                if (consentUri != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    return SourceDeleteOutcome(deleted = false, needsConsent = true, consentUri = consentUri, errorMessage = se.message)
                }
            } catch (_: Throwable) {}
        }

        if (sourcePath.isNotBlank() && UriSafetyGuard.isSafeExternalFilePath(context, sourcePath)) {
            val f = File(sourcePath)
            if (f.exists() && f.isFile && runCatching { f.delete() }.getOrDefault(false)) {
                scanPathAsync(sourcePath)
                return SourceDeleteOutcome(deleted = true)
            }
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val consentUri = parsed?.let { resolveMediaStoreConsentUri(it, sourcePath) }
                ?: resolveMediaStoreConsentUriByPath(sourcePath)
            if (consentUri != null) {
                return SourceDeleteOutcome(deleted = false, needsConsent = true, consentUri = consentUri)
            }
        }
        return SourceDeleteOutcome(deleted = false, errorMessage = "Unable to delete source file")
    }

    private fun rollbackDestFile(destUri: String, destPath: String, isSaf: Boolean) {
        if (isSaf && destUri.startsWith("content://", ignoreCase = true)) {
            runCatching { DocumentsContract.deleteDocument(context.contentResolver, Uri.parse(destUri)) }
        } else if (destPath.isNotBlank()) {
            runCatching { File(destPath).delete() }
            scanPathAsync(destPath)
        }
    }

    // --- MediaStore, SAF & Path Helpers ---

    fun resolveMediaStoreConsentUri(uri: Uri, filePath: String): Uri? {
        val raw = uri.toString()
        if (raw.contains("/video/media/") ||
            raw.contains("/audio/media/") ||
            raw.contains("/images/media/") ||
            raw.contains("/downloads/")
        ) {
            return uri
        }
        return resolveMediaStoreConsentUriByPath(filePath)
    }

    fun resolveMediaStoreConsentUriByPath(filePath: String): Uri? {
        if (filePath.isBlank()) return null
        val candidates = listOf(
            (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) MediaStore.Video.Media.getContentUri(MediaStore.VOLUME_EXTERNAL) else MediaStore.Video.Media.EXTERNAL_CONTENT_URI)
                to MediaStore.Video.Media.EXTERNAL_CONTENT_URI,
            (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL) else MediaStore.Audio.Media.EXTERNAL_CONTENT_URI)
                to MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        )
        for ((queryCol, baseUri) in candidates) {
            val found = runCatching {
                @Suppress("DEPRECATION")
                context.contentResolver.query(
                    queryCol,
                    arrayOf(MediaStore.MediaColumns._ID),
                    "${MediaStore.MediaColumns.DATA} = ?",
                    arrayOf(filePath),
                    null
                )?.use { c ->
                    if (c.moveToFirst()) ContentUris.withAppendedId(baseUri, c.getLong(0)) else null
                }
            }.getOrNull()
            if (found != null) return found
        }
        return null
    }

    private fun transferSiblingSidecarsPosix(srcVideo: File, destDir: File, isMove: Boolean) {
        val parent = srcVideo.parentFile ?: return
        if (!parent.exists() || !parent.isDirectory) return
        val stem = srcVideo.nameWithoutExtension.lowercase(Locale.ROOT)
        if (stem.length < 2) return
        val siblings = runCatching { parent.listFiles() }.getOrNull().orEmpty()
        for (s in siblings) {
            if (!s.isFile) continue
            val ext = s.extension.lowercase(Locale.ROOT)
            if (ext !in LocalMediaScanner.SUBTITLE_EXTENSIONS) continue
            val subStem = s.nameWithoutExtension.lowercase(Locale.ROOT)
            if (subStem == stem || subStem.startsWith("$stem.") || subStem.startsWith("${stem}_")) {
                val target = File(destDir, s.name)
                if (!target.exists()) {
                    runCatching {
                        if (isMove) {
                            if (!s.renameTo(target)) {
                                s.copyTo(target, overwrite = false)
                                if (target.length() == s.length()) s.delete()
                            }
                        } else {
                            s.copyTo(target, overwrite = false)
                        }
                    }
                }
            }
        }
    }

    private fun collectPosixTreeRecursive(dir: File, relPrefix: String, out: MutableList<Map<String, String>>) {
        val children = runCatching { dir.listFiles() }.getOrNull().orEmpty()
        for (c in children) {
            if (c.name.startsWith(".")) continue
            if (c.isDirectory) {
                collectPosixTreeRecursive(c, "$relPrefix/${c.name}", out)
            } else if (c.isFile) {
                out.add(
                    mapOf(
                        "contentUri" to (resolveMediaStoreConsentUriByPath(c.absolutePath)?.toString() ?: Uri.fromFile(c).toString()),
                        "filePath" to c.absolutePath,
                        "displayName" to c.name,
                        "isDirectory" to "false",
                        "relativeSubDir" to relPrefix
                    )
                )
            }
        }
    }

    private fun collectSafTreeRecursive(
        dir: DocumentFile,
        treeUri: String,
        relPrefix: String,
        out: MutableList<Map<String, String>>
    ) {
        for (c in dir.listFiles()) {
            val name = c.name ?: continue
            if (name.startsWith(".")) continue
            if (c.isDirectory) {
                collectSafTreeRecursive(c, treeUri, "$relPrefix/$name", out)
            } else if (c.isFile) {
                val docId = runCatching { DocumentsContract.getDocumentId(c.uri) }.getOrDefault("")
                out.add(
                    mapOf(
                        "contentUri" to c.uri.toString(),
                        "filePath" to docId,
                        "displayName" to name,
                        "treeUri" to treeUri,
                        "documentId" to docId,
                        "isDirectory" to "false",
                        "relativeSubDir" to relPrefix
                    )
                )
            }
        }
    }

    private fun resolveNestedPosixDir(base: File, relSubDir: String): File {
        if (relSubDir.isBlank() || UriSafetyGuard.hasTraversalSegment(relSubDir)) return base
        val nested = File(base, relSubDir)
        runCatching { if (!nested.exists()) nested.mkdirs() }
        return nested
    }

    private fun resolveOrCreateNestedSafDir(base: DocumentFile, relSubDir: String): DocumentFile? {
        if (relSubDir.isBlank()) return base
        if (UriSafetyGuard.hasTraversalSegment(relSubDir)) return null
        var curr = base
        for (seg in relSubDir.replace('\\', '/').split('/').filter { it.isNotEmpty() && it != "." }) {
            val existing = curr.listFiles().firstOrNull { it.isDirectory && it.name.equals(seg, ignoreCase = true) }
            curr = existing ?: curr.createDirectory(seg) ?: return null
        }
        return curr
    }

    private fun resolveSafDirectory(treeUriString: String, documentId: String?, relativePath: String): DocumentFile? {
        return runCatching {
            val treeUri = Uri.parse(treeUriString)
            if (!documentId.isNullOrBlank()) {
                val docUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, documentId)
                DocumentFile.fromTreeUri(context, docUri)
            } else if (relativePath.isNotBlank() && !relativePath.startsWith("content://")) {
                volumeRegistry.resolveDocumentFile(treeUriString, relativePath)
            } else {
                DocumentFile.fromTreeUri(context, treeUri)
            }
        }.getOrNull()
    }

    private fun readExistingNamesLower(
        dirPath: String,
        treeUri: String?,
        documentId: String?
    ): Map<String, String> {
        if (!treeUri.isNullOrBlank()) {
            val dir = resolveSafDirectory(treeUri, documentId, dirPath) ?: return emptyMap()
            return readExistingNamesLowerSaf(dir)
        }
        if (dirPath.isBlank() || !UriSafetyGuard.isSafeExternalFilePath(context, dirPath)) return emptyMap()
        return readExistingNamesLowerPosix(File(dirPath))
    }

    private fun readExistingNamesLowerPosix(dir: File): Map<String, String> {
        val out = HashMap<String, String>()
        val files = runCatching { dir.listFiles() }.getOrNull().orEmpty()
        for (f in files) {
            out[f.name.lowercase(Locale.ROOT)] = f.absolutePath
        }
        return out
    }

    private fun readExistingNamesLowerSaf(dir: DocumentFile): Map<String, String> {
        val out = HashMap<String, String>()
        for (c in dir.listFiles()) {
            val name = c.name ?: continue
            out[name.lowercase(Locale.ROOT)] = c.uri.toString()
        }
        return out
    }

    private fun probeSourceByteSize(uriStr: String, filePath: String): Long {
        if (filePath.isNotBlank() && UriSafetyGuard.isSafeExternalFilePath(context, filePath)) {
            val f = File(filePath)
            if (f.exists() && f.isFile) return f.length()
        }
        if (uriStr.startsWith("content://", ignoreCase = true) &&
            UriSafetyGuard.isPlayableOrReadableUri(context, uriStr)
        ) {
            return runCatching {
                context.contentResolver.openAssetFileDescriptor(Uri.parse(uriStr), "r")?.use { it.length } ?: -1L
            }.getOrDefault(-1L)
        }
        return -1L
    }

    private fun openSourceInputStream(uriStr: String, filePath: String): InputStream? {
        if (uriStr.startsWith("content://", ignoreCase = true) &&
            UriSafetyGuard.isPlayableOrReadableUri(context, uriStr)
        ) {
            val s = runCatching { context.contentResolver.openInputStream(Uri.parse(uriStr)) }.getOrNull()
            if (s != null) return s
        }
        if (filePath.isNotBlank() && UriSafetyGuard.isSafeExternalFilePath(context, filePath)) {
            val f = File(filePath)
            if (f.exists() && f.isFile && f.canRead()) {
                return runCatching { FileInputStream(f) }.getOrNull()
            }
        }
        return null
    }

    private fun estimateTotalBytes(items: List<Map<String, String>>): Long {
        var total = 0L
        for (item in items) {
            val sz = item["sizeBytes"]?.toLongOrNull() ?: probeSourceByteSize(
                item["contentUri"].orEmpty(),
                item["filePath"].orEmpty()
            )
            if (sz > 0L) total += sz
        }
        return total
    }

    private fun queryMediaStoreDataPath(uri: Uri): String? {
        return runCatching {
            @Suppress("DEPRECATION")
            context.contentResolver.query(uri, arrayOf(MediaStore.MediaColumns.DATA), null, null, null)?.use { c ->
                if (c.moveToFirst()) c.getString(0)?.takeIf { it.isNotBlank() } else null
            }
        }.getOrNull()
    }

    private fun resolveDisplayNameFromUri(rawUri: String): String {
        return runCatching {
            val uri = Uri.parse(rawUri)
            if (uri.scheme.equals("content", ignoreCase = true)) {
                context.contentResolver.query(
                    uri,
                    arrayOf(android.provider.OpenableColumns.DISPLAY_NAME),
                    null,
                    null,
                    null
                )?.use { c ->
                    if (c.moveToFirst()) return@runCatching c.getString(0).orEmpty()
                }
            }
            uri.lastPathSegment?.substringAfterLast('/').orEmpty()
        }.getOrDefault("")
    }

    private fun buildTargetFileNamePreservingExt(rawNewName: String, currentDisplayName: String): String {
        val clean = UriSafetyGuard.sanitizeFileName(rawNewName)
        if (clean.isEmpty()) return ""
        val curDot = currentDisplayName.lastIndexOf('.')
        val curExt = if (curDot > 0 && curDot < currentDisplayName.length - 1) {
            currentDisplayName.substring(curDot)
        } else ""
        return if (curExt.isNotEmpty() && !clean.endsWith(curExt, ignoreCase = true)) {
            "$clean$curExt"
        } else {
            clean
        }
    }

    private fun isMediaStoreUri(uri: Uri): Boolean =
        uri.authority.equals(MediaStore.AUTHORITY, ignoreCase = true)

    private fun isSafDocumentUri(uri: Uri): Boolean =
        uri.scheme.equals("content", ignoreCase = true) && !isMediaStoreUri(uri)

    private fun isForbiddenSystemPath(path: String, storageRoot: String): Boolean {
        val cPath = UriSafetyGuard.canonicalOrNull(path) ?: return true
        val cRoot = UriSafetyGuard.canonicalOrNull(storageRoot) ?: return true
        if (cPath.equals("$cRoot/Android/data", ignoreCase = true) ||
            cPath.startsWith("$cRoot/Android/data/", ignoreCase = true) ||
            cPath.equals("$cRoot/Android/obb", ignoreCase = true) ||
            cPath.startsWith("$cRoot/Android/obb/", ignoreCase = true)
        ) {
            return true
        }
        return false
    }

    private fun deleteEmptyDirectoriesBottomUp(dir: File) {
        if (!dir.exists() || !dir.isDirectory) return
        if (UriSafetyGuard.isProtectedStorageRoot(dir.absolutePath)) return
        val children = runCatching { dir.listFiles() }.getOrNull().orEmpty()
        for (c in children) {
            if (c.isDirectory) deleteEmptyDirectoriesBottomUp(c)
        }
        if (runCatching { dir.listFiles()?.isEmpty() == true }.getOrDefault(false)) {
            runCatching { dir.delete() }
        }
    }

    private fun scanPathAsync(path: String) {
        if (path.isBlank()) return
        runCatching { MediaScannerConnection.scanFile(context, arrayOf(path), null, null) }
    }

    private fun scanPathBlocking(path: String): String? {
        if (path.isBlank()) return null
        var scanned: Uri? = null
        val latch = CountDownLatch(1)
        runCatching {
            MediaScannerConnection.scanFile(context, arrayOf(path), null) { _, uri ->
                scanned = uri
                latch.countDown()
            }
            latch.await(2, TimeUnit.SECONDS)
        }
        return scanned?.toString()
    }

    private fun scanDirectoryAsync(dir: File) {
        val paths = mutableListOf<String>()
        fun collect(d: File, depth: Int) {
            if (depth > 6 || paths.size >= 500) return
            for (c in runCatching { d.listFiles() }.getOrNull().orEmpty()) {
                if (c.isDirectory) collect(c, depth + 1) else paths.add(c.absolutePath)
            }
        }
        collect(dir, 0)
        if (paths.isNotEmpty()) {
            runCatching { MediaScannerConnection.scanFile(context, paths.toTypedArray(), null, null) }
        }
    }

    private fun resolveUniqueFileName(desired: String, existingLower: Set<String>): String {
        val trimmed = desired.trim().ifEmpty { "media" }
        if (trimmed.lowercase(Locale.ROOT) !in existingLower) return trimmed
        val dot = trimmed.lastIndexOf('.')
        val hasExt = dot > 0 && dot < trimmed.length - 1
        val base = if (hasExt) trimmed.substring(0, dot) else trimmed
        val ext = if (hasExt) trimmed.substring(dot) else ""
        var i = 1
        while (i < 10_000) {
            val candidate = "$base ($i)$ext"
            if (candidate.lowercase(Locale.ROOT) !in existingLower) return candidate
            i++
        }
        return "${base}_${System.currentTimeMillis()}$ext"
    }
}
