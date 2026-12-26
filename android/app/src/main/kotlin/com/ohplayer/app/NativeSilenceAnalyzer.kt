package com.ohplayer.app

import android.content.Context
import android.media.AudioFormat
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.net.Uri
import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicReference
import kotlin.math.log10
import kotlin.math.sqrt

/**
 * Pure Android SDK offline audio RMS silence analyzer.
 * Decodes the selected audio track in a background single-thread executor using
 * a two-phase scan (starting from current playhead to EOF, then 0 to playhead)
 * and emits progressive batches of silence intervals `[startMs, endMs]`.
 */
class NativeSilenceAnalyzer(private val context: Context) {

    private val executorLock = Any()
    @Volatile
    private var executor: ExecutorService = Executors.newSingleThreadExecutor()
    private val activeAnalysisId = AtomicReference<String?>(null)

    private fun ensureExecutor(): ExecutorService {
        synchronized(executorLock) {
            if (executor.isShutdown || executor.isTerminated) {
                executor = Executors.newSingleThreadExecutor()
            }
            return executor
        }
    }

    fun startAnalysis(
        analysisId: String,
        uriString: String,
        startFromMs: Long,
        audioTrackIndex: Int,
        onBatch: (String, List<List<Int>>) -> Unit,
        onDone: (String, Boolean) -> Unit
    ) {
        val normalizedUri = normalizeUri(uriString)
        if (!UriSafetyGuard.isPlayableOrReadableUri(context, normalizedUri)) {
            onDone(analysisId, false)
            return
        }
        activeAnalysisId.set(analysisId)
        val exec = ensureExecutor()
        runCatching {
            exec.execute {
                var supported = false
                try {
                    if (isCancelled(analysisId)) return@execute
                    supported = analyzeUri(
                        analysisId = analysisId,
                        uriString = normalizedUri,
                        startFromMs = startFromMs.coerceAtLeast(0L),
                        audioTrackIndex = audioTrackIndex.coerceAtLeast(1),
                        onBatch = onBatch
                    )
                } catch (_: Throwable) {
                    supported = false
                } finally {
                    if (activeAnalysisId.get() == analysisId) {
                        onDone(analysisId, supported)
                        activeAnalysisId.compareAndSet(analysisId, null)
                    }
                }
            }
        }.onFailure {
            if (activeAnalysisId.compareAndSet(analysisId, null)) {
                onDone(analysisId, false)
            }
        }
    }

    fun cancel(analysisId: String?) {
        if (analysisId == null) {
            activeAnalysisId.set(null)
        } else {
            activeAnalysisId.compareAndSet(analysisId, null)
        }
    }

    fun cancelAll() {
        activeAnalysisId.set(null)
        synchronized(executorLock) {
            runCatching { executor.shutdownNow() }
        }
    }

    private fun normalizeUri(raw: String): String {
        val trimmed = raw.trim()
        return if (trimmed.startsWith("/")) Uri.fromFile(File(trimmed)).toString() else trimmed
    }

    private fun isCancelled(analysisId: String): Boolean {
        return activeAnalysisId.get() != analysisId || Thread.currentThread().isInterrupted
    }

    private fun analyzeUri(
        analysisId: String,
        uriString: String,
        startFromMs: Long,
        audioTrackIndex: Int,
        onBatch: (String, List<List<Int>>) -> Unit
    ): Boolean {
        if (!UriSafetyGuard.isPlayableOrReadableUri(context, uriString)) return false
        val extractor = MediaExtractor()
        var codec: MediaCodec? = null
        try {
            if (uriString.startsWith("content://", ignoreCase = true)) {
                extractor.setDataSource(context, Uri.parse(uriString), null)
            } else if (uriString.startsWith("file://", ignoreCase = true)) {
                val path = Uri.parse(uriString).path ?: return false
                extractor.setDataSource(path)
            } else {
                extractor.setDataSource(uriString)
            }

            val audioTracks = mutableListOf<Int>()
            for (i in 0 until extractor.trackCount) {
                val fmt = extractor.getTrackFormat(i)
                val mime = fmt.getString(MediaFormat.KEY_MIME).orEmpty()
                if (mime.startsWith("audio/")) {
                    audioTracks.add(i)
                }
            }
            if (audioTracks.isEmpty()) return false
            val targetIdx = audioTracks.getOrElse(audioTrackIndex - 1) { audioTracks.first() }
            val format = extractor.getTrackFormat(targetIdx)
            val mime = format.getString(MediaFormat.KEY_MIME) ?: return false

            extractor.selectTrack(targetIdx)

            codec = MediaCodec.createDecoderByType(mime)
            codec.configure(format, null, null, 0)
            codec.start()

            val windowMs = 40L
            val minSilenceMs = 450L
            val leadPadMs = 120L
            val trailPadMs = 120L
            val pcmFormatState = PcmFormatState()

            if (startFromMs > 3000L) {
                // Phase 1: scan ahead from playhead so pauses appear quickly
                decodeRange(
                    analysisId = analysisId,
                    extractor = extractor,
                    codec = codec,
                    seekUs = startFromMs * 1000L,
                    stopAtUs = Long.MAX_VALUE,
                    windowMs = windowMs,
                    minSilenceMs = minSilenceMs,
                    leadPadMs = leadPadMs,
                    trailPadMs = trailPadMs,
                    pcmState = pcmFormatState,
                    onBatch = onBatch
                )
                if (!isCancelled(analysisId)) {
                    codec.flush()
                    // Phase 2: backfill from start to playhead for backward seeks
                    decodeRange(
                        analysisId = analysisId,
                        extractor = extractor,
                        codec = codec,
                        seekUs = 0L,
                        stopAtUs = startFromMs * 1000L,
                        windowMs = windowMs,
                        minSilenceMs = minSilenceMs,
                        leadPadMs = leadPadMs,
                        trailPadMs = trailPadMs,
                        pcmState = pcmFormatState,
                        onBatch = onBatch
                    )
                }
            } else {
                decodeRange(
                    analysisId = analysisId,
                    extractor = extractor,
                    codec = codec,
                    seekUs = 0L,
                    stopAtUs = Long.MAX_VALUE,
                    windowMs = windowMs,
                    minSilenceMs = minSilenceMs,
                    leadPadMs = leadPadMs,
                    trailPadMs = trailPadMs,
                    pcmState = pcmFormatState,
                    onBatch = onBatch
                )
            }
            return true
        } finally {
            runCatching { codec?.stop() }
            runCatching { codec?.release() }
            runCatching { extractor.release() }
        }
    }

