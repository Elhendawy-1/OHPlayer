package com.ohplayer.app

import android.app.Activity
import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.OpenableColumns
import androidx.core.content.FileProvider
import androidx.core.content.IntentCompat
import java.io.BufferedInputStream
import java.io.BufferedOutputStream
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.util.Locale
import java.util.concurrent.atomic.AtomicBoolean
import java.util.zip.ZipEntry
import java.util.zip.ZipOutputStream

/**
 * Native Android Sharesheet bridge for:
 * - Outgoing single, multi, and mixed video/audio sharing using secure content:// URIs + ClipData
 * - Outgoing folder sharing as a ZIP archive under cache/shared_archives/ with cleanup
 * - Incoming ACTION_VIEW, ACTION_SEND, and ACTION_SEND_MULTIPLE validation & media parsing
 */
class ShareBridge(private val context: Context) {

    /**
     * Shares one or more local media files via Android's native Sharesheet.
     * Never exposes raw file:// URIs or app-private files.
     */
    fun shareMedia(
        activity: Activity,
        items: List<Map<String, String>>,
        chooserTitle: String
    ): Map<String, Any?> {
        if (items.isEmpty()) {
            return mapOf(
                "success" to false,
                "sharedCount" to 0,
                "skippedCount" to 0,
                "errorMessage" to "No files to share"
            )
        }

        val shareUris = ArrayList<Uri>(items.size)
        val mimeTypes = ArrayList<String>(items.size)
        var skipped = 0

        for (item in items) {
            val rawUri = (item["contentUri"]?.takeIf { it.isNotBlank() } ?: item["uri"]).orEmpty().trim()
            val filePath = item["filePath"].orEmpty().trim()
            val displayName = item["displayName"].orEmpty().trim()
            val explicitMime = item["mimeType"].orEmpty().trim()

            val resolved = resolveShareableContentUri(rawUri, filePath)
            if (resolved == null) {
                skipped++
                continue
            }
            shareUris.add(resolved)
            val mime = explicitMime.ifBlank {
                context.contentResolver.getType(resolved)
                    ?.takeIf { it.isNotBlank() && it != "application/octet-stream" }
                    ?: LocalMediaScanner.guessMediaMime(displayName.ifBlank { filePath.ifBlank { rawUri } })
            }
            mimeTypes.add(mime)
        }

        if (shareUris.isEmpty()) {
            return mapOf(
                "success" to false,
                "sharedCount" to 0,
                "skippedCount" to skipped,
                "errorMessage" to "No shareable media URIs could be resolved"
            )
        }

        val effectiveMime = computeCombinedMimeType(mimeTypes)
        val launched = runCatching {
            val sendIntent = if (shareUris.size == 1) {
                Intent(Intent.ACTION_SEND).apply {
                    type = effectiveMime
                    putExtra(Intent.EXTRA_STREAM, shareUris.first())
                }
            } else {
                Intent(Intent.ACTION_SEND_MULTIPLE).apply {
                    type = effectiveMime
                    putParcelableArrayListExtra(Intent.EXTRA_STREAM, shareUris)
                }
            }

            // Attach ClipData so Android 10–16 grants FLAG_GRANT_READ_URI_PERMISSION to every URI
            val clip = ClipData.newUri(context.contentResolver, chooserTitle, shareUris.first())
            for (i in 1 until shareUris.size) {
                clip.addItem(ClipData.Item(shareUris[i]))
            }
            sendIntent.clipData = clip
            sendIntent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)

            val chooser = Intent.createChooser(sendIntent, chooserTitle).apply {
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            activity.startActivity(chooser)
            true
        }.getOrElse { err ->
            return mapOf(
                "success" to false,
                "sharedCount" to 0,
                "skippedCount" to items.size,
                "errorMessage" to (err.message ?: err.javaClass.simpleName)
            )
        }

        return mapOf(
            "success" to launched,
            "sharedCount" to shareUris.size,
            "skippedCount" to skipped,
            "mimeType" to effectiveMime,
            "errorMessage" to null
        )
    }

