package com.ohplayer.app

import android.content.ContentValues
import android.content.Context
import android.graphics.BitmapFactory
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.ParcelFileDescriptor
import android.provider.MediaStore
import java.io.BufferedInputStream
import java.io.BufferedOutputStream
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.io.InputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.channels.FileChannel
import java.nio.charset.Charset
import java.util.Locale
import java.util.UUID

/**
 * Pure Android native engine for:
 * 1. Reading sidecar (.lrc / .txt) and embedded audio lyrics (ID3v2 USLT/ULT/TXXX,
 *    FLAC/OGG Vorbis comments LYRICS/UNSYNCEDLYRICS, MP4/M4A ©lyr atoms).
 * 2. Writing sidecar .lrc lyrics safely next to writable local audio files.
 * 3. Safely updating writable MP3 ID3v2.3 metadata & embedded APIC artwork using
 *    atomic cache staging + backup/replace without ever corrupting audio payload bytes,
 *    plus MediaStore/MediaScanner synchronization.
 */
class NativeAudioLyricsAndTags(private val context: Context) {

    // -------------------------------------------------------------------------
    // Public API: Read Lyrics
    // -------------------------------------------------------------------------

    fun readAudioLyrics(uriString: String, filePath: String = ""): Map<String, Any> {
        val resolvedPath = resolveSafeAudioFilePath(uriString, filePath)

        // 1. Check same-directory sidecar .lrc then .txt
        if (resolvedPath != null) {
            val sidecarLrc = findSidecarFile(resolvedPath, "lrc")
            if (sidecarLrc != null) {
                val text = readBoundedTextFile(sidecarLrc)
                if (!text.isNullOrBlank()) {
                    return mapOf(
                        "found" to true,
                        "text" to text,
                        "source" to "sidecar_lrc",
                        "sidecarPath" to sidecarLrc.absolutePath
                    )
                }
            }
            val sidecarTxt = findSidecarFile(resolvedPath, "txt")
            if (sidecarTxt != null) {
                val text = readBoundedTextFile(sidecarTxt)
                if (!text.isNullOrBlank()) {
                    return mapOf(
                        "found" to true,
                        "text" to text,
                        "source" to "sidecar_txt",
                        "sidecarPath" to sidecarTxt.absolutePath
                    )
                }
            }
        }

        // 2. Inspect embedded container/tag lyrics
        val readableUri = normalizeReadableUri(uriString.ifBlank { resolvedPath.orEmpty() })
        if (readableUri != null) {
            val embedded = runCatching { extractEmbeddedLyrics(readableUri) }.getOrNull()
            if (!embedded.isNullOrBlank()) {
                return mapOf(
                    "found" to true,
                    "text" to embedded,
                    "source" to "embedded",
                    "sidecarPath" to ""
                )
            }
        }

        return mapOf(
            "found" to false,
            "text" to "",
            "source" to "none",
            "sidecarPath" to ""
        )
    }

    // -------------------------------------------------------------------------
    // Public API: Write Sidecar .lrc Lyrics
    // -------------------------------------------------------------------------

    fun writeSidecarLyrics(filePath: String, content: String): Map<String, Any?> {
        val trimmed = filePath.trim()
        if (trimmed.isEmpty() || !UriSafetyGuard.isSafeExternalFilePath(context, trimmed)) {
            return mapOf(
                "success" to false,
                "writtenToFile" to false,
                "path" to "",
                "error" to "invalid_path"
            )
        }

        return try {
            val audioFile = File(trimmed)
            val parentDir = audioFile.parentFile
            if (parentDir == null ||
                !parentDir.exists() ||
                !parentDir.isDirectory ||
                UriSafetyGuard.isInsideAppPrivateDir(context, parentDir.absolutePath)
            ) {
                return mapOf(
                    "success" to false,
                    "writtenToFile" to false,
                    "path" to "",
                    "error" to "parent_unavailable"
                )
            }

            val rawStem = audioFile.name.substringBeforeLast('.').ifBlank { audioFile.name }
            val safeStem = UriSafetyGuard.sanitizeFileName(rawStem)
            if (safeStem.isBlank()) {
                return mapOf(
                    "success" to false,
                    "writtenToFile" to false,
                    "path" to "",
                    "error" to "invalid_filename"
                )
            }

            val targetFile = File(parentDir, "$safeStem.lrc")
            val parentCanonical = UriSafetyGuard.canonicalOrNull(parentDir.absolutePath)
            val targetCanonical = UriSafetyGuard.canonicalOrNull(targetFile.absolutePath)
            if (parentCanonical == null ||
                targetCanonical == null ||
                !targetCanonical.startsWith("$parentCanonical/") ||
                !UriSafetyGuard.isSafeExternalFilePath(context, targetFile.absolutePath)
            ) {
                return mapOf(
                    "success" to false,
                    "writtenToFile" to false,
                    "path" to "",
                    "error" to "unsafe_target_path"
                )
            }

            val canWrite = if (targetFile.exists()) targetFile.canWrite() else parentDir.canWrite()
            if (!canWrite) {
                return mapOf(
                    "success" to false,
                    "writtenToFile" to false,
                    "path" to targetFile.absolutePath,
                    "error" to "read_only_directory"
                )
            }

            val utf8Bytes = content.toByteArray(Charsets.UTF_8)
            val tempSibling = File(parentDir, ".$safeStem.${UUID.randomUUID().toString().take(8)}.lrc.tmp")
            var wrote = false
            try {
                FileOutputStream(tempSibling).use { fos ->
                    fos.write(utf8Bytes)
                    fos.flush()
                    runCatching { fos.fd.sync() }
                }
                if (tempSibling.renameTo(targetFile)) {
                    wrote = true
                } else {
                    runCatching { tempSibling.delete() }
                }
            } catch (_: Throwable) {
                runCatching { tempSibling.delete() }
            }

            if (!wrote) {
                FileOutputStream(targetFile, false).use { fos ->
                    fos.write(utf8Bytes)
                    fos.flush()
                    runCatching { fos.fd.sync() }
                }
            }

            mapOf(
                "success" to true,
                "writtenToFile" to true,
                "path" to targetFile.absolutePath,
                "error" to null
            )
        } catch (se: SecurityException) {
            mapOf(
                "success" to false,
                "writtenToFile" to false,
                "path" to "",
                "error" to (se.message ?: "permission_denied")
            )
        } catch (t: Throwable) {
            mapOf(
                "success" to false,
                "writtenToFile" to false,
                "path" to "",
                "error" to (t.message ?: t.javaClass.simpleName)
            )
        }
    }

    // -------------------------------------------------------------------------
    // Public API: Write Audio Tags (MP3 ID3v2.3 + MediaStore / MediaScanner)
    // -------------------------------------------------------------------------

