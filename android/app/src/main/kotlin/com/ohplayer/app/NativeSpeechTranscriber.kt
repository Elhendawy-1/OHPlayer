package com.ohplayer.app

import android.content.Context
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.net.Uri
import android.os.Build
import android.os.StatFs
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.nio.ByteOrder
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.max
import kotlin.math.min

/**
 * Offline speech-to-text engine that streams any local audio/video file
 * (including SAF `content://` URIs validated by [UriSafetyGuard]) through
 * `MediaExtractor` + `MediaCodec`, resamples to 16kHz mono float32 PCM chunks
 * (30s window, 2s overlap — never loading the full file into RAM), runs
 * Whisper inference via [WhisperLib], deduplicates overlap boundaries, and
 * always frees `whisper_context` on completion, cancel, or error.
 */
object NativeSpeechTranscriber {
    private const val TARGET_SAMPLE_RATE = 16_000
    private const val CHUNK_SECONDS = 30
    private const val OVERLAP_SECONDS = 2
    private const val CHUNK_SAMPLES = TARGET_SAMPLE_RATE * CHUNK_SECONDS
    private const val OVERLAP_SAMPLES = TARGET_SAMPLE_RATE * OVERLAP_SECONDS
    private const val STEP_SAMPLES = CHUNK_SAMPLES - OVERLAP_SAMPLES
    private const val SILENCE_RMS_THRESHOLD = 0.0003f
    private const val CODEC_TIMEOUT_US = 10_000L

    private val cancelFlags = ConcurrentHashMap<String, AtomicBoolean>()
    private val downloadCancelFlags = ConcurrentHashMap<String, AtomicBoolean>()
    private val activeContexts = ConcurrentHashMap<String, Long>()

    data class SegmentResult(
        val startMs: Long,
        val endMs: Long,
        val text: String,
        val wordStartsMs: List<Long>,
    ) {
        fun toMap(): Map<String, Any> = mapOf(
            "startMs" to startMs,
            "endMs" to endMs,
            "text" to text,
            "wordStartsMs" to wordStartsMs,
        )
    }

    data class TranscriptionResult(
        val jobId: String,
        val segments: List<SegmentResult>,
        val durationMs: Long,
        val cancelled: Boolean = false,
    ) {
        fun toMap(): Map<String, Any> = mapOf(
            "jobId" to jobId,
            "segments" to segments.map { it.toMap() },
            "durationMs" to durationMs,
            "cancelled" to cancelled,
        )
    }

    fun getModelsDir(context: Context): File {
        val base = context.getExternalFilesDir(null) ?: context.filesDir
        return File(base, "whisper_models").apply { mkdirs() }
    }

    fun modelFileForId(context: Context, modelId: String): File {
        val safeName = when (modelId) {
            "tiny-q5_1" -> "ggml-tiny-q5_1.bin"
            "base-q5_1" -> "ggml-base-q5_1.bin"
            "small-q5_1" -> "ggml-small-q5_1.bin"
            "large-v3-turbo-q5_0" -> "ggml-large-v3-turbo-q5_0.bin"
            else -> UriSafetyGuard.sanitizeFileName(modelId)
        }
        return File(getModelsDir(context), safeName)
    }

    fun listDownloadedModelIds(context: Context): List<String> {
        val known = mapOf(
            "tiny-q5_1" to "ggml-tiny-q5_1.bin",
            "base-q5_1" to "ggml-base-q5_1.bin",
            "small-q5_1" to "ggml-small-q5_1.bin",
            "large-v3-turbo-q5_0" to "ggml-large-v3-turbo-q5_0.bin",
        )
        val dir = getModelsDir(context)
        return known.entries
            .filter { (_, fileName) ->
                val f = File(dir, fileName)
                f.exists() && f.length() > 1024L
            }
            .map { it.key }
    }

    fun deleteModel(context: Context, modelId: String): Boolean {
        val file = modelFileForId(context, modelId)
        return if (file.exists()) file.delete() else false
    }

    /**
     * Streams a GGML Whisper model over HTTPS into the app's `whisper_models`
     * directory using a `.part` temp file and atomic rename on completion.
     * Verifies free storage via [StatFs], follows HTTP redirects, reports byte
     * progress, and cleans up `.part` on cancellation or failure.
     */
    fun cancelDownload(modelId: String) {
        downloadCancelFlags[modelId]?.set(true)
    }

