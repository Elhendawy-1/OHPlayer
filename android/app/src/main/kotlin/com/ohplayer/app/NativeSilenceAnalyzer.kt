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
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.log10
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin
import kotlin.math.sqrt

/**
 * Configuration parameters for the adaptive multi-feature Voice Activity Detector.
 */
data class SkipSilenceConfig(
    val sensitivity: String = "balanced",
    val minSilenceMs: Long = 650L,
    val retainedPauseMs: Long = 200L,
    val speechPaddingMs: Long = 150L,
    val musicAware: Boolean = true
) {
    fun normalized(): SkipSilenceConfig {
        val sens = when (sensitivity.lowercase()) {
            "low", "high", "balanced" -> sensitivity.lowercase()
            else -> "balanced"
        }
        return SkipSilenceConfig(
            sensitivity = sens,
            minSilenceMs = minSilenceMs.coerceIn(300L, 2000L),
            retainedPauseMs = retainedPauseMs.coerceIn(100L, 600L),
            speechPaddingMs = speechPaddingMs.coerceIn(80L, 300L),
            musicAware = musicAware
        )
    }

    fun configHash(): String {
        val n = normalized()
        return "${n.sensitivity}|${n.minSilenceMs}|${n.retainedPauseMs}|${n.speechPaddingMs}|${n.musicAware}"
    }
}

/**
 * Pure Android SDK offline audio adaptive multi-feature VAD silence analyzer.
 * Decodes the selected audio track in a background single-thread executor using
 * a two-phase scan (starting from current playhead to EOF, then 0 to playhead)
 * and emits progressive batches of silence intervals `[startMs, endMs]`.
 */
class NativeSilenceAnalyzer(private val context: Context) {

    private val executorLock = Any()
    @Volatile
    private var executor: ExecutorService = Executors.newSingleThreadExecutor()
    private val activeAnalysisId = AtomicReference<String?>(null)

    private val cacheLock = Any()
    private val lruCache = object : LinkedHashMap<String, List<List<Int>>>(16, 0.75f, true) {
        override fun removeEldestEntry(eldest: MutableMap.MutableEntry<String, List<List<Int>>>?): Boolean {
            return size > MAX_CACHE_ENTRIES
        }
    }

    private fun ensureExecutor(): ExecutorService {
        synchronized(executorLock) {
            if (executor.isShutdown || executor.isTerminated) {
                executor = Executors.newSingleThreadExecutor()
            }
            return executor
        }
    }

    /**
     * Backward-compatible overload using default [SkipSilenceConfig].
     */
    fun startAnalysis(
        analysisId: String,
        uriString: String,
        startFromMs: Long,
        audioTrackIndex: Int,
        onBatch: (String, List<List<Int>>) -> Unit,
        onDone: (String, Boolean) -> Unit
    ) {
        startAnalysis(
            analysisId = analysisId,
            uriString = uriString,
            startFromMs = startFromMs,
            audioTrackIndex = audioTrackIndex,
            config = SkipSilenceConfig(),
            onBatch = onBatch,
            onDone = onDone
        )
    }