    fun writeAudioTags(
        uriString: String,
        filePath: String,
        tags: Map<String, Any?>
    ): Map<String, Any?> {
        val resolvedPath = resolveSafeAudioFilePath(uriString, filePath)
        val normalizedUri = normalizeReadableUri(uriString.ifBlank { resolvedPath.orEmpty() })

        var writtenToFile = false
        var updatedMediaStore = false
        var lastError: String? = null

        val parsed = parseTagUpdates(tags)

        // 1. Update writable MP3 file directly via safe atomic ID3v2.3 rewrite
        if (resolvedPath != null) {
            val audioFile = File(resolvedPath)
            if (audioFile.exists() && audioFile.isFile && audioFile.canRead()) {
                if (isMp3Candidate(audioFile)) {
                    val writeOutcome = rewriteMp3Id3v23Atomically(audioFile, parsed)
                    writtenToFile = writeOutcome.first
                    if (!writtenToFile && writeOutcome.second != null) {
                        lastError = writeOutcome.second
                    }
                } else {
                    lastError = "unsupported_tag_write_format"
                }
            } else {
                lastError = "file_not_accessible"
            }
        } else {
            lastError = "path_unavailable"
        }

        // 2. MediaStore ContentValues update on API <= 29 when permitted
        if (Build.VERSION.SDK_INT <= Build.VERSION_CODES.Q &&
            normalizedUri != null &&
            normalizedUri.startsWith("content://media/", ignoreCase = true)
        ) {
            val values = ContentValues().apply {
                parsed.title?.let { put(MediaStore.Audio.Media.TITLE, it) }
                parsed.artist?.let { put(MediaStore.Audio.Media.ARTIST, it) }
                parsed.album?.let { put(MediaStore.Audio.Media.ALBUM, it) }
                parsed.year?.let { put(MediaStore.Audio.Media.YEAR, it.coerceAtLeast(0)) }
                parsed.trackNumber?.let { put(MediaStore.Audio.Media.TRACK, it.coerceAtLeast(0)) }
            }
            if (values.size() > 0) {
                val rows = runCatching {
                    context.contentResolver.update(Uri.parse(normalizedUri), values, null, null)
                }.getOrDefault(0)
                if (rows > 0) {
                    updatedMediaStore = true
                }
            }
        }

        // 3. Trigger MediaScannerConnection on all APIs when file bytes changed
        if (writtenToFile && resolvedPath != null) {
            runCatching {
                MediaScannerConnection.scanFile(
                    context,
                    arrayOf(resolvedPath),
                    arrayOf("audio/mpeg"),
                    null
                )
                updatedMediaStore = true
            }
        }

        val success = writtenToFile || updatedMediaStore
        return mapOf(
            "success" to success,
            "writtenToFile" to writtenToFile,
            "updatedMediaStore" to updatedMediaStore,
            "error" to if (success) null else (lastError ?: "read_only_storage")
        )
    }

    // -------------------------------------------------------------------------
    // Sidecar Lookup & Bounded Text Decoding
    // -------------------------------------------------------------------------

    private fun findSidecarFile(audioFilePath: String, ext: String): File? {
        val audioFile = File(audioFilePath)
        val parent = audioFile.parentFile ?: return null
        if (!parent.exists() || !parent.isDirectory) return null
        if (UriSafetyGuard.isInsideAppPrivateDir(context, parent.absolutePath)) return null

        val parentCanonical = UriSafetyGuard.canonicalOrNull(parent.absolutePath) ?: return null
        val stem = audioFile.name.substringBeforeLast('.')
        if (stem.isBlank()) return null

        fun isValidSibling(candidate: File): Boolean {
            if (!candidate.exists() || !candidate.isFile || !candidate.canRead()) return false
            if (!UriSafetyGuard.isSafeExternalFilePath(context, candidate.absolutePath)) return false
            val candCanonical = UriSafetyGuard.canonicalOrNull(candidate.absolutePath) ?: return false
            return candCanonical.startsWith("$parentCanonical/") &&
                File(candCanonical).parentFile?.canonicalPath?.trimEnd('/') == parentCanonical
        }

        val candidates = linkedSetOf(
            "$stem.${ext.lowercase(Locale.ROOT)}",
            "$stem.${ext.uppercase(Locale.ROOT)}",
            "$stem.${ext.lowercase(Locale.ROOT).replaceFirstChar { it.uppercase(Locale.ROOT) }}"
        )
        for (name in candidates) {
            val candidate = File(parent, name)
            if (isValidSibling(candidate)) return candidate
        }
        return null
    }

    private fun readBoundedTextFile(file: File): String? {
        return runCatching {
            val len = file.length()
            if (len <= 0L || len > MAX_LYRICS_FILE_BYTES) return@runCatching null
            val bytes = FileInputStream(file).use { input ->
                readUpTo(input, MAX_LYRICS_FILE_BYTES)
            }
            decodeTextWithBom(bytes).trim()
        }.getOrNull()
    }

    private fun decodeTextWithBom(bytes: ByteArray): String {
        if (bytes.size >= 3 &&
            (bytes[0].toInt() and 0xFF) == 0xEF &&
            (bytes[1].toInt() and 0xFF) == 0xBB &&
            (bytes[2].toInt() and 0xFF) == 0xBF
        ) {
            return String(bytes, 3, bytes.size - 3, Charsets.UTF_8)
        }
        if (bytes.size >= 2) {
            val b0 = bytes[0].toInt() and 0xFF
            val b1 = bytes[1].toInt() and 0xFF
            if (b0 == 0xFF && b1 == 0xFE) {
                return String(bytes, 2, bytes.size - 2, Charsets.UTF_16LE)
            }
            if (b0 == 0xFE && b1 == 0xFF) {
                return String(bytes, 2, bytes.size - 2, Charsets.UTF_16BE)
            }
        }
        val utf8 = String(bytes, Charsets.UTF_8)
        // If replacement character spikes on non-UTF8 legacy files, fall back to Windows-1256/ISO-8859-1
        return if (utf8.contains('\uFFFD')) {
            String(bytes, Charsets.ISO_8859_1)
        } else {
            utf8
        }
    }

    // -------------------------------------------------------------------------
    // Embedded Lyrics Extraction (ID3v2 / FLAC / OGG / MP4)
    // -------------------------------------------------------------------------

    private fun extractEmbeddedLyrics(readableUri: String): String? {
        val magic = openStream(readableUri)?.use { stream ->
            readUpTo(stream, 12)
        } ?: return null
        if (magic.size < 4) return null

        return when {
            magic[0] == 'I'.code.toByte() &&
                magic[1] == 'D'.code.toByte() &&
                magic[2] == '3'.code.toByte() -> {
                openStream(readableUri)?.use { raw ->
                    parseId3v2Lyrics(BufferedInputStream(raw, 16 * 1024))
                }
            }
            magic[0] == 'f'.code.toByte() &&
                magic[1] == 'L'.code.toByte() &&
                magic[2] == 'a'.code.toByte() &&
                magic[3] == 'C'.code.toByte() -> {
                openStream(readableUri)?.use { raw ->
                    parseFlacLyrics(BufferedInputStream(raw, 16 * 1024))
                }
            }
            magic[0] == 'O'.code.toByte() &&
                magic[1] == 'g'.code.toByte() &&
                magic[2] == 'g'.code.toByte() &&
                magic[3] == 'S'.code.toByte() -> {
                openStream(readableUri)?.use { raw ->
                    parseOggLyrics(BufferedInputStream(raw, 16 * 1024))
                }
            }
            magic.size >= 8 &&
                magic[4] == 'f'.code.toByte() &&
                magic[5] == 't'.code.toByte() &&
                magic[6] == 'y'.code.toByte() &&
                magic[7] == 'p'.code.toByte() -> {
                parseMp4Lyrics(readableUri)
            }
            else -> null
        }
    }