    fun downloadModel(
        context: Context,
        modelId: String,
        url: String,
        expectedBytes: Long,
        cancelFlag: AtomicBoolean = AtomicBoolean(false),
        onProgress: (downloadedBytes: Long, totalBytes: Long, percent: Int) -> Unit = { _, _, _ -> },
    ): Boolean {
        downloadCancelFlags[modelId] = cancelFlag
        val dir = getModelsDir(context)
        val requiredBytes = max(expectedBytes, 1L) + (32L * 1024L * 1024L)
        val availableBytes = runCatching { StatFs(dir.absolutePath).availableBytes }.getOrDefault(0L)
        if (availableBytes in 1 until requiredBytes) {
            throw IllegalStateException("Insufficient storage to download Whisper model.")
        }

        val targetFile = modelFileForId(context, modelId)
        val partFile = File(dir, "${targetFile.name}.part")
        if (partFile.exists()) {
            partFile.delete()
        }

        var conn: HttpURLConnection? = null
        try {
            var currentUrl = url
            var redirects = 0
            while (redirects < 5) {
                val c = (URL(currentUrl).openConnection() as HttpURLConnection).apply {
                    instanceFollowRedirects = true
                    connectTimeout = 30_000
                    readTimeout = 60_000
                    requestMethod = "GET"
                }
                c.connect()
                val code = c.responseCode
                if (code == HttpURLConnection.HTTP_MOVED_PERM ||
                    code == HttpURLConnection.HTTP_MOVED_TEMP ||
                    code == HttpURLConnection.HTTP_SEE_OTHER ||
                    code == 307 ||
                    code == 308
                ) {
                    val location = c.getHeaderField("Location")
                    c.disconnect()
                    if (location.isNullOrBlank()) {
                        throw IllegalStateException("Redirect missing Location header.")
                    }
                    // Resolve relative redirect URLs (e.g., HuggingFace CDN)
                    currentUrl = URL(URL(currentUrl), location).toString()
                    redirects++
                    continue
                }
                conn = c
                break
            }

            val activeConn = conn ?: throw IllegalStateException("Too many redirects.")
            if (activeConn.responseCode !in 200..299) {
                throw IllegalStateException("HTTP ${activeConn.responseCode} while downloading model.")
            }

            val contentLength = activeConn.contentLengthLong
            val totalBytes = if (contentLength > 0L) contentLength else max(expectedBytes, 0L)
            var downloaded = 0L
            var lastPct = -1

            activeConn.inputStream.use { input ->
                FileOutputStream(partFile).use { output ->
                    val buffer = ByteArray(64 * 1024)
                    while (true) {
                        if (cancelFlag.get()) {
                            partFile.delete()
                            return false
                        }
                        val read = input.read(buffer)
                        if (read == -1) break
                        output.write(buffer, 0, read)
                        downloaded += read
                        val pct = if (totalBytes > 0L) {
                            ((downloaded * 100L) / totalBytes).toInt().coerceIn(0, 100)
                        } else {
                            0
                        }
                        if (pct != lastPct) {
                            lastPct = pct
                            onProgress(downloaded, totalBytes, pct)
                        }
                    }
                    output.flush()
                }
            }

            if (downloaded < 1024L) {
                partFile.delete()
                throw IllegalStateException("Downloaded model file is unexpectedly small.")
            }
            if (targetFile.exists()) {
                targetFile.delete()
            }
            val renamed = partFile.renameTo(targetFile)
            if (!renamed) {
                partFile.copyTo(targetFile, overwrite = true)
                partFile.delete()
            }
            onProgress(downloaded, max(totalBytes, downloaded), 100)
            return true
        } catch (t: Throwable) {
            runCatching { partFile.delete() }
            throw t
        } finally {
            downloadCancelFlags.remove(modelId)
            runCatching { conn?.disconnect() }
        }
    }

    fun cancel(jobId: String) {
        cancelFlags[jobId]?.set(true)
        activeContexts[jobId]?.let { ptr ->
            if (ptr != 0L && WhisperLib.isLibraryLoaded()) {
                runCatching { WhisperLib.abortTranscription(ptr) }
            }
        }
    }

    fun cancelAll() {
        cancelFlags.values.forEach { it.set(true) }
        activeContexts.values.forEach { ptr ->
            if (ptr != 0L && WhisperLib.isLibraryLoaded()) {
                runCatching { WhisperLib.abortTranscription(ptr) }
            }
        }
    }

