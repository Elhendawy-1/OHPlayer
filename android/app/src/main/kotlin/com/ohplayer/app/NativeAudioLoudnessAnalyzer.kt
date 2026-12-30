package com.ohplayer.app

import android.content.Context
import android.media.AudioFormat
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.net.Uri
import android.os.Build
import android.os.ParcelFileDescriptor
import java.io.BufferedInputStream
import java.io.File
import java.io.FileInputStream
import java.io.InputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.charset.Charset
import java.util.Locale
import kotlin.math.abs
import kotlin.math.log10
import kotlin.math.min
import kotlin.math.roundToLong
import kotlin.math.sqrt

/**
 * Fast-sampled native audio loudness & ReplayGain analyzer.
 *
 * Inspects lightweight container/tag headers (ID3v2 TXXX, Vorbis/Opus comments,
 * MP4 freeform atoms) when readable and fast-samples up to 16 x 1-second slices
 * via [MediaExtractor] + [MediaCodec] PCM decode on a background executor.
 */
class NativeAudioLoudnessAnalyzer(private val context: Context) {

    private val cacheLock = Any()
    private val lruCache = object : LinkedHashMap<String, Map<String, Any?>>(32, 0.75f, true) {
        override fun removeEldestEntry(
            eldest: MutableMap.MutableEntry<String, Map<String, Any?>>?
        ): Boolean {
            return size > MAX_CACHE_ENTRIES
        }
    }

    fun clearCache() {
        synchronized(cacheLock) {
            lruCache.clear()
        }
    }

    fun analyzeLoudness(
        uriString: String,
        targetDbfs: Double = DEFAULT_TARGET_DBFS
    ): Map<String, Any?>? {
        val normalizedUri = normalizeUri(uriString)
        if (!UriSafetyGuard.isPlayableOrReadableUri(context, normalizedUri)) {
            return null
        }
        val safeTargetDbfs = targetDbfs.takeIf { it.isFinite() }?.coerceIn(-36.0, -6.0)
            ?: DEFAULT_TARGET_DBFS
        val cacheKey = "$normalizedUri|${(safeTargetDbfs * 10.0).roundToLong()}"

        synchronized(cacheLock) {
            lruCache[cacheKey]?.let { return HashMap(it) }
        }

        val tagResult = runCatching { inspectReplayGainTags(normalizedUri) }.getOrNull()
        val pcmResult = runCatching { samplePcmLoudness(normalizedUri) }.getOrNull()

        if (pcmResult == null && (tagResult == null || !tagResult.hasAnyTag)) {
            return null
        }

        val hasReplayGainTag = tagResult?.hasAnyTag == true
        val tagTrackGainDb = tagResult?.trackGainDb
        val tagAlbumGainDb = tagResult?.albumGainDb

        val measuredRmsDbfs: Double
        val peakDbfs: Double
        val recommendedGainDb: Double

        if (pcmResult != null) {
            measuredRmsDbfs = pcmResult.rmsDbfs
            peakDbfs = pcmResult.peakDbfs
            val rawGain = (safeTargetDbfs - measuredRmsDbfs).coerceIn(-MAX_GAIN_DB, MAX_GAIN_DB)
            val clipCeilingDb = HEADROOM_CEILING_DBFS - peakDbfs
            recommendedGainDb = min(rawGain, clipCeilingDb).coerceIn(-MAX_GAIN_DB, MAX_GAIN_DB)
        } else {
            // Tag-only fallback if PCM decode is unsupported on this container/device
            val tagGain = (tagTrackGainDb ?: tagAlbumGainDb ?: 0.0).coerceIn(-MAX_GAIN_DB, MAX_GAIN_DB)
            measuredRmsDbfs = (safeTargetDbfs - tagGain).coerceIn(-90.0, 0.0)
            peakDbfs = HEADROOM_CEILING_DBFS
            recommendedGainDb = tagGain
        }

        val resultMap = linkedMapOf<String, Any?>(
            "hasReplayGainTag" to hasReplayGainTag,
            "tagTrackGainDb" to tagTrackGainDb,
            "tagAlbumGainDb" to tagAlbumGainDb,
            "measuredRmsDbfs" to measuredRmsDbfs,
            "peakDbfs" to peakDbfs,
            "recommendedGainDb" to recommendedGainDb
        )

        synchronized(cacheLock) {
            lruCache[cacheKey] = resultMap
        }
        return HashMap(resultMap)
    }