    private fun parseId3v2Lyrics(stream: InputStream): String? {
        val header = readExactOrNull(stream, 10) ?: return null
        if (header[0] != 'I'.code.toByte() ||
            header[1] != 'D'.code.toByte() ||
            header[2] != '3'.code.toByte()
        ) return null

        val major = header[3].toInt() and 0xFF
        if (major !in 2..4) return null
        val flags = header[5].toInt() and 0xFF
        val tagUnsync = (flags and 0x80) != 0
        val hasExtended = (flags and 0x40) != 0
        val tagSize = readSyncSafeInt(header, 6)
        if (tagSize <= 0 || tagSize > MAX_ID3_TAG_SCAN_BYTES) return null

        var remaining = tagSize

        if (hasExtended && major >= 3 && remaining >= 4) {
            val extHeader = readExactOrNull(stream, 4) ?: return null
            remaining -= 4
            val extSize = if (major == 4) {
                (readSyncSafeInt(extHeader, 0) - 4).coerceAtLeast(0)
            } else {
                readInt32BE(extHeader, 0).coerceAtLeast(0)
            }
            if (extSize > remaining) return null
            if (!skipFully(stream, extSize.toLong())) return null
            remaining -= extSize
        }

        val frameHeaderSize = if (major == 2) 6 else 10
        var plainUsltFallback: String? = null
        var txxxFallback: String? = null
        val timestampRegex = Regex("""\[\d{1,3}:[0-5]?\d(?:[.:]\d{1,3})?\]""")

        while (remaining >= frameHeaderSize) {
            val fh = readExactOrNull(stream, frameHeaderSize) ?: break
            remaining -= frameHeaderSize
            if (fh[0] == 0.toByte()) break // padding reached

            val frameId: String
            val frameSize: Int
            var frameFlags2 = 0
            if (major == 2) {
                frameId = String(fh, 0, 3, Charsets.ISO_8859_1)
                frameSize = ((fh[3].toInt() and 0xFF) shl 16) or
                    ((fh[4].toInt() and 0xFF) shl 8) or
                    (fh[5].toInt() and 0xFF)
            } else {
                frameId = String(fh, 0, 4, Charsets.ISO_8859_1)
                frameSize = if (major == 4) readSyncSafeInt(fh, 4) else readInt32BE(fh, 4)
                frameFlags2 = fh[9].toInt() and 0xFF
            }

            if (frameSize <= 0 || frameSize > remaining) break

            val wantFrame = (frameId == "USLT" || frameId == "ULT" ||
                frameId == "SYLT" || frameId == "SLT" || frameId == "TXXX")
            if (wantFrame && frameSize <= MAX_LYRICS_FILE_BYTES) {
                val rawBody = readExactOrNull(stream, frameSize) ?: break
                remaining -= frameSize
                val frameUnsync = major == 4 && (frameFlags2 and 0x02) != 0
                val hasDataLenIndicator = major == 4 && (frameFlags2 and 0x01) != 0
                val body = normalizeId3FrameBody(
                    raw = rawBody,
                    unsync = tagUnsync || frameUnsync,
                    stripDataLengthIndicator = hasDataLenIndicator
                )
                if (frameId == "SYLT" || frameId == "SLT") {
                    val syltLrc = decodeSyltPayload(body)
                    if (!syltLrc.isNullOrBlank()) return syltLrc
                } else if (frameId == "USLT" || frameId == "ULT") {
                    val lyrics = decodeUsltPayload(body)
                    if (!lyrics.isNullOrBlank()) {
                        if (timestampRegex.containsMatchIn(lyrics)) {
                            return lyrics
                        }
                        if (plainUsltFallback == null) {
                            plainUsltFallback = lyrics
                        }
                    }
                } else if (frameId == "TXXX" && txxxFallback == null) {
                    val pair = decodeTxxxPayload(body)
                    if (pair != null && isLyricsKey(pair.first) && pair.second.isNotBlank()) {
                        val trimmed = pair.second.trim()
                        if (timestampRegex.containsMatchIn(trimmed)) return trimmed
                        txxxFallback = trimmed
                    }
                }
            } else {
                if (!skipFully(stream, frameSize.toLong())) break
                remaining -= frameSize
            }
        }
        return plainUsltFallback ?: txxxFallback
    }

    private fun decodeSyltPayload(data: ByteArray): String? {
        // Header: 1 byte encoding, 3 bytes lang, 1 byte timestamp format (2=ms), 1 byte content type
        if (data.size < 8) return null
        val encoding = data[0].toInt() and 0xFF
        val timeStampFormat = data[5].toInt() and 0xFF
        if (timeStampFormat != 2) return null // Only millisecond timestamps can map to LRC cleanly

        var pos = 6
        val isUtf16 = (encoding == 1 || encoding == 2)
        val descEnd = if (isUtf16) indexOfDoubleZeroAligned(data, pos) else indexOfZeroByte(data, pos)
        if (descEnd < 0) return null
        pos = descEnd + if (isUtf16) 2 else 1

        val sb = StringBuilder()
        var lineCount = 0
        while (pos < data.size && lineCount < 1000) {
            val textEnd = if (isUtf16) indexOfDoubleZeroAligned(data, pos) else indexOfZeroByte(data, pos)
            if (textEnd < 0 || textEnd + (if (isUtf16) 2 else 1) + 4 > data.size) break
            val rawText = when (encoding) {
                0 -> String(data, pos, textEnd - pos, Charsets.ISO_8859_1)
                3 -> String(data, pos, textEnd - pos, Charsets.UTF_8)
                1, 2 -> decodeUtf16Slice(data, pos, textEnd - pos, withBom = (encoding == 1))
                else -> return null
            }
            val tsOffset = textEnd + if (isUtf16) 2 else 1
            val tsMs = readInt32BE(data, tsOffset).coerceAtLeast(0)
            pos = tsOffset + 4

            val clean = rawText.replace("\r", " ").replace("\n", " ").trim()
            if (clean.isEmpty()) continue
            val min = tsMs / 60000
            val sec = (tsMs % 60000) / 1000
            val cs = (tsMs % 1000) / 10
            if (sb.isNotEmpty()) sb.append('\n')
            sb.append(String.format(Locale.US, "[%02d:%02d.%02d]%s", min, sec, cs, clean))
            lineCount++
        }
        return if (lineCount > 0) sb.toString() else null
    }

    private fun decodeUsltPayload(data: ByteArray): String? {
        if (data.size < 5) return null
        val encoding = data[0].toInt() and 0xFF
        // Bytes 1..3 are ISO-639-2 language code; description starts at byte 4
        val descStart = 4
        return when (encoding) {
            0 -> {
                val sep = indexOfZeroByte(data, descStart)
                val textStart = if (sep >= 0) sep + 1 else descStart
                if (textStart >= data.size) null
                else String(data, textStart, data.size - textStart, Charsets.ISO_8859_1)
                    .trimEnd('\u0000').trim()
            }
            3 -> {
                val sep = indexOfZeroByte(data, descStart)
                val textStart = if (sep >= 0) sep + 1 else descStart
                if (textStart >= data.size) null
                else String(data, textStart, data.size - textStart, Charsets.UTF_8)
                    .trimEnd('\u0000').trim()
            }
            1, 2 -> {
                val sep = indexOfDoubleZeroAligned(data, descStart)
                val textStart = if (sep >= 0) sep + 2 else descStart
                if (textStart >= data.size) null
                else decodeUtf16Slice(data, textStart, data.size - textStart, withBom = (encoding == 1))
                    .trimEnd('\u0000').trim()
            }
            else -> null
        }
    }

    private fun decodeTxxxPayload(data: ByteArray): Pair<String, String>? {
        if (data.size < 2) return null
        val encoding = data[0].toInt() and 0xFF
        val start = 1
        return when (encoding) {
            0 -> {
                val sep = indexOfZeroByte(data, start)
                if (sep < 0) null else {
                    val key = String(data, start, sep - start, Charsets.ISO_8859_1)
                    val value = String(data, sep + 1, data.size - sep - 1, Charsets.ISO_8859_1).trimEnd('\u0000')
                    key to value
                }
            }
            3 -> {
                val sep = indexOfZeroByte(data, start)
                if (sep < 0) null else {
                    val key = String(data, start, sep - start, Charsets.UTF_8)
                    val value = String(data, sep + 1, data.size - sep - 1, Charsets.UTF_8).trimEnd('\u0000')
                    key to value
                }
            }
            1, 2 -> {
                val sep = indexOfDoubleZeroAligned(data, start)
                if (sep < 0) null else {
                    val key = decodeUtf16Slice(data, start, sep - start, withBom = (encoding == 1))
                    val value = decodeUtf16Slice(data, sep + 2, data.size - sep - 2, withBom = (encoding == 1))
                        .trimEnd('\u0000')
                    key to value
                }
            }
            else -> null
        }
    }