    fun transcribe(
        context: Context,
        jobId: String,
        contentUri: String,
        modelId: String,
        language: String,
        initialPrompt: String,
        translate: Boolean = false,
        onProgress: (percent: Int, statusText: String) -> Unit = { _, _ -> },
        onPartialSegments: (List<SegmentResult>) -> Unit = {},
    ): TranscriptionResult {
        if (!UriSafetyGuard.isPlayableOrReadableUri(context, contentUri)) {
            throw SecurityException("Blocked unsafe or non-local media URI.")
        }
        if (!WhisperLib.isLibraryLoaded()) {
            throw IllegalStateException(
                "Offline Whisper engine is not bundled in this build (${WhisperLib.loadError ?: "missing libwhisper_jni.so"})."
            )
        }
        val modelFile = modelFileForId(context, modelId)
        if (!modelFile.exists() || modelFile.length() < 1024L) {
            throw IllegalStateException("Whisper model '$modelId' is not downloaded.")
        }

        val cancelled = AtomicBoolean(false)
        cancelFlags[jobId] = cancelled

        var ctxPtr = 0L
        val segments = mutableListOf<SegmentResult>()
        var totalDurationMs = 0L

        try {
            onProgress(0, "Loading model...")
            ctxPtr = WhisperLib.initContext(modelFile.absolutePath)
            if (ctxPtr == 0L) {
                throw IllegalStateException("Failed to initialize Whisper model context.")
            }
            activeContexts[jobId] = ctxPtr

            val threads = max(1, min(4, Runtime.getRuntime().availableProcessors() - 1))

            streamAndTranscribeChunks(
                context = context,
                contentUri = contentUri,
                cancelled = cancelled,
                onDuration = { totalDurationMs = it },
                onChunk = { chunkSamples, chunkStartMs, progressPct ->
                    if (cancelled.get()) return@streamAndTranscribeChunks
                    val newSegments = mutableListOf<SegmentResult>()
                    val ranges = speechRanges(chunkSamples)
                    if (ranges.isEmpty()) onProgress(progressPct, "Skipping silence...")
                    for (range in ranges) {
                        if (cancelled.get()) break
                        onProgress(progressPct, "Transcribing offline...")
                        val offset = chunkStartMs + range.first * 1000L / TARGET_SAMPLE_RATE
                        val end = chunkStartMs + (range.last + 1) * 1000L / TARGET_SAMPLE_RATE
                        val raw = WhisperLib.transcribeSamples(
                            contextPtr = ctxPtr,
                            audioSamples = if (range == chunkSamples.indices) chunkSamples
                                else chunkSamples.copyOfRange(range.first, range.last + 1),
                            language = language,
                            initialPrompt = initialPrompt,
                            numThreads = threads,
                            translate = translate,
                        )
                        val words = mutableListOf<String>()
                        val starts = mutableListOf<Long>()
                        var lastEnd = offset
                        fun emitCue() {
                            if (words.isEmpty()) return
                            val cue = SegmentResult(starts.first(), lastEnd, words.joinToString(" "), starts.toList())
                            val before = segments.size
                            appendWithOverlapDedup(segments, cue)
                            if (segments.size > before) newSegments.add(cue)
                            words.clear()
                            starts.clear()
                        }
                        for (entry in raw) {
                            val parts = entry.split('|', limit = 3)
                            if (parts.size < 3 || parts[2].isBlank()) continue
                            val start = (offset + (parts[0].toLongOrNull() ?: 0L)).coerceIn(offset, end)
                            if (start - lastEnd > 650L || words.size >= 10) emitCue()
                            words.add(parts[2].trim())
                            starts.add(start)
                            lastEnd = (offset + (parts[1].toLongOrNull() ?: 0L)).coerceIn(start, end)
                            if (words.last().last() in ".!?؟") emitCue()
                        }
                        emitCue()
                    }
                    if (newSegments.isNotEmpty()) {
                        onPartialSegments(newSegments)
                    }
                },
            )

            onProgress(100, if (cancelled.get()) "Cancelled" else "Completed")
            return TranscriptionResult(
                jobId = jobId,
                segments = segments,
                durationMs = totalDurationMs,
                cancelled = cancelled.get(),
            )
        } finally {
            activeContexts.remove(jobId)
            cancelFlags.remove(jobId)
            if (ctxPtr != 0L) {
                runCatching { WhisperLib.freeContext(ctxPtr) }
            }
        }
    }