    private fun normalizeUri(raw: String): String {
        val trimmed = raw.trim()
        return if (trimmed.startsWith("/")) Uri.fromFile(File(trimmed)).toString() else trimmed
    }

    // -------------------------------------------------------------------------
    // Fast-Sampled PCM Loudness Decode
    // -------------------------------------------------------------------------

    private data class PcmSampleStats(
        val rmsDbfs: Double,
        val peakDbfs: Double
    )

    private fun samplePcmLoudness(uriString: String): PcmSampleStats? {
        var pfd: ParcelFileDescriptor? = null
        val extractor = MediaExtractor()
        var codec: MediaCodec? = null
        try {
            if (uriString.startsWith("content://", ignoreCase = true)) {
                val uri = Uri.parse(uriString)
                pfd = runCatching { context.contentResolver.openFileDescriptor(uri, "r") }.getOrNull()
                if (pfd != null) {
                    runCatching {
                        extractor.setDataSource(pfd.fileDescriptor)
                    }.onFailure {
                        extractor.setDataSource(context, uri, null)
                    }
                } else {
                    extractor.setDataSource(context, uri, null)
                }
            } else if (uriString.startsWith("file://", ignoreCase = true)) {
                val path = Uri.parse(uriString).path ?: return null
                extractor.setDataSource(path)
            } else {
                extractor.setDataSource(uriString)
            }

            var targetTrackIdx = -1
            var targetFormat: MediaFormat? = null
            var targetMime: String? = null
            for (i in 0 until extractor.trackCount) {
                val fmt = extractor.getTrackFormat(i)
                val mime = fmt.getString(MediaFormat.KEY_MIME).orEmpty()
                if (mime.startsWith("audio/")) {
                    targetTrackIdx = i
                    targetFormat = fmt
                    targetMime = mime
                    break
                }
            }
            if (targetTrackIdx < 0 || targetFormat == null || targetMime == null) {
                return null
            }

            extractor.selectTrack(targetTrackIdx)
            val durationUs = if (targetFormat.containsKey(MediaFormat.KEY_DURATION)) {
                targetFormat.getLong(MediaFormat.KEY_DURATION).coerceAtLeast(0L)
            } else {
                0L
            }

            codec = MediaCodec.createDecoderByType(targetMime)
            codec.configure(targetFormat, null, null, 0)
            codec.start()

            val sliceStartsUs = computeSliceStartsUs(durationUs)
            var sampleRate = if (targetFormat.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
                targetFormat.getInteger(MediaFormat.KEY_SAMPLE_RATE).coerceAtLeast(8000)
            } else {
                44100
            }
            var channels = if (targetFormat.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
                targetFormat.getInteger(MediaFormat.KEY_CHANNEL_COUNT).coerceAtLeast(1)
            } else {
                2
            }
            var pcmEncoding = if (targetFormat.containsKey(MediaFormat.KEY_PCM_ENCODING)) {
                targetFormat.getInteger(MediaFormat.KEY_PCM_ENCODING)
            } else {
                AudioFormat.ENCODING_PCM_16BIT
            }

            var totalSumSq = 0.0
            var totalSampleCount = 0L
            var maxAbsPeak = 0.0
            val deadlineMs = System.currentTimeMillis() + MAX_WALL_CLOCK_MS
            val bufferInfo = MediaCodec.BufferInfo()

            if (sliceStartsUs.isEmpty()) {
                // Unknown or short duration: sequential decode up to 16s
                val limitUs = if (durationUs > 0L) durationUs else MAX_SEQUENTIAL_US
                val acc = decodeSlice(
                    extractor = extractor,
                    codec = codec,
                    bufferInfo = bufferInfo,
                    startUs = 0L,
                    stopUs = limitUs,
                    needSeekAndFlush = false,
                    deadlineMs = deadlineMs,
                    initialSampleRate = sampleRate,
                    initialChannels = channels,
                    initialPcmEncoding = pcmEncoding
                )
                sampleRate = acc.sampleRate
                channels = acc.channels
                pcmEncoding = acc.pcmEncoding
                totalSumSq += acc.sumSq
                totalSampleCount += acc.sampleCount
                if (acc.maxAbs > maxAbsPeak) maxAbsPeak = acc.maxAbs
            } else {
                for ((idx, startUs) in sliceStartsUs.withIndex()) {
                    if (System.currentTimeMillis() >= deadlineMs || Thread.currentThread().isInterrupted) {
                        break
                    }
                    val stopUs = startUs + SLICE_DURATION_US
                    val acc = decodeSlice(
                        extractor = extractor,
                        codec = codec,
                        bufferInfo = bufferInfo,
                        startUs = startUs,
                        stopUs = stopUs,
                        needSeekAndFlush = idx > 0 || startUs > 0L,
                        deadlineMs = deadlineMs,
                        initialSampleRate = sampleRate,
                        initialChannels = channels,
                        initialPcmEncoding = pcmEncoding
                    )
                    sampleRate = acc.sampleRate
                    channels = acc.channels
                    pcmEncoding = acc.pcmEncoding
                    totalSumSq += acc.sumSq
                    totalSampleCount += acc.sampleCount
                    if (acc.maxAbs > maxAbsPeak) maxAbsPeak = acc.maxAbs
                }
            }

            if (totalSampleCount <= 0L) {
                return null
            }

            val rms = sqrt(totalSumSq / totalSampleCount.toDouble())
            val rmsDbfs = if (rms > 1e-6) (20.0 * log10(rms)).coerceIn(-90.0, 0.0) else -90.0
            val peakDbfs = if (maxAbsPeak > 1e-6) (20.0 * log10(maxAbsPeak)).coerceIn(-90.0, 0.0) else -90.0
            return PcmSampleStats(rmsDbfs = rmsDbfs, peakDbfs = peakDbfs)
        } finally {
            runCatching { codec?.stop() }
            runCatching { codec?.release() }
            runCatching { extractor.release() }
            runCatching { pfd?.close() }
        }
    }