    private class PcmFormatState(
        var sampleRate: Int = 48000,
        var channels: Int = 2,
        var pcmEncoding: Int = AudioFormat.ENCODING_PCM_16BIT
    )

    private fun decodeRange(
        analysisId: String,
        extractor: MediaExtractor,
        codec: MediaCodec,
        seekUs: Long,
        stopAtUs: Long,
        windowMs: Long,
        minSilenceMs: Long,
        leadPadMs: Long,
        trailPadMs: Long,
        pcmState: PcmFormatState,
        onBatch: (String, List<List<Int>>) -> Unit
    ) {
        if (seekUs > 0L) {
            extractor.seekTo(seekUs, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)
        } else {
            extractor.seekTo(0L, MediaExtractor.SEEK_TO_CLOSEST_SYNC)
        }

        val bufferInfo = MediaCodec.BufferInfo()
        var inputDone = false
        var outputDone = false
        var sampleRate = pcmState.sampleRate
        var channels = pcmState.channels
        var pcmEncoding = pcmState.pcmEncoding

        var accumSumSq = 0.0
        var accumSamples = 0L
        var windowStartMs = -1L
        var windowTargetSamples = (sampleRate * windowMs / 1000L).coerceAtLeast(1L)

        var calibrated = false
        val calibrationDbs = ArrayList<Double>(64)
        var thresholdDb = -32.0

        var runStartMs = -1L
        var runEndMs = -1L
        val pendingBatch = ArrayList<List<Int>>(16)
        var lastFlushWallMs = System.currentTimeMillis()

        fun flushRun() {
            if (runStartMs < 0L) return
            if (runEndMs - runStartMs >= minSilenceMs) {
                val trimmedStart = runStartMs + leadPadMs
                val trimmedEnd = runEndMs - trailPadMs
                if (trimmedEnd - trimmedStart >= 180L) {
                    pendingBatch.add(listOf(trimmedStart.toInt(), trimmedEnd.toInt()))
                }
            }
            runStartMs = -1L
            runEndMs = -1L
        }

        fun maybeFlushBatch(force: Boolean) {
            if (pendingBatch.isEmpty()) return
            val now = System.currentTimeMillis()
            if (force || pendingBatch.size >= 10 || now - lastFlushWallMs >= 300L) {
                val copy = ArrayList(pendingBatch)
                pendingBatch.clear()
                lastFlushWallMs = now
                if (!isCancelled(analysisId)) {
                    onBatch(analysisId, copy)
                }
            }
        }

        fun processWindow(timeMs: Long, rms: Double) {
            val db = if (rms > 1e-6) 20.0 * log10(rms) else -90.0
            if (!calibrated) {
                if (db > -80.0 && db.isFinite()) {
                    calibrationDbs.add(db)
                }
                if (calibrationDbs.size >= 62) {
                    calibrationDbs.sort()
                    val floorIdx = ((calibrationDbs.size - 1) * 0.15).toInt()
                    val speechIdx = ((calibrationDbs.size - 1) * 0.85).toInt()
                    val floorDb = calibrationDbs[floorIdx]
                    val speechDb = calibrationDbs[speechIdx]
                    if (speechDb - floorDb >= 12.0) {
                        thresholdDb = (floorDb + 7.0).coerceIn(-36.0, -24.0)
                        if (thresholdDb > speechDb - 8.0) {
                            thresholdDb = (speechDb - 8.0).coerceIn(-38.0, -24.0)
                        }
                    }
                    calibrated = true
                }
            }
            if (db <= thresholdDb) {
                if (runStartMs < 0L) runStartMs = timeMs
                runEndMs = timeMs + windowMs
            } else {
                flushRun()
                maybeFlushBatch(false)
            }
        }

        while (!outputDone && !isCancelled(analysisId)) {
            if (!inputDone) {
                val inIdx = codec.dequeueInputBuffer(10_000L)
                if (inIdx >= 0) {
                    val inBuf = codec.getInputBuffer(inIdx)
                    if (inBuf != null) {
                        val size = extractor.readSampleData(inBuf, 0)
                        val sampleTime = extractor.sampleTime
                        if (size < 0 || (stopAtUs != Long.MAX_VALUE && sampleTime > stopAtUs)) {
                            codec.queueInputBuffer(inIdx, 0, 0, 0L, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                            inputDone = true
                        } else {
                            codec.queueInputBuffer(inIdx, 0, size, sampleTime, 0)
                            extractor.advance()
                        }
                    }
                }
            }

            val outIdx = codec.dequeueOutputBuffer(bufferInfo, 10_000L)
            when {
                outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                    val outFmt = codec.outputFormat
                    if (outFmt.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
                        sampleRate = outFmt.getInteger(MediaFormat.KEY_SAMPLE_RATE).coerceAtLeast(8000)
                        pcmState.sampleRate = sampleRate
                    }
                    if (outFmt.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
                        channels = outFmt.getInteger(MediaFormat.KEY_CHANNEL_COUNT).coerceAtLeast(1)
                        pcmState.channels = channels
                    }
                    if (outFmt.containsKey(MediaFormat.KEY_PCM_ENCODING)) {
                        pcmEncoding = outFmt.getInteger(MediaFormat.KEY_PCM_ENCODING)
                        pcmState.pcmEncoding = pcmEncoding
                    }
                    windowTargetSamples = (sampleRate * windowMs / 1000L).coerceAtLeast(1L)
                }
                outIdx >= 0 -> {
                    val outBuf = codec.getOutputBuffer(outIdx)
                    val ptsUs = bufferInfo.presentationTimeUs
                    if (outBuf != null && bufferInfo.size > 0 && ptsUs >= 0L) {
                        if (stopAtUs != Long.MAX_VALUE && ptsUs > stopAtUs) {
                            outputDone = true
                        } else {
                            outBuf.position(bufferInfo.offset)
                            outBuf.limit(bufferInfo.offset + bufferInfo.size)
                            outBuf.order(ByteOrder.LITTLE_ENDIAN)
                            val baseTimeMs = ptsUs / 1000L
                            val frames = countPcmFrames(outBuf, bufferInfo.size, pcmEncoding, channels)
                            var frameIdx = 0L
                            while (frameIdx < frames && !isCancelled(analysisId)) {
                                if (windowStartMs < 0L) {
                                    windowStartMs = baseTimeMs + (frameIdx * 1000L / sampleRate)
                                }
                                val sampleSq = readFrameMeanSquare(outBuf, pcmEncoding, channels)
                                accumSumSq += sampleSq
                                accumSamples++
                                frameIdx++
                                if (accumSamples >= windowTargetSamples) {
                                    val rms = sqrt(accumSumSq / accumSamples)
                                    processWindow(windowStartMs, rms)
                                    accumSumSq = 0.0
                                    accumSamples = 0L
                                    windowStartMs = -1L
                                }
                            }
                        }
                    }
                    codec.releaseOutputBuffer(outIdx, false)
                    if ((bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                        outputDone = true
                    }
                }
            }
        }

        flushRun()
        maybeFlushBatch(true)
    }

    private fun countPcmFrames(
        buf: ByteBuffer,
        sizeBytes: Int,
        pcmEncoding: Int,
        channels: Int
    ): Long {
        val bytesPerSample = when (pcmEncoding) {
            AudioFormat.ENCODING_PCM_FLOAT -> 4
            AudioFormat.ENCODING_PCM_8BIT -> 1
            else -> 2
        }
        val frameBytes = bytesPerSample * channels
        return if (frameBytes > 0) (sizeBytes / frameBytes).toLong() else 0L
    }

    private fun readFrameMeanSquare(
        buf: ByteBuffer,
        pcmEncoding: Int,
        channels: Int
    ): Double {
        var sumSq = 0.0
        for (ch in 0 until channels) {
            val s = when (pcmEncoding) {
                AudioFormat.ENCODING_PCM_FLOAT -> {
                    if (buf.remaining() >= 4) buf.float.toDouble().coerceIn(-1.0, 1.0) else 0.0
                }
                AudioFormat.ENCODING_PCM_8BIT -> {
                    if (buf.remaining() >= 1) ((buf.get().toInt() and 0xFF) - 128) / 128.0 else 0.0
                }
                else -> {
                    if (buf.remaining() >= 2) buf.short.toDouble() / 32768.0 else 0.0
                }
            }
            sumSq += s * s
        }
        return sumSq / channels
    }
}