    private fun decodeUtf16Slice(data: ByteArray, offset: Int, length: Int, withBom: Boolean): String {
        if (length <= 0 || offset >= data.size) return ""
        val safeLen = minOf(length, data.size - offset)
        if (withBom && safeLen >= 2) {
            val b0 = data[offset].toInt() and 0xFF
            val b1 = data[offset + 1].toInt() and 0xFF
            if (b0 == 0xFF && b1 == 0xFE) {
                return String(data, offset + 2, safeLen - 2, Charsets.UTF_16LE)
            }
            if (b0 == 0xFE && b1 == 0xFF) {
                return String(data, offset + 2, safeLen - 2, Charsets.UTF_16BE)
            }
        }
        return String(data, offset, safeLen, if (withBom) Charsets.UTF_16 else Charsets.UTF_16BE)
    }

    private fun parseFlacLyrics(stream: InputStream): String? {
        val sig = readExactOrNull(stream, 4) ?: return null
        if (String(sig, Charsets.US_ASCII) != "fLaC") return null
        while (true) {
            val bh = readExactOrNull(stream, 4) ?: break
            val headerByte = bh[0].toInt() and 0xFF
            val isLast = (headerByte and 0x80) != 0
            val blockType = headerByte and 0x7F
            val blockLen = ((bh[1].toInt() and 0xFF) shl 16) or
                ((bh[2].toInt() and 0xFF) shl 8) or
                (bh[3].toInt() and 0xFF)
            if (blockLen < 0) break
            if (blockType == 4 && blockLen <= MAX_VORBIS_BLOCK_BYTES) {
                val block = readExactOrNull(stream, blockLen) ?: return null
                return extractLyricsFromVorbisComment(block, 0, block.size)
            } else {
                if (!skipFully(stream, blockLen.toLong())) break
            }
            if (isLast) break
        }
        return null
    }

    private fun parseOggLyrics(stream: InputStream): String? {
        // Reassemble payload across initial Ogg pages (strips page headers so multi-page comments stay contiguous)
        val payload = ByteArrayOutputStream()
        var pagesRead = 0
        while (pagesRead < 64 && payload.size() < MAX_LYRICS_FILE_BYTES) {
            val header = readExactOrNull(stream, 27) ?: break
            if (header[0] != 'O'.code.toByte() ||
                header[1] != 'g'.code.toByte() ||
                header[2] != 'g'.code.toByte() ||
                header[3] != 'S'.code.toByte()
            ) break
            val segCount = header[26].toInt() and 0xFF
            val segTable = readExactOrNull(stream, segCount) ?: break
            var pageBodyLen = 0
            for (b in segTable) pageBodyLen += (b.toInt() and 0xFF)
            if (pageBodyLen > 0) {
                val body = readExactOrNull(stream, pageBodyLen) ?: break
                payload.write(body)
            }
            pagesRead++
        }

        val bytes = payload.toByteArray()
        if (bytes.isEmpty()) return null

        val vorbisMarker = byteArrayOf(
            0x03, 'v'.code.toByte(), 'o'.code.toByte(), 'r'.code.toByte(),
            'b'.code.toByte(), 'i'.code.toByte(), 's'.code.toByte()
        )
        val opusMarker = "OpusTags".toByteArray(Charsets.US_ASCII)

        val vIdx = indexOfBytes(bytes, vorbisMarker)
        if (vIdx >= 0) {
            extractLyricsFromVorbisComment(bytes, vIdx + vorbisMarker.size, bytes.size)?.let { return it }
        }
        val oIdx = indexOfBytes(bytes, opusMarker)
        if (oIdx >= 0) {
            extractLyricsFromVorbisComment(bytes, oIdx + opusMarker.size, bytes.size)?.let { return it }
        }
        return null
    }

    private fun extractLyricsFromVorbisComment(data: ByteArray, start: Int, end: Int): String? {
        var pos = start
        if (pos + 4 > end) return null
        val vendorLen = readInt32LE(data, pos)
        pos += 4
        if (vendorLen < 0 || pos + vendorLen + 4 > end) return null
        pos += vendorLen
        val count = readInt32LE(data, pos).coerceIn(0, 1024)
        pos += 4
        for (i in 0 until count) {
            if (pos + 4 > end) break
            val len = readInt32LE(data, pos)
            pos += 4
            if (len <= 0 || pos + len > end) break
            val entry = String(data, pos, len, Charsets.UTF_8)
            val eq = entry.indexOf('=')
            if (eq > 0) {
                val key = entry.substring(0, eq)
                val value = entry.substring(eq + 1).trim()
                if (isLyricsKey(key) && value.isNotEmpty()) {
                    return value
                }
            }
            pos += len
        }
        return null
    }

    private fun parseMp4Lyrics(readableUri: String): String? {
        // Use seekable FileChannel via PFD when possible so moov-at-end M4A files jump over mdat in O(1)
        var pfd: ParcelFileDescriptor? = null
        return try {
            pfd = openReadOnlyPfd(readableUri)
            if (pfd != null) {
                FileInputStream(pfd.fileDescriptor).use { fis ->
                    val ch = fis.channel
                    val fileSize = ch.size()
                    if (fileSize > 0L) {
                        return@use findMp4LyricsInContainer(ch, 0L, fileSize, depth = 0)
                    }
                    null
                }
            } else {
                // Bounded stream fallback when PFD isn't available
                openStream(readableUri)?.use { raw ->
                    val bytes = readUpTo(raw, MAX_LYRICS_FILE_BYTES)
                    findMp4LyricsInByteArray(bytes, 0, bytes.size, depth = 0)
                }
            }
        } catch (_: Throwable) {
            null
        } finally {
            runCatching { pfd?.close() }
        }
    }

    private fun findMp4LyricsInContainer(
        ch: FileChannel,
        startPos: Long,
        endPos: Long,
        depth: Int
    ): String? {
        if (depth > 6) return null
        var pos = startPos
        val hdr = ByteBuffer.allocate(8)
        val ext = ByteBuffer.allocate(8)

        while (pos + 8L <= endPos) {
            hdr.clear()
            if (readFullyChannel(ch, hdr, pos) < 8) break
            hdr.flip()
            val size32 = hdr.int.toLong() and 0xFFFFFFFFL
            val typeBytes = ByteArray(4)
            hdr.get(typeBytes)
            val boxType = String(typeBytes, Charsets.ISO_8859_1)

            var headerSize = 8L
            val boxSize: Long = when (size32) {
                0L -> endPos - pos
                1L -> {
                    if (pos + 16L > endPos) break
                    ext.clear()
                    if (readFullyChannel(ch, ext, pos + 8L) < 8) break
                    ext.flip()
                    headerSize = 16L
                    ext.long
                }
                else -> size32
            }
            if (boxSize < headerSize || pos + boxSize > endPos) break

            val payloadStart = pos + headerSize
            val payloadEnd = pos + boxSize

            // Check ©lyr (0xA9, 'l', 'y', 'r')
            val isLyrBox = (typeBytes[0].toInt() and 0xFF) == 0xA9 &&
                typeBytes[1] == 'l'.code.toByte() &&
                typeBytes[2] == 'y'.code.toByte() &&
                typeBytes[3] == 'r'.code.toByte()

            if (isLyrBox) {
                val len = (payloadEnd - payloadStart).toInt()
                if (len in 16..MAX_LYRICS_FILE_BYTES) {
                    val buf = ByteBuffer.allocate(len)
                    if (readFullyChannel(ch, buf, payloadStart) == len) {
                        extractMp4DataAtomText(buf.array(), 0, len)?.let { return it }
                    }
                }
            } else if (boxType == "----") {
                val len = (payloadEnd - payloadStart).toInt()
                if (len in 16..MAX_LYRICS_FILE_BYTES) {
                    val buf = ByteBuffer.allocate(len)
                    if (readFullyChannel(ch, buf, payloadStart) == len) {
                        extractMp4FreeformLyrics(buf.array(), 0, len)?.let { return it }
                    }
                }
            } else if (boxType == "moov" || boxType == "udta" || boxType == "ilst") {
                findMp4LyricsInContainer(ch, payloadStart, payloadEnd, depth + 1)?.let { return it }
            } else if (boxType == "meta" && payloadStart + 4L < payloadEnd) {
                // MP4 'meta' is a FullBox: 4 bytes version/flags precede children
                findMp4LyricsInContainer(ch, payloadStart + 4L, payloadEnd, depth + 1)?.let { return it }
            }

            pos = payloadEnd
        }
        return null
    }