    private fun streamAndTranscribeChunks(
        context: Context,
        contentUri: String,
        cancelled: AtomicBoolean,
        onDuration: (Long) -> Unit,
        onChunk: (samples: FloatArray, chunkStartMs: Long, progressPct: Int) -> Unit,
    ) {
        val extractor = MediaExtractor()
        var codec: MediaCodec? = null
        try {
            if (contentUri.startsWith("content://") || contentUri.startsWith("file://")) {
                extractor.setDataSource(context, Uri.parse(contentUri), null)
            } else {
                extractor.setDataSource(contentUri)
            }

            val audioTrackIndex = findAudioTrack(extractor)
                ?: throw IllegalStateException("No audio track found in media file.")
            extractor.selectTrack(audioTrackIndex)

            val format = extractor.getTrackFormat(audioTrackIndex)
            val mime = format.getString(MediaFormat.KEY_MIME)
                ?: throw IllegalStateException("Missing audio MIME type.")
            var srcSampleRate = if (format.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
                format.getInteger(MediaFormat.KEY_SAMPLE_RATE)
            } else {
                44_100
            }
            var srcChannels = if (format.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
                format.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
            } else {
                1
            }
            val durationUs = if (format.containsKey(MediaFormat.KEY_DURATION)) {
                format.getLong(MediaFormat.KEY_DURATION)
            } else {
                0L
            }
            val durationMs = max(0L, durationUs / 1000L)
            onDuration(durationMs)

            codec = MediaCodec.createDecoderByType(mime)
            codec.configure(format, null, null, 0)
            codec.start()

            val bufferInfo = MediaCodec.BufferInfo()
            var inputDone = false
            var outputDone = false

            val chunkBuffer = FloatArray(CHUNK_SAMPLES)
            var chunkFill = 0
            var processedSamples = 0L
            var decodedFrames = 0L

            while (!outputDone && !cancelled.get()) {
                if (!inputDone) {
                    val inIdx = codec.dequeueInputBuffer(CODEC_TIMEOUT_US)
                    if (inIdx >= 0) {
                        val inBuf = codec.getInputBuffer(inIdx)
                        if (inBuf != null) {
                            val readSize = extractor.readSampleData(inBuf, 0)
                            if (readSize < 0) {
                                codec.queueInputBuffer(
                                    inIdx,
                                    0,
                                    0,
                                    0L,
                                    MediaCodec.BUFFER_FLAG_END_OF_STREAM,
                                )
                                inputDone = true
                            } else {
                                codec.queueInputBuffer(
                                    inIdx,
                                    0,
                                    readSize,
                                    extractor.sampleTime,
                                    0,
                                )
                                extractor.advance()
                            }
                        }
                    }
                }

                val outIdx = codec.dequeueOutputBuffer(bufferInfo, CODEC_TIMEOUT_US)
                if (outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) {
                    val outFmt = codec.outputFormat
                    if (outFmt.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
                        srcSampleRate = outFmt.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                    }
                    if (outFmt.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
                        srcChannels = outFmt.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                    }
                } else if (outIdx >= 0) {
                    val outBuf = codec.getOutputBuffer(outIdx)
                    if (outBuf != null && bufferInfo.size > 0) {
                        outBuf.position(bufferInfo.offset)
                        outBuf.limit(bufferInfo.offset + bufferInfo.size)
                        outBuf.order(ByteOrder.LITTLE_ENDIAN)

                        val shortBuf = outBuf.asShortBuffer()
                        val totalShorts = shortBuf.remaining()
                        val frameCount = if (srcChannels > 0) totalShorts / srcChannels else 0
                        if (frameCount > 0) {
                            val mono = FloatArray(frameCount)
                            for (i in 0 until frameCount) {
                                var sum = 0f
                                for (c in 0 until srcChannels) {
                                    sum += shortBuf.get(i * srcChannels + c) / 32768.0f
                                }
                                mono[i] = sum / srcChannels
                            }
                            // Round the cumulative frame count, not each codec buffer.
                            // Independent rounding drifts on long 44.1 kHz lectures.
                            val start = (decodedFrames * TARGET_SAMPLE_RATE + srcSampleRate / 2) / srcSampleRate
                            decodedFrames += frameCount
                            val end = (decodedFrames * TARGET_SAMPLE_RATE + srcSampleRate / 2) / srcSampleRate
                            val resampled = resampleLinear(mono, srcSampleRate, TARGET_SAMPLE_RATE, (end - start).toInt())
                            var offset = 0
                            while (offset < resampled.size && !cancelled.get()) {
                                val toCopy = min(CHUNK_SAMPLES - chunkFill, resampled.size - offset)
                                System.arraycopy(resampled, offset, chunkBuffer, chunkFill, toCopy)
                                chunkFill += toCopy
                                offset += toCopy

                                if (chunkFill >= CHUNK_SAMPLES) {
                                    val chunkStartMs = (processedSamples * 1000L) / TARGET_SAMPLE_RATE
                                    val pct = if (durationMs > 0) {
                                        ((chunkStartMs * 100L) / durationMs).toInt().coerceIn(0, 99)
                                    } else {
                                        50
                                    }
                                    onChunk(chunkBuffer, chunkStartMs, pct)
                                    // Slide window forward preserving 2s overlap.
                                    System.arraycopy(
                                        chunkBuffer,
                                        STEP_SAMPLES,
                                        chunkBuffer,
                                        0,
                                        OVERLAP_SAMPLES,
                                    )
                                    chunkFill = OVERLAP_SAMPLES
                                    processedSamples += STEP_SAMPLES.toLong()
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

            if (!cancelled.get() && chunkFill > (if (processedSamples == 0L) 0 else OVERLAP_SAMPLES)) {
                val chunkStartMs = (processedSamples * 1000L) / TARGET_SAMPLE_RATE
                onChunk(chunkBuffer.copyOf(chunkFill), chunkStartMs, 95)
            }
        } finally {
            runCatching { codec?.stop() }
            runCatching { codec?.release() }
            runCatching { extractor.release() }
        }
    }

    private fun findAudioTrack(extractor: MediaExtractor): Int? {
        for (i in 0 until extractor.trackCount) {
            val mime = extractor.getTrackFormat(i).getString(MediaFormat.KEY_MIME) ?: continue
            if (mime.startsWith("audio/")) return i
        }
        return null
    }

    private fun resampleLinear(input: FloatArray, srcRate: Int, dstRate: Int, outLen: Int): FloatArray {
        if (input.isEmpty() || srcRate == dstRate || srcRate <= 0) return input
        val ratio = srcRate.toDouble() / dstRate.toDouble()
        val out = FloatArray(outLen)
        for (i in 0 until outLen) {
            val srcPos = i * ratio
            val idx = srcPos.toInt()
            val frac = (srcPos - idx).toFloat()
            val s0 = input[min(idx, input.size - 1)]
            val s1 = input[min(idx + 1, input.size - 1)]
            out[i] = s0 + (s1 - s0) * frac
        }
        return out
    }

    // A short word in a long pause must not disappear into a 30 s average.
    private fun speechRanges(samples: FloatArray): List<IntRange> {
        val window = TARGET_SAMPLE_RATE / 50
        val threshold = SILENCE_RMS_THRESHOLD * SILENCE_RMS_THRESHOLD
        val pad = TARGET_SAMPLE_RATE / 4
        val ranges = mutableListOf<IntRange>()
        var first = -1
        var last = 0
        fun flush() {
            if (first >= 0) ranges.add(max(0, first - pad) until min(samples.size, last + pad))
            first = -1
        }
        for (start in samples.indices step window) {
            val end = min(start + window, samples.size)
            var energy = 0f
            for (i in start until end) energy += samples[i] * samples[i]
            if (energy < threshold * (end - start)) continue
            // Split only on long, near-digital silence. Keep natural pauses
            // intact and preserve the original time base on both sides.
            if (start - last >= 2 * TARGET_SAMPLE_RATE) flush()
            if (first < 0) first = start
            last = end
        }
        flush()
        return ranges
    }

    private fun appendWithOverlapDedup(
        target: MutableList<SegmentResult>,
        next: SegmentResult,
    ) {
        if (target.isEmpty()) {
            target.add(next)
            return
        }
        val prev = target.last()
        val isNear = next.startMs < prev.endMs && next.endMs > prev.startMs
        if (isNear && prev.text.equals(next.text, ignoreCase = true)) {
            if (next.endMs > prev.endMs) {
                target[target.lastIndex] = prev.copy(endMs = next.endMs)
            }
            return
        }
        target.add(next)
    }

    fun isSdkSupported(): Boolean = Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP
}