    private fun computeSliceStartsUs(durationUs: Long): List<Long> {
        if (durationUs <= 0L || durationUs <= MAX_SLICES * SLICE_DURATION_US) {
            return emptyList()
        }
        val usableStart = if (durationUs >= 20_000_000L) (durationUs * 0.05).toLong() else 0L
        val usableEnd = (durationUs - SLICE_DURATION_US).coerceAtLeast(usableStart)
        val span = (usableEnd - usableStart).coerceAtLeast(1L)
        val slices = ArrayList<Long>(MAX_SLICES)
        for (i in 0 until MAX_SLICES) {
            val pos = usableStart + (span * i) / (MAX_SLICES - 1)
            slices.add(pos)
        }
        return slices
    }

    private data class SliceAccumulation(
        val sumSq: Double,
        val sampleCount: Long,
        val maxAbs: Double,
        val sampleRate: Int,
        val channels: Int,
        val pcmEncoding: Int
    )

    private fun decodeSlice(
        extractor: MediaExtractor,
        codec: MediaCodec,
        bufferInfo: MediaCodec.BufferInfo,
        startUs: Long,
        stopUs: Long,
        needSeekAndFlush: Boolean,
        deadlineMs: Long,
        initialSampleRate: Int,
        initialChannels: Int,
        initialPcmEncoding: Int
    ): SliceAccumulation {
        if (needSeekAndFlush) {
            extractor.seekTo(startUs, MediaExtractor.SEEK_TO_CLOSEST_SYNC)
            codec.flush()
        }

        var sampleRate = initialSampleRate
        var channels = initialChannels
        var pcmEncoding = initialPcmEncoding
        var sumSq = 0.0
        var sampleCount = 0L
        var maxAbs = 0.0

        var inputDone = false
        var outputDone = false
        var idleCycles = 0

        while (!outputDone &&
            idleCycles < MAX_IDLE_CYCLES &&
            System.currentTimeMillis() < deadlineMs &&
            !Thread.currentThread().isInterrupted
        ) {
            var didWork = false
            if (!inputDone) {
                val inIdx = codec.dequeueInputBuffer(CODEC_TIMEOUT_US)
                if (inIdx >= 0) {
                    didWork = true
                    val inBuf = codec.getInputBuffer(inIdx)
                    if (inBuf != null) {
                        val size = extractor.readSampleData(inBuf, 0)
                        val sampleTime = extractor.sampleTime
                        if (size < 0 || sampleTime < 0L || sampleTime > stopUs + 250_000L) {
                            codec.queueInputBuffer(
                                inIdx,
                                0,
                                0,
                                0L,
                                MediaCodec.BUFFER_FLAG_END_OF_STREAM
                            )
                            inputDone = true
                        } else {
                            codec.queueInputBuffer(inIdx, 0, size, sampleTime, 0)
                            extractor.advance()
                        }
                    }
                }
            }

            val outIdx = codec.dequeueOutputBuffer(bufferInfo, CODEC_TIMEOUT_US)
            when {
                outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                    didWork = true
                    val outFmt = codec.outputFormat
                    if (outFmt.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
                        sampleRate = outFmt.getInteger(MediaFormat.KEY_SAMPLE_RATE).coerceAtLeast(8000)
                    }
                    if (outFmt.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
                        channels = outFmt.getInteger(MediaFormat.KEY_CHANNEL_COUNT).coerceAtLeast(1)
                    }
                    if (outFmt.containsKey(MediaFormat.KEY_PCM_ENCODING)) {
                        pcmEncoding = outFmt.getInteger(MediaFormat.KEY_PCM_ENCODING)
                    }
                }
                outIdx >= 0 -> {
                    didWork = true
                    val outBuf = codec.getOutputBuffer(outIdx)
                    val ptsUs = bufferInfo.presentationTimeUs
                    if (outBuf != null && bufferInfo.size > 0) {
                        if (ptsUs > stopUs) {
                            outputDone = true
                        } else if (ptsUs < 0L || ptsUs >= startUs - 100_000L) {
                            outBuf.position(bufferInfo.offset)
                            outBuf.limit(bufferInfo.offset + bufferInfo.size)
                            outBuf.order(ByteOrder.LITTLE_ENDIAN)
                            val stats = accumulatePcmBuffer(outBuf, bufferInfo.size, pcmEncoding)
                            sumSq += stats.sumSq
                            sampleCount += stats.count
                            if (stats.maxAbs > maxAbs) {
                                maxAbs = stats.maxAbs
                            }
                        }
                    }
                    codec.releaseOutputBuffer(outIdx, false)
                    if ((bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                        outputDone = true
                    }
                }
            }

            if (didWork) {
                idleCycles = 0
            } else {
                idleCycles++
            }
        }

        return SliceAccumulation(
            sumSq = sumSq,
            sampleCount = sampleCount,
            maxAbs = maxAbs,
            sampleRate = sampleRate,
            channels = channels,
            pcmEncoding = pcmEncoding
        )
    }

