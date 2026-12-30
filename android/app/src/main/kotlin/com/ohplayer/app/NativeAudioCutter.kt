package com.ohplayer.app

import android.content.ContentValues
import android.content.Context
import android.media.AudioFormat
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMetadataRetriever
import android.media.MediaMuxer
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.ParcelFileDescriptor
import android.provider.MediaStore
import java.io.BufferedOutputStream
import java.io.File
import java.io.FileOutputStream
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.Locale
import java.util.UUID
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.math.sqrt

/**
 * Pure Android SDK offline audio waveform extractor & precision audio cutter.
 *
 * - [extractAudioWaveform]: bounded, timeout-safe `MediaExtractor` + `MediaCodec`
 *   RMS peak extraction with fast skip-sampling for long files and deterministic
 *   fallback envelope when a codec is unavailable.
 * - [cutAudioFile]: supports lossless-fast AAC M4A remux (when fades are 0),
 *   universal PCM decode -> linear fade-in/fade-out -> AAC M4A encode, and
 *   PCM16LE RIFF/WAVE export saved safely into `Music/OHPlayer Cuts/` via Scoped
 *   Storage (`MediaStore.Audio.Media` on API 29+) or legacy Music + MediaScanner.
 */
class NativeAudioCutter(private val context: Context) {

    // -------------------------------------------------------------------------
    // Public API: Waveform Extraction
    // -------------------------------------------------------------------------

    fun extractAudioWaveform(uriString: String, sampleCount: Int = 72): Map<String, Any> {
        val count = sampleCount.coerceIn(MIN_WAVEFORM_SAMPLES, MAX_WAVEFORM_SAMPLES)
        val normalizedUri = normalizeReadableUri(uriString)
            ?: return mapOf(
                "success" to false,
                "peaks" to buildDeterministicEnvelope(uriString, count),
                "durationMs" to 0L
            )

        val fallbackDurationMs = probeDurationMsFallback(normalizedUri)
        val extracted = runCatching { decodeWaveformPeaks(normalizedUri, count) }.getOrNull()
        if (extracted != null && extracted.peaks.size == count) {
            return mapOf(
                "success" to true,
                "peaks" to extracted.peaks,
                "durationMs" to extracted.durationMs.coerceAtLeast(fallbackDurationMs)
            )
        }

        // Graceful fallback to deterministic smooth envelope when codec is unavailable
        return mapOf(
            "success" to true,
            "peaks" to buildDeterministicEnvelope(normalizedUri, count),
            "durationMs" to fallbackDurationMs
        )
    }

    // -------------------------------------------------------------------------
    // Public API: Audio Cutting (M4A & WAV with Linear Fade-In / Fade-Out)
    // -------------------------------------------------------------------------

    fun cutAudioFile(
        uriString: String,
        startMs: Long,
        endMs: Long,
        outputName: String,
        format: String = "m4a",
        fadeInMs: Int = 0,
        fadeOutMs: Int = 0
    ): Map<String, Any?> {
        if (startMs < 0L || endMs <= startMs + MIN_CUT_RANGE_MS) {
            return cutError("invalid_range")
        }
        val normalizedUri = normalizeReadableUri(uriString)
            ?: return cutError("invalid_uri")

        val normalizedFmt = when (format.trim().lowercase(Locale.US)) {
            "wav" -> "wav"
            else -> "m4a"
        }
        val targetDurationMs = endMs - startMs
        val safeFadeInMs = fadeInMs.coerceIn(0, (targetDurationMs / 2L).toInt())
        val safeFadeOutMs = fadeOutMs.coerceIn(0, (targetDurationMs / 2L).toInt())

        val rawBase = stripKnownAudioExtension(outputName.trim())
        val safeBase = UriSafetyGuard.sanitizeFileName(rawBase)
            .ifBlank { "OH_Cut_${System.currentTimeMillis()}" }
        val finalFileName = "$safeBase.$normalizedFmt"

        val workDir = File(context.cacheDir, CUT_CACHE_SUBDIR)
        if (!UriSafetyGuard.isInsideCacheDir(context, workDir.absolutePath)) {
            return cutError("unsafe_cache_dir")
        }
        workDir.mkdirs()

        val tempFile = File(workDir, "cut_${UUID.randomUUID()}.$normalizedFmt")
        if (!UriSafetyGuard.isInsideCacheDir(context, tempFile.absolutePath)) {
            return cutError("unsafe_temp_path")
        }

        return try {
            val cutOk = if (normalizedFmt == "wav") {
                decodeAndWriteWav(
                    normalizedUri = normalizedUri,
                    startMs = startMs,
                    endMs = endMs,
                    fadeInMs = safeFadeInMs,
                    fadeOutMs = safeFadeOutMs,
                    outFile = tempFile
                )
            } else {
                var fastDone = false
                if (safeFadeInMs == 0 && safeFadeOutMs == 0) {
                    fastDone = tryFastRemuxAacM4a(
                        normalizedUri = normalizedUri,
                        startMs = startMs,
                        endMs = endMs,
                        outFile = tempFile
                    )
                    if (fastDone && !verifyPlayableAudio(tempFile)) {
                        runCatching { tempFile.delete() }
                        fastDone = false
                    }
                }
                if (fastDone) {
                    true
                } else {
                    runCatching { if (tempFile.exists()) tempFile.delete() }
                    transcodeAudioToM4a(
                        normalizedUri = normalizedUri,
                        startMs = startMs,
                        endMs = endMs,
                        fadeInMs = safeFadeInMs,
                        fadeOutMs = safeFadeOutMs,
                        outFile = tempFile
                    )
                }
            }

            if (!cutOk || !tempFile.exists() || tempFile.length() <= 0L) {
                return cutError("cut_processing_failed")
            }

            val sizeBytes = tempFile.length()
            val actualDurationMs = probeDurationMsFallback(Uri.fromFile(tempFile).toString())
                .takeIf { it > 0L } ?: targetDurationMs

            val saved = saveCutToMusicFolder(
                tempFile = tempFile,
                fileName = finalFileName,
                format = normalizedFmt,
                durationMs = actualDurationMs
            ) ?: return cutError("save_failed")

            mapOf(
                "success" to true,
                "outputUri" to saved.outputUri,
                "outputPath" to saved.outputPath,
                "sizeBytes" to sizeBytes,
                "durationMs" to actualDurationMs,
                "error" to null
            )
        } catch (se: SecurityException) {
            cutError(se.message ?: "permission_denied")
        } catch (t: Throwable) {
            cutError(t.message ?: t.javaClass.simpleName)
        } finally {
            runCatching { if (tempFile.exists()) tempFile.delete() }
        }
    }

    // -------------------------------------------------------------------------
    // Waveform Implementation
    // -------------------------------------------------------------------------