    private fun findMp4LyricsInByteArray(
        data: ByteArray,
        start: Int,
        end: Int,
        depth: Int
    ): String? {
        if (depth > 6) return null
        var pos = start
        while (pos + 8 <= end) {
            val size = readInt32BE(data, pos)
            if (size < 8 || pos + size > end) break
            val b0 = data[pos + 4].toInt() and 0xFF
            val type = String(data, pos + 4, 4, Charsets.ISO_8859_1)
            val pStart = pos + 8
            val pEnd = pos + size
            if (b0 == 0xA9 &&
                data[pos + 5] == 'l'.code.toByte() &&
                data[pos + 6] == 'y'.code.toByte() &&
                data[pos + 7] == 'r'.code.toByte()
            ) {
                extractMp4DataAtomText(data, pStart, pEnd)?.let { return it }
            } else if (type == "----") {
                extractMp4FreeformLyrics(data, pStart, pEnd)?.let { return it }
            } else if (type == "moov" || type == "udta" || type == "ilst") {
                findMp4LyricsInByteArray(data, pStart, pEnd, depth + 1)?.let { return it }
            } else if (type == "meta" && pStart + 4 < pEnd) {
                findMp4LyricsInByteArray(data, pStart + 4, pEnd, depth + 1)?.let { return it }
            }
            pos = pEnd
        }
        return null
    }

    private fun extractMp4DataAtomText(data: ByteArray, start: Int, end: Int): String? {
        var pos = start
        while (pos + 8 <= end) {
            val size = readInt32BE(data, pos)
            if (size < 8 || pos + size > end) break
            val type = String(data, pos + 4, 4, Charsets.ISO_8859_1)
            if (type == "data" && size > 16) {
                val text = String(data, pos + 16, size - 16, Charsets.UTF_8).trimEnd('\u0000').trim()
                if (text.isNotEmpty()) return text
            }
            pos += size
        }
        return null
    }

    private fun extractMp4FreeformLyrics(data: ByteArray, start: Int, end: Int): String? {
        var pos = start
        var nameText: String? = null
        var dataText: String? = null
        while (pos + 8 <= end) {
            val size = readInt32BE(data, pos)
            if (size < 8 || pos + size > end) break
            val type = String(data, pos + 4, 4, Charsets.ISO_8859_1)
            if (type == "name" && size > 12) {
                nameText = String(data, pos + 12, size - 12, Charsets.UTF_8)
            } else if (type == "data" && size > 16) {
                dataText = String(data, pos + 16, size - 16, Charsets.UTF_8)
            }
            pos += size
        }
        return if (!nameText.isNullOrBlank() && isLyricsKey(nameText) && !dataText.isNullOrBlank()) {
            dataText.trim()
        } else null
    }

    private fun isLyricsKey(rawKey: String): Boolean {
        val k = rawKey.trim().uppercase(Locale.ROOT)
        return k == "LYRICS" ||
            k == "UNSYNCEDLYRICS" ||
            k == "UNSYNCED LYRICS" ||
            k == "SYNCEDLYRICS" ||
            k == "SYNCED LYRICS" ||
            k == "LYRIC"
    }

    // -------------------------------------------------------------------------
    // Safe Atomic MP3 ID3v2.3 Writer
    // -------------------------------------------------------------------------

    private data class TagUpdateRequest(
        val title: String? = null,
        val artist: String? = null,
        val album: String? = null,
        val albumArtist: String? = null,
        val genre: String? = null,
        val year: Int? = null,
        val trackNumber: Int? = null,
        val comment: String? = null,
        val coverPath: String? = null,
        val clearCover: Boolean = false
    )

    private data class Id3Frame(
        val id: String,
        val body: ByteArray
    )

    private fun parseTagUpdates(tags: Map<String, Any?>): TagUpdateRequest {
        fun strOrNull(key: String): String? = (tags[key] as? String)
        fun intOrNull(key: String): Int? = when (val v = tags[key]) {
            is Number -> v.toInt()
            is String -> v.trim().toIntOrNull()
            else -> null
        }
        return TagUpdateRequest(
            title = strOrNull("title"),
            artist = strOrNull("artist"),
            album = strOrNull("album"),
            albumArtist = strOrNull("albumArtist"),
            genre = strOrNull("genre"),
            year = intOrNull("year"),
            trackNumber = intOrNull("trackNumber"),
            comment = strOrNull("comment"),
            coverPath = strOrNull("coverPath")?.takeIf { it.isNotBlank() },
            clearCover = tags["clearCover"] == true
        )
    }

    private fun isMp3Candidate(file: File): Boolean {
        if (file.extension.equals("mp3", ignoreCase = true)) return true
        val head = runCatching {
            FileInputStream(file).use { readUpTo(it, 3) }
        }.getOrNull() ?: return false
        if (head.size >= 3 &&
            head[0] == 'I'.code.toByte() &&
            head[1] == 'D'.code.toByte() &&
            head[2] == '3'.code.toByte()
        ) return true
        if (head.size >= 2 &&
            (head[0].toInt() and 0xFF) == 0xFF &&
            (head[1].toInt() and 0xE0) == 0xE0
        ) return true
        return false
    }

    private fun rewriteMp3Id3v23Atomically(
        audioFile: File,
        req: TagUpdateRequest
    ): Pair<Boolean, String?> {
        if (!audioFile.canWrite()) {
            return false to "file_read_only"
        }

        val cacheTemp = File(context.cacheDir, "id3_stage_${UUID.randomUUID()}.mp3")
        val cacheBackup = File(context.cacheDir, "id3_bak_${UUID.randomUUID()}.mp3")
        if (!UriSafetyGuard.isInsideCacheDir(context, cacheTemp.absolutePath) ||
            !UriSafetyGuard.isInsideCacheDir(context, cacheBackup.absolutePath)
        ) {
            return false to "unsafe_cache_path"
        }

        return try {
            val originalLen = audioFile.length()
            if (originalLen <= 0L) return false to "empty_file"

            // 1. Inspect existing ID3v2 header & preserve untouched frames
            val (audioPayloadOffset, existingFrames) = readExistingId3Frames(audioFile)
            if (audioPayloadOffset < 0L || audioPayloadOffset > originalLen) {
                return false to "invalid_id3_header"
            }

            // 2. Apply updated frames cleanly
            val frames = existingFrames.toMutableList()
            req.title?.let { replaceOrRemoveTextFrame(frames, "TIT2", it) }
            req.artist?.let { replaceOrRemoveTextFrame(frames, "TPE1", it) }
            req.album?.let { replaceOrRemoveTextFrame(frames, "TALB", it) }
            req.albumArtist?.let { replaceOrRemoveTextFrame(frames, "TPE2", it) }
            req.genre?.let { replaceOrRemoveTextFrame(frames, "TCON", it) }
            req.year?.let { y ->
                if (y > 0) replaceOrRemoveTextFrame(frames, "TYER", y.toString())
                else frames.removeAll { it.id == "TYER" || it.id == "TDRC" }
            }
            req.trackNumber?.let { trk ->
                if (trk > 0) replaceOrRemoveTextFrame(frames, "TRCK", trk.toString())
                else frames.removeAll { it.id == "TRCK" }
            }
            req.comment?.let { cmt ->
                frames.removeAll { it.id == "COMM" }
                if (cmt.isNotEmpty()) {
                    frames.add(Id3Frame("COMM", buildCommBody(cmt)))
                }
            }
            if (req.clearCover) {
                frames.removeAll { it.id == "APIC" }
            } else if (!req.coverPath.isNullOrBlank()) {
                val apicBody = buildApicBodyFromCover(req.coverPath)
                if (apicBody != null) {
                    frames.removeAll { it.id == "APIC" }
                    frames.add(Id3Frame("APIC", apicBody))
                }
            }

            // 3. Serialize new ID3v2.3 tag
            val newTagBytes = serializeId3v23Tag(frames)
            val expectedAudioBytes = originalLen - audioPayloadOffset

            // 4. Write staged file in cacheDir: [newTagBytes] + [verbatim audio payload]
            var copiedAudioBytes = 0L
            FileOutputStream(cacheTemp).use { fos ->
                BufferedOutputStream(fos, 64 * 1024).use { bos ->
                    bos.write(newTagBytes)
                    FileInputStream(audioFile).use { fis ->
                        val ch = fis.channel
                        ch.position(audioPayloadOffset)
                        val buf = ByteArray(64 * 1024)
                        while (true) {
                            val n = fis.read(buf)
                            if (n <= 0) break
                            bos.write(buf, 0, n)
                            copiedAudioBytes += n
                        }
                    }
                    bos.flush()
                }
                runCatching { fos.fd.sync() }
            }

            if (copiedAudioBytes != expectedAudioBytes ||
                cacheTemp.length() != newTagBytes.size.toLong() + expectedAudioBytes
            ) {
                return false to "payload_verification_failed"
            }

            // 5. Atomic replace with backup & rollback safety
            val replaced = commitStagedFileSafely(audioFile, cacheTemp, cacheBackup)
            if (replaced) {
                true to null
            } else {
                false to "write_replace_failed"
            }
        } catch (se: SecurityException) {
            false to (se.message ?: "permission_denied")
        } catch (t: Throwable) {
            false to (t.message ?: t.javaClass.simpleName)
        } finally {
            runCatching { if (cacheTemp.exists()) cacheTemp.delete() }
            runCatching { if (cacheBackup.exists()) cacheBackup.delete() }
        }
    }