    private data class BufferPcmStats(
        val sumSq: Double,
        val count: Long,
        val maxAbs: Double
    )

    private fun accumulatePcmBuffer(
        buf: ByteBuffer,
        sizeBytes: Int,
        pcmEncoding: Int
    ): BufferPcmStats {
        var sumSq = 0.0
        var count = 0L
        var maxAbs = 0.0

        when (pcmEncoding) {
            AudioFormat.ENCODING_PCM_FLOAT -> {
                val n = sizeBytes / 4
                for (i in 0 until n) {
                    if (buf.remaining() < 4) break
                    val s = buf.float.toDouble().coerceIn(-1.0, 1.0)
                    sumSq += s * s
                    val a = abs(s)
                    if (a > maxAbs) maxAbs = a
                    count++
                }
            }
            AudioFormat.ENCODING_PCM_8BIT -> {
                for (i in 0 until sizeBytes) {
                    if (buf.remaining() < 1) break
                    val s = ((buf.get().toInt() and 0xFF) - 128) / 128.0
                    sumSq += s * s
                    val a = abs(s)
                    if (a > maxAbs) maxAbs = a
                    count++
                }
            }
            PCM_24BIT_PACKED -> {
                val n = sizeBytes / 3
                for (i in 0 until n) {
                    if (buf.remaining() < 3) break
                    val b0 = buf.get().toInt() and 0xFF
                    val b1 = buf.get().toInt() and 0xFF
                    val b2 = buf.get().toInt() // sign-extended MSB
                    val raw = (b2 shl 16) or (b1 shl 8) or b0
                    val s = raw.toDouble() / 8388608.0
                    sumSq += s * s
                    val a = abs(s)
                    if (a > maxAbs) maxAbs = a
                    count++
                }
            }
            PCM_32BIT -> {
                val n = sizeBytes / 4
                for (i in 0 until n) {
                    if (buf.remaining() < 4) break
                    val s = buf.int.toDouble() / 2147483648.0
                    sumSq += s * s
                    val a = abs(s)
                    if (a > maxAbs) maxAbs = a
                    count++
                }
            }
            else -> {
                val n = sizeBytes / 2
                for (i in 0 until n) {
                    if (buf.remaining() < 2) break
                    val s = buf.short.toDouble() / 32768.0
                    sumSq += s * s
                    val a = abs(s)
                    if (a > maxAbs) maxAbs = a
                    count++
                }
            }
        }
        return BufferPcmStats(sumSq, count, maxAbs)
    }