    /**
     * Config-aware overload accepting [SkipSilenceConfig] parameters.
     */
    fun startAnalysis(
        analysisId: String,
        uriString: String,
        startFromMs: Long,
        audioTrackIndex: Int,
        config: SkipSilenceConfig,
        onBatch: (String, List<List<Int>>) -> Unit,
        onDone: (String, Boolean) -> Unit
    ) {
        val normalizedUri = normalizeUri(uriString)
        if (!UriSafetyGuard.isPlayableOrReadableUri(context, normalizedUri)) {
            onDone(analysisId, false)
            return
        }
        val normalizedConfig = config.normalized()
        val trackIdx = audioTrackIndex.coerceAtLeast(1)
        val cacheKey = "$normalizedUri|$trackIdx|${normalizedConfig.configHash()}"

        val cached = synchronized(cacheLock) { lruCache[cacheKey] }
        if (cached != null) {
            activeAnalysisId.set(analysisId)
            val exec = ensureExecutor()
            runCatching {
                exec.execute {
                    try {
                        if (!isCancelled(analysisId) && cached.isNotEmpty()) {
                            onBatch(analysisId, ArrayList(cached))
                        }
                    } finally {
                        if (activeAnalysisId.get() == analysisId) {
                            onDone(analysisId, true)
                            activeAnalysisId.compareAndSet(analysisId, null)
                        }
                    }
                }
            }.onFailure {
                if (activeAnalysisId.compareAndSet(analysisId, null)) {
                    onDone(analysisId, false)
                }
            }
            return
        }

        activeAnalysisId.set(analysisId)
        val exec = ensureExecutor()
        runCatching {
            exec.execute {
                var supported = false
                val collected = ArrayList<List<Int>>()
                val collectingBatch: (String, List<List<Int>>) -> Unit = { id, batch ->
                    collected.addAll(batch)
                    onBatch(id, batch)
                }
                try {
                    if (isCancelled(analysisId)) return@execute
                    supported = analyzeUri(
                        analysisId = analysisId,
                        uriString = normalizedUri,
                        startFromMs = startFromMs.coerceAtLeast(0L),
                        audioTrackIndex = trackIdx,
                        config = normalizedConfig,
                        onBatch = collectingBatch
                    )
                    if (supported && !isCancelled(analysisId)) {
                        val merged = mergeIntervals(collected)
                        synchronized(cacheLock) {
                            lruCache[cacheKey] = merged
                        }
                    }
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

    fun clearCache() {
        synchronized(cacheLock) {
            lruCache.clear()
        }
    }

    private fun normalizeUri(raw: String): String {
        val trimmed = raw.trim()
        return if (trimmed.startsWith("/")) Uri.fromFile(File(trimmed)).toString() else trimmed
    }

    private fun isCancelled(analysisId: String): Boolean {
        return activeAnalysisId.get() != analysisId || Thread.currentThread().isInterrupted
    }

    private fun mergeIntervals(raw: List<List<Int>>): List<List<Int>> {
        if (raw.size <= 1) return ArrayList(raw)
        val sorted = raw.filter { it.size >= 2 && it[1] > it[0] }
            .sortedWith(compareBy({ it[0] }, { it[1] }))
        if (sorted.isEmpty()) return emptyList()
        val merged = ArrayList<List<Int>>(sorted.size)
        var curStart = sorted[0][0]
        var curEnd = sorted[0][1]
        for (i in 1 until sorted.size) {
            val s = sorted[i][0]
            val e = sorted[i][1]
            if (s <= curEnd + 80) {
                curEnd = max(curEnd, e)
            } else {
                merged.add(listOf(curStart, curEnd))
                curStart = s
                curEnd = e
            }
        }
        merged.add(listOf(curStart, curEnd))
        return merged
    }

    private fun analyzeUri(
        analysisId: String,
        uriString: String,
        startFromMs: Long,
        audioTrackIndex: Int,
        config: SkipSilenceConfig,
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

            val pcmFormatState = PcmFormatState()

            if (startFromMs > 3000L) {
                decodeRange(
                    analysisId = analysisId,
                    extractor = extractor,
                    codec = codec,
                    seekUs = startFromMs * 1000L,
                    stopAtUs = Long.MAX_VALUE,
                    config = config,
                    pcmState = pcmFormatState,
                    onBatch = onBatch
                )
                if (!isCancelled(analysisId)) {
                    codec.flush()
                    decodeRange(
                        analysisId = analysisId,
                        extractor = extractor,
                        codec = codec,
                        seekUs = 0L,
                        stopAtUs = startFromMs * 1000L,
                        config = config,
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
                    config = config,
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

    /**
     * 2nd-order Butterworth biquad filter (direct form II transposed).
     */
    private class BiquadFilter(
        private val b0: Double,
        private val b1: Double,
        private val b2: Double,
        private val a1: Double,
        private val a2: Double
    ) {
        private var z1 = 0.0
        private var z2 = 0.0

        fun process(x: Double): Double {
            val y = b0 * x + z1
            z1 = b1 * x - a1 * y + z2
            z2 = b2 * x - a2 * y
            return y
        }

        fun reset() {
            z1 = 0.0
            z2 = 0.0
        }

        companion object {
            fun highPass(sampleRate: Double, cutoffHz: Double): BiquadFilter {
                val safeFc = cutoffHz.coerceIn(20.0, sampleRate * 0.45)
                val w0 = 2.0 * PI * safeFc / sampleRate
                val cosW0 = cos(w0)
                val alpha = sin(w0) / (2.0 * 0.70710678)
                val a0 = 1.0 + alpha
                val b0 = (1.0 + cosW0) / 2.0
                val b1 = -(1.0 + cosW0)
                val b2 = (1.0 + cosW0) / 2.0
                val a1 = -2.0 * cosW0
                val a2 = 1.0 - alpha
                return BiquadFilter(b0 / a0, b1 / a0, b2 / a0, a1 / a0, a2 / a0)
            }

            fun lowPass(sampleRate: Double, cutoffHz: Double): BiquadFilter {
                val safeFc = cutoffHz.coerceIn(100.0, sampleRate * 0.45)
                val w0 = 2.0 * PI * safeFc / sampleRate
                val cosW0 = cos(w0)
                val alpha = sin(w0) / (2.0 * 0.70710678)
                val a0 = 1.0 + alpha
                val b0 = (1.0 - cosW0) / 2.0
                val b1 = 1.0 - cosW0
                val b2 = (1.0 - cosW0) / 2.0
                val a1 = -2.0 * cosW0
                val a2 = 1.0 - alpha
                return BiquadFilter(b0 / a0, b1 / a0, b2 / a0, a1 / a0, a2 / a0)
            }
        }
    }

    /**
     * Cascaded 300–3400 Hz voice-band bandpass filter.
     */
    private class VoiceBandFilter(sampleRate: Int) {
        private val hp = BiquadFilter.highPass(sampleRate.toDouble(), 300.0)
        private val lp = BiquadFilter.lowPass(sampleRate.toDouble(), min(3400.0, sampleRate * 0.45))

        fun process(sample: Double): Double = lp.process(hp.process(sample))
    }

    private fun decodeRange(
        analysisId: String,
        extractor: MediaExtractor,
        codec: MediaCodec,
        seekUs: Long,
        stopAtUs: Long,
        config: SkipSilenceConfig,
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

        val frameMs = 40L
        val hopMs = 20L
        var frameSamples = (sampleRate * frameMs / 1000L).toInt().coerceAtLeast(32)
        var hopSamples = (sampleRate * hopMs / 1000L).toInt().coerceAtLeast(16)
        var monoRing = FloatArray(frameSamples)
        var voiceRing = FloatArray(frameSamples)
        var ringWriteIdx = 0
        var totalSamplesInRing = 0
        var samplesSinceLastHop = 0
        var currentTimeMs = -1L
        var voiceFilter = VoiceBandFilter(sampleRate)

        // Sensitivity tuning for Schmitt trigger + hangover
        val enterOffsetDb: Double
        val exitOffsetDb: Double
        val hangoverMs: Long
        when (config.sensitivity) {
            "low" -> {
                enterOffsetDb = 6.5
                exitOffsetDb = 3.5
                hangoverMs = 280L
            }
            "high" -> {
                enterOffsetDb = 12.0
                exitOffsetDb = 7.5
                hangoverMs = 200L
            }
            else -> {
                enterOffsetDb = 9.0
                exitOffsetDb = 5.5
                hangoverMs = 240L
            }
        }

        val padMs = max(config.speechPaddingMs, config.retainedPauseMs / 2L)

        // Rolling ~6s noise floor window (300 hops at 20ms hop)
        val floorWindowSize = 300
        val floorHistory = DoubleArray(floorWindowSize)
        var floorCount = 0
        var floorWriteIdx = 0
        val sortScratch = DoubleArray(floorWindowSize)
        var hopsSinceFloorUpdate = 0
        var noiseFloorDb = -48.0
        var floorInitialized = false

        // Music-aware sliding window (~2s = 100 hops)
        val musicWindowSize = 100
        val musicFlags = BooleanArray(musicWindowSize)
        var musicWriteIdx = 0
        var musicCount = 0
        var musicTrueCount = 0

        // Schmitt-trigger speech state & hangover
        var isSpeech = false
        var lastSpeechActiveMs = Long.MIN_VALUE / 2

        var runStartMs = -1L
        var runEndMs = -1L
        var publishedEndMs = -1L
        val pendingBatch = ArrayList<List<Int>>(16)
        var lastFlushWallMs = System.currentTimeMillis()

        fun flushRun() {
            if (runStartMs < 0L) return
            if (runEndMs - runStartMs >= config.minSilenceMs) {
                val trimmedStart = runStartMs + padMs
                val trimmedEnd = runEndMs - padMs
                if (trimmedEnd - trimmedStart >= 120L) {
                    pendingBatch.add(listOf(trimmedStart.toInt(), trimmedEnd.toInt()))
                }
            }
            runStartMs = -1L
            runEndMs = -1L
            publishedEndMs = -1L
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

        fun updateNoiseFloor(db: Double) {
            if (db.isFinite() && db > -85.0) {
                floorHistory[floorWriteIdx] = db
                floorWriteIdx = (floorWriteIdx + 1) % floorWindowSize
                if (floorCount < floorWindowSize) floorCount++
            }
            hopsSinceFloorUpdate++
            if (floorCount >= 20 && (!floorInitialized || hopsSinceFloorUpdate >= 10)) {
                hopsSinceFloorUpdate = 0
                for (i in 0 until floorCount) {
                    sortScratch[i] = floorHistory[i]
                }
                java.util.Arrays.sort(sortScratch, 0, floorCount)
                val p15Idx = ((floorCount - 1) * 0.15).toInt()
                val targetFloor = sortScratch[p15Idx].coerceIn(-75.0, -42.0)
                if (!floorInitialized) {
                    noiseFloorDb = targetFloor
                    floorInitialized = true
                } else {
                    val alpha = if (targetFloor < noiseFloorDb) 0.25 else 0.02
                    noiseFloorDb += alpha * (targetFloor - noiseFloorDb)
                }
            }
        }

        fun analyzeHop(frameStartMs: Long) {
            var fullSumSq = 0.0
            var voiceSumSq = 0.0
            var zeroCrossings = 0
            var prevSample = 0f

            val n = frameSamples
            val startIdx = ringWriteIdx // oldest sample in ring buffer when full
            for (i in 0 until n) {
                val idx = (startIdx + i) % n
                val s = monoRing[idx]
                val v = voiceRing[idx]
                fullSumSq += s * s
                voiceSumSq += v * v
                if (i > 0 && ((s >= 0f && prevSample < 0f) || (s < 0f && prevSample >= 0f))) {
                    zeroCrossings++
                }
                prevSample = s
            }

            val fullRms = sqrt(fullSumSq / n)
            val voiceRms = sqrt(voiceSumSq / n)
            val fullDb = if (fullRms > 1e-6) 20.0 * log10(fullRms) else -90.0
            val voiceDb = if (voiceRms > 1e-6) 20.0 * log10(voiceRms) else -90.0
            val voiceRatio = if (fullRms > 1e-6) voiceRms / fullRms else 0.0
            val zcr = if (n > 1) zeroCrossings.toDouble() / (n - 1) else 0.0

            updateNoiseFloor(fullDb)

            // Music-aware feature: sustained energy with strong non-voice-band content
            val aboveFloor = fullDb > noiseFloorDb + 10.0
            val hopLooksMusical = (aboveFloor || fullDb > -35.0) && voiceRatio < 0.52
            if (musicCount == musicWindowSize) {
                if (musicFlags[musicWriteIdx]) musicTrueCount--
            } else {
                musicCount++
            }
            musicFlags[musicWriteIdx] = hopLooksMusical
            if (hopLooksMusical) musicTrueCount++
            musicWriteIdx = (musicWriteIdx + 1) % musicWindowSize

            val musicActive = config.musicAware &&
                musicCount >= 40 &&
                (musicTrueCount.toDouble() / musicCount) >= 0.45

            if (musicActive) {
                isSpeech = true
                lastSpeechActiveMs = frameStartMs
                flushRun()
                maybeFlushBatch(false)
                return
            }

            val enterThreshold = (noiseFloorDb + enterOffsetDb).coerceIn(-60.0, -18.0)
            val exitThreshold = (noiseFloorDb + exitOffsetDb).coerceIn(-64.0, -22.0)

            val voiceBoosted = voiceDb >= enterThreshold - 2.0 && voiceRatio >= 0.40
            val fricativeActive = zcr >= 0.14 && fullDb >= exitThreshold - 2.5

            if (!isSpeech) {
                // Protect quiet consonants after a loud passage, even before
                // the rolling noise floor has settled.
                val onset = voiceRatio >= 0.60 && voiceDb >= -52.0 &&
                    voiceDb >= noiseFloorDb + 3.0
                if (fullDb >= enterThreshold || voiceBoosted || fricativeActive || onset) {
                    isSpeech = true
                    lastSpeechActiveMs = frameStartMs
                }
            } else {
                if (fullDb >= exitThreshold || voiceBoosted || fricativeActive) {
                    lastSpeechActiveMs = frameStartMs
                } else if (frameStartMs - lastSpeechActiveMs >= hangoverMs) {
                    isSpeech = false
                }
            }

            if (!isSpeech) {
                if (runStartMs < 0L) runStartMs = frameStartMs
                runEndMs = frameStartMs + hopMs
                // Publish a confirmed prefix during long pauses. Waiting for
                // speech to resume can leave slow decoders behind playback.
                if (runEndMs - runStartMs >= max(config.minSilenceMs, 1800L) &&
                    runEndMs - publishedEndMs >= 1500L) {
                    pendingBatch.add(listOf((runStartMs + padMs).toInt(), (runEndMs - padMs).toInt()))
                    publishedEndMs = runEndMs
                    maybeFlushBatch(true)
                }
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
                    frameSamples = (sampleRate * frameMs / 1000L).toInt().coerceAtLeast(32)
                    hopSamples = (sampleRate * hopMs / 1000L).toInt().coerceAtLeast(16)
                    monoRing = FloatArray(frameSamples)
                    voiceRing = FloatArray(frameSamples)
                    ringWriteIdx = 0
                    totalSamplesInRing = 0
                    samplesSinceLastHop = 0
                    voiceFilter = VoiceBandFilter(sampleRate)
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
                            val frames = countPcmFrames(bufferInfo.size, pcmEncoding, channels)
                            var frameIdx = 0L
                            while (frameIdx < frames && !isCancelled(analysisId)) {
                                val mono = readMonoSample(outBuf, pcmEncoding, channels)
                                val voice = voiceFilter.process(mono).toFloat()
                                monoRing[ringWriteIdx] = mono.toFloat()
                                voiceRing[ringWriteIdx] = voice
                                ringWriteIdx = (ringWriteIdx + 1) % frameSamples
                                if (totalSamplesInRing < frameSamples) {
                                    totalSamplesInRing++
                                }
                                samplesSinceLastHop++
                                currentTimeMs = baseTimeMs + (frameIdx * 1000L / sampleRate)
                                if (totalSamplesInRing == frameSamples && samplesSinceLastHop >= hopSamples) {
                                    samplesSinceLastHop = 0
                                    val frameStartMs = (currentTimeMs - frameMs).coerceAtLeast(0L)
                                    analyzeHop(frameStartMs)
                                }
                                frameIdx++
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

    private fun readMonoSample(
        buf: ByteBuffer,
        pcmEncoding: Int,
        channels: Int
    ): Double {
        var sum = 0.0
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
            sum += s
        }
        return if (channels > 0) sum / channels else 0.0
    }

    companion object {
        private const val MAX_CACHE_ENTRIES = 12
    }
}