    private fun readExistingId3Frames(audioFile: File): Pair<Long, List<Id3Frame>> {
        val frames = mutableListOf<Id3Frame>()
        FileInputStream(audioFile).use { raw ->
            val stream = BufferedInputStream(raw, 16 * 1024)
            val hdr = readExactOrNull(stream, 10) ?: return 0L to emptyList()
            if (hdr[0] != 'I'.code.toByte() ||
                hdr[1] != 'D'.code.toByte() ||
                hdr[2] != '3'.code.toByte()
            ) {
                return 0L to emptyList()
            }

            val major = hdr[3].toInt() and 0xFF
            val flags = hdr[5].toInt() and 0xFF
            val tagUnsync = (flags and 0x80) != 0
            val hasExtended = (flags and 0x40) != 0
            val hasFooter = (flags and 0x10) != 0
            val tagSize = readSyncSafeInt(hdr, 6)
            if (tagSize < 0) return -1L to emptyList()
            val payloadOffset = 10L + tagSize.toLong() + if (hasFooter) 10L else 0L

            if (major != 3 && major != 4) {
                return payloadOffset to emptyList()
            }

            var remaining = tagSize
            if (hasExtended && remaining >= 4) {
                val extHdr = readExactOrNull(stream, 4) ?: return payloadOffset to emptyList()
                remaining -= 4
                val extSize = if (major == 4) {
                    (readSyncSafeInt(extHdr, 0) - 4).coerceAtLeast(0)
                } else {
                    readInt32BE(extHdr, 0).coerceAtLeast(0)
                }
                if (extSize > remaining || !skipFully(stream, extSize.toLong())) {
                    return payloadOffset to emptyList()
                }
                remaining -= extSize
            }

            var preservedBytes = 0L
            while (remaining >= 10) {
                val fh = readExactOrNull(stream, 10) ?: break
                remaining -= 10
                if (fh[0] == 0.toByte()) break

                val frameId = String(fh, 0, 4, Charsets.ISO_8859_1)
                val frameSize = if (major == 4) readSyncSafeInt(fh, 4) else readInt32BE(fh, 4)
                val fFlags1 = fh[8].toInt() and 0xFF
                val fFlags2 = fh[9].toInt() and 0xFF
                if (frameSize <= 0 || frameSize > remaining) break

                val validId = frameId.all { it in 'A'..'Z' || it in '0'..'9' }
                val compressedOrEncrypted = if (major == 4) {
                    (fFlags2 and 0x0C) != 0
                } else {
                    (fFlags2 and 0xC0) != 0
                }

                if (validId &&
                    !compressedOrEncrypted &&
                    frameSize <= MAX_SINGLE_FRAME_PRESERVE_BYTES &&
                    preservedBytes + frameSize <= MAX_TOTAL_PRESERVE_BYTES
                ) {
                    val rawBody = readExactOrNull(stream, frameSize) ?: break
                    remaining -= frameSize
                    val frameUnsync = major == 4 && (fFlags2 and 0x02) != 0
                    val hasDli = major == 4 && (fFlags2 and 0x01) != 0
                    // Skip frame if read-only / grouping complexity unsupported
                    if ((fFlags1 and 0x10) == 0) {
                        val normalized = normalizeId3FrameBody(
                            raw = rawBody,
                            unsync = tagUnsync || frameUnsync,
                            stripDataLengthIndicator = hasDli
                        )
                        // Convert ID3v2.4 UTF-8 text frames (enc=3) to UTF-16LE+BOM (enc=1) for strict ID3v2.3 compatibility
                        val compatBody = if (major == 4 && frameId.startsWith("T") && frameId != "TXXX") {
                            convertUtf8TextFrameToId3v23(normalized)
                        } else {
                            normalized
                        }
                        frames.add(Id3Frame(frameId, compatBody))
                        preservedBytes += compatBody.size
                    }
                } else {
                    if (!skipFully(stream, frameSize.toLong())) break
                    remaining -= frameSize
                }
            }
            return payloadOffset to frames
        }
    }

    private fun convertUtf8TextFrameToId3v23(body: ByteArray): ByteArray {
        if (body.isEmpty() || (body[0].toInt() and 0xFF) != 3) return body
        val text = String(body, 1, body.size - 1, Charsets.UTF_8).trimEnd('\u0000')
        return buildTextFrameBody(text)
    }

    private fun replaceOrRemoveTextFrame(
        frames: MutableList<Id3Frame>,
        frameId: String,
        value: String
    ) {
        frames.removeAll { it.id == frameId }
        if (frameId == "TYER") {
            frames.removeAll { it.id == "TDRC" }
        }
        val trimmed = value.trim()
        if (trimmed.isNotEmpty()) {
            frames.add(Id3Frame(frameId, buildTextFrameBody(trimmed)))
        }
    }

    private fun buildTextFrameBody(text: String): ByteArray {
        val pureAscii = text.all { it.code in 0x20..0x7E }
        return if (pureAscii) {
            val raw = text.toByteArray(Charsets.ISO_8859_1)
            ByteArray(1 + raw.size).apply {
                this[0] = 0x00
                System.arraycopy(raw, 0, this, 1, raw.size)
            }
        } else {
            val raw = text.toByteArray(Charsets.UTF_16LE)
            ByteArray(3 + raw.size).apply {
                this[0] = 0x01 // UTF-16 with BOM
                this[1] = 0xFF.toByte()
                this[2] = 0xFE.toByte()
                System.arraycopy(raw, 0, this, 3, raw.size)
            }
        }
    }