    /**
     * Compresses a folder's files into cache/shared_archives/<name>.zip and shares it via FileProvider.
     * Supports both POSIX file paths and SAF/MediaStore content:// URIs.
     */
    fun shareFolderAsZip(
        activity: Activity,
        folderPath: String,
        items: List<Map<String, String>>,
        archiveName: String,
        chooserTitle: String,
        progressCb: ((completed: Int, total: Int, bytesWritten: Long, currentName: String) -> Unit)? = null,
        cancelFlag: AtomicBoolean? = null
    ): Map<String, Any?> {
        val archivesDir = UriSafetyGuard.getSharedArchivesDir(context)
        if (!archivesDir.exists()) {
            archivesDir.mkdirs()
        }

        val cleanBase = UriSafetyGuard.sanitizeFileName(archiveName)
            .removeSuffix(".zip")
            .ifBlank { "OHPlayer_Folder" }
        val zipFile = File(archivesDir, "${cleanBase}_${System.currentTimeMillis()}.zip")
        if (!UriSafetyGuard.isInsideSharedArchivesDir(context, zipFile.absolutePath)) {
            return mapOf(
                "success" to false,
                "fileCount" to 0,
                "sizeBytes" to 0L,
                "cancelled" to false,
                "errorMessage" to "Invalid archive path"
            )
        }

        // Gather source entries from explicit items or folderPath fallback
        val sources = ArrayList<ZipSourceItem>()
        if (items.isNotEmpty()) {
            val baseNorm = folderPath.replace('\\', '/').trimEnd('/')
            for (item in items) {
                val uri = (item["contentUri"]?.takeIf { it.isNotBlank() } ?: item["uri"]).orEmpty().trim()
                val path = item["filePath"].orEmpty().trim()
                val displayName = item["displayName"].orEmpty().trim()
                val relName = item["relativePath"].orEmpty().trim().ifBlank {
                    if (baseNorm.isNotEmpty() && path.replace('\\', '/').startsWith("$baseNorm/", ignoreCase = true)) {
                        path.replace('\\', '/').substring(baseNorm.length + 1)
                    } else {
                        displayName.ifBlank { File(path).name.ifBlank { "file" } }
                    }
                }
                sources.add(ZipSourceItem(uri = uri, filePath = path, entryName = sanitizeZipEntryPath(relName)))
            }
        } else if (folderPath.isNotBlank() && UriSafetyGuard.isSafeExternalFilePath(context, folderPath)) {
            val rootDir = File(folderPath)
            if (rootDir.exists() && rootDir.isDirectory) {
                collectFolderFilesRecursive(rootDir, "", sources)
            }
        }

        if (sources.isEmpty()) {
            return mapOf(
                "success" to false,
                "fileCount" to 0,
                "sizeBytes" to 0L,
                "cancelled" to false,
                "errorMessage" to "No readable files found in folder"
            )
        }

        var writtenCount = 0
        var totalBytesWritten = 0L
        val usedNames = HashSet<String>()

        try {
            ZipOutputStream(BufferedOutputStream(FileOutputStream(zipFile))).use { zos ->
                // Media files are already compressed; store level 0-1 keeps archiving fast
                zos.setLevel(1)
                val buf = ByteArray(64 * 1024)

                for ((index, src) in sources.withIndex()) {
                    if (cancelFlag?.get() == true) {
                        throw InterruptedException("Archive cancelled")
                    }
                    val input = openSourceStream(src.uri, src.filePath) ?: continue
                    val entryName = resolveUniqueZipEntryName(src.entryName, usedNames)
                    usedNames.add(entryName.lowercase(Locale.ROOT))

                    zos.putNextEntry(ZipEntry(entryName))
                    BufferedInputStream(input).use { bis ->
                        while (true) {
                            if (cancelFlag?.get() == true) {
                                throw InterruptedException("Archive cancelled")
                            }
                            val n = bis.read(buf)
                            if (n <= 0) break
                            zos.write(buf, 0, n)
                            totalBytesWritten += n
                        }
                    }
                    zos.closeEntry()
                    writtenCount++
                    progressCb?.invoke(index + 1, sources.size, totalBytesWritten, entryName)
                }
            }
        } catch (e: InterruptedException) {
            runCatching { if (zipFile.exists()) zipFile.delete() }
            return mapOf(
                "success" to false,
                "fileCount" to 0,
                "sizeBytes" to 0L,
                "cancelled" to true,
                "errorMessage" to "Cancelled"
            )
        } catch (t: Throwable) {
            runCatching { if (zipFile.exists()) zipFile.delete() }
            return mapOf(
                "success" to false,
                "fileCount" to 0,
                "sizeBytes" to 0L,
                "cancelled" to false,
                "errorMessage" to (t.message ?: t.javaClass.simpleName)
            )
        }

        if (writtenCount == 0 || !zipFile.exists() || zipFile.length() == 0L) {
            runCatching { if (zipFile.exists()) zipFile.delete() }
            return mapOf(
                "success" to false,
                "fileCount" to 0,
                "sizeBytes" to 0L,
                "cancelled" to false,
                "errorMessage" to "Could not read files for archive"
            )
        }

        val launched = runCatching {
            val zipUri = FileProvider.getUriForFile(
                context,
                "${context.packageName}.fileprovider",
                zipFile
            )
            val sendIntent = Intent(Intent.ACTION_SEND).apply {
                type = "application/zip"
                putExtra(Intent.EXTRA_STREAM, zipUri)
                clipData = ClipData.newUri(context.contentResolver, cleanBase, zipUri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            val chooser = Intent.createChooser(sendIntent, chooserTitle).apply {
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            activity.startActivity(chooser)
            true
        }.getOrElse { err ->
            return mapOf(
                "success" to false,
                "archivePath" to zipFile.absolutePath,
                "fileCount" to writtenCount,
                "sizeBytes" to zipFile.length(),
                "cancelled" to false,
                "errorMessage" to (err.message ?: err.javaClass.simpleName)
            )
        }

        return mapOf(
            "success" to launched,
            "archivePath" to zipFile.absolutePath,
            "fileCount" to writtenCount,
            "sizeBytes" to zipFile.length(),
            "cancelled" to false,
            "errorMessage" to null
        )
    }

    /**
     * Sweeps stale temporary ZIP archives under cache/shared_archives/.
     */
    fun cleanupSharedArchives(maxAgeMs: Long = 3_600_000L): Int {
        val dir = UriSafetyGuard.getSharedArchivesDir(context)
        if (!dir.exists() || !dir.isDirectory) return 0
        val now = System.currentTimeMillis()
        var removed = 0
        val files = runCatching { dir.listFiles() }.getOrNull().orEmpty()
        for (f in files) {
            if (!UriSafetyGuard.isInsideSharedArchivesDir(context, f.absolutePath)) continue
            val age = now - f.lastModified()
            if (maxAgeMs <= 0L || age >= maxAgeMs) {
                if (runCatching { f.deleteRecursively() }.getOrDefault(false)) {
                    removed++
                }
            }
        }
        return removed
    }

    /**
     * Parses and validates incoming ACTION_VIEW, ACTION_SEND, and ACTION_SEND_MULTIPLE intents
     * (from WhatsApp, Telegram, Files, Gallery, etc.) using non-deprecated IntentCompat APIs.
     */
    fun parseIncomingIntent(intent: Intent?): Map<String, Any?>? {
        if (intent == null) return null
        val action = intent.action ?: return null
        if (action != Intent.ACTION_VIEW &&
            action != Intent.ACTION_SEND &&
            action != Intent.ACTION_SEND_MULTIPLE
        ) {
            return null
        }

        val rawUris = ArrayList<Uri>()
        val seen = HashSet<String>()

        fun addCandidate(uri: Uri?) {
            val str = uri?.toString()?.trim().orEmpty()
            if (str.isNotEmpty() && seen.add(str)) {
                rawUris.add(uri!!)
            }
        }

        when (action) {
            Intent.ACTION_VIEW -> addCandidate(intent.data)
            Intent.ACTION_SEND -> {
                addCandidate(IntentCompat.getParcelableExtra(intent, Intent.EXTRA_STREAM, Uri::class.java))
                val clip = intent.clipData
                if (clip != null) {
                    for (i in 0 until clip.itemCount) {
                        addCandidate(clip.getItemAt(i).uri)
                    }
                }
            }
            Intent.ACTION_SEND_MULTIPLE -> {
                val list = IntentCompat.getParcelableArrayListExtra(intent, Intent.EXTRA_STREAM, Uri::class.java)
                if (list != null) {
                    for (u in list) addCandidate(u)
                }
                val clip = intent.clipData
                if (clip != null) {
                    for (i in 0 until clip.itemCount) {
                        addCandidate(clip.getItemAt(i).uri)
                    }
                }
            }
        }

        if (rawUris.isEmpty()) return null

        val validatedItems = ArrayList<Map<String, Any>>()
        val validUris = ArrayList<String>()
        var rejectedCount = 0

        for (uri in rawUris) {
            val raw = uri.toString()
            if (!UriSafetyGuard.isPlayableOrReadableUri(context, raw)) {
                rejectedCount++
                continue
            }
            val probe = validateReadableIncomingUri(uri, intent.type)
            if (probe == null) {
                rejectedCount++
                continue
            }
            validatedItems.add(probe)
            validUris.add(raw)
        }

        if (validatedItems.isEmpty()) return null

        return mapOf(
            "action" to action,
            "isQueue" to (validatedItems.size > 1 || action == Intent.ACTION_SEND_MULTIPLE),
            "items" to validatedItems,
            "uris" to validUris,
            "rejectedCount" to rejectedCount
        )
    }

    private fun validateReadableIncomingUri(uri: Uri, intentMime: String?): Map<String, Any>? {
        val raw = uri.toString()
        var displayName = ""
        var sizeBytes = 0L
        var readable = false

        if (uri.scheme.equals("content", ignoreCase = true)) {
            runCatching {
                context.contentResolver.query(
                    uri,
                    arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE),
                    null,
                    null,
                    null
                )?.use { c ->
                    if (c.moveToFirst()) {
                        val nCol = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                        val sCol = c.getColumnIndex(OpenableColumns.SIZE)
                        if (nCol >= 0) displayName = c.getString(nCol).orEmpty()
                        if (sCol >= 0 && !c.isNull(sCol)) sizeBytes = c.getLong(sCol).coerceAtLeast(0L)
                    }
                }
            }
            readable = runCatching {
                context.contentResolver.openAssetFileDescriptor(uri, "r")?.use { afd ->
                    if (sizeBytes <= 0L && afd.length > 0L) {
                        sizeBytes = afd.length
                    }
                    true
                } ?: false
            }.getOrDefault(false)
        } else if (uri.scheme.equals("file", ignoreCase = true) && !uri.path.isNullOrBlank()) {
            val f = File(uri.path!!)
            readable = f.exists() && f.isFile && f.canRead()
            if (readable) {
                displayName = f.name
                sizeBytes = f.length().coerceAtLeast(0L)
            }
        }

        if (!readable) return null

        if (displayName.isBlank()) {
            displayName = uri.lastPathSegment?.substringAfterLast('/')?.ifBlank { "Shared Media" } ?: "Shared Media"
        }
        val resolvedMime = runCatching {
            if (uri.scheme.equals("content", ignoreCase = true)) {
                context.contentResolver.getType(uri)
            } else null
        }.getOrNull()?.takeIf { it.isNotBlank() && it != "application/octet-stream" }
            ?: intentMime?.takeIf { it.isNotBlank() && it != "*/*" && it != "application/octet-stream" }
            ?: LocalMediaScanner.guessMediaMime(displayName)

        val ext = displayName.substringAfterLast('.', "").lowercase(Locale.ROOT)
        val mediaType = when {
            resolvedMime.startsWith("audio/", ignoreCase = true) || ext in LocalMediaScanner.ALL_AUDIO_EXTENSIONS -> "audio"
            else -> "video"
        }

        return mapOf(
            "uri" to raw,
            "displayName" to displayName,
            "mimeType" to resolvedMime,
            "mediaType" to mediaType,
            "sizeBytes" to sizeBytes
        )
    }

    private fun resolveShareableContentUri(rawUri: String, filePath: String): Uri? {
        if (rawUri.startsWith("content://", ignoreCase = true)) {
            if (!UriSafetyGuard.isPlayableOrReadableUri(context, rawUri)) return null
            val parsed = runCatching { Uri.parse(rawUri) }.getOrNull() ?: return null
            val readable = runCatching {
                context.contentResolver.openAssetFileDescriptor(parsed, "r")?.use { true } ?: false
            }.getOrDefault(false)
            if (readable) return parsed
        }

        val candidatePath = when {
            filePath.isNotBlank() -> filePath
            rawUri.startsWith("file://", ignoreCase = true) -> Uri.parse(rawUri).path.orEmpty()
            rawUri.startsWith("/") -> rawUri
            else -> ""
        }
        if (candidatePath.isBlank() || UriSafetyGuard.isInsideRecycleBinDir(context, candidatePath)) {
            return null
        }
        val isAllowedClipExport = isInsideClipExportCacheDir(candidatePath)
        if (!isAllowedClipExport && !UriSafetyGuard.isSafeExternalFilePath(context, candidatePath)) {
            return null
        }
        val file = File(candidatePath)
        if (!file.exists() || !file.isFile || !file.canRead()) return null
        return runCatching {
            FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", file)
        }.getOrNull()
    }

    private fun isInsideClipExportCacheDir(rawPath: String): Boolean {
        if (rawPath.isBlank() || rawPath.contains("..")) return false
        val clipDir = runCatching { File(context.cacheDir, "clip_export").canonicalPath }.getOrNull()
            ?: return false
        val target = runCatching { File(rawPath).canonicalPath }.getOrNull() ?: return false
        return target.startsWith("$clipDir${File.separator}")
    }

    private fun openSourceStream(rawUri: String, filePath: String): java.io.InputStream? {
        if (rawUri.startsWith("content://", ignoreCase = true) &&
            UriSafetyGuard.isPlayableOrReadableUri(context, rawUri)
        ) {
            val stream = runCatching {
                context.contentResolver.openInputStream(Uri.parse(rawUri))
            }.getOrNull()
            if (stream != null) return stream
        }
        if (filePath.isNotBlank() && UriSafetyGuard.isSafeExternalFilePath(context, filePath)) {
            val f = File(filePath)
            if (f.exists() && f.isFile && f.canRead()) {
                return runCatching { FileInputStream(f) }.getOrNull()
            }
        }
        return null
    }

    private fun collectFolderFilesRecursive(dir: File, prefix: String, out: MutableList<ZipSourceItem>) {
        val children = runCatching { dir.listFiles() }.getOrNull().orEmpty()
        for (child in children) {
            if (child.name.startsWith(".")) continue
            val rel = if (prefix.isEmpty()) child.name else "$prefix/${child.name}"
            if (child.isDirectory) {
                collectFolderFilesRecursive(child, rel, out)
            } else if (child.isFile && child.canRead()) {
                out.add(ZipSourceItem(uri = "", filePath = child.absolutePath, entryName = sanitizeZipEntryPath(rel)))
            }
        }
    }

    private fun sanitizeZipEntryPath(raw: String): String {
        val segments = raw.replace('\\', '/')
            .split('/')
            .map { UriSafetyGuard.sanitizeFileName(it) }
            .filter { it.isNotEmpty() && it != "." && it != ".." }
        return segments.joinToString("/").ifBlank { "file" }
    }

    private fun resolveUniqueZipEntryName(desired: String, usedLower: Set<String>): String {
        if (desired.lowercase(Locale.ROOT) !in usedLower) return desired
        val slash = desired.lastIndexOf('/')
        val dir = if (slash >= 0) desired.substring(0, slash + 1) else ""
        val file = if (slash >= 0) desired.substring(slash + 1) else desired
        val dot = file.lastIndexOf('.')
        val hasExt = dot > 0 && dot < file.length - 1
        val base = if (hasExt) file.substring(0, dot) else file
        val ext = if (hasExt) file.substring(dot) else ""
        var i = 1
        while (i < 10_000) {
            val candidate = "$dir$base ($i)$ext"
            if (candidate.lowercase(Locale.ROOT) !in usedLower) return candidate
            i++
        }
        return "$dir${base}_${System.currentTimeMillis()}$ext"
    }

    private fun computeCombinedMimeType(mimes: List<String>): String {
        if (mimes.size == 1) return mimes.first()
        val allVideo = mimes.all { it.startsWith("video/", ignoreCase = true) }
        val allAudio = mimes.all { it.startsWith("audio/", ignoreCase = true) }
        return when {
            allVideo -> "video/*"
            allAudio -> "audio/*"
            else -> "*/*"
        }
    }

    private data class ZipSourceItem(
        val uri: String,
        val filePath: String,
        val entryName: String
    )
}