    // -------------------------------------------------------------------------
    // Lightweight ReplayGain Tag Inspection (ID3v2 / Vorbis / Opus / MP4)
    // -------------------------------------------------------------------------

    private data class ReplayGainTags(
        var trackGainDb: Double? = null,
        var albumGainDb: Double? = null
    ) {
        val hasAnyTag: Boolean
            get() = trackGainDb != null || albumGainDb != null
    }

    private fun inspectReplayGainTags(uriString: String): ReplayGainTags? {
        val inputStream = openBoundedStream(uriString) ?: return null
        return inputStream.use { raw ->
            val buffered = BufferedInputStream(raw, 16 * 1024)
            val header = readUpTo(buffered, MAX_HEADER_PROBE_BYTES)
            if (header.size < 12) return@use null

            val tags = ReplayGainTags()
            when {
                header[0] == 'I'.code.toByte() &&
                    header[1] == 'D'.code.toByte() &&
                    header[2] == '3'.code.toByte() -> {
                    parseId3v2Tags(header, tags)
                }
                header[0] == 'f'.code.toByte() &&
                    header[1] == 'L'.code.toByte() &&
                    header[2] == 'a'.code.toByte() &&
                    header[3] == 'C'.code.toByte() -> {
                    parseFlacVorbisTags(header, tags)
                }
                header[0] == 'O'.code.toByte() &&
                    header[1] == 'g'.code.toByte() &&
                    header[2] == 'g'.code.toByte() &&
                    header[3] == 'S'.code.toByte() -> {
                    parseOggVorbisOrOpusTags(header, tags)
                }
                header.size >= 8 &&
                    header[4] == 'f'.code.toByte() &&
                    header[5] == 't'.code.toByte() &&
                    header[6] == 'y'.code.toByte() &&
                    header[7] == 'p'.code.toByte() -> {
                    parseMp4FreeformTags(header, tags)
                }
            }
            if (tags.hasAnyTag) tags else null
        }
    }