    private fun buildCommBody(comment: String): ByteArray {
        val pureAscii = comment.all { it.code in 0x09..0x7E }
        val out = ByteArrayOutputStream()
        if (pureAscii) {
            out.write(0x00) // ISO-8859-1
            out.write("eng".toByteArray(Charsets.US_ASCII))
            out.write(0x00) // empty short description terminator
            out.write(comment.toByteArray(Charsets.ISO_8859_1))
        } else {
            out.write(0x01) // UTF-16 with BOM
            out.write("eng".toByteArray(Charsets.US_ASCII))
            out.write(0xFF)
            out.write(0xFE)
            out.write(0x00)
            out.write(0x00) // empty UTF-16 short description terminator
            out.write(0xFF)
            out.write(0xFE)
            out.write(comment.toByteArray(Charsets.UTF_16LE))
        }
        return out.toByteArray()
    }

    private fun buildApicBodyFromCover(coverPath: String): ByteArray? {
        val trimmed = coverPath.trim()
        if (trimmed.isEmpty()) return null

        val imageBytes: ByteArray = try {
            when {
                trimmed.startsWith("content://", ignoreCase = true) -> {
                    if (!UriSafetyGuard.isPlayableOrReadableUri(context, trimmed)) return null
                    context.contentResolver.openInputStream(Uri.parse(trimmed))?.use {
                        readUpTo(it, MAX_COVER_BYTES + 1)
                    } ?: return null
                }
                else -> {
                    val path = if (trimmed.startsWith("file://", ignoreCase = true)) {
                        Uri.parse(trimmed).path ?: return null
                    } else trimmed
                    val allowed = UriSafetyGuard.isSafeExternalFilePath(context, path) ||
                        UriSafetyGuard.isInsideCacheDir(context, path) ||
                        isInsideAppAudioCoversDir(path)
                    if (!allowed) return null
                    val f = File(path)
                    if (!f.exists() || !f.isFile || !f.canRead() || f.length() <= 0L || f.length() > MAX_COVER_BYTES) {
                        return null
                    }
                    FileInputStream(f).use { readUpTo(it, MAX_COVER_BYTES + 1) }
                }
            }
        } catch (_: Throwable) {
            return null
        }

        if (imageBytes.isEmpty() || imageBytes.size > MAX_COVER_BYTES) return null

        // Verify valid decodable image before embedding
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(imageBytes, 0, imageBytes.size, bounds)
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null

        val mime = when {
            imageBytes.size >= 8 &&
                (imageBytes[0].toInt() and 0xFF) == 0x89 &&
                imageBytes[1] == 'P'.code.toByte() &&
                imageBytes[2] == 'N'.code.toByte() &&
                imageBytes[3] == 'G'.code.toByte() -> "image/png"
            else -> "image/jpeg"
        }

        val out = ByteArrayOutputStream(imageBytes.size + 32)
        out.write(0x00) // ISO-8859-1
        out.write(mime.toByteArray(Charsets.ISO_8859_1))
        out.write(0x00) // MIME null terminator
        out.write(0x03) // Picture type: Front Cover
        out.write(0x00) // Empty description terminator
        out.write(imageBytes)
        return out.toByteArray()
    }

    private fun isInsideAppAudioCoversDir(rawPath: String): Boolean {
        val targetCanonical = UriSafetyGuard.canonicalOrNull(rawPath) ?: return false
        val coversRoots = buildList {
            UriSafetyGuard.canonicalOrNull(File(context.filesDir, "audio_covers").absolutePath)
                ?.let { add(it) }
            context.getExternalFilesDir(null)?.let { ext ->
                UriSafetyGuard.canonicalOrNull(File(ext, "audio_covers").absolutePath)?.let { add(it) }
            }
        }
        return coversRoots.any { root -> targetCanonical.startsWith("$root/") }
    }

    private fun serializeId3v23Tag(frames: List<Id3Frame>): ByteArray {
        val body = ByteArrayOutputStream()
        for (frame in frames) {
            if (frame.id.length != 4 || frame.body.isEmpty()) continue
            body.write(frame.id.toByteArray(Charsets.ISO_8859_1))
            writeInt32BE(body, frame.body.size)
            body.write(0x00) // flags byte 1
            body.write(0x00) // flags byte 2
            body.write(frame.body)
        }
        // Small padding for future in-place tag tools
        repeat(64) { body.write(0x00) }

        val payloadBytes = body.toByteArray()
        val tagSize = payloadBytes.size
        val out = ByteArray(10 + tagSize)
        out[0] = 'I'.code.toByte()
        out[1] = 'D'.code.toByte()
        out[2] = '3'.code.toByte()
        out[3] = 0x03 // ID3v2.3
        out[4] = 0x00
        out[5] = 0x00
        out[6] = ((tagSize ushr 21) and 0x7F).toByte()
        out[7] = ((tagSize ushr 14) and 0x7F).toByte()
        out[8] = ((tagSize ushr 7) and 0x7F).toByte()
        out[9] = (tagSize and 0x7F).toByte()
        System.arraycopy(payloadBytes, 0, out, 10, tagSize)
        return out
    }

    private fun commitStagedFileSafely(
        targetFile: File,
        cacheTemp: File,
        cacheBackup: File
    ): Boolean {
        val parentDir = targetFile.parentFile
        // Strategy 1: Atomic rename inside target directory (same mount point)
        if (parentDir != null && parentDir.canWrite()) {
            val suffix = UUID.randomUUID().toString().take(8)
            val siblingTmp = File(parentDir, ".${targetFile.name}.$suffix.ohtmp")
            val siblingBak = File(parentDir, ".${targetFile.name}.$suffix.ohbak")
            try {
                copyFileSynced(cacheTemp, siblingTmp)
                if (siblingTmp.length() == cacheTemp.length()) {
                    if (targetFile.renameTo(siblingBak)) {
                        if (siblingTmp.renameTo(targetFile)) {
                            runCatching { siblingBak.delete() }
                            return true
                        } else {
                            // Rollback original file immediately
                            siblingBak.renameTo(targetFile)
                        }
                    }
                }
            } catch (_: Throwable) {
                if (!targetFile.exists() && siblingBak.exists()) {
                    runCatching { siblingBak.renameTo(targetFile) }
                }
            } finally {
                runCatching { if (siblingTmp.exists()) siblingTmp.delete() }
                if (targetFile.exists() && siblingBak.exists()) {
                    runCatching { siblingBak.delete() }
                }
            }
        }

        // Strategy 2: Cache backup + in-place overwrite with guaranteed rollback on error
        return try {
            copyFileSynced(targetFile, cacheBackup)
            if (cacheBackup.length() != targetFile.length()) return false
            copyFileSynced(cacheTemp, targetFile)
            if (targetFile.length() != cacheTemp.length()) {
                runCatching { copyFileSynced(cacheBackup, targetFile) }
                return false
            }
            true
        } catch (_: Throwable) {
            if (cacheBackup.exists()) {
                runCatching { copyFileSynced(cacheBackup, targetFile) }
            }
            false
        }
    }

    private fun copyFileSynced(src: File, dst: File) {
        FileInputStream(src).use { fis ->
            FileOutputStream(dst, false).use { fos ->
                val buf = ByteArray(64 * 1024)
                while (true) {
                    val n = fis.read(buf)
                    if (n <= 0) break
                    fos.write(buf, 0, n)
                }
                fos.flush()
                runCatching { fos.fd.sync() }
            }
        }
    }

    // -------------------------------------------------------------------------
    // Shared Path / URI / Byte Utilities
    // -------------------------------------------------------------------------