    private data class WaveformDecodeResult(
        val peaks: List<Double>,
        val durationMs: Long
    )

    private fun decodeWaveformPeaks(uriString: String, sampleCount: Int): WaveformDecodeResult? {
        var pfd: ParcelFileDescriptor? = null
        val extractor = MediaExtractor()
        var codec: MediaCodec? = null
        try {
            pfd = setExtractorSource(extractor, uriString)
            val audioTrack = selectFirstAudioTrack(extractor) ?: return null
            val format = extractor.getTrackFormat(audioTrack)
            val mime = format.getString(MediaFormat.KEY_MIME) ?: return null
            extractor.selectTrack(audioTrack)

            val durationUs = if (format.containsKey(MediaFormat.KEY_DURATION)) {
                format.getLong(MediaFormat.KEY_DURATION).coerceAtLeast(0L)
            } else 0L
            val durationMs = durationUs / 1000L

            codec = MediaCodec.createDecoderByType(mime)
            codec.configure(format, null, null, 0)
            codec.start()

            var pcmEncoding = if (format.containsKey(MediaFormat.KEY_PCM_ENCODING)) {
                format.getInteger(MediaFormat.KEY_PCM_ENCODING)
            } else AudioFormat.ENCODING_PCM_16BIT

            val bucketSumSq = DoubleArray(sampleCount)
            val bucketCount = LongArray(sampleCount)
            val info = MediaCodec.BufferInfo()
            val deadlineMs = System.currentTimeMillis() + MAX_WAVEFORM_WALL_CLOCK_MS

            if (durationUs > SEQUENTIAL_WAVEFORM_THRESHOLD_US) {
                // Fast skip-sampling across `sampleCount` slices for long files
                val stepUs = durationUs / sampleCount
                val sliceWindowUs = min(stepUs, 70_000L).coerceAtLeast(25_000L)

                for (bucket in 0 until sampleCount) {
                    if (System.currentTimeMillis() >= deadlineMs || Thread.currentThread().isInterrupted) {
                        break
                    }
                    val targetUs = (bucket * durationUs) / sampleCount
                    extractor.seekTo(targetUs, MediaExtractor.SEEK_TO_CLOSEST_SYNC)
                    codec.flush()

                    var inputDone = false
                    var outputDone = false
                    var idleCycles = 0
                    var buffersDecoded = 0

                    while (!outputDone &&
                        idleCycles < 20 &&
                        buffersDecoded < 8 &&
                        System.currentTimeMillis() < deadlineMs
                    ) {
                        var didWork = false
                        if (!inputDone) {
                            val inIdx = codec.dequeueInputBuffer(WAVEFORM_TIMEOUT_US)
                            if (inIdx >= 0) {
                                didWork = true
                                val inBuf = codec.getInputBuffer(inIdx)
                                if (inBuf != null) {
                                    val size = extractor.readSampleData(inBuf, 0)
                                    val sampleTime = extractor.sampleTime
                                    if (size < 0 || sampleTime < 0L || sampleTime > targetUs + sliceWindowUs + 120_000L) {
                                        codec.queueInputBuffer(inIdx, 0, 0, 0L, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                                        inputDone = true
                                    } else {
                                        codec.queueInputBuffer(inIdx, 0, size, sampleTime, 0)
                                        extractor.advance()
                                    }
                                }
                            }
                        }

                        val outIdx = codec.dequeueOutputBuffer(info, WAVEFORM_TIMEOUT_US)
                        when {
                            outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                                didWork = true
                                val outFmt = codec.outputFormat
                                if (outFmt.containsKey(MediaFormat.KEY_PCM_ENCODING)) {
                                    pcmEncoding = outFmt.getInteger(MediaFormat.KEY_PCM_ENCODING)
                                }
                            }
                            outIdx >= 0 -> {
                                didWork = true
                                val outBuf = codec.getOutputBuffer(outIdx)
                                if (outBuf != null && info.size > 0) {
                                    outBuf.position(info.offset)
                                    outBuf.limit(info.offset + info.size)
                                    outBuf.order(ByteOrder.LITTLE_ENDIAN)
                                    val (sumSq, samples) = accumulatePcmRms(outBuf, info.size, pcmEncoding)
                                    bucketSumSq[bucket] += sumSq
                                    bucketCount[bucket] += samples
                                    buffersDecoded++
                                }
                                codec.releaseOutputBuffer(outIdx, false)
                                if ((info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0 ||
                                    info.presentationTimeUs > targetUs + sliceWindowUs
                                ) {
                                    outputDone = true
                                }
                            }
                        }
                        if (didWork) idleCycles = 0 else idleCycles++
                    }
                }
            } else {
                // Short file or unknown duration: single sequential pass
                val effectiveDurUs = if (durationUs > 0L) durationUs else SEQUENTIAL_WAVEFORM_THRESHOLD_US
                var inputDone = false
                var outputDone = false
                var idleCycles = 0

                while (!outputDone &&
                    idleCycles < 80 &&
                    System.currentTimeMillis() < deadlineMs &&
                    !Thread.currentThread().isInterrupted
                ) {
                    var didWork = false
                    if (!inputDone) {
                        val inIdx = codec.dequeueInputBuffer(WAVEFORM_TIMEOUT_US)
                        if (inIdx >= 0) {
                            didWork = true
                            val inBuf = codec.getInputBuffer(inIdx)
                            if (inBuf != null) {
                                val size = extractor.readSampleData(inBuf, 0)
                                val sampleTime = extractor.sampleTime
                                if (size < 0 || sampleTime < 0L || sampleTime > effectiveDurUs + 500_000L) {
                                    codec.queueInputBuffer(inIdx, 0, 0, 0L, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                                    inputDone = true
                                } else {
                                    codec.queueInputBuffer(inIdx, 0, size, sampleTime, 0)
                                    extractor.advance()
                                }
                            }
                        }
                    }

                    val outIdx = codec.dequeueOutputBuffer(info, WAVEFORM_TIMEOUT_US)
                    when {
                        outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                            didWork = true
                            val outFmt = codec.outputFormat
                            if (outFmt.containsKey(MediaFormat.KEY_PCM_ENCODING)) {
                                pcmEncoding = outFmt.getInteger(MediaFormat.KEY_PCM_ENCODING)
                            }
                        }
                        outIdx >= 0 -> {
                            didWork = true
                            val outBuf = codec.getOutputBuffer(outIdx)
                            if (outBuf != null && info.size > 0) {
                                val frac = (info.presentationTimeUs.coerceAtLeast(0L).toDouble() /
                                    effectiveDurUs.coerceAtLeast(1L).toDouble()).coerceIn(0.0, 0.9999)
                                val bucket = (frac * sampleCount).toInt().coerceIn(0, sampleCount - 1)
                                outBuf.position(info.offset)
                                outBuf.limit(info.offset + info.size)
                                outBuf.order(ByteOrder.LITTLE_ENDIAN)
                                val (sumSq, samples) = accumulatePcmRms(outBuf, info.size, pcmEncoding)
                                bucketSumSq[bucket] += sumSq
                                bucketCount[bucket] += samples
                            }
                            codec.releaseOutputBuffer(outIdx, false)
                            if ((info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                                outputDone = true
                            }
                        }
                    }
                    if (didWork) idleCycles = 0 else idleCycles++
                }
            }

            // Compute normalized RMS peaks with clean interpolation for any skipped buckets
            val rawRms = DoubleArray(sampleCount) { -1.0 }
            var populated = 0
            var maxRms = 0.0
            for (i in 0 until sampleCount) {
                if (bucketCount[i] > 0L) {
                    val rms = sqrt(bucketSumSq[i] / bucketCount[i].toDouble())
                    rawRms[i] = rms
                    if (rms > maxRms) maxRms = rms
                    populated++
                }
            }
            if (populated == 0) return null

            // Fill any empty buckets via nearest/linear neighbor interpolation
            for (i in 0 until sampleCount) {
                if (rawRms[i] < 0.0) {
                    var left = i - 1
                    while (left >= 0 && rawRms[left] < 0.0) left--
                    var right = i + 1
                    while (right < sampleCount && rawRms[right] < 0.0) right++
                    rawRms[i] = when {
                        left >= 0 && right < sampleCount -> {
                            val t = (i - left).toDouble() / (right - left).toDouble()
                            rawRms[left] * (1.0 - t) + rawRms[right] * t
                        }
                        left >= 0 -> rawRms[left]
                        right < sampleCount -> rawRms[right]
                        else -> 0.0
                    }
                }
            }

            val normDiv = max(maxRms, 1e-4)
            val peaks = ArrayList<Double>(sampleCount)
            for (i in 0 until sampleCount) {
                val ratio = (rawRms[i] / normDiv).coerceIn(0.0, 1.0)
                val shaped = if (ratio <= 0.005) 0.05 else ratio.pow(0.75).coerceIn(0.06, 1.0)
                peaks.add((shaped * 1000.0).roundToInt() / 1000.0)
            }
            return WaveformDecodeResult(peaks = peaks, durationMs = durationMs)
        } finally {
            runCatching { codec?.stop() }
            runCatching { codec?.release() }
            runCatching { extractor.release() }
            runCatching { pfd?.close() }
        }
    }

    private fun accumulatePcmRms(
        buf: ByteBuffer,
        sizeBytes: Int,
        pcmEncoding: Int
    ): Pair<Double, Long> {
        var sumSq = 0.0
        var count = 0L
        when (pcmEncoding) {
            AudioFormat.ENCODING_PCM_FLOAT -> {
                val n = sizeBytes / 4
                val step = max(1, n / 256)
                var i = 0
                while (i < n) {
                    val pos = buf.position() + i * 4
                    if (pos + 4 > buf.limit()) break
                    val s = buf.getFloat(pos).toDouble().coerceIn(-1.0, 1.0)
                    sumSq += s * s
                    count++
                    i += step
                }
            }
            AudioFormat.ENCODING_PCM_8BIT -> {
                val step = max(1, sizeBytes / 256)
                var i = 0
                while (i < sizeBytes) {
                    val pos = buf.position() + i
                    if (pos >= buf.limit()) break
                    val s = ((buf.get(pos).toInt() and 0xFF) - 128) / 128.0
                    sumSq += s * s
                    count++
                    i += step
                }
            }
            PCM_24BIT_PACKED -> {
                val n = sizeBytes / 3
                val step = max(1, n / 256)
                var i = 0
                while (i < n) {
                    val pos = buf.position() + i * 3
                    if (pos + 3 > buf.limit()) break
                    val b0 = buf.get(pos).toInt() and 0xFF
                    val b1 = buf.get(pos + 1).toInt() and 0xFF
                    val b2 = buf.get(pos + 2).toInt()
                    val raw = (b2 shl 16) or (b1 shl 8) or b0
                    val s = raw.toDouble() / 8388608.0
                    sumSq += s * s
                    count++
                    i += step
                }
            }
            PCM_32BIT -> {
                val n = sizeBytes / 4
                val step = max(1, n / 256)
                var i = 0
                while (i < n) {
                    val pos = buf.position() + i * 4
                    if (pos + 4 > buf.limit()) break
                    val s = buf.getInt(pos).toDouble() / 2147483648.0
                    sumSq += s * s
                    count++
                    i += step
                }
            }
            else -> {
                val n = sizeBytes / 2
                val step = max(1, n / 256)
                var i = 0
                while (i < n) {
                    val pos = buf.position() + i * 2
                    if (pos + 2 > buf.limit()) break
                    val s = buf.getShort(pos).toDouble() / 32768.0
                    sumSq += s * s
                    count++
                    i += step
                }
            }
        }
        return sumSq to count
    }

    private fun buildDeterministicEnvelope(seedSource: String, count: Int): List<Double> {
        val seed = seedSource.hashCode()
        val phase1 = ((seed and 0xFF) / 255.0) * PI * 2.0
        val phase2 = (((seed ushr 8) and 0xFF) / 255.0) * PI * 2.0
        val out = ArrayList<Double>(count)
        for (i in 0 until count) {
            val t = i.toDouble() / max(1, count - 1).toDouble()
            val env = sin(t * PI).pow(0.45)
            val wave = 0.55 + 0.25 * sin(t * 17.0 + phase1) + 0.20 * sin(t * 37.0 + phase2)
            val peak = (0.14 + 0.78 * env * wave).coerceIn(0.12, 0.96)
            out.add((peak * 1000.0).roundToInt() / 1000.0)
        }
        return out
    }

    // -------------------------------------------------------------------------
    // Fast AAC M4A Remux (Zero-Reencode when fades == 0)
    // -------------------------------------------------------------------------

    private fun tryFastRemuxAacM4a(
        normalizedUri: String,
        startMs: Long,
        endMs: Long,
        outFile: File
    ): Boolean {
        var pfd: ParcelFileDescriptor? = null
        val extractor = MediaExtractor()
        var muxer: MediaMuxer? = null
        var muxerStarted = false
        var muxerStopped = false

        return try {
            pfd = setExtractorSource(extractor, normalizedUri)
            val trackIdx = selectFirstAudioTrack(extractor) ?: return false
            val fmt = extractor.getTrackFormat(trackIdx)
            val mime = fmt.getString(MediaFormat.KEY_MIME).orEmpty()
            if (!mime.equals(MediaFormat.MIMETYPE_AUDIO_AAC, ignoreCase = true)) {
                return false
            }

            extractor.selectTrack(trackIdx)
            val startUs = startMs * 1000L
            val endUs = endMs * 1000L
            extractor.seekTo(startUs, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)

            muxer = MediaMuxer(outFile.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            val dstTrack = muxer.addTrack(fmt)
            muxer.start()
            muxerStarted = true

            val maxInput = if (fmt.containsKey(MediaFormat.KEY_MAX_INPUT_SIZE)) {
                fmt.getInteger(MediaFormat.KEY_MAX_INPUT_SIZE).coerceIn(64 * 1024, 2 * 1024 * 1024)
            } else 256 * 1024
            val buffer = ByteBuffer.allocate(maxInput)
            val info = MediaCodec.BufferInfo()

            var basePtsUs = -1L
            var lastMuxedPtsUs = -1L
            var wroteAny = false

            while (true) {
                if (extractor.sampleTrackIndex != trackIdx) {
                    if (!extractor.advance()) break
                    continue
                }
                buffer.clear()
                val size = extractor.readSampleData(buffer, 0)
                if (size < 0) break
                val ptsUs = extractor.sampleTime
                if (ptsUs < 0L) {
                    if (!extractor.advance()) break
                    continue
                }
                if (ptsUs > endUs) break
                if (ptsUs >= startUs) {
                    if (basePtsUs < 0L) basePtsUs = ptsUs
                    val rebased = max(ptsUs - basePtsUs, lastMuxedPtsUs + 1L)
                    lastMuxedPtsUs = rebased
                    info.offset = 0
                    info.size = size
                    info.presentationTimeUs = rebased
                    info.flags = if ((extractor.sampleFlags and MediaExtractor.SAMPLE_FLAG_SYNC) != 0) {
                        MediaCodec.BUFFER_FLAG_KEY_FRAME
                    } else 0
                    muxer.writeSampleData(dstTrack, buffer, info)
                    wroteAny = true
                }
                if (!extractor.advance()) break
            }

            muxer.stop()
            muxerStopped = true
            wroteAny && outFile.exists() && outFile.length() > 0L
        } catch (_: Throwable) {
            false
        } finally {
            if (muxerStarted && !muxerStopped) runCatching { muxer?.stop() }
            runCatching { muxer?.release() }
            runCatching { extractor.release() }
            runCatching { pfd?.close() }
        }
    }

    // -------------------------------------------------------------------------
    // Universal PCM Decode + Linear Fade-In / Fade-Out -> AAC M4A Encode
    // -------------------------------------------------------------------------

    private fun transcodeAudioToM4a(
        normalizedUri: String,
        startMs: Long,
        endMs: Long,
        fadeInMs: Int,
        fadeOutMs: Int,
        outFile: File
    ): Boolean {
        var pfd: ParcelFileDescriptor? = null
        val extractor = MediaExtractor()
        var decoder: MediaCodec? = null
        var encoder: MediaCodec? = null
        var muxer: MediaMuxer? = null
        var muxerStarted = false
        var muxerStopped = false

        return try {
            pfd = setExtractorSource(extractor, normalizedUri)
            val trackIdx = selectFirstAudioTrack(extractor) ?: return false
            val inFmt = extractor.getTrackFormat(trackIdx)
            val mime = inFmt.getString(MediaFormat.KEY_MIME) ?: return false
            extractor.selectTrack(trackIdx)

            val startUs = startMs * 1000L
            val endUs = endMs * 1000L
            val prerollUs = (startUs - PREROLL_US).coerceAtLeast(0L)
            extractor.seekTo(prerollUs, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)

            decoder = MediaCodec.createDecoderByType(mime)
            decoder.configure(inFmt, null, null, 0)
            decoder.start()

            var sampleRate = if (inFmt.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
                inFmt.getInteger(MediaFormat.KEY_SAMPLE_RATE).coerceIn(8_000, 96_000)
            } else 44_100
            var srcChannels = if (inFmt.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
                inFmt.getInteger(MediaFormat.KEY_CHANNEL_COUNT).coerceIn(1, 8)
            } else 2
            var outChannels = srcChannels.coerceIn(1, 2)
            var pcmEncoding = if (inFmt.containsKey(MediaFormat.KEY_PCM_ENCODING)) {
                inFmt.getInteger(MediaFormat.KEY_PCM_ENCODING)
            } else AudioFormat.ENCODING_PCM_16BIT

            muxer = MediaMuxer(outFile.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            var muxerTrack = -1
            var wroteAny = false

            val decInfo = MediaCodec.BufferInfo()
            val encInfo = MediaCodec.BufferInfo()

            var extractorDone = false
            var decoderDone = false
            var encoderEosSent = false
            var encoderDone = false
            var totalOutputFramesWritten = 0L
            var totalSamplesEncoded = 0L
            var lastMuxedPtsUs = -1L
            var idleLoops = 0

            fun ensureEncoderStarted(): MediaCodec {
                encoder?.let { return it }
                outChannels = srcChannels.coerceIn(1, 2)
                val encFmt = MediaFormat.createAudioFormat(
                    MediaFormat.MIMETYPE_AUDIO_AAC,
                    sampleRate,
                    outChannels
                ).apply {
                    setInteger(MediaFormat.KEY_AAC_PROFILE, MediaCodecInfo.CodecProfileLevel.AACObjectLC)
                    setInteger(MediaFormat.KEY_BIT_RATE, if (outChannels == 1) 128_000 else 192_000)
                    setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, 256 * 1024)
                }
                val enc = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC)
                enc.configure(encFmt, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
                enc.start()
                encoder = enc
                return enc
            }

            fun drainEncoder(blocking: Boolean): Boolean {
                val enc = encoder ?: return false
                var progressed = false
                while (true) {
                    val outIdx = enc.dequeueOutputBuffer(encInfo, if (blocking) CODEC_TIMEOUT_US else 0L)
                    when {
                        outIdx == MediaCodec.INFO_TRY_AGAIN_LATER -> break
                        outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                            progressed = true
                            if (!muxerStarted) {
                                muxerTrack = muxer.addTrack(enc.outputFormat)
                                muxer.start()
                                muxerStarted = true
                            }
                        }
                        outIdx >= 0 -> {
                            progressed = true
                            val outBuf = enc.getOutputBuffer(outIdx)
                            val isConfig = (encInfo.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) != 0
                            if (!isConfig && encInfo.size > 0 && muxerStarted && outBuf != null) {
                                outBuf.position(encInfo.offset)
                                outBuf.limit(encInfo.offset + encInfo.size)
                                val pts = max(encInfo.presentationTimeUs.coerceAtLeast(0L), lastMuxedPtsUs + 1L)
                                lastMuxedPtsUs = pts
                                encInfo.presentationTimeUs = pts
                                muxer.writeSampleData(muxerTrack, outBuf, encInfo)
                                wroteAny = true
                            }
                            enc.releaseOutputBuffer(outIdx, false)
                            if ((encInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                                encoderDone = true
                                break
                            }
                        }
                        else -> break
                    }
                }
                return progressed
            }

            val targetTotalFrames = ((endMs - startMs) * sampleRate.toLong()) / 1000L

            while (!encoderDone) {
                var progressed = false

                if (!extractorDone) {
                    val inIdx = decoder.dequeueInputBuffer(CODEC_TIMEOUT_US)
                    if (inIdx >= 0) {
                        progressed = true
                        val inBuf = decoder.getInputBuffer(inIdx)
                        if (inBuf != null) {
                            inBuf.clear()
                            val size = extractor.readSampleData(inBuf, 0)
                            val sampleTime = extractor.sampleTime
                            if (size < 0 || sampleTime > endUs + 250_000L) {
                                decoder.queueInputBuffer(inIdx, 0, 0, 0L, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                                extractorDone = true
                            } else {
                                decoder.queueInputBuffer(inIdx, 0, size, sampleTime.coerceAtLeast(0L), 0)
                                if (!extractor.advance()) extractorDone = true
                            }
                        }
                    }
                }

                if (!decoderDone) {
                    val outIdx = decoder.dequeueOutputBuffer(decInfo, CODEC_TIMEOUT_US)
                    when {
                        outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                            progressed = true
                            val outFmt = decoder.outputFormat
                            if (outFmt.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
                                sampleRate = outFmt.getInteger(MediaFormat.KEY_SAMPLE_RATE).coerceIn(8_000, 96_000)
                            }
                            if (outFmt.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
                                srcChannels = outFmt.getInteger(MediaFormat.KEY_CHANNEL_COUNT).coerceIn(1, 8)
                                outChannels = srcChannels.coerceIn(1, 2)
                            }
                            if (outFmt.containsKey(MediaFormat.KEY_PCM_ENCODING)) {
                                pcmEncoding = outFmt.getInteger(MediaFormat.KEY_PCM_ENCODING)
                            }
                        }
                        outIdx >= 0 -> {
                            progressed = true
                            val isEos = (decInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0
                            val ptsUs = decInfo.presentationTimeUs
                            val pcmBuf = decoder.getOutputBuffer(outIdx)

                            if (pcmBuf != null && decInfo.size > 0) {
                                pcmBuf.position(decInfo.offset)
                                pcmBuf.limit(decInfo.offset + decInfo.size)
                                pcmBuf.order(ByteOrder.LITTLE_ENDIAN)

                                val processed = extractAndFadePcm16Chunk(
                                    pcmBuf = pcmBuf,
                                    sizeBytes = decInfo.size,
                                    pcmEncoding = pcmEncoding,
                                    srcChannels = srcChannels,
                                    outChannels = outChannels,
                                    sampleRate = sampleRate,
                                    chunkStartUs = ptsUs,
                                    cutStartUs = startUs,
                                    cutEndUs = endUs,
                                    totalFramesWrittenSoFar = totalOutputFramesWritten,
                                    totalCutFrames = ((endMs - startMs) * sampleRate.toLong()) / 1000L,
                                    fadeInFrames = (fadeInMs.toLong() * sampleRate.toLong()) / 1000L,
                                    fadeOutFrames = (fadeOutMs.toLong() * sampleRate.toLong()) / 1000L
                                )

                                if (processed.bytes.isNotEmpty()) {
                                    totalOutputFramesWritten += processed.frameCount
                                    val enc = ensureEncoderStarted()
                                    val bytesPerFrame = (outChannels * 2).coerceAtLeast(2)
                                    var offset = 0
                                    while (offset < processed.bytes.size) {
                                        drainEncoder(false)
                                        val encInIdx = enc.dequeueInputBuffer(CODEC_TIMEOUT_US)
                                        if (encInIdx >= 0) {
                                            val encInBuf = enc.getInputBuffer(encInIdx)
                                            if (encInBuf != null) {
                                                encInBuf.clear()
                                                val chunk = min(encInBuf.remaining(), processed.bytes.size - offset)
                                                encInBuf.put(processed.bytes, offset, chunk)
                                                val chunkPtsUs = (totalSamplesEncoded * 1_000_000L) / sampleRate
                                                enc.queueInputBuffer(encInIdx, 0, chunk, chunkPtsUs, 0)
                                                totalSamplesEncoded += chunk / bytesPerFrame
                                                offset += chunk
                                            }
                                        }
                                    }
                                }
                            }
                            decoder.releaseOutputBuffer(outIdx, false)

                            if (isEos || ptsUs > endUs ||
                                (targetTotalFrames > 0L && totalOutputFramesWritten >= targetTotalFrames + sampleRate / 4)
                            ) {
                                decoderDone = true
                            }
                        }
                    }
                }

                if (decoderDone && !encoderEosSent) {
                    val enc = encoder
                    if (enc == null) {
                        encoderDone = true
                    } else {
                        val encInIdx = enc.dequeueInputBuffer(CODEC_TIMEOUT_US)
                        if (encInIdx >= 0) {
                            enc.queueInputBuffer(encInIdx, 0, 0, 0L, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                            encoderEosSent = true
                            progressed = true
                        }
                    }
                }

                if (drainEncoder(encoderEosSent)) {
                    progressed = true
                }

                if (progressed) {
                    idleLoops = 0
                } else {
                    idleLoops++
                    if (encoderEosSent && idleLoops > 250) break
                    if (idleLoops > 1000) break
                }
            }

            if (muxerStarted) {
                muxer.stop()
                muxerStopped = true
            }
            wroteAny && outFile.exists() && outFile.length() > 0L
        } catch (_: Throwable) {
            false
        } finally {
            if (muxerStarted && !muxerStopped) runCatching { muxer?.stop() }
            runCatching { muxer?.release() }
            runCatching { encoder?.stop() }
            runCatching { encoder?.release() }
            runCatching { decoder?.stop() }
            runCatching { decoder?.release() }
            runCatching { extractor.release() }
            runCatching { pfd?.close() }
        }
    }

    // -------------------------------------------------------------------------
    // Universal PCM Decode + Linear Fade-In / Fade-Out -> 44-Byte RIFF/WAVE
    // -------------------------------------------------------------------------

    private fun decodeAndWriteWav(
        normalizedUri: String,
        startMs: Long,
        endMs: Long,
        fadeInMs: Int,
        fadeOutMs: Int,
        outFile: File
    ): Boolean {
        var pfd: ParcelFileDescriptor? = null
        val extractor = MediaExtractor()
        var decoder: MediaCodec? = null

        return try {
            pfd = setExtractorSource(extractor, normalizedUri)
            val trackIdx = selectFirstAudioTrack(extractor) ?: return false
            val inFmt = extractor.getTrackFormat(trackIdx)
            val mime = inFmt.getString(MediaFormat.KEY_MIME) ?: return false
            extractor.selectTrack(trackIdx)

            val startUs = startMs * 1000L
            val endUs = endMs * 1000L
            val prerollUs = (startUs - PREROLL_US).coerceAtLeast(0L)
            extractor.seekTo(prerollUs, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)

            decoder = MediaCodec.createDecoderByType(mime)
            decoder.configure(inFmt, null, null, 0)
            decoder.start()

            var sampleRate = if (inFmt.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
                inFmt.getInteger(MediaFormat.KEY_SAMPLE_RATE).coerceIn(8_000, 192_000)
            } else 44_100
            var srcChannels = if (inFmt.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
                inFmt.getInteger(MediaFormat.KEY_CHANNEL_COUNT).coerceIn(1, 8)
            } else 2
            var outChannels = srcChannels.coerceIn(1, 2)
            var pcmEncoding = if (inFmt.containsKey(MediaFormat.KEY_PCM_ENCODING)) {
                inFmt.getInteger(MediaFormat.KEY_PCM_ENCODING)
            } else AudioFormat.ENCODING_PCM_16BIT

            var dataBytesWritten = 0L
            var totalFramesWritten = 0L

            FileOutputStream(outFile).use { fos ->
                BufferedOutputStream(fos, 64 * 1024).use { bos ->
                    // Reserve 44-byte RIFF/WAVE header (patched cleanly after PCM stream finishes)
                    bos.write(ByteArray(44))

                    val info = MediaCodec.BufferInfo()
                    var extractorDone = false
                    var decoderDone = false
                    var idleLoops = 0

                    while (!decoderDone && idleLoops < 1000) {
                        var progressed = false

                        if (!extractorDone) {
                            val inIdx = decoder.dequeueInputBuffer(CODEC_TIMEOUT_US)
                            if (inIdx >= 0) {
                                progressed = true
                                val inBuf = decoder.getInputBuffer(inIdx)
                                if (inBuf != null) {
                                    inBuf.clear()
                                    val size = extractor.readSampleData(inBuf, 0)
                                    val sampleTime = extractor.sampleTime
                                    if (size < 0 || sampleTime > endUs + 250_000L) {
                                        decoder.queueInputBuffer(inIdx, 0, 0, 0L, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                                        extractorDone = true
                                    } else {
                                        decoder.queueInputBuffer(inIdx, 0, size, sampleTime.coerceAtLeast(0L), 0)
                                        if (!extractor.advance()) extractorDone = true
                                    }
                                }
                            }
                        }

                        val outIdx = decoder.dequeueOutputBuffer(info, CODEC_TIMEOUT_US)
                        when {
                            outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                                progressed = true
                                val outFmt = decoder.outputFormat
                                if (outFmt.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
                                    sampleRate = outFmt.getInteger(MediaFormat.KEY_SAMPLE_RATE).coerceIn(8_000, 192_000)
                                }
                                if (outFmt.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
                                    srcChannels = outFmt.getInteger(MediaFormat.KEY_CHANNEL_COUNT).coerceIn(1, 8)
                                    outChannels = srcChannels.coerceIn(1, 2)
                                }
                                if (outFmt.containsKey(MediaFormat.KEY_PCM_ENCODING)) {
                                    pcmEncoding = outFmt.getInteger(MediaFormat.KEY_PCM_ENCODING)
                                }
                            }
                            outIdx >= 0 -> {
                                progressed = true
                                val isEos = (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0
                                val ptsUs = info.presentationTimeUs
                                val pcmBuf = decoder.getOutputBuffer(outIdx)

                                if (pcmBuf != null && info.size > 0) {
                                    pcmBuf.position(info.offset)
                                    pcmBuf.limit(info.offset + info.size)
                                    pcmBuf.order(ByteOrder.LITTLE_ENDIAN)

                                    val processed = extractAndFadePcm16Chunk(
                                        pcmBuf = pcmBuf,
                                        sizeBytes = info.size,
                                        pcmEncoding = pcmEncoding,
                                        srcChannels = srcChannels,
                                        outChannels = outChannels,
                                        sampleRate = sampleRate,
                                        chunkStartUs = ptsUs,
                                        cutStartUs = startUs,
                                        cutEndUs = endUs,
                                        totalFramesWrittenSoFar = totalFramesWritten,
                                        totalCutFrames = ((endMs - startMs) * sampleRate.toLong()) / 1000L,
                                        fadeInFrames = (fadeInMs.toLong() * sampleRate.toLong()) / 1000L,
                                        fadeOutFrames = (fadeOutMs.toLong() * sampleRate.toLong()) / 1000L
                                    )
                                    if (processed.bytes.isNotEmpty()) {
                                        bos.write(processed.bytes)
                                        dataBytesWritten += processed.bytes.size
                                        totalFramesWritten += processed.frameCount
                                    }
                                }
                                decoder.releaseOutputBuffer(outIdx, false)

                                if (isEos || ptsUs > endUs) {
                                    decoderDone = true
                                }
                            }
                        }

                        if (progressed) idleLoops = 0 else idleLoops++
                    }
                    bos.flush()
                }
            }

            if (dataBytesWritten <= 0L) return false

            // Patch clean 44-byte RIFF/WAVE PCM16LE header
            val header = buildWaveHeader(
                dataBytes = dataBytesWritten,
                sampleRate = sampleRate,
                channels = outChannels,
                bitsPerSample = 16
            )
            RandomAccessFile(outFile, "rw").use { raf ->
                raf.seek(0L)
                raf.write(header)
            }
            outFile.exists() && outFile.length() == 44L + dataBytesWritten
        } catch (_: Throwable) {
            false
        } finally {
            runCatching { decoder?.stop() }
            runCatching { decoder?.release() }
            runCatching { extractor.release() }
            runCatching { pfd?.close() }
        }
    }

    private data class ProcessedPcmChunk(
        val bytes: ByteArray,
        val frameCount: Int
    )

    private fun extractAndFadePcm16Chunk(
        pcmBuf: ByteBuffer,
        sizeBytes: Int,
        pcmEncoding: Int,
        srcChannels: Int,
        outChannels: Int,
        sampleRate: Int,
        chunkStartUs: Long,
        cutStartUs: Long,
        cutEndUs: Long,
        totalFramesWrittenSoFar: Long,
        totalCutFrames: Long,
        fadeInFrames: Long,
        fadeOutFrames: Long
    ): ProcessedPcmChunk {
        val bytesPerSample = when (pcmEncoding) {
            AudioFormat.ENCODING_PCM_8BIT -> 1
            PCM_24BIT_PACKED -> 3
            AudioFormat.ENCODING_PCM_FLOAT, PCM_32BIT -> 4
            else -> 2
        }
        val safeSrcCh = srcChannels.coerceAtLeast(1)
        val srcFrameBytes = bytesPerSample * safeSrcCh
        val totalSrcFrames = sizeBytes / srcFrameBytes
        if (totalSrcFrames <= 0) return ProcessedPcmChunk(ByteArray(0), 0)

        val chunkDurationUs = (totalSrcFrames.toLong() * 1_000_000L) / sampleRate.coerceAtLeast(1)
        val chunkEndUs = chunkStartUs + chunkDurationUs
        if (chunkEndUs <= cutStartUs || chunkStartUs >= cutEndUs) {
            return ProcessedPcmChunk(ByteArray(0), 0)
        }

        val startFrameIdx = if (chunkStartUs < cutStartUs) {
            (((cutStartUs - chunkStartUs) * sampleRate) / 1_000_000L).toInt().coerceIn(0, totalSrcFrames)
        } else 0
        val endFrameIdx = if (chunkEndUs > cutEndUs) {
            (((cutEndUs - chunkStartUs) * sampleRate) / 1_000_000L).toInt().coerceIn(startFrameIdx, totalSrcFrames)
        } else totalSrcFrames

        val framesToEmit = endFrameIdx - startFrameIdx
        if (framesToEmit <= 0) return ProcessedPcmChunk(ByteArray(0), 0)

        val outBytes = ByteArray(framesToEmit * outChannels * 2)
        var outOffset = 0
        val basePos = pcmBuf.position()

        for (f in 0 until framesToEmit) {
            val srcFrame = startFrameIdx + f
            val framePos = basePos + srcFrame * srcFrameBytes
            val globalFrame = totalFramesWrittenSoFar + f

            // Compute smooth linear fade-in & fade-out gain
            var gain = 1.0
            if (fadeInFrames > 0L && globalFrame < fadeInFrames) {
                gain *= (globalFrame.toDouble() / fadeInFrames.toDouble()).coerceIn(0.0, 1.0)
            }
            if (fadeOutFrames > 0L && totalCutFrames > 0L) {
                val remaining = totalCutFrames - globalFrame
                if (remaining < fadeOutFrames) {
                    gain *= (remaining.toDouble() / fadeOutFrames.toDouble()).coerceIn(0.0, 1.0)
                }
            }

            if (outChannels == 1) {
                var sum = 0.0
                for (c in 0 until safeSrcCh) {
                    sum += readNormalizedSample(pcmBuf, framePos + c * bytesPerSample, pcmEncoding)
                }
                val s = ((sum / safeSrcCh) * gain).coerceIn(-1.0, 1.0)
                writeShortLE(outBytes, outOffset, (s * 32767.0).roundToInt().coerceIn(-32768, 32767))
                outOffset += 2
            } else {
                val left = readNormalizedSample(pcmBuf, framePos, pcmEncoding)
                val right = if (safeSrcCh >= 2) {
                    readNormalizedSample(pcmBuf, framePos + bytesPerSample, pcmEncoding)
                } else left
                val sl = (left * gain).coerceIn(-1.0, 1.0)
                val sr = (right * gain).coerceIn(-1.0, 1.0)
                writeShortLE(outBytes, outOffset, (sl * 32767.0).roundToInt().coerceIn(-32768, 32767))
                writeShortLE(outBytes, outOffset + 2, (sr * 32767.0).roundToInt().coerceIn(-32768, 32767))
                outOffset += 4
            }
        }
        return ProcessedPcmChunk(outBytes, framesToEmit)
    }

    private fun readNormalizedSample(buf: ByteBuffer, offset: Int, pcmEncoding: Int): Double {
        return when (pcmEncoding) {
            AudioFormat.ENCODING_PCM_FLOAT -> buf.getFloat(offset).toDouble().coerceIn(-1.0, 1.0)
            AudioFormat.ENCODING_PCM_8BIT -> ((buf.get(offset).toInt() and 0xFF) - 128) / 128.0
            PCM_24BIT_PACKED -> {
                val b0 = buf.get(offset).toInt() and 0xFF
                val b1 = buf.get(offset + 1).toInt() and 0xFF
                val b2 = buf.get(offset + 2).toInt()
                ((b2 shl 16) or (b1 shl 8) or b0).toDouble() / 8388608.0
            }
            PCM_32BIT -> buf.getInt(offset).toDouble() / 2147483648.0
            else -> buf.getShort(offset).toDouble() / 32768.0
        }
    }

    private fun buildWaveHeader(
        dataBytes: Long,
        sampleRate: Int,
        channels: Int,
        bitsPerSample: Int
    ): ByteArray {
        val safeDataSize = dataBytes.coerceAtMost(Int.MAX_VALUE.toLong() - 36L).toInt()
        val chunkSize = 36 + safeDataSize
        val byteRate = sampleRate * channels * (bitsPerSample / 8)
        val blockAlign = channels * (bitsPerSample / 8)

        val buf = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
        buf.put("RIFF".toByteArray(Charsets.US_ASCII))
        buf.putInt(chunkSize)
        buf.put("WAVE".toByteArray(Charsets.US_ASCII))
        buf.put("fmt ".toByteArray(Charsets.US_ASCII))
        buf.putInt(16) // PCM fmt chunk size
        buf.putShort(1) // PCM format
        buf.putShort(channels.toShort())
        buf.putInt(sampleRate)
        buf.putInt(byteRate)
        buf.putShort(blockAlign.toShort())
        buf.putShort(bitsPerSample.toShort())
        buf.put("data".toByteArray(Charsets.US_ASCII))
        buf.putInt(safeDataSize)
        return buf.array()
    }

    private fun writeShortLE(dst: ByteArray, offset: Int, value: Int) {
        dst[offset] = (value and 0xFF).toByte()
        dst[offset + 1] = ((value ushr 8) and 0xFF).toByte()
    }

    // -------------------------------------------------------------------------
    // Save to Music/OHPlayer Cuts/ (Scoped Storage + Legacy API < 29)
    // -------------------------------------------------------------------------

    private data class SavedCutLocation(
        val outputUri: String,
        val outputPath: String
    )

    private fun saveCutToMusicFolder(
        tempFile: File,
        fileName: String,
        format: String,
        durationMs: Long
    ): SavedCutLocation? {
        val mimeType = if (format == "wav") "audio/wav" else "audio/mp4"
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val relPath = "${Environment.DIRECTORY_MUSIC}/$CUTS_FOLDER_NAME"
            val values = ContentValues().apply {
                put(MediaStore.Audio.Media.DISPLAY_NAME, fileName)
                put(MediaStore.Audio.Media.MIME_TYPE, mimeType)
                put(MediaStore.Audio.Media.RELATIVE_PATH, relPath)
                put(MediaStore.Audio.Media.IS_MUSIC, 1)
                put(MediaStore.Audio.Media.DURATION, durationMs.coerceAtLeast(0L))
                put(MediaStore.Audio.Media.IS_PENDING, 1)
            }
            val resolver = context.contentResolver
            val inserted = resolver.insert(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, values)
                ?: return null
            val copied = runCatching {
                resolver.openOutputStream(inserted)?.use { out ->
                    tempFile.inputStream().use { inp -> inp.copyTo(out) }
                } ?: return@runCatching false
                values.clear()
                values.put(MediaStore.Audio.Media.IS_PENDING, 0)
                resolver.update(inserted, values, null, null)
                true
            }.getOrDefault(false)

            if (!copied) {
                runCatching { resolver.delete(inserted, null, null) }
                return null
            }

            val resolvedPath = runCatching {
                @Suppress("DEPRECATION")
                resolver.query(
                    inserted,
                    arrayOf(MediaStore.MediaColumns.DATA),
                    null,
                    null,
                    null
                )?.use { c ->
                    @Suppress("DEPRECATION")
                    val col = c.getColumnIndex(MediaStore.MediaColumns.DATA)
                    if (col >= 0 && c.moveToFirst()) c.getString(col) else null
                }
            }.getOrNull().takeUnless { it.isNullOrBlank() } ?: "$relPath/$fileName"

            SavedCutLocation(outputUri = inserted.toString(), outputPath = resolvedPath)
        } else {
            @Suppress("DEPRECATION")
            val publicMusic = File(
                Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_MUSIC),
                CUTS_FOLDER_NAME
            )
            val targetDir = if ((publicMusic.exists() || publicMusic.mkdirs()) && publicMusic.canWrite()) {
                publicMusic
            } else {
                val appMusic = context.getExternalFilesDir(Environment.DIRECTORY_MUSIC) ?: context.cacheDir
                File(appMusic, CUTS_FOLDER_NAME).apply { mkdirs() }
            }

            val base = fileName.substringBeforeLast('.')
            val ext = fileName.substringAfterLast('.', format)
            var dest = File(targetDir, "$base.$ext")
            var idx = 1
            while (dest.exists() && idx < 500) {
                dest = File(targetDir, "$base ($idx).$ext")
                idx++
            }
            tempFile.copyTo(dest, overwrite = true)
            val scanLatch = CountDownLatch(1)
            var scannedUri: String? = null
            runCatching {
                MediaScannerConnection.scanFile(
                    context,
                    arrayOf(dest.absolutePath),
                    arrayOf(mimeType)
                ) { _, uri ->
                    scannedUri = uri?.toString()
                    scanLatch.countDown()
                }
                scanLatch.await(MEDIA_SCAN_TIMEOUT_MS, TimeUnit.MILLISECONDS)
            }
            SavedCutLocation(
                outputUri = scannedUri?.takeIf { it.isNotBlank() } ?: Uri.fromFile(dest).toString(),
                outputPath = dest.absolutePath
            )
        }
    }

    // -------------------------------------------------------------------------
    // Helpers
    // -------------------------------------------------------------------------

    private fun setExtractorSource(extractor: MediaExtractor, uriString: String): ParcelFileDescriptor? {
        if (uriString.startsWith("content://", ignoreCase = true)) {
            val uri = Uri.parse(uriString)
            val pfd = runCatching { context.contentResolver.openFileDescriptor(uri, "r") }.getOrNull()
            if (pfd != null) {
                val setOk = runCatching {
                    extractor.setDataSource(pfd.fileDescriptor)
                    true
                }.getOrDefault(false)
                if (setOk) return pfd
                runCatching { pfd.close() }
            }
            extractor.setDataSource(context, uri, null)
            return null
        }
        val path = if (uriString.startsWith("file://", ignoreCase = true)) {
            Uri.parse(uriString).path ?: uriString
        } else uriString
        extractor.setDataSource(path)
        return null
    }

    private fun selectFirstAudioTrack(extractor: MediaExtractor): Int? {
        for (i in 0 until extractor.trackCount) {
            val fmt = extractor.getTrackFormat(i)
            val mime = fmt.getString(MediaFormat.KEY_MIME).orEmpty()
            if (mime.startsWith("audio/")) return i
        }
        return null
    }

    private fun probeDurationMsFallback(uriString: String): Long {
        val retriever = MediaMetadataRetriever()
        return try {
            val uri = Uri.parse(uriString)
            if (uriString.startsWith("content://", ignoreCase = true)) {
                retriever.setDataSource(context, uri)
            } else {
                retriever.setDataSource(uri.path ?: uriString)
            }
            retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)
                ?.toLongOrNull()
                ?.coerceAtLeast(0L) ?: 0L
        } catch (_: Throwable) {
            0L
        } finally {
            runCatching { retriever.release() }
        }
    }

    private fun verifyPlayableAudio(file: File): Boolean {
        if (!file.exists() || file.length() <= 0L) return false
        return probeDurationMsFallback(Uri.fromFile(file).toString()) > 0L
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

    private fun stripKnownAudioExtension(rawName: String): String {
        val lastDot = rawName.lastIndexOf('.')
        if (lastDot <= 0 || lastDot >= rawName.length - 1) return rawName
        val ext = rawName.substring(lastDot + 1).lowercase(Locale.US)
        return if (ext in KNOWN_AUDIO_EXTENSIONS) {
            rawName.substring(0, lastDot)
        } else {
            rawName
        }
    }

    private fun cutError(code: String): Map<String, Any?> = mapOf(
        "success" to false,
        "outputUri" to null,
        "outputPath" to null,
        "sizeBytes" to 0L,
        "durationMs" to 0L,
        "error" to code
    )

    companion object {
        private const val CUT_CACHE_SUBDIR = "audio_cuts"
        private const val CUTS_FOLDER_NAME = "OHPlayer Cuts"
        private const val MIN_WAVEFORM_SAMPLES = 24
        private const val MAX_WAVEFORM_SAMPLES = 160
        private const val MIN_CUT_RANGE_MS = 200L
        private const val SEQUENTIAL_WAVEFORM_THRESHOLD_US = 12_000_000L
        private const val MAX_WAVEFORM_WALL_CLOCK_MS = 4_500L
        private const val WAVEFORM_TIMEOUT_US = 8_000L
        private const val CODEC_TIMEOUT_US = 10_000L
        private const val PREROLL_US = 500_000L
        private const val MEDIA_SCAN_TIMEOUT_MS = 2_000L
        private const val PCM_24BIT_PACKED = 21
        private const val PCM_32BIT = 22
        private val KNOWN_AUDIO_EXTENSIONS = setOf(
            "m4a", "wav", "mp3", "aac", "flac", "ogg", "opus", "wma", "aiff", "mka", "alac"
        )
    }
}
