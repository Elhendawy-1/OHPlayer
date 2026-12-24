package com.ohplayer.app

import android.content.ContentValues
import android.content.Context
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import java.io.File
import java.util.Locale

data class NativeMoveOutcome(
    val succeededCount: Int,
    val failedCount: Int,
    val movedUriMap: Map<String, String>,
    val pendingConsentUris: List<Uri>,
    val errorMessage: String? = null
)

data class NativeDeleteOutcome(
    val succeededCount: Int,
    val failedCount: Int,
    val deletedUris: List<String>,
    val pendingConsentUris: List<Uri>,
    val errorMessage: String? = null
)

class VideoFileManager(private val context: Context) {

    fun getTargetFolders(): List<Map<String, Any>> {
        val folderCounts = linkedMapOf<String, Int>()
        val storageRoot = Environment.getExternalStorageDirectory().absolutePath.trimEnd('/')

        fun addFolder(path: String, countIncrement: Int) {
            val clean = path.trimEnd('/')
            if (clean.isEmpty()) return
            folderCounts[clean] = (folderCounts[clean] ?: 0) + countIncrement
        }

        // Standard roots so user always has destinations ready
        for (sub in listOf("Movies", "Download", "DCIM")) {
            val dir = File(storageRoot, sub)
            if (dir.exists() || sub == "Movies") {
                addFolder(dir.absolutePath, 0)
            }
        }

        runCatching {
            val collection = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                MediaStore.Video.Media.getContentUri(MediaStore.VOLUME_EXTERNAL)
            } else {
                MediaStore.Video.Media.EXTERNAL_CONTENT_URI
            }
            @Suppress("DEPRECATION")
            val projection = arrayOf(MediaStore.MediaColumns.DATA)
            context.contentResolver.query(collection, projection, null, null, null)?.use { cursor ->
                @Suppress("DEPRECATION")
                val dataCol = cursor.getColumnIndex(MediaStore.MediaColumns.DATA)
                if (dataCol >= 0) {
                    while (cursor.moveToNext()) {
                        val filePath = cursor.getString(dataCol) ?: continue
                        val parent = File(filePath).parent ?: continue
                        addFolder(parent, 1)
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

    private fun isAllowedMediaRootPath(path: String, storageRoot: String): Boolean {
        val clean = path.trimEnd('/')
        return listOf("Movies", "DCIM", "Download").any { root ->
            val allowed = "$storageRoot/$root"
            clean.equals(allowed, ignoreCase = true) ||
                clean.startsWith("$allowed/", ignoreCase = true)
        }
    }

    fun createVideoFolder(parentPath: String, rawFolderName: String): Map<String, Any>? {
        val cleanName = sanitizeFolderName(rawFolderName)
        if (cleanName.isEmpty()) return null
        val storageRoot = Environment.getExternalStorageDirectory().absolutePath.trimEnd('/')
        val baseParent = parentPath.trim().ifEmpty { "$storageRoot/Movies" }
        val targetDir = File(baseParent, cleanName)
        val created = runCatching { targetDir.exists() || targetDir.mkdirs() }.getOrDefault(false)
        // On Android 10+ Scoped Storage, MediaStore RELATIVE_PATH creates the directory on move.
        val allowedScopedTarget = Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
            isAllowedMediaRootPath(targetDir.absolutePath, storageRoot)
        if (!created && !allowedScopedTarget) return null

        val path = targetDir.absolutePath
        val rel = if (path.startsWith("$storageRoot/")) {
            path.removePrefix("$storageRoot/")
        } else {
            targetDir.name
        }
        return mapOf(
            "path" to path,
            "displayName" to targetDir.name,
            "relativePath" to rel,
            "videoCount" to 0
        )
    }

    fun moveVideos(
        items: List<Map<String, String>>,
        targetDirPath: String
    ): NativeMoveOutcome {
        val targetDir = File(targetDirPath)
        runCatching {
            if (!targetDir.exists()) {
                targetDir.mkdirs()
            }
        }
        val storageRoot = Environment.getExternalStorageDirectory().absolutePath.trimEnd('/')
        var succeeded = 0
        var failed = 0
        val movedMap = linkedMapOf<String, String>()
        val consentUris = mutableListOf<Uri>()
        var lastError: String? = null

        for (item in items) {
            val uriStr = item["contentUri"].orEmpty()
            val filePath = item["filePath"].orEmpty()
            val displayName = item["displayName"].orEmpty().ifBlank { "video.mp4" }
            if (uriStr.isEmpty()) {
                failed++
                continue
            }

            if (filePath.isNotEmpty()) {
                val srcParent = File(filePath).parent.orEmpty().trimEnd('/')
                if (srcParent.equals(targetDirPath.trimEnd('/'), ignoreCase = true)) {
                    succeeded++
                    continue
                }
            }

            val parsedUri = Uri.parse(uriStr)

            // API 29+ MediaStore RELATIVE_PATH move for content:// media URIs
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
                parsedUri.scheme.equals("content", ignoreCase = true) &&
                targetDirPath.startsWith("$storageRoot/")
            ) {
                val relPath = targetDirPath.removePrefix("$storageRoot/").trimEnd('/') + "/"
                val values = ContentValues().apply {
                    put(MediaStore.MediaColumns.RELATIVE_PATH, relPath)
                }
                val updated = try {
                    context.contentResolver.update(parsedUri, values, null, null) > 0
                } catch (se: SecurityException) {
                    resolveMediaDeleteUri(parsedUri, filePath)?.let { consentUris += it }
                    lastError = se.message
                    continue
                } catch (e: Exception) {
                    lastError = e.message
                    false
                }
                if (updated) {
                    succeeded++
                    movedMap[uriStr] = uriStr
                    continue
                }
            }

            // Fallback direct File move
            if (filePath.isNotEmpty()) {
                val src = File(filePath)
                if (src.exists()) {
                    val existingNames = targetDir.list()?.map { it.lowercase(Locale.ROOT) }?.toSet() ?: emptySet()
                    val destName = resolveUniqueFileName(displayName, existingNames)
                    val dest = File(targetDir, destName)
                    val moved = runCatching {
                        if (src.renameTo(dest)) {
                            true
                        } else {
                            src.copyTo(dest, overwrite = false)
                            src.delete()
                        }
                    }.getOrDefault(false)
                    if (moved) {
                        MediaScannerConnection.scanFile(
                            context,
                            arrayOf(src.absolutePath),
                            null,
                            null
                        )
                        var scannedUri: Uri? = null
                        val latch = java.util.concurrent.CountDownLatch(1)
                        MediaScannerConnection.scanFile(
                            context,
                            arrayOf(dest.absolutePath),
                            null
                        ) { _, uri ->
                            scannedUri = uri
                            latch.countDown()
                        }
                        runCatching { latch.await(2, java.util.concurrent.TimeUnit.SECONDS) }
                        succeeded++
                        movedMap[uriStr] = scannedUri?.toString() ?: Uri.fromFile(dest).toString()
                        continue
                    }
                }
            }
            failed++
        }

        return NativeMoveOutcome(
            succeededCount = succeeded,
            failedCount = failed,
            movedUriMap = movedMap,
            pendingConsentUris = consentUris,
            errorMessage = lastError
        )
    }

    fun deleteVideos(items: List<Map<String, String>>): NativeDeleteOutcome {
        var succeeded = 0
        var failed = 0
        val deletedUris = mutableListOf<String>()
        val consentUris = mutableListOf<Uri>()
        var lastError: String? = null

        for (item in items) {
            val uriStr = item["contentUri"].orEmpty()
            val filePath = item["filePath"].orEmpty()
            if (uriStr.isEmpty()) {
                failed++
                continue
            }
            val parsedUri = Uri.parse(uriStr)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R &&
                parsedUri.scheme.equals("content", ignoreCase = true)
            ) {
                val consentUri = resolveMediaDeleteUri(parsedUri, filePath)
                if (consentUri != null) {
                    consentUris += consentUri
                    continue
                }
            }

            val deleted = try {
                if (parsedUri.scheme.equals("content", ignoreCase = true)) {
                    context.contentResolver.delete(parsedUri, null, null) > 0
                } else if (filePath.isNotEmpty()) {
                    File(filePath).delete()
                } else if (parsedUri.scheme.equals("file", ignoreCase = true) && parsedUri.path != null) {
                    File(parsedUri.path!!).delete()
                } else {
                    false
                }
            } catch (e: Exception) {
                lastError = e.message
                false
            }
            if (deleted) {
                succeeded++
                deletedUris += uriStr
            } else {
                failed++
            }
        }

        return NativeDeleteOutcome(
            succeededCount = succeeded,
            failedCount = failed,
            deletedUris = deletedUris,
            pendingConsentUris = consentUris,
            errorMessage = lastError
        )
    }

    private fun resolveMediaDeleteUri(uri: Uri, filePath: String): Uri? {
        val raw = uri.toString()
        if (raw.contains("/video/media/") ||
            raw.contains("/audio/media/") ||
            raw.contains("/images/media/") ||
            raw.contains("/downloads/")
        ) {
            return uri
        }
        if (filePath.isNotEmpty()) {
            runCatching {
                val videoCollection = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    MediaStore.Video.Media.getContentUri(MediaStore.VOLUME_EXTERNAL)
                } else {
                    MediaStore.Video.Media.EXTERNAL_CONTENT_URI
                }
                @Suppress("DEPRECATION")
                context.contentResolver.query(
                    videoCollection,
                    arrayOf(MediaStore.Video.Media._ID),
                    "${MediaStore.MediaColumns.DATA} = ?",
                    arrayOf(filePath),
                    null
                )?.use { cursor ->
                    if (cursor.moveToFirst()) {
                        val id = cursor.getLong(0)
                        return@runCatching android.content.ContentUris.withAppendedId(
                            MediaStore.Video.Media.EXTERNAL_CONTENT_URI,
                            id
                        )
                    }
                }
                null
            }.getOrNull()?.let { return it }
        }
        return null
    }

    private fun sanitizeFolderName(raw: String): String {
        var cleaned = raw
            .replace(Regex("[\\x00-\\x1F\\x7F]"), "")
            .trim()
            .replace(Regex("[\\\\/:*?\"<>|]"), "_")
            .replace(Regex("\\s+"), " ")
            .trim()
        while (cleaned.startsWith('.')) cleaned = cleaned.drop(1).trim()
        while (cleaned.endsWith('.')) cleaned = cleaned.dropLast(1).trim()
        if (cleaned.length > 64) cleaned = cleaned.take(64).trim()
        while (cleaned.endsWith('.')) cleaned = cleaned.dropLast(1).trim()
        return cleaned
    }

    private fun resolveUniqueFileName(desired: String, existingLower: Set<String>): String {
        val trimmed = desired.trim().ifEmpty { "video.mp4" }
        if (trimmed.lowercase(Locale.ROOT) !in existingLower) return trimmed
        val dot = trimmed.lastIndexOf('.')
        val hasExt = dot > 0 && dot < trimmed.length - 1
        val base = if (hasExt) trimmed.substring(0, dot) else trimmed
        val ext = if (hasExt) trimmed.substring(dot) else ""
        var i = 1
        while (i < 10000) {
            val candidate = "$base ($i)$ext"
            if (candidate.lowercase(Locale.ROOT) !in existingLower) return candidate
            i++
        }
        return "${base}_${System.currentTimeMillis()}$ext"
    }
}