    private fun resolveSafeAudioFilePath(uriString: String, filePath: String): String? {
        val candidatePath = filePath.trim()
        if (candidatePath.isNotEmpty() && UriSafetyGuard.isSafeExternalFilePath(context, candidatePath)) {
            return candidatePath
        }
        val rawUri = uriString.trim()
        if (rawUri.startsWith("/") && UriSafetyGuard.isSafeExternalFilePath(context, rawUri)) {
            return rawUri
        }
        if (rawUri.startsWith("file://", ignoreCase = true)) {
            val path = runCatching { Uri.parse(rawUri).path }.getOrNull().orEmpty()
            if (path.isNotEmpty() && UriSafetyGuard.isSafeExternalFilePath(context, path)) {
                return path
            }
        }
        if (rawUri.startsWith("content://", ignoreCase = true) &&
            UriSafetyGuard.isPlayableOrReadableUri(context, rawUri)
        ) {
            val queried = runCatching {
                @Suppress("DEPRECATION")
                context.contentResolver.query(
                    Uri.parse(rawUri),
                    arrayOf(MediaStore.MediaColumns.DATA),
                    null,
                    null,
                    null
                )?.use { cursor ->
                    @Suppress("DEPRECATION")
                    val col = cursor.getColumnIndex(MediaStore.MediaColumns.DATA)
                    if (col >= 0 && cursor.moveToFirst()) cursor.getString(col) else null
                }
            }.getOrNull()
            if (!queried.isNullOrBlank() && UriSafetyGuard.isSafeExternalFilePath(context, queried)) {
                return queried
            }
        }
        return null
    }

    private fun normalizeReadableUri(raw: String): String? {
        val trimmed = raw.trim()
        if (trimmed.isEmpty()) return null
        val candidate = if (trimmed.startsWith("/")) {
            Uri.fromFile(File(trimmed)).toString()
        } else {
            trimmed
        }
        return if (UriSafetyGuard.isPlayableOrReadableUri(context, candidate)) candidate else null
    }

    private fun openStream(readableUri: String): InputStream? {
        return runCatching {
            when {
                readableUri.startsWith("content://", ignoreCase = true) ->
                    context.contentResolver.openInputStream(Uri.parse(readableUri))
                readableUri.startsWith("file://", ignoreCase = true) -> {
                    val p = Uri.parse(readableUri).path ?: return@runCatching null
                    FileInputStream(File(p))
                }
                else -> FileInputStream(File(readableUri))
            }
        }.getOrNull()
    }

    private fun openReadOnlyPfd(readableUri: String): ParcelFileDescriptor? {
        return runCatching {
            when {
                readableUri.startsWith("content://", ignoreCase = true) ->
                    context.contentResolver.openFileDescriptor(Uri.parse(readableUri), "r")
                readableUri.startsWith("file://", ignoreCase = true) -> {
                    val p = Uri.parse(readableUri).path ?: return@runCatching null
                    ParcelFileDescriptor.open(File(p), ParcelFileDescriptor.MODE_READ_ONLY)
                }
                else -> ParcelFileDescriptor.open(File(readableUri), ParcelFileDescriptor.MODE_READ_ONLY)
            }
        }.getOrNull()
    }

    private fun normalizeId3FrameBody(
        raw: ByteArray,
        unsync: Boolean,
        stripDataLengthIndicator: Boolean
    ): ByteArray {
        val deunsynced = if (unsync) removeUnsynchronisation(raw) else raw
        return if (stripDataLengthIndicator && deunsynced.size > 4) {
            deunsynced.copyOfRange(4, deunsynced.size)
        } else {
            deunsynced
        }
    }

    private fun removeUnsynchronisation(data: ByteArray): ByteArray {
        val out = ByteArrayOutputStream(data.size)
        var i = 0
        while (i < data.size) {
            out.write(data[i].toInt() and 0xFF)
            if ((data[i].toInt() and 0xFF) == 0xFF &&
                i + 1 < data.size &&
                data[i + 1] == 0.toByte()
            ) {
                i += 2
            } else {
                i++
            }
        }
        return out.toByteArray()
    }

    private fun readFullyChannel(ch: FileChannel, buf: ByteBuffer, position: Long): Int {
        var total = 0
        while (buf.hasRemaining()) {
            val n = ch.read(buf, position + total)
            if (n <= 0) break
            total += n
        }
        return total
    }

    private fun readUpTo(stream: InputStream, maxBytes: Int): ByteArray {
        val out = ByteArray(maxBytes)
        var offset = 0
        while (offset < maxBytes) {
            val n = stream.read(out, offset, maxBytes - offset)
            if (n <= 0) break
            offset += n
        }
        return if (offset == maxBytes) out else out.copyOf(offset)
    }

    private fun readExactOrNull(stream: InputStream, length: Int): ByteArray? {
        if (length < 0) return null
        val out = ByteArray(length)
        var offset = 0
        while (offset < length) {
            val n = stream.read(out, offset, length - offset)
            if (n <= 0) return null
            offset += n
        }
        return out
    }

    private fun skipFully(stream: InputStream, bytesToSkip: Long): Boolean {
        var remaining = bytesToSkip
        val discard = ByteArray(8192)
        while (remaining > 0L) {
            val skipped = stream.skip(remaining)
            if (skipped > 0L) {
                remaining -= skipped
            } else {
                val n = stream.read(discard, 0, minOf(discard.size.toLong(), remaining).toInt())
                if (n <= 0) return false
                remaining -= n
            }
        }
        return true
    }

    private fun readSyncSafeInt(data: ByteArray, offset: Int): Int {
        if (offset + 4 > data.size) return -1
        return ((data[offset].toInt() and 0x7F) shl 21) or
            ((data[offset + 1].toInt() and 0x7F) shl 14) or
            ((data[offset + 2].toInt() and 0x7F) shl 7) or
            (data[offset + 3].toInt() and 0x7F)
    }

    private fun readInt32BE(data: ByteArray, offset: Int): Int {
        if (offset + 4 > data.size) return -1
        return ((data[offset].toInt() and 0xFF) shl 24) or
            ((data[offset + 1].toInt() and 0xFF) shl 16) or
            ((data[offset + 2].toInt() and 0xFF) shl 8) or
            (data[offset + 3].toInt() and 0xFF)
    }

    private fun readInt32LE(data: ByteArray, offset: Int): Int {
        if (offset + 4 > data.size) return -1
        return (data[offset].toInt() and 0xFF) or
            ((data[offset + 1].toInt() and 0xFF) shl 8) or
            ((data[offset + 2].toInt() and 0xFF) shl 16) or
            ((data[offset + 3].toInt() and 0xFF) shl 24)
    }

    private fun writeInt32BE(out: ByteArrayOutputStream, value: Int) {
        out.write((value ushr 24) and 0xFF)
        out.write((value ushr 16) and 0xFF)
        out.write((value ushr 8) and 0xFF)
        out.write(value and 0xFF)
    }

    private fun indexOfZeroByte(data: ByteArray, start: Int): Int {
        for (i in start until data.size) {
            if (data[i] == 0.toByte()) return i
        }
        return -1
    }

    private fun indexOfDoubleZeroAligned(data: ByteArray, start: Int): Int {
        var i = start
        while (i + 1 < data.size) {
            if (data[i] == 0.toByte() && data[i + 1] == 0.toByte()) return i
            i += 2
        }
        return -1
    }

    private fun indexOfBytes(haystack: ByteArray, needle: ByteArray, fromIndex: Int = 0): Int {
        if (needle.isEmpty() || haystack.size < needle.size) return -1
        val limit = haystack.size - needle.size
        for (i in fromIndex.coerceAtLeast(0)..limit) {
            var match = true
            for (j in needle.indices) {
                if (haystack[i + j] != needle[j]) {
                    match = false
                    break
                }
            }
            if (match) return i
        }
        return -1
    }

    companion object {
        private const val MAX_LYRICS_FILE_BYTES = 512 * 1024
        private const val MAX_VORBIS_BLOCK_BYTES = 2 * 1024 * 1024
        private const val MAX_ID3_TAG_SCAN_BYTES = 16 * 1024 * 1024
        private const val MAX_COVER_BYTES = 8 * 1024 * 1024
        private const val MAX_SINGLE_FRAME_PRESERVE_BYTES = 8 * 1024 * 1024
        private const val MAX_TOTAL_PRESERVE_BYTES = 12 * 1024 * 1024
    }
}