    private fun openBoundedStream(uriString: String): InputStream? {
        return runCatching {
            when {
                uriString.startsWith("content://", ignoreCase = true) -> {
                    context.contentResolver.openInputStream(Uri.parse(uriString))
                }
                uriString.startsWith("file://", ignoreCase = true) -> {
                    val path = Uri.parse(uriString).path ?: return@runCatching null
                    FileInputStream(File(path))
                }
                else -> FileInputStream(File(uriString))
            }
        }.getOrNull()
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

    private fun parseId3v2Tags(data: ByteArray, tags: ReplayGainTags) {
        if (data.size < 10) return
        val versionMajor = data[3].toInt() and 0xFF
        if (versionMajor < 3 || versionMajor > 4) return
        val flags = data[5].toInt() and 0xFF
        val tagSize = readSyncSafeInt(data, 6)
        if (tagSize <= 0) return

        val endLimit = min(data.size, 10 + tagSize)
        var pos = 10

        // Skip extended header if present
        if ((flags and 0x40) != 0 && pos + 4 <= endLimit) {
            val extSize = if (versionMajor == 4) {
                readSyncSafeInt(data, pos)
            } else {
                readInt32BE(data, pos) + 4
            }
            if (extSize > 0) pos += extSize
        }

        while (pos + 10 <= endLimit) {
            if (data[pos] == 0.toByte()) break // padding
            val frameId = String(data, pos, 4, Charsets.ISO_8859_1)
            val frameSize = if (versionMajor == 4) {
                readSyncSafeInt(data, pos + 4)
            } else {
                readInt32BE(data, pos + 4)
            }
            if (frameSize <= 0 || pos + 10 + frameSize > endLimit) break

            if (frameId == "TXXX") {
                parseId3TxxxFrame(data, pos + 10, frameSize, tags)
                if (tags.trackGainDb != null && tags.albumGainDb != null) return
            }
            pos += 10 + frameSize
        }
    }

    private fun parseId3TxxxFrame(
        data: ByteArray,
        offset: Int,
        length: Int,
        tags: ReplayGainTags
    ) {
        if (length < 2) return
        val encoding = data[offset].toInt() and 0xFF
        val payloadStart = offset + 1
        val payloadEnd = offset + length

        val (desc, value) = when (encoding) {
            0 -> splitSingleByteNull(data, payloadStart, payloadEnd, Charsets.ISO_8859_1)
            3 -> splitSingleByteNull(data, payloadStart, payloadEnd, Charsets.UTF_8)
            1, 2 -> splitUtf16Null(data, payloadStart, payloadEnd, encoding == 1)
            else -> return
        } ?: return

        assignReplayGainKeyValue(desc, value, tags)
    }

    private fun splitSingleByteNull(
        data: ByteArray,
        start: Int,
        end: Int,
        charset: Charset
    ): Pair<String, String>? {
        var nullIdx = -1
        for (i in start until end) {
            if (data[i] == 0.toByte()) {
                nullIdx = i
                break
            }
        }
        if (nullIdx < 0) return null
        val key = String(data, start, nullIdx - start, charset)
        val valStart = nullIdx + 1
        val valLen = (end - valStart).coerceAtLeast(0)
        val value = String(data, valStart, valLen, charset).trimEnd('\u0000')
        return key to value
    }

    private fun splitUtf16Null(
        data: ByteArray,
        start: Int,
        end: Int,
        withBom: Boolean
    ): Pair<String, String>? {
        var nullIdx = -1
        var i = start
        while (i + 1 < end) {
            if (data[i] == 0.toByte() && data[i + 1] == 0.toByte()) {
                nullIdx = i
                break
            }
            i += 2
        }
        if (nullIdx < 0) return null
        val cs = if (withBom) Charsets.UTF_16 else Charsets.UTF_16BE
        val key = String(data, start, nullIdx - start, cs)
        val valStart = nullIdx + 2
        val valLen = (end - valStart).coerceAtLeast(0)
        val value = String(data, valStart, valLen, cs).trimEnd('\u0000')
        return key to value
    }

    private fun parseFlacVorbisTags(data: ByteArray, tags: ReplayGainTags) {
        var pos = 4
        while (pos + 4 <= data.size) {
            val headerByte = data[pos].toInt() and 0xFF
            val isLast = (headerByte and 0x80) != 0
            val blockType = headerByte and 0x7F
            val blockLen = ((data[pos + 1].toInt() and 0xFF) shl 16) or
                ((data[pos + 2].toInt() and 0xFF) shl 8) or
                (data[pos + 3].toInt() and 0xFF)
            pos += 4
            if (blockLen < 0 || pos + blockLen > data.size) break
            if (blockType == 4) {
                parseVorbisCommentBlock(data, pos, pos + blockLen, tags)
                return
            }
            pos += blockLen
            if (isLast) break
        }
    }

    private fun parseOggVorbisOrOpusTags(data: ByteArray, tags: ReplayGainTags) {
        // Scan header bytes for "\x03vorbis" or "OpusTags"
        val vorbisMarker = byteArrayOf(0x03, 'v'.code.toByte(), 'o'.code.toByte(), 'r'.code.toByte(), 'b'.code.toByte(), 'i'.code.toByte(), 's'.code.toByte())
        val opusMarker = "OpusTags".toByteArray(Charsets.US_ASCII)

        val vorbisIdx = indexOfBytes(data, vorbisMarker)
        if (vorbisIdx >= 0) {
            parseVorbisCommentBlock(data, vorbisIdx + vorbisMarker.size, data.size, tags)
            return
        }
        val opusIdx = indexOfBytes(data, opusMarker)
        if (opusIdx >= 0) {
            parseVorbisCommentBlock(data, opusIdx + opusMarker.size, data.size, tags)
        }
    }

    private fun parseVorbisCommentBlock(
        data: ByteArray,
        start: Int,
        end: Int,
        tags: ReplayGainTags
    ) {
        var pos = start
        if (pos + 4 > end) return
        val vendorLen = readInt32LE(data, pos)
        pos += 4
        if (vendorLen < 0 || pos + vendorLen + 4 > end) return
        pos += vendorLen
        val commentCount = readInt32LE(data, pos).coerceIn(0, 512)
        pos += 4
        for (i in 0 until commentCount) {
            if (pos + 4 > end) break
            val commentLen = readInt32LE(data, pos)
            pos += 4
            if (commentLen <= 0 || pos + commentLen > end) break
            val entry = String(data, pos, commentLen, Charsets.UTF_8)
            val eqIdx = entry.indexOf('=')
            if (eqIdx > 0) {
                val key = entry.substring(0, eqIdx)
                val value = entry.substring(eqIdx + 1)
                assignReplayGainKeyValue(key, value, tags)
            }
            pos += commentLen
        }
    }

    private fun parseMp4FreeformTags(data: ByteArray, tags: ReplayGainTags) {
        // Scan for "----" atoms inside header bytes (handles moov-at-front MP4/M4A)
        val freeformMarker = "----".toByteArray(Charsets.US_ASCII)
        var searchFrom = 8
        while (searchFrom + 16 < data.size) {
            val idx = indexOfBytes(data, freeformMarker, searchFrom)
            if (idx < 4) break
            val atomSize = readInt32BE(data, idx - 4)
            if (atomSize < 16 || idx - 4 + atomSize > data.size) {
                searchFrom = idx + 4
                continue
            }
            val atomEnd = idx - 4 + atomSize
            var childPos = idx + 4
            var nameText: String? = null
            var dataText: String? = null
            while (childPos + 8 <= atomEnd) {
                val cSize = readInt32BE(data, childPos)
                if (cSize < 8 || childPos + cSize > atomEnd) break
                val cType = String(data, childPos + 4, 4, Charsets.ISO_8859_1)
                if (cType == "name" && cSize > 12) {
                    nameText = String(data, childPos + 12, cSize - 12, Charsets.UTF_8)
                } else if (cType == "data" && cSize > 16) {
                    dataText = String(data, childPos + 16, cSize - 16, Charsets.UTF_8)
                }
                childPos += cSize
            }
            if (!nameText.isNullOrBlank() && !dataText.isNullOrBlank()) {
                assignReplayGainKeyValue(nameText, dataText, tags)
            }
            searchFrom = atomEnd
        }
    }

    private fun assignReplayGainKeyValue(rawKey: String, rawValue: String, tags: ReplayGainTags) {
        val key = rawKey.trim().uppercase(Locale.ROOT)
        when (key) {
            "REPLAYGAIN_TRACK_GAIN" -> {
                parseGainDb(rawValue, isR128 = false)?.let { tags.trackGainDb = it }
            }
            "REPLAYGAIN_ALBUM_GAIN" -> {
                parseGainDb(rawValue, isR128 = false)?.let { tags.albumGainDb = it }
            }
            "R128_TRACK_GAIN" -> {
                if (tags.trackGainDb == null) {
                    parseGainDb(rawValue, isR128 = true)?.let { tags.trackGainDb = it }
                }
            }
            "R128_ALBUM_GAIN" -> {
                if (tags.albumGainDb == null) {
                    parseGainDb(rawValue, isR128 = true)?.let { tags.albumGainDb = it }
                }
            }
        }
    }

    private fun parseGainDb(raw: String, isR128: Boolean): Double? {
        val trimmed = raw.trim()
        if (trimmed.isEmpty()) return null
        val lower = trimmed.lowercase(Locale.ROOT)
        val hasDbUnit = lower.contains("db")
        val cleaned = lower
            .replace("db", "")
            .trim()
            .split(Regex("\\s+"))
            .firstOrNull()
            ?: return null
        val parsed = cleaned.toDoubleOrNull() ?: return null
        if (!parsed.isFinite()) return null
        return if (isR128 && !hasDbUnit && !cleaned.contains('.')) {
            // RFC 7845 R128_*_GAIN is stored in Q7.8 fixed-point (1/256 dB)
            (parsed / 256.0).coerceIn(-48.0, 48.0)
        } else {
            parsed.coerceIn(-48.0, 48.0)
        }
    }

    private fun indexOfBytes(haystack: ByteArray, needle: ByteArray, fromIndex: Int = 0): Int {
        if (needle.isEmpty() || haystack.size < needle.size) return -1
        val maxStart = haystack.size - needle.size
        var i = fromIndex.coerceAtLeast(0)
        while (i <= maxStart) {
            var matched = true
            for (j in needle.indices) {
                if (haystack[i + j] != needle[j]) {
                    matched = false
                    break
                }
            }
            if (matched) return i
            i++
        }
        return -1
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

    companion object {
        private const val DEFAULT_TARGET_DBFS = -18.0
        private const val HEADROOM_CEILING_DBFS = -0.5
        private const val MAX_GAIN_DB = 12.0
        private const val MAX_SLICES = 16
        private const val SLICE_DURATION_US = 1_000_000L
        private const val MAX_SEQUENTIAL_US = 16_000_000L
        private const val CODEC_TIMEOUT_US = 10_000L
        private const val MAX_IDLE_CYCLES = 200
        private const val MAX_WALL_CLOCK_MS = 2500L
        private const val MAX_HEADER_PROBE_BYTES = 256 * 1024
        private const val MAX_CACHE_ENTRIES = 64
        private const val PCM_24BIT_PACKED = 21
        private const val PCM_32BIT = 22
    }
}
