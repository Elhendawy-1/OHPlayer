package com.ohplayer.app

import android.content.ContentResolver
import android.content.Context
import android.content.IntentSender
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.StatFs
import android.provider.DocumentsContract
import android.provider.MediaStore
import androidx.documentfile.provider.DocumentFile
import org.json.JSONArray
import org.json.JSONObject
import java.io.BufferedInputStream
import java.io.BufferedOutputStream
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.io.IOException
import java.io.InputStream
import java.security.DigestInputStream
import java.security.MessageDigest
import java.util.Locale
import java.util.UUID
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean

data class RecycleMoveOutcome(
    val success: Boolean,
    val stagedEntries: List<Map<String, Any?>>,
    val pendingConsentEntries: List<Map<String, Any?>>,
    val pendingConsentUris: List<Uri>,
    val failedCount: Int,
    val cancelled: Boolean = false,
    val errorCode: String? = null,
    val errorMessage: String? = null
) {
    fun toMap(): Map<String, Any?> = mapOf(
        "success" to success,
        "stagedEntries" to stagedEntries,
        "pendingConsentEntries" to pendingConsentEntries,
        "pendingConsentUris" to pendingConsentUris.map { it.toString() },
        "succeededCount" to stagedEntries.size,
        "failedCount" to failedCount,
        "cancelled" to cancelled,
        "errorCode" to errorCode,
        "errorMessage" to errorMessage
    )
}

data class RecycleRestoreOutcome(
    val success: Boolean,
    val restoredEntries: List<Map<String, Any?>>,
    val conflicts: List<Map<String, Any>>,
    val skippedCount: Int,
    val failedEntries: List<Map<String, Any>>,
    val cancelled: Boolean = false,
    val errorCode: String? = null,
    val errorMessage: String? = null
) {
    fun toMap(): Map<String, Any?> = mapOf(
        "success" to success,
        "restoredEntries" to restoredEntries,
        "conflicts" to conflicts,
        "succeededCount" to restoredEntries.size,
        "skippedCount" to skippedCount,
        "failedCount" to failedEntries.size,
        "failedEntries" to failedEntries,
        "cancelled" to cancelled,
        "errorCode" to errorCode,
        "errorMessage" to errorMessage
    )
}

/**
 * Real filesystem-backed 30-day Recycle Bin manager.
 *
 * Stages trashed videos, audio files, and recursive folders inside
 * `<appExternalFilesDir>/.recycle_bin/<uuid>/` with `.nomedia` so trashed media
 * immediately disappears from Android Gallery/MediaStore.
 *
 * Enforces:
 * - Free-space check via StatFs before staging
 * - Safe copy + byte-count (+ SHA-256 for <= 32 MB) verification BEFORE source deletion
 * - Full rollback if MediaStore delete consent is denied or transfer is cancelled
 * - Conflict-safe restore back to internal or external SAF location (never silent overwrite)
 * - Strict canonical `.recycle_bin/` confinement on every permanent delete/purge
 */
class RecycleBinNativeManager(
    private val context: Context,
    private val volumeRegistry: StorageVolumeRegistry = StorageVolumeRegistry(context),
    private val fileOps: UnifiedFileOpsManager = UnifiedFileOpsManager(context, volumeRegistry)
) {

    companion object {
        const val RETENTION_DAYS = 30L
        const val RETENTION_MS = RETENTION_DAYS * 24L * 60L * 60L * 1000L
        private const val SAFETY_FREE_SPACE_MARGIN_BYTES = 16L * 1024L * 1024L
        private const val SHA256_VERIFY_MAX_BYTES = 32L * 1024L * 1024L
        private const val ORPHAN_GRACE_MS = 5L * 60L * 1000L
    }

    fun ensureTrashRoot(): File {
        val root = UriSafetyGuard.getRecycleBinRootDir(context)
        if (!root.exists()) {
            root.mkdirs()
        }
        val nomedia = File(root, ".nomedia")
        if (!nomedia.exists()) {
            runCatching { nomedia.createNewFile() }
        }
        return root
    }

    /**
     * Moves single/multi videos, audio files, or recursive folders (internal or external SAF)
     * into the Recycle Bin vault.
     */
    fun moveToRecycleBin(
        items: List<Map<String, Any?>>,
        progressCb: ((completed: Int, total: Int, bytesCopied: Long, totalBytes: Long, currentName: String) -> Unit)? = null,
        cancelFlag: AtomicBoolean? = null
    ): RecycleMoveOutcome {
        if (items.isEmpty()) {
            return RecycleMoveOutcome(
                success = true,
                stagedEntries = emptyList(),
                pendingConsentEntries = emptyList(),
                pendingConsentUris = emptyList(),
                failedCount = 0
            )
        }

        val trashRoot = ensureTrashRoot()
        val requiredBytes = estimateRequiredBytes(items)
        val availableBytes = runCatching { StatFs(trashRoot.absolutePath).availableBytes }.getOrDefault(0L)
        if (requiredBytes > 0L && availableBytes < requiredBytes + SAFETY_FREE_SPACE_MARGIN_BYTES) {
            return RecycleMoveOutcome(
                success = false,
                stagedEntries = emptyList(),
                pendingConsentEntries = emptyList(),
                pendingConsentUris = emptyList(),
                failedCount = items.size,
                errorCode = "insufficient_space",
                errorMessage = "Not enough free storage to move items to Recycle Bin"
            )
        }

        val stagedEntries = mutableListOf<Map<String, Any?>>()
        val pendingConsentEntries = mutableListOf<Map<String, Any?>>()
        val pendingConsentUris = mutableListOf<Uri>()
        var failedCount = 0
        var cancelled = false
        var lastError: String? = null
        var cumulativeBytes = 0L
        val nowMs = System.currentTimeMillis()
        val expiresAtMs = nowMs + RETENTION_MS

        for ((idx, item) in items.withIndex()) {
            if (cancelFlag?.get() == true) {
                cancelled = true
                break
            }

            val originalUri = item["contentUri"]?.toString().orEmpty()
            val originalPath = item["filePath"]?.toString().orEmpty()
            val itemType = item["itemType"]?.toString()?.ifBlank { "video" } ?: "video"
            val displayName = UriSafetyGuard.sanitizeFileName(
                item["displayName"]?.toString().orEmpty().ifBlank {
                    File(originalPath).name.ifBlank { "item_${idx + 1}" }
                }
            )
            val mimeType = item["mimeType"]?.toString().orEmpty().ifBlank {
                if (itemType == "folder") DocumentsContract.Document.MIME_TYPE_DIR
                else LocalMediaScanner.guessMediaMime(displayName)
            }
            val durationMs = (item["durationMs"] as? Number)?.toLong() ?: 0L
            val storageVolumeId = item["storageVolumeId"]?.toString().orEmpty().ifBlank {
                deriveVolumeId(originalPath, item["storageTreeUri"]?.toString().orEmpty())
            }
            val storageTreeUri = item["storageTreeUri"]?.toString().orEmpty()
            val originalFolderName = item["folderName"]?.toString().orEmpty().ifBlank {
                File(originalPath).parentFile?.name.orEmpty()
            }
            val metadataSnapshotJson = item["metadataSnapshotJson"]?.toString().orEmpty().ifBlank { "{}" }

            val entryId = UUID.randomUUID().toString()
            val stageDir = File(trashRoot, entryId)
            if (!stageDir.mkdirs()) {
                failedCount++
                lastError = "Unable to create Recycle Bin staging directory"
                continue
            }

            if (itemType == "folder") {
                val folderRes = stageFolderToTrash(
                    entryId = entryId,
                    stageDir = stageDir,
                    originalUri = originalUri,
                    originalPath = originalPath,
                    displayName = displayName,
                    storageTreeUri = storageTreeUri,
                    storageVolumeId = storageVolumeId,
                    metadataSnapshotJson = metadataSnapshotJson,
                    deletedAtMs = nowMs,
                    expiresAtMs = expiresAtMs,
                    cancelFlag = cancelFlag,
                    onBytes = { delta, name ->
                        cumulativeBytes += delta
                        progressCb?.invoke(idx, items.size, cumulativeBytes, requiredBytes, name)
                    }
                )
                if (folderRes.cancelled) {
                    safeDeleteInsideTrash(stageDir)
                    cancelled = true
                    break
                }
                if (folderRes.entry == null) {
                    safeDeleteInsideTrash(stageDir)
                    failedCount++
                    lastError = folderRes.errorMessage
                    continue
                }
                if (folderRes.pendingConsentUris.isNotEmpty()) {
                    pendingConsentEntries.add(folderRes.entry)
                    pendingConsentUris.addAll(folderRes.pendingConsentUris)
                } else {
                    stagedEntries.add(folderRes.entry)
                }
                progressCb?.invoke(idx + 1, items.size, cumulativeBytes, requiredBytes, displayName)
                continue
            }

            // Single file (video or audio)
            val stagedFile = File(stageDir, displayName)
            val originalParentPath = when {
                originalPath.isNotBlank() && storageTreeUri.isBlank() -> File(originalPath).parent.orEmpty()
                else -> item["originalParentPath"]?.toString().orEmpty()
            }
            var stagedBytes = (item["sizeBytes"] as? Number)?.toLong()?.coerceAtLeast(0L) ?: 0L

            // Step A: Try fast atomic rename for internal same-volume POSIX files
            var fastMoved = false
            if (storageTreeUri.isBlank() &&
                originalPath.isNotBlank() &&
                UriSafetyGuard.isSafeExternalFilePath(context, originalPath)
            ) {
                val srcFile = File(originalPath)
                if (srcFile.exists() && srcFile.isFile) {
                    stagedBytes = srcFile.length()
                    if (runCatching { srcFile.renameTo(stagedFile) }.getOrDefault(false) && stagedFile.exists()) {
                        fastMoved = true
                        scanPathAsync(originalPath)
                    }
                }
            }

            if (fastMoved) {
                stagedEntries.add(
                    buildEntryMap(
                        id = entryId,
                        originalUri = originalUri,
                        originalPath = originalPath,
                        originalParentPath = originalParentPath,
                        originalFolderName = originalFolderName,
                        displayName = displayName,
                        itemType = itemType,
                        mimeType = mimeType,
                        sizeBytes = stagedBytes,
                        durationMs = durationMs,
                        storageVolumeId = storageVolumeId,
                        storageTreeUri = storageTreeUri,
                        stagedPath = stagedFile.absolutePath,
                        childManifestJson = "[]",
                        metadataSnapshotJson = metadataSnapshotJson,
                        deletedAt = nowMs,
                        expiresAt = expiresAtMs
                    )
                )
                progressCb?.invoke(idx + 1, items.size, cumulativeBytes, requiredBytes, displayName)
                continue
            }

            // Step B: Safe Copy + Verify Exact Byte Count (+ SHA-256 <= 32MB) → Delete Source
            val copyOutcome = copyAndVerifyToStaging(
                sourceUri = originalUri,
                sourcePath = originalPath,
                destFile = stagedFile,
                cancelFlag = cancelFlag,
                onBytes = { delta ->
                    cumulativeBytes += delta
                    progressCb?.invoke(idx, items.size, cumulativeBytes, requiredBytes, displayName)
                }
            )
            if (copyOutcome.cancelled) {
                safeDeleteInsideTrash(stageDir)
                cancelled = true
                break
            }
            if (!copyOutcome.ok) {
                safeDeleteInsideTrash(stageDir)
                failedCount++
                lastError = copyOutcome.errorMessage
                continue
            }
            stagedBytes = copyOutcome.bytesCopied

            val entryMap = buildEntryMap(
                id = entryId,
                originalUri = originalUri,
                originalPath = originalPath,
                originalParentPath = originalParentPath,
                originalFolderName = originalFolderName,
                displayName = displayName,
                itemType = itemType,
                mimeType = mimeType,
                sizeBytes = stagedBytes,
                durationMs = durationMs,
                storageVolumeId = storageVolumeId,
                storageTreeUri = storageTreeUri,
                stagedPath = stagedFile.absolutePath,
                childManifestJson = "[]",
                metadataSnapshotJson = metadataSnapshotJson,
                deletedAt = nowMs,
                expiresAt = expiresAtMs
            )

            // Delete original source ONLY after staging copy is verified
            val deleteRes = deleteOriginalSource(originalUri, originalPath, storageTreeUri)
            when {
                deleteRes.deleted -> {
                    stagedEntries.add(entryMap)
                }
                deleteRes.needsConsent && deleteRes.consentUri != null -> {
                    pendingConsentEntries.add(entryMap)
                    pendingConsentUris.add(deleteRes.consentUri)
                }
                else -> {
                    // Rollback staged copy so source and bin stay consistent
                    safeDeleteInsideTrash(stageDir)
                    failedCount++
                    lastError = deleteRes.errorMessage ?: "Could not delete source after staging"
                }
            }
            progressCb?.invoke(idx + 1, items.size, cumulativeBytes, requiredBytes, displayName)
        }

        return RecycleMoveOutcome(
            success = !cancelled && failedCount == 0 && pendingConsentUris.isEmpty(),
            stagedEntries = stagedEntries,
            pendingConsentEntries = pendingConsentEntries,
            pendingConsentUris = pendingConsentUris,
            failedCount = failedCount,
            cancelled = cancelled,
            errorCode = when {
                cancelled -> "cancelled"
                pendingConsentUris.isNotEmpty() -> "needs_consent"
                failedCount > 0 -> "partial_failure"
                else -> null
            },
            errorMessage = lastError
        )
    }

    /**
     * Called after Android MediaStore.createDeleteRequest consent finishes.
     * - If approved: cleans up empty source directories if folder entries were trashed & confirms entries.
     * - If rejected: rolls back by deleting staged copies inside `.recycle_bin/` so nothing is leaked!
     */
    fun finalizePendingTrashConsent(
        pendingEntries: List<Map<String, Any?>>,
        approved: Boolean
    ): Map<String, Any?> {
        if (!approved) {
            for (entry in pendingEntries) {
                val stagedPath = entry["stagedPath"]?.toString().orEmpty()
                rollbackStagedPath(stagedPath)
            }
            return mapOf(
                "success" to false,
                "stagedEntries" to emptyList<Map<String, Any?>>(),
                "rolledBackCount" to pendingEntries.size
            )
        }

        for (entry in pendingEntries) {
            val origPath = entry["originalPath"]?.toString().orEmpty()
            val itemType = entry["itemType"]?.toString().orEmpty()
            if (origPath.isNotBlank()) {
                if (itemType == "folder" &&
                    UriSafetyGuard.isSafeExternalFilePath(context, origPath) &&
                    !UriSafetyGuard.isProtectedStorageRoot(origPath)
                ) {
                    deleteEmptyDirectoriesBottomUp(File(origPath))
                } else {
                    scanPathAsync(origPath)
                }
            }
        }
        return mapOf(
            "success" to true,
            "stagedEntries" to pendingEntries,
            "succeededCount" to pendingEntries.size,
            "failedCount" to 0
        )
    }

    /**
     * Restores single files, multiple files, or recursive folder trees back to their original
     * internal or external SAF locations, with conflict protection and MediaScanner re-indexing.
     */
    fun restoreFromRecycleBin(
        entries: List<Map<String, Any?>>,
        conflictPolicy: String = "ask",
        fallbackDir: String? = null,
        progressCb: ((completed: Int, total: Int, currentName: String) -> Unit)? = null,
        cancelFlag: AtomicBoolean? = null
    ): RecycleRestoreOutcome {
        if (entries.isEmpty()) {
            return RecycleRestoreOutcome(
                success = true,
                restoredEntries = emptyList(),
                conflicts = emptyList(),
                skippedCount = 0,
                failedEntries = emptyList()
            )
        }

        val restoredEntries = mutableListOf<Map<String, Any?>>()
        val conflicts = mutableListOf<Map<String, Any>>()
        val failedEntries = mutableListOf<Map<String, Any>>()
        var skippedCount = 0
        var cancelled = false

        for ((idx, entry) in entries.withIndex()) {
            if (cancelFlag?.get() == true) {
                cancelled = true
                break
            }

            val id = entry["id"]?.toString().orEmpty()
            val itemType = entry["itemType"]?.toString().orEmpty().ifBlank { "video" }
            val originalUri = entry["originalUri"]?.toString().orEmpty()
            val originalPath = entry["originalPath"]?.toString().orEmpty()
            val originalParentPath = entry["originalParentPath"]?.toString().orEmpty()
            val displayName = UriSafetyGuard.sanitizeFileName(entry["displayName"]?.toString().orEmpty()).ifBlank { "restored" }
            val storageTreeUri = entry["storageTreeUri"]?.toString().orEmpty()
            val stagedPath = entry["stagedPath"]?.toString().orEmpty()
            val childManifestJson = entry["childManifestJson"]?.toString().orEmpty()

            if (stagedPath.isBlank() || !UriSafetyGuard.isInsideRecycleBinDir(context, stagedPath)) {
                failedEntries.add(mapOf("id" to id, "displayName" to displayName, "errorCode" to "invalid_staged_path"))
                continue
            }
            val stagedEntity = File(stagedPath)
            if (!stagedEntity.exists()) {
                failedEntries.add(mapOf("id" to id, "displayName" to displayName, "errorCode" to "staged_missing"))
                continue
            }

            // Decide destination: external SAF vs internal POSIX (or explicit fallbackDir)
            val useFallback = !fallbackDir.isNullOrBlank()
            val restoreToSaf = !useFallback && storageTreeUri.isNotBlank()

            if (restoreToSaf) {
                val safCheck = checkSafDestinationHealth(storageTreeUri)
                if (safCheck != null) {
                    failedEntries.add(mapOf("id" to id, "displayName" to displayName, "errorCode" to safCheck))
                    continue
                }
            }

            if (itemType == "folder" && stagedEntity.isDirectory) {
                val folderRestore = restoreFolderFromTrash(
                    id = id,
                    stagedDir = stagedEntity,
                    displayName = displayName,
                    originalParentPath = if (useFallback) fallbackDir else originalParentPath,
                    storageTreeUri = if (restoreToSaf) storageTreeUri else "",
                    childManifestJson = childManifestJson,
                    conflictPolicy = conflictPolicy,
                    cancelFlag = cancelFlag
                )
                when {
                    folderRestore.cancelled -> {
                        cancelled = true
                        break
                    }
                    folderRestore.conflict != null -> conflicts.add(folderRestore.conflict)
                    folderRestore.skipped -> skippedCount++
                    folderRestore.restoredMap != null -> {
                        safeDeleteEntryRoot(stagedPath)
                        restoredEntries.add(folderRestore.restoredMap)
                    }
                    else -> failedEntries.add(
                        mapOf(
                            "id" to id,
                            "displayName" to displayName,
                            "errorCode" to (folderRestore.errorCode ?: "restore_failed")
                        )
                    )
                }
                progressCb?.invoke(idx + 1, entries.size, displayName)
                continue
            }

            // Single file restore
            if (restoreToSaf) {
                val targetSafDir = resolveOrCreateSafPath(storageTreeUri, originalParentPath)
                if (targetSafDir == null) {
                    failedEntries.add(mapOf("id" to id, "displayName" to displayName, "errorCode" to "not_writable"))
                    continue
                }
                val existing = targetSafDir.listFiles().firstOrNull { it.name.equals(displayName, ignoreCase = true) }
                var resolvedName = displayName
                if (existing != null) {
                    when (conflictPolicy.lowercase(Locale.ROOT)) {
                        "ask" -> {
                            conflicts.add(
                                mapOf(
                                    "id" to id,
                                    "displayName" to displayName,
                                    "existingPath" to existing.uri.toString(),
                                    "isDirectory" to false
                                )
                            )
                            continue
                        }
                        "skip" -> {
                            skippedCount++
                            continue
                        }
                        "cancel" -> {
                            cancelled = true
                            break
                        }
                        "keepboth" -> {
                            val names = targetSafDir.listFiles().mapNotNull { it.name?.lowercase(Locale.ROOT) }.toSet()
                            resolvedName = resolveUniqueName(displayName, names)
                        }
                    }
                }
                val replace = existing != null && conflictPolicy.equals("replace", ignoreCase = true)
                val mime = LocalMediaScanner.guessMediaMime(resolvedName)
                val tempName = if (replace) ".oh_restore_${System.currentTimeMillis()}_$resolvedName" else resolvedName
                val createdDoc = runCatching { targetSafDir.createFile(mime, tempName) }.getOrNull()
                if (createdDoc == null) {
                    failedEntries.add(mapOf("id" to id, "displayName" to displayName, "errorCode" to "not_writable"))
                    continue
                }
                val copied = copyFileToSafVerified(stagedEntity, createdDoc.uri, cancelFlag)
                if (!copied) {
                    runCatching { createdDoc.delete() }
                    failedEntries.add(mapOf("id" to id, "displayName" to displayName, "errorCode" to "restore_failed"))
                    continue
                }
                var finalUri = createdDoc.uri
                if (replace) {
                    runCatching { existing.delete() }
                    val renamed = runCatching {
                        DocumentsContract.renameDocument(context.contentResolver, createdDoc.uri, resolvedName)
                    }.getOrNull()
                    if (renamed != null) finalUri = renamed
                }
                safeDeleteEntryRoot(stagedPath)
                val docId = runCatching { DocumentsContract.getDocumentId(finalUri) }.getOrDefault("")
                restoredEntries.add(
                    mapOf(
                        "id" to id,
                        "oldUri" to originalUri,
                        "newUri" to finalUri.toString(),
                        "newPath" to docId,
                        "displayName" to resolvedName,
                        "childRestoredMap" to emptyMap<String, String>()
                    )
                )
            } else {
                val targetParent = if (useFallback) {
                    fallbackDir
                } else {
                    originalParentPath.ifBlank { File(originalPath).parent.orEmpty() }
                }
                if (targetParent.isBlank() || !UriSafetyGuard.isSafeExternalFilePath(context, targetParent)) {
                    failedEntries.add(mapOf("id" to id, "displayName" to displayName, "errorCode" to "invalid_destination"))
                    continue
                }
                val parentDir = File(targetParent)
                if (!parentDir.exists()) {
                    // Check if external mount disappeared
                    if (isExternalPosixVolumeDisconnected(targetParent)) {
                        failedEntries.add(mapOf("id" to id, "displayName" to displayName, "errorCode" to "volume_disconnected"))
                        continue
                    }
                    if (!runCatching { parentDir.mkdirs() }.getOrDefault(false)) {
                        failedEntries.add(mapOf("id" to id, "displayName" to displayName, "errorCode" to "not_writable"))
                        continue
                    }
                }
                val existingNames = parentDir.listFiles()?.map { it.name.lowercase(Locale.ROOT) }?.toSet().orEmpty()
                val hasConflict = displayName.lowercase(Locale.ROOT) in existingNames
                var resolvedName = displayName
                if (hasConflict) {
                    when (conflictPolicy.lowercase(Locale.ROOT)) {
                        "ask" -> {
                            conflicts.add(
                                mapOf(
                                    "id" to id,
                                    "displayName" to displayName,
                                    "existingPath" to File(parentDir, displayName).absolutePath,
                                    "isDirectory" to false
                                )
                            )
                            continue
                        }
                        "skip" -> {
                            skippedCount++
                            continue
                        }
                        "cancel" -> {
                            cancelled = true
                            break
                        }
                        "keepboth" -> {
                            resolvedName = resolveUniqueName(displayName, existingNames)
                        }
                    }
                }

                val destFile = File(parentDir, resolvedName)
                val replace = hasConflict && conflictPolicy.equals("replace", ignoreCase = true)
                val restoredOk = restoreStagedFileToPosix(stagedEntity, destFile, replace, cancelFlag)
                if (!restoredOk) {
                    failedEntries.add(mapOf("id" to id, "displayName" to displayName, "errorCode" to "restore_failed"))
                    continue
                }
                safeDeleteEntryRoot(stagedPath)
                val scannedUri = scanPathBlocking(destFile.absolutePath) ?: Uri.fromFile(destFile).toString()
                restoredEntries.add(
                    mapOf(
                        "id" to id,
                        "oldUri" to originalUri,
                        "newUri" to scannedUri,
                        "newPath" to destFile.absolutePath,
                        "displayName" to destFile.name,
                        "childRestoredMap" to emptyMap<String, String>()
                    )
                )
            }
            progressCb?.invoke(idx + 1, entries.size, displayName)
        }

        return RecycleRestoreOutcome(
            success = !cancelled && failedEntries.isEmpty() && conflicts.isEmpty(),
            restoredEntries = restoredEntries,
            conflicts = conflicts,
            skippedCount = skippedCount,
            failedEntries = failedEntries,
            cancelled = cancelled,
            errorCode = when {
                cancelled -> "cancelled"
                conflicts.isNotEmpty() -> "conflict_exists"
                failedEntries.isNotEmpty() -> failedEntries.first()["errorCode"]?.toString()
                else -> null
            }
        )
    }

    /**
     * Physically deletes staged Recycle Bin files/directories.
     * Hard security guard: refuses ANY path not canonically inside `.recycle_bin/`.
     */
    fun permanentlyDelete(stagedPaths: List<String>): Map<String, Any> {
        var deletedCount = 0
        var failedCount = 0
        var freedBytes = 0L
        val deletedPaths = mutableListOf<String>()

        for (rawPath in stagedPaths) {
            if (!UriSafetyGuard.isInsideRecycleBinDir(context, rawPath)) {
                failedCount++
                continue
            }
            val target = resolveEntryRootDir(rawPath) ?: continue
            val bytes = calculateFileSizeRecursive(target)
            val ok = !target.exists() || runCatching { target.deleteRecursively() }.getOrDefault(false)
            if (ok) {
                deletedCount++
                freedBytes += bytes
                deletedPaths.add(rawPath)
            } else {
                failedCount++
            }
        }
        return mapOf(
            "deletedCount" to deletedCount,
            "failedCount" to failedCount,
            "freedBytes" to freedBytes,
            "deletedPaths" to deletedPaths
        )
    }

    /**
     * Non-blocking startup/periodic purge for expired entries + optional orphan directory sweep.
     */
    fun purgeOrphanedAndExpired(
        expiredStagedPaths: List<String>,
        activeStagedPaths: Set<String> = emptySet(),
        sweepOrphans: Boolean = false
    ): Map<String, Any> {
        val expiredResult = permanentlyDelete(expiredStagedPaths)
        var orphanCount = 0
        var orphanFreedBytes = 0L

        if (sweepOrphans) {
            val trashRoot = UriSafetyGuard.getRecycleBinRootDir(context)
            if (trashRoot.exists() && trashRoot.isDirectory) {
                val activeEntryRoots = activeStagedPaths
                    .mapNotNull { resolveEntryRootDir(it)?.canonicalPath?.lowercase(Locale.ROOT) }
                    .toSet()
                val now = System.currentTimeMillis()
                val children = runCatching { trashRoot.listFiles() }.getOrNull().orEmpty()
                for (child in children) {
                    if (child.name == ".nomedia") continue
                    if (!UriSafetyGuard.isInsideRecycleBinDir(context, child.absolutePath)) continue
                    val canonical = UriSafetyGuard.canonicalOrNull(child.absolutePath)?.lowercase(Locale.ROOT) ?: continue
                    if (canonical in activeEntryRoots) continue
                    // Only sweep directories untouched for >5 min so active staging ops are never disturbed
                    if (now - child.lastModified() < ORPHAN_GRACE_MS) continue
                    val sz = calculateFileSizeRecursive(child)
                    if (runCatching { child.deleteRecursively() }.getOrDefault(false)) {
                        orphanCount++
                        orphanFreedBytes += sz
                    }
                }
            }
        }

        return mapOf(
            "expiredDeletedCount" to ((expiredResult["deletedCount"] as? Int) ?: 0),
            "expiredFailedCount" to ((expiredResult["failedCount"] as? Int) ?: 0),
            "orphanDeletedCount" to orphanCount,
            "freedBytes" to (((expiredResult["freedBytes"] as? Long) ?: 0L) + orphanFreedBytes),
            "deletedPaths" to (expiredResult["deletedPaths"] ?: emptyList<String>())
        )
    }

    // --- Folder Staging & Restoring ---

    private data class FolderStageResult(
        val entry: Map<String, Any?>? = null,
        val pendingConsentUris: List<Uri> = emptyList(),
        val cancelled: Boolean = false,
        val errorMessage: String? = null
    )

    private fun stageFolderToTrash(
        entryId: String,
        stageDir: File,
        originalUri: String,
        originalPath: String,
        displayName: String,
        storageTreeUri: String,
        storageVolumeId: String,
        metadataSnapshotJson: String,
        deletedAtMs: Long,
        expiresAtMs: Long,
        cancelFlag: AtomicBoolean?,
        onBytes: (Long, String) -> Unit
    ): FolderStageResult {
        val payloadDir = File(stageDir, "payload")
        if (!payloadDir.mkdirs()) {
            return FolderStageResult(errorMessage = "Could not create folder payload dir")
        }

        val manifest = JSONArray()
        val consentUris = mutableListOf<Uri>()
        var totalBytes = 0L

        if (storageTreeUri.isNotBlank()) {
            val docId = if (originalUri.startsWith("content://")) {
                runCatching { DocumentsContract.getDocumentId(Uri.parse(originalUri)) }.getOrNull()
            } else null
            val srcSaf = if (!docId.isNullOrBlank()) {
                val docUri = DocumentsContract.buildDocumentUriUsingTree(Uri.parse(storageTreeUri), docId)
                DocumentFile.fromTreeUri(context, docUri)
            } else {
                volumeRegistry.resolveDocumentFile(storageTreeUri, originalPath)
            } ?: return FolderStageResult(errorMessage = "External folder is not accessible")

            fun walkAndStageSaf(dir: DocumentFile, relPrefix: String): Boolean {
                for (c in dir.listFiles()) {
                    if (cancelFlag?.get() == true) return false
                    val name = c.name ?: continue
                    val rel = if (relPrefix.isEmpty()) name else "$relPrefix/$name"
                    if (c.isDirectory) {
                        File(payloadDir, rel).mkdirs()
                        if (!walkAndStageSaf(c, rel)) return false
                    } else if (c.isFile) {
                        val dest = File(payloadDir, rel)
                        dest.parentFile?.mkdirs()
                        val res = copyAndVerifyToStaging(c.uri.toString(), "", dest, cancelFlag) { delta ->
                            onBytes(delta, name)
                        }
                        if (!res.ok) return false
                        totalBytes += res.bytesCopied
                        manifest.put(
                            JSONObject().apply {
                                put("relativePath", rel)
                                put("originalUri", c.uri.toString())
                                put("originalPath", runCatching { DocumentsContract.getDocumentId(c.uri) }.getOrDefault(""))
                                put("displayName", name)
                                put("sizeBytes", res.bytesCopied)
                                put("mimeType", c.type ?: LocalMediaScanner.guessMediaMime(name))
                            }
                        )
                    }
                }
                return true
            }

            if (!walkAndStageSaf(srcSaf, "")) {
                return FolderStageResult(
                    cancelled = cancelFlag?.get() == true,
                    errorMessage = "Failed staging external folder"
                )
            }
            // All files verified in staging -> delete external folder tree
            if (!runCatching { srcSaf.delete() }.getOrDefault(false)) {
                return FolderStageResult(errorMessage = "Could not remove source external folder after staging")
            }
        } else {
            if (originalPath.isBlank() ||
                !UriSafetyGuard.isSafeExternalFilePath(context, originalPath) ||
                UriSafetyGuard.isProtectedStorageRoot(originalPath)
            ) {
                return FolderStageResult(errorMessage = "Protected or invalid folder path")
            }
            val srcDir = File(originalPath)
            if (!srcDir.exists() || !srcDir.isDirectory) {
                return FolderStageResult(errorMessage = "Source folder not found")
            }
            val sourcesToDelete = mutableListOf<Pair<String, String>>()

            fun walkAndStagePosix(dir: File, relPrefix: String): Boolean {
                val children = runCatching { dir.listFiles() }.getOrNull().orEmpty()
                for (c in children) {
                    if (cancelFlag?.get() == true) return false
                    val rel = if (relPrefix.isEmpty()) c.name else "$relPrefix/${c.name}"
                    if (c.isDirectory) {
                        File(payloadDir, rel).mkdirs()
                        if (!walkAndStagePosix(c, rel)) return false
                    } else if (c.isFile) {
                        val dest = File(payloadDir, rel)
                        dest.parentFile?.mkdirs()
                        val mediaUri = fileOps.resolveMediaStoreConsentUriByPath(c.absolutePath)?.toString()
                            ?: Uri.fromFile(c).toString()
                        val res = copyAndVerifyToStaging(mediaUri, c.absolutePath, dest, cancelFlag) { delta ->
                            onBytes(delta, c.name)
                        }
                        if (!res.ok) return false
                        totalBytes += res.bytesCopied
                        sourcesToDelete.add(mediaUri to c.absolutePath)
                        manifest.put(
                            JSONObject().apply {
                                put("relativePath", rel)
                                put("originalUri", mediaUri)
                                put("originalPath", c.absolutePath)
                                put("displayName", c.name)
                                put("sizeBytes", res.bytesCopied)
                                put("mimeType", LocalMediaScanner.guessMediaMime(c.name))
                            }
                        )
                    }
                }
                return true
            }

            if (!walkAndStagePosix(srcDir, "")) {
                return FolderStageResult(
                    cancelled = cancelFlag?.get() == true,
                    errorMessage = "Failed staging folder"
                )
            }

            // Pre-check on Android 11+ Scoped Storage BEFORE deleting any child file:
            // if any child requires MediaStore delete consent, collect ALL consent URIs
            // up-front without deleting files 1..k so denying consent never causes data loss.
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R && !Environment.isExternalStorageManager()) {
                val preConsent = mutableListOf<Uri>()
                for ((mUri, fPath) in sourcesToDelete) {
                    val f = File(fPath)
                    if (!f.canWrite()) {
                        val resolved = if (mUri.startsWith("content://", ignoreCase = true)) {
                            runCatching { Uri.parse(mUri) }.getOrNull()
                        } else {
                            fileOps.resolveMediaStoreConsentUriByPath(fPath)
                        }
                        if (resolved != null) {
                            preConsent.add(resolved)
                        }
                    }
                }
                if (preConsent.isNotEmpty()) {
                    consentUris.addAll(preConsent)
                }
            }

            if (consentUris.isEmpty()) {
                val deletedPairs = mutableListOf<Pair<String, File>>()
                var deleteError: String? = null
                for (i in sourcesToDelete.indices) {
                    val (mUri, fPath) = sourcesToDelete[i]
                    val del = deleteOriginalSource(mUri, fPath, "")
                    when {
                        del.deleted -> {
                            val rel = manifest.optJSONObject(i)?.optString("relativePath").orEmpty()
                            if (rel.isNotEmpty()) {
                                deletedPairs.add(fPath to File(payloadDir, rel))
                            }
                        }
                        del.needsConsent && del.consentUri != null -> {
                            consentUris.add(del.consentUri)
                        }
                        else -> {
                            deleteError = del.errorMessage ?: "Could not remove source file after staging"
                            break
                        }
                    }
                }

                // If a child unexpectedly required consent or failed AFTER earlier files
                // were already deleted, restore those earlier files back from staging so
                // neither consent-cancel nor partial failure can ever cause data loss.
                if (deleteError != null || (consentUris.isNotEmpty() && deletedPairs.isNotEmpty())) {
                    for ((origPathStr, stagedCopy) in deletedPairs) {
                        runCatching {
                            val origFile = File(origPathStr)
                            origFile.parentFile?.mkdirs()
                            if (stagedCopy.exists() && !origFile.exists()) {
                                stagedCopy.copyTo(origFile, overwrite = false)
                                scanPathAsync(origFile.absolutePath)
                            }
                        }
                    }
                    if (deleteError != null) {
                        return FolderStageResult(errorMessage = deleteError)
                    }
                }

                if (consentUris.isEmpty()) {
                    deleteEmptyDirectoriesBottomUp(srcDir)
                }
            }
        }

        val computedParentPath = if (storageTreeUri.isBlank()) {
            File(originalPath).parent.orEmpty()
        } else {
            originalPath.substringAfter(':').replace('\\', '/').trim('/').substringBeforeLast('/', "")
        }
        val entry = buildEntryMap(
            id = entryId,
            originalUri = originalUri,
            originalPath = originalPath,
            originalParentPath = computedParentPath,
            originalFolderName = displayName,
            displayName = displayName,
            itemType = "folder",
            mimeType = DocumentsContract.Document.MIME_TYPE_DIR,
            sizeBytes = totalBytes,
            durationMs = 0L,
            storageVolumeId = storageVolumeId,
            storageTreeUri = storageTreeUri,
            stagedPath = payloadDir.absolutePath,
            childManifestJson = manifest.toString(),
            metadataSnapshotJson = metadataSnapshotJson,
            deletedAt = deletedAtMs,
            expiresAt = expiresAtMs
        )
        return FolderStageResult(entry = entry, pendingConsentUris = consentUris)
    }

    private data class FolderRestoreResult(
        val restoredMap: Map<String, Any?>? = null,
        val conflict: Map<String, Any>? = null,
        val skipped: Boolean = false,
        val cancelled: Boolean = false,
        val errorCode: String? = null
    )

    private fun restoreFolderFromTrash(
        id: String,
        stagedDir: File,
        displayName: String,
        originalParentPath: String,
        storageTreeUri: String,
        childManifestJson: String,
        conflictPolicy: String,
        cancelFlag: AtomicBoolean?
    ): FolderRestoreResult {
        val oldUriByRel = HashMap<String, String>()
        runCatching {
            val arr = JSONArray(childManifestJson)
            for (i in 0 until arr.length()) {
                val obj = arr.getJSONObject(i)
                val rel = obj.optString("relativePath")
                val oldUri = obj.optString("originalUri")
                if (rel.isNotEmpty() && oldUri.isNotEmpty()) {
                    oldUriByRel[rel.replace('\\', '/')] = oldUri
                }
            }
        }

        val childRestoredMap = linkedMapOf<String, String>()

        if (storageTreeUri.isNotBlank()) {
            val parentSaf = resolveOrCreateSafPath(storageTreeUri, originalParentPath)
                ?: return FolderRestoreResult(errorCode = "not_writable")
            val existing = parentSaf.listFiles().firstOrNull { it.name.equals(displayName, ignoreCase = true) }
            var resolvedName = displayName
            if (existing != null) {
                when (conflictPolicy.lowercase(Locale.ROOT)) {
                    "ask" -> return FolderRestoreResult(
                        conflict = mapOf(
                            "id" to id,
                            "displayName" to displayName,
                            "existingPath" to existing.uri.toString(),
                            "isDirectory" to true
                        )
                    )
                    "skip" -> return FolderRestoreResult(skipped = true)
                    "cancel" -> return FolderRestoreResult(cancelled = true)
                    "keepboth" -> {
                        val names = parentSaf.listFiles().mapNotNull { it.name?.lowercase(Locale.ROOT) }.toSet()
                        resolvedName = resolveUniqueName(displayName, names)
                    }
                    "replace" -> { /* staged first, replaced after copy succeeds */ }
                }
            }
            val replaceExisting = existing != null && conflictPolicy.equals("replace", ignoreCase = true)
            val stagingDirName = if (replaceExisting) ".oh_restore_${System.currentTimeMillis()}_$resolvedName" else resolvedName
            val destRootSaf = parentSaf.createDirectory(stagingDirName)
                ?: return FolderRestoreResult(errorCode = "not_writable")

            fun copyTreeToSaf(src: File, dstSaf: DocumentFile, relPrefix: String): Boolean {
                for (c in runCatching { src.listFiles() }.getOrNull().orEmpty()) {
                    if (cancelFlag?.get() == true) return false
                    val rel = if (relPrefix.isEmpty()) c.name else "$relPrefix/${c.name}"
                    if (c.isDirectory) {
                        val sub = dstSaf.createDirectory(c.name) ?: return false
                        if (!copyTreeToSaf(c, sub, rel)) return false
                    } else if (c.isFile) {
                        val fDoc = dstSaf.createFile(LocalMediaScanner.guessMediaMime(c.name), c.name) ?: return false
                        if (!copyFileToSafVerified(c, fDoc.uri, cancelFlag)) return false
                        oldUriByRel[rel]?.let { oldU -> childRestoredMap[oldU] = fDoc.uri.toString() }
                    }
                }
                return true
            }

            if (!copyTreeToSaf(stagedDir, destRootSaf, "")) {
                runCatching { destRootSaf.delete() }
                return FolderRestoreResult(
                    cancelled = cancelFlag?.get() == true,
                    errorCode = "restore_failed"
                )
            }
            var finalFolderUri = destRootSaf.uri
            if (replaceExisting) {
                runCatching { existing.delete() }
                val renamed = runCatching {
                    DocumentsContract.renameDocument(context.contentResolver, destRootSaf.uri, resolvedName)
                }.getOrNull()
                if (renamed != null) finalFolderUri = renamed
            }
            return FolderRestoreResult(
                restoredMap = mapOf(
                    "id" to id,
                    "oldUri" to "",
                    "newUri" to finalFolderUri.toString(),
                    "newPath" to runCatching { DocumentsContract.getDocumentId(finalFolderUri) }.getOrDefault(""),
                    "displayName" to resolvedName,
                    "childRestoredMap" to childRestoredMap
                )
            )
        }

        // Internal POSIX folder restore
        if (originalParentPath.isBlank() || !UriSafetyGuard.isSafeExternalFilePath(context, originalParentPath)) {
            return FolderRestoreResult(errorCode = "invalid_destination")
        }
        val parentDir = File(originalParentPath)
        if (!parentDir.exists()) {
            if (isExternalPosixVolumeDisconnected(originalParentPath)) {
                return FolderRestoreResult(errorCode = "volume_disconnected")
            }
            if (!runCatching { parentDir.mkdirs() }.getOrDefault(false)) {
                return FolderRestoreResult(errorCode = "not_writable")
            }
        }
        val existingNames = parentDir.listFiles()?.map { it.name.lowercase(Locale.ROOT) }?.toSet().orEmpty()
        var resolvedName = displayName
        if (displayName.lowercase(Locale.ROOT) in existingNames) {
            when (conflictPolicy.lowercase(Locale.ROOT)) {
                "ask" -> return FolderRestoreResult(
                    conflict = mapOf(
                        "id" to id,
                        "displayName" to displayName,
                        "existingPath" to File(parentDir, displayName).absolutePath,
                        "isDirectory" to true
                    )
                )
                "skip" -> return FolderRestoreResult(skipped = true)
                "cancel" -> return FolderRestoreResult(cancelled = true)
                "keepboth" -> resolvedName = resolveUniqueName(displayName, existingNames)
            }
        }

        val destRoot = File(parentDir, resolvedName)
        runCatching { destRoot.mkdirs() }

        fun restoreTreeToPosix(src: File, dst: File, relPrefix: String): Boolean {
            for (c in runCatching { src.listFiles() }.getOrNull().orEmpty()) {
                if (cancelFlag?.get() == true) return false
                val rel = if (relPrefix.isEmpty()) c.name else "$relPrefix/${c.name}"
                val target = File(dst, c.name)
                if (c.isDirectory) {
                    target.mkdirs()
                    if (!restoreTreeToPosix(c, target, rel)) return false
                } else if (c.isFile) {
                    if (!restoreStagedFileToPosix(c, target, replaceExisting = conflictPolicy.equals("replace", ignoreCase = true), cancelFlag = cancelFlag)) {
                        return false
                    }
                    val scanned = scanPathBlocking(target.absolutePath) ?: Uri.fromFile(target).toString()
                    oldUriByRel[rel]?.let { oldU -> childRestoredMap[oldU] = scanned }
                }
            }
            return true
        }

        if (!restoreTreeToPosix(stagedDir, destRoot, "")) {
            return FolderRestoreResult(
                cancelled = cancelFlag?.get() == true,
                errorCode = "restore_failed"
            )
        }

        return FolderRestoreResult(
            restoredMap = mapOf(
                "id" to id,
                "oldUri" to "",
                "newUri" to Uri.fromFile(destRoot).toString(),
                "newPath" to destRoot.absolutePath,
                "displayName" to destRoot.name,
                "childRestoredMap" to childRestoredMap
            )
        )
    }

    // --- Copy + Verify + Delete Helpers ---

    private data class VerifyCopyOutcome(
        val ok: Boolean,
        val bytesCopied: Long = 0L,
        val cancelled: Boolean = false,
        val errorMessage: String? = null
    )

    private fun copyAndVerifyToStaging(
        sourceUri: String,
        sourcePath: String,
        destFile: File,
        cancelFlag: AtomicBoolean?,
        onBytes: (Long) -> Unit
    ): VerifyCopyOutcome {
        val expectedSize = probeSize(sourceUri, sourcePath)
        val rawInput = openInput(sourceUri, sourcePath)
            ?: return VerifyCopyOutcome(ok = false, errorMessage = "Source file is unreadable")

        val useSha256 = expectedSize in 1L..SHA256_VERIFY_MAX_BYTES
        val srcDigest = if (useSha256) MessageDigest.getInstance("SHA-256") else null
        val input: InputStream = if (srcDigest != null) DigestInputStream(rawInput, srcDigest) else rawInput

        var copied = 0L
        try {
            BufferedInputStream(input, 64 * 1024).use { bis ->
                BufferedOutputStream(FileOutputStream(destFile), 64 * 1024).use { bos ->
                    val buf = ByteArray(64 * 1024)
                    while (true) {
                        if (cancelFlag?.get() == true) {
                            return VerifyCopyOutcome(ok = false, cancelled = true, errorMessage = "Cancelled")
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
        } catch (ioe: IOException) {
            return VerifyCopyOutcome(ok = false, errorMessage = ioe.message ?: "I/O error during staging")
        } catch (t: Throwable) {
            return VerifyCopyOutcome(ok = false, errorMessage = t.message ?: t.javaClass.simpleName)
        }

        if (!destFile.exists() || destFile.length() != copied) {
            return VerifyCopyOutcome(ok = false, errorMessage = "Staged file size verification failed")
        }
        if (expectedSize >= 0L && copied != expectedSize) {
            return VerifyCopyOutcome(ok = false, errorMessage = "Byte count mismatch ($copied != $expectedSize)")
        }
        if (srcDigest != null) {
            val expectedHash = srcDigest.digest()
            val actualHash = computeSha256(destFile)
            if (actualHash == null || !expectedHash.contentEquals(actualHash)) {
                return VerifyCopyOutcome(ok = false, errorMessage = "SHA-256 verification failed")
            }
        }
        return VerifyCopyOutcome(ok = true, bytesCopied = copied)
    }

    private fun restoreStagedFileToPosix(
        stagedFile: File,
        destFile: File,
        replaceExisting: Boolean,
        cancelFlag: AtomicBoolean?
    ): Boolean {
        if (!replaceExisting && !destFile.exists()) {
            if (runCatching { stagedFile.renameTo(destFile) }.getOrDefault(false) && destFile.exists()) {
                return true
            }
        }
        val tempFile = File(destFile.parentFile, ".oh_restore_${System.currentTimeMillis()}_${destFile.name}")
        val expected = stagedFile.length()
        val copied = try {
            BufferedInputStream(FileInputStream(stagedFile), 64 * 1024).use { bis ->
                BufferedOutputStream(FileOutputStream(tempFile), 64 * 1024).use { bos ->
                    val buf = ByteArray(64 * 1024)
                    var total = 0L
                    while (true) {
                        if (cancelFlag?.get() == true) return false
                        val n = bis.read(buf)
                        if (n <= 0) break
                        bos.write(buf, 0, n)
                        total += n
                    }
                    bos.flush()
                    total == expected
                }
            }
        } catch (_: Throwable) {
            false
        }
        if (!copied || tempFile.length() != expected) {
            runCatching { if (tempFile.exists()) tempFile.delete() }
            return false
        }
        if (replaceExisting && destFile.exists()) {
            runCatching { destFile.delete() }
        }
        return runCatching { tempFile.renameTo(destFile) && destFile.exists() }.getOrElse {
            runCatching { if (tempFile.exists()) tempFile.delete() }
            false
        }
    }

    private fun copyFileToSafVerified(stagedFile: File, destUri: Uri, cancelFlag: AtomicBoolean?): Boolean {
        val expected = stagedFile.length()
        return try {
            val out = context.contentResolver.openOutputStream(destUri) ?: return false
            var total = 0L
            BufferedInputStream(FileInputStream(stagedFile), 64 * 1024).use { bis ->
                BufferedOutputStream(out, 64 * 1024).use { bos ->
                    val buf = ByteArray(64 * 1024)
                    while (true) {
                        if (cancelFlag?.get() == true) return false
                        val n = bis.read(buf)
                        if (n <= 0) break
                        bos.write(buf, 0, n)
                        total += n
                    }
                    bos.flush()
                }
            }
            total == expected
        } catch (_: Throwable) {
            false
        }
    }

    private data class DeleteSourceRes(
        val deleted: Boolean,
        val needsConsent: Boolean = false,
        val consentUri: Uri? = null,
        val errorMessage: String? = null
    )

    private fun deleteOriginalSource(sourceUri: String, sourcePath: String, storageTreeUri: String): DeleteSourceRes {
        val parsed = if (sourceUri.isNotBlank()) runCatching { Uri.parse(sourceUri) }.getOrNull() else null

        if (storageTreeUri.isNotBlank() ||
            (parsed != null && parsed.scheme.equals("content", ignoreCase = true) && !parsed.authority.equals("media", ignoreCase = true))
        ) {
            val ok = parsed != null && runCatching {
                DocumentsContract.deleteDocument(context.contentResolver, parsed)
            }.getOrDefault(false)
            return DeleteSourceRes(deleted = ok, errorMessage = if (ok) null else "Could not remove external source file")
        }

        if (parsed != null && parsed.scheme.equals("content", ignoreCase = true)) {
            try {
                if (context.contentResolver.delete(parsed, null, null) > 0) {
                    return DeleteSourceRes(deleted = true)
                }
            } catch (se: SecurityException) {
                val consentUri = fileOps.resolveMediaStoreConsentUri(parsed, sourcePath)
                if (consentUri != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    return DeleteSourceRes(deleted = false, needsConsent = true, consentUri = consentUri, errorMessage = se.message)
                }
            } catch (_: Throwable) {}
        }

        if (sourcePath.isNotBlank() && UriSafetyGuard.isSafeExternalFilePath(context, sourcePath)) {
            val f = File(sourcePath)
            if (f.exists() && f.isFile && runCatching { f.delete() }.getOrDefault(false)) {
                scanPathAsync(sourcePath)
                return DeleteSourceRes(deleted = true)
            }
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val consentUri = parsed?.let { fileOps.resolveMediaStoreConsentUri(it, sourcePath) }
                ?: fileOps.resolveMediaStoreConsentUriByPath(sourcePath)
            if (consentUri != null) {
                return DeleteSourceRes(deleted = false, needsConsent = true, consentUri = consentUri)
            }
        }
        return DeleteSourceRes(deleted = false, errorMessage = "Unable to remove source file")
    }

    // --- Safety, Health & Utility Helpers ---

    private fun checkSafDestinationHealth(treeUriString: String): String? {
        val persisted = runCatching { context.contentResolver.persistedUriPermissions }.getOrNull().orEmpty()
        val perm = persisted.firstOrNull { it.uri.toString() == treeUriString }
            ?: return "permission_expired"
        val doc = runCatching { DocumentFile.fromTreeUri(context, Uri.parse(treeUriString)) }.getOrNull()
        if (doc == null || !doc.exists() || !doc.canRead()) {
            return "volume_disconnected"
        }
        if (!perm.isWritePermission || !doc.canWrite()) {
            return "not_writable"
        }
        return null
    }

    private fun resolveOrCreateSafPath(treeUriString: String, relativePath: String): DocumentFile? {
        val root = runCatching { DocumentFile.fromTreeUri(context, Uri.parse(treeUriString)) }.getOrNull()
            ?: return null
        if (relativePath.isBlank()) return root
        if (UriSafetyGuard.hasTraversalSegment(relativePath)) return null
        // Strip volume prefix like "XXXX-XXXX:" if present in documentId
        val cleaned = relativePath.substringAfter(':').replace('\\', '/').trim('/')
        if (cleaned.isEmpty()) return root
        var curr = root
        for (seg in cleaned.split('/').filter { it.isNotEmpty() && it != "." }) {
            val next = curr.listFiles().firstOrNull { it.isDirectory && it.name.equals(seg, ignoreCase = true) }
                ?: curr.createDirectory(seg)
                ?: return null
            curr = next
        }
        return curr
    }

    private fun isExternalPosixVolumeDisconnected(targetPath: String): Boolean {
        val norm = targetPath.replace('\\', '/')
        if (!norm.startsWith("/storage/") || norm.startsWith("/storage/emulated/")) return false
        val mountPoint = "/storage/" + norm.removePrefix("/storage/").substringBefore('/')
        val mountDir = File(mountPoint)
        return !mountDir.exists() || !mountDir.isDirectory
    }

    private fun resolveEntryRootDir(stagedPath: String): File? {
        if (!UriSafetyGuard.isInsideRecycleBinDir(context, stagedPath)) return null
        val trashRoot = UriSafetyGuard.canonicalOrNull(UriSafetyGuard.getRecycleBinRootDir(context).absolutePath)
            ?: return null
        val target = UriSafetyGuard.canonicalOrNull(stagedPath) ?: return null
        val rel = target.removePrefix("$trashRoot/").trimStart('/')
        val uuidSegment = rel.substringBefore('/')
        if (uuidSegment.isEmpty() || uuidSegment == ".nomedia") return null
        val rootDir = File(trashRoot, uuidSegment)
        return if (UriSafetyGuard.isInsideRecycleBinDir(context, rootDir.absolutePath)) rootDir else null
    }

    private fun safeDeleteEntryRoot(stagedPath: String) {
        val rootDir = resolveEntryRootDir(stagedPath) ?: return
        safeDeleteInsideTrash(rootDir)
    }

    private fun rollbackStagedPath(stagedPath: String) {
        if (stagedPath.isBlank()) return
        safeDeleteEntryRoot(stagedPath)
    }

    private fun safeDeleteInsideTrash(dir: File) {
        if (UriSafetyGuard.isInsideRecycleBinDir(context, dir.absolutePath)) {
            runCatching { dir.deleteRecursively() }
        }
    }

    private fun buildEntryMap(
        id: String,
        originalUri: String,
        originalPath: String,
        originalParentPath: String,
        originalFolderName: String,
        displayName: String,
        itemType: String,
        mimeType: String,
        sizeBytes: Long,
        durationMs: Long,
        storageVolumeId: String,
        storageTreeUri: String,
        stagedPath: String,
        childManifestJson: String,
        metadataSnapshotJson: String,
        deletedAt: Long,
        expiresAt: Long
    ): Map<String, Any?> = mapOf(
        "id" to id,
        "originalUri" to originalUri,
        "originalPath" to originalPath,
        "originalParentPath" to originalParentPath,
        "originalFolderName" to originalFolderName,
        "displayName" to displayName,
        "itemType" to itemType,
        "mimeType" to mimeType,
        "sizeBytes" to sizeBytes,
        "durationMs" to durationMs,
        "storageVolumeId" to storageVolumeId,
        "storageTreeUri" to storageTreeUri.ifBlank { null },
        "stagedPath" to stagedPath,
        "childManifestJson" to childManifestJson,
        "metadataSnapshotJson" to metadataSnapshotJson,
        "deletedAt" to deletedAt,
        "expiresAt" to expiresAt
    )

    private fun probeSize(uriStr: String, path: String): Long {
        if (path.isNotBlank() && UriSafetyGuard.isSafeExternalFilePath(context, path)) {
            val f = File(path)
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

    private fun openInput(uriStr: String, path: String): InputStream? {
        if (uriStr.startsWith("content://", ignoreCase = true) &&
            UriSafetyGuard.isPlayableOrReadableUri(context, uriStr)
        ) {
            val s = runCatching { context.contentResolver.openInputStream(Uri.parse(uriStr)) }.getOrNull()
            if (s != null) return s
        }
        if (path.isNotBlank() && UriSafetyGuard.isSafeExternalFilePath(context, path)) {
            val f = File(path)
            if (f.exists() && f.isFile && f.canRead()) {
                return runCatching { FileInputStream(f) }.getOrNull()
            }
        }
        return null
    }

    // --- Android 11+ (API 30+) Native MediaStore Trash Helpers ---

    /**
     * Returns true only on Android 11+ (API 30+) for `content://media/` video/audio URIs.
     * Returns false for SAF tree/document URIs, folders, raw file paths, or older API levels.
     */
    fun isMediaStoreTrashSupported(uriString: String): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return false
        val trimmed = uriString.trim().lowercase(Locale.ROOT)
        if (!trimmed.startsWith("content://media/")) return false
        val isVideo = trimmed.contains("/video/")
        val isAudio = trimmed.contains("/audio/")
        return isVideo || isAudio
    }

    /**
     * Builds an [IntentSender] for Android 11+ native MediaStore Trash / Restore consent.
     * Returns null on API < 30, empty URI list, or if no supported media URIs are provided.
     */
    fun buildNativeTrashIntent(uris: List<Uri>, trashed: Boolean): IntentSender? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return null
        val supported = uris.filter { isMediaStoreTrashSupported(it.toString()) }
        if (supported.isEmpty()) return null
        return runCatching {
            MediaStore.createTrashRequest(context.contentResolver, supported, trashed).intentSender
        }.getOrNull()
    }

    /**
     * Builds an [IntentSender] for Android 11+ native MediaStore permanent delete consent.
     * Returns null on API < 30, empty URI list, or if no supported media URIs are provided.
     */
    fun buildNativeDeleteIntent(uris: List<Uri>): IntentSender? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return null
        val supported = uris.filter { isMediaStoreTrashSupported(it.toString()) }
        if (supported.isEmpty()) return null
        return runCatching {
            MediaStore.createDeleteRequest(context.contentResolver, supported).intentSender
        }.getOrNull()
    }

    /**
     * Queries MediaStore for each URI's native trash state using
     * [MediaStore.QUERY_ARG_MATCH_TRASHED] = [MediaStore.MATCH_INCLUDE].
     * Returns a map of uriString -> `"trashed"` | `"restored"` | `"deleted"`.
     */
    fun queryNativeTrashState(uris: List<String>): Map<String, String> {
        val result = LinkedHashMap<String, String>(uris.size)
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            for (u in uris) {
                result[u] = "deleted"
            }
            return result
        }

        val queryArgs = Bundle().apply {
            putInt(MediaStore.QUERY_ARG_MATCH_TRASHED, MediaStore.MATCH_INCLUDE)
        }
        val projection = arrayOf(MediaStore.MediaColumns.IS_TRASHED)

        for (uriString in uris) {
            if (!isMediaStoreTrashSupported(uriString)) {
                result[uriString] = "deleted"
                continue
            }
            val parsed = runCatching { Uri.parse(uriString) }.getOrNull()
            if (parsed == null) {
                result[uriString] = "deleted"
                continue
            }
            val status = runCatching {
                context.contentResolver.query(parsed, projection, queryArgs, null)?.use { cursor ->
                    if (!cursor.moveToFirst()) {
                        "deleted"
                    } else {
                        val idx = cursor.getColumnIndex(MediaStore.MediaColumns.IS_TRASHED)
                        val isTrashed = if (idx >= 0) cursor.getInt(idx) != 0 else false
                        if (isTrashed) "trashed" else "restored"
                    }
                } ?: "deleted"
            }.getOrDefault("deleted")
            result[uriString] = status
        }
        return result
    }

    private fun estimateRequiredBytes(items: List<Map<String, Any?>>): Long {
        var total = 0L
        for (item in items) {
            val explicit = (item["sizeBytes"] as? Number)?.toLong() ?: 0L
            if (explicit > 0L) {
                total += explicit
            } else {
                val path = item["filePath"]?.toString().orEmpty()
                if (path.isNotBlank() && UriSafetyGuard.isSafeExternalFilePath(context, path)) {
                    total += calculateFileSizeRecursive(File(path))
                }
            }
        }
        return total
    }

    private fun calculateFileSizeRecursive(entity: File): Long {
        if (!entity.exists()) return 0L
        if (entity.isFile) return entity.length().coerceAtLeast(0L)
        var sum = 0L
        for (c in runCatching { entity.listFiles() }.getOrNull().orEmpty()) {
            sum += calculateFileSizeRecursive(c)
        }
        return sum
    }

    private fun computeSha256(file: File): ByteArray? {
        return runCatching {
            val md = MessageDigest.getInstance("SHA-256")
            BufferedInputStream(FileInputStream(file), 64 * 1024).use { bis ->
                val buf = ByteArray(64 * 1024)
                while (true) {
                    val n = bis.read(buf)
                    if (n <= 0) break
                    md.update(buf, 0, n)
                }
            }
            md.digest()
        }.getOrNull()
    }

    private fun deriveVolumeId(path: String, treeUri: String): String {
        if (treeUri.isNotBlank()) {
            val docId = runCatching { DocumentsContract.getTreeDocumentId(Uri.parse(treeUri)) }.getOrDefault("")
            val vol = docId.substringBefore(':')
            if (vol.isNotBlank()) return vol
        }
        val norm = path.replace('\\', '/')
        if (norm.startsWith("/storage/emulated/")) return "primary"
        if (norm.startsWith("/storage/")) {
            return norm.removePrefix("/storage/").substringBefore('/').ifBlank { "primary" }
        }
        return "primary"
    }

    private fun resolveUniqueName(desired: String, existingLower: Set<String>): String {
        val trimmed = desired.trim().ifEmpty { "restored" }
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

    private fun deleteEmptyDirectoriesBottomUp(dir: File) {
        if (!dir.exists() || !dir.isDirectory) return
        if (UriSafetyGuard.isProtectedStorageRoot(dir.absolutePath)) return
        for (c in runCatching { dir.listFiles() }.getOrNull().orEmpty()) {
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
}
