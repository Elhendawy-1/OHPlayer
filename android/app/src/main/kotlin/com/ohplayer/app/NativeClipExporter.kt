package com.ohplayer.app

import android.content.ContentValues
import android.content.Context
import android.graphics.Bitmap
import android.media.Image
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
import android.provider.MediaStore
import java.io.BufferedOutputStream
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream
import java.io.OutputStream
import java.nio.ByteBuffer
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * Pure Android SDK offline clip exporter supporting:
 * - Fast MP4 stream remux (`MediaExtractor` + `MediaMuxer`) with per-track end trimming
 *   and B-frame-safe PTS handling.
 * - Universal `MediaCodec` H.264 + AAC transcode fallback for non-MP4 containers/codecs
 *   (MKV/WEBM/VP9/VP8/AV1/Opus/Vorbis/FLAC) and custom downscale/bitrate/FPS settings.
 * - Disk-backed GIF frame extraction (zero Binder byte arrays) + native streaming GIF89a
 *   LZW encoder directly to disk.
 * - M4A audio track extraction (with automatic AAC transcode fallback when needed).
 * - Real-time cancellation, progress + ETA reporting, foreground notification sync,
 *   URI safety guards, and stale cache cleanup.
 */
class NativeClipExporter(private val context: Context) {

    fun cancelExport(exportId: String): Boolean = cancelExportStatic(exportId)

    fun cancelAllExports() = cancelAllExportsStatic()

    fun cleanupStaleTempFiles(forceAll: Boolean = false): Int =
        cleanupStaleExportTempFiles(context, forceAll)

    /**
     * Backward-compatible MP4 trim entry point used by existing MethodChannel code.
     * Automatically delegates to [exportMp4Clip] (with universal transcode fallback).
     */
    fun trimVideoClip(
        uriString: String,
        startMs: Long,
        endMs: Long,
        outputPath: String
    ): String? {
        val result = exportMp4Clip(
            exportId = "trim_${System.currentTimeMillis()}",
            uriString = uriString,
            startMs = startMs,
            endMs = endMs,
            outputPath = outputPath,
            mode = MODE_FAST_REMUX
        )
        return if (result["success"] == true) result["outputPath"] as? String else null
    }

    /**
     * Upgraded offline MP4 clip exporter with progress, ETA, cancellation, foreground
     * service lifecycle, fast remux, and automatic universal H.264/AAC transcode fallback.
     */
    fun exportMp4Clip(
        exportId: String,
        uriString: String,
        startMs: Long,
        endMs: Long,
        outputPath: String,
        mode: String = MODE_FAST_REMUX,
        maxHeight: Int = 0,
        videoBitrateMbps: Double = 0.0,
        fps: Int = 0,
        onProgress: ((percent: Int, status: String, etaMs: Long) -> Unit)? = null
    ): Map<String, Any?> {
        val safeExportId = sanitizeExportId(exportId, "mp4")
        if (startMs < 0L || endMs <= startMs || outputPath.isBlank()) {
            return errorResult(safeExportId, "invalid_range")
        }
        val normalizedUri = normalizeReadableUri(uriString)
            ?: return errorResult(safeExportId, "invalid_uri")
        if (!UriSafetyGuard.isInsideCacheDir(context, outputPath)) {
            return errorResult(safeExportId, "invalid_output_path")
        }

        val cancelFlag = registerCancelToken(safeExportId)
        val startedAtMs = System.currentTimeMillis()
        val reporter = ProgressReporter(context, safeExportId, "mp4", startedAtMs, onProgress)
        ClipExportForegroundService.startExport(context, safeExportId, "mp4")
        reporter.emit(0, "preparing", force = true)

        return try {
            val outFile = File(outputPath)
            outFile.parentFile?.mkdirs()
            if (outFile.exists()) outFile.delete()

            val wantsTransform = !mode.equals(MODE_FAST_REMUX, ignoreCase = true) ||
                maxHeight > 0 ||
                videoBitrateMbps > 0.0 ||
                fps > 0

            val probe = probeTracks(normalizedUri)
                ?: return errorResult(safeExportId, "unreadable_source")

            val canFastRemux = !wantsTransform && probe.isMp4RemuxCompatible()

            var fastRemuxSucceeded = false
            if (canFastRemux) {
                val fastRes = fastRemuxMp4Internal(
                    normalizedUri = normalizedUri,
                    startMs = startMs,
                    endMs = endMs,
                    outFile = outFile,
                    cancelFlag = cancelFlag,
                    reporter = reporter
                )
                if (fastRes == InternalResult.CANCELLED) {
                    safeDelete(outFile)
                    return cancelledResult(safeExportId)
                }
                if (fastRes == InternalResult.SUCCESS && outFile.exists() && outFile.length() > 0L) {
                    fastRemuxSucceeded = true
                } else {
                    safeDelete(outFile)
                }
            }

            if (fastRemuxSucceeded) {
                if (!verifyOutputPlayable(outFile)) {
                    safeDelete(outFile)
                    fastRemuxSucceeded = false
                } else {
                    val fileSize = outFile.length()
                    val mediaStoreUri = saveVideoToMovies(outFile, outFile.name)
                    if (mediaStoreUri != null) {
                        safeDelete(outFile)
                    }
                    reporter.emit(100, "completed", force = true)
                    ClipExportForegroundService.finishExport(context, safeExportId, "mp4", true)
                    return mapOf(
                        "success" to true,
                        "cancelled" to false,
                        "exportId" to safeExportId,
                        "outputPath" to (mediaStoreUri ?: outFile.absolutePath),
                        "outputUri" to mediaStoreUri,
                        "modeUsed" to MODE_FAST_REMUX,
                        "sizeBytes" to fileSize,
                        "durationMs" to (endMs - startMs)
                    )
                }
            }

            if (cancelFlag.get()) {
                safeDelete(outFile)
                return cancelledResult(safeExportId)
            }

            reporter.emit(2, "transcoding", force = true)
            val transcodeRes = transcodeMp4Internal(
                exportId = safeExportId,
                normalizedUri = normalizedUri,
                probe = probe,
                startMs = startMs,
                endMs = endMs,
                outFile = outFile,
                maxHeight = maxHeight,
                videoBitrateMbps = videoBitrateMbps,
                targetFpsOverride = fps,
                cancelFlag = cancelFlag,
                reporter = reporter
            )
            when (transcodeRes) {
                InternalResult.CANCELLED -> {
                    safeDelete(outFile)
                    cancelledResult(safeExportId)
                }
                InternalResult.SUCCESS -> {
                    if (outFile.exists() && outFile.length() > 0L && verifyOutputPlayable(outFile)) {
                        val fileSize = outFile.length()
                        val mediaStoreUri = saveVideoToMovies(outFile, outFile.name)
                        if (mediaStoreUri != null) {
                            safeDelete(outFile)
                        }
                        reporter.emit(100, "completed", force = true)
                        ClipExportForegroundService.finishExport(context, safeExportId, "mp4", true)
                        mapOf(
                            "success" to true,
                            "cancelled" to false,
                            "exportId" to safeExportId,
                            "outputPath" to (mediaStoreUri ?: outFile.absolutePath),
                            "outputUri" to mediaStoreUri,
                            "modeUsed" to MODE_TRANSCODE,
                            "sizeBytes" to fileSize,
                            "durationMs" to (endMs - startMs)
                        )
                    } else {
                        safeDelete(outFile)
                        ClipExportForegroundService.finishExport(context, safeExportId, "mp4", false, "empty_output")
                        errorResult(safeExportId, "empty_output")
                    }
                }
                InternalResult.FAILED -> {
                    safeDelete(outFile)
                    errorResult(safeExportId, "export_failed")
                }
            }
        } catch (_: Throwable) {
            safeDelete(File(outputPath))
            errorResult(safeExportId, "export_exception")
        } finally {
            activeCancels.remove(safeExportId)
            ClipExportForegroundService.finishExport(context, safeExportId)
        }
    }

    /**
     * Backward-compatible audio extraction entry point returning saved MediaStore URI or path.
     */
    fun extractAudioTrack(
        uriString: String,
        outputFileName: String
    ): String? {
        val result = extractAudioTrack(
            exportId = "audio_${System.currentTimeMillis()}",
            uriString = uriString,
            outputFileName = outputFileName,
            onProgress = null
        )
        return if (result["success"] == true) result["outputUri"] as? String else null
    }

    /**
     * Upgraded audio extraction with URI safety guard, cancellation, progress, foreground
     * service, and automatic AAC transcode fallback for non-MP4 audio (Opus/Vorbis/FLAC).
     */
    fun extractAudioTrack(
        exportId: String,
        uriString: String,
        outputFileName: String,
        onProgress: ((percent: Int, status: String, etaMs: Long) -> Unit)? = null
    ): Map<String, Any?> {
        val safeExportId = sanitizeExportId(exportId, "audio")
        val normalizedUri = normalizeReadableUri(uriString)
            ?: return errorResult(safeExportId, "invalid_uri")

        val sanitizedRaw = UriSafetyGuard.sanitizeFileName(outputFileName)
            .ifBlank { "extracted_audio.m4a" }
        val safeName = if (sanitizedRaw.lowercase().endsWith(".m4a")) {
            sanitizedRaw
        } else {
            "${sanitizedRaw.substringBeforeLast('.')}.m4a"
        }

        val cancelFlag = registerCancelToken(safeExportId)
        val startedAtMs = System.currentTimeMillis()
        val reporter = ProgressReporter(context, safeExportId, "audio", startedAtMs, onProgress)
        ClipExportForegroundService.startExport(context, safeExportId, "audio")
        reporter.emit(0, "preparing", force = true)

        val workDir = getExportWorkDir(safeExportId)
        val tempFile = File(workDir, "audio_extract_${System.currentTimeMillis()}.m4a")
        return try {
            val probe = probeTracks(normalizedUri)
                ?: return errorResult(safeExportId, "unreadable_source")
            val audioTrackIdx = probe.audioTrackIndex
            if (audioTrackIdx < 0) {
                return errorResult(safeExportId, "no_audio_track")
            }

            val totalDurationUs = probe.audioDurationUs.coerceAtLeast(probe.videoDurationUs)
            var extracted = false
            var modeUsed = MODE_FAST_REMUX

            if (probe.isAudioMp4Compatible()) {
                val remuxRes = remuxSingleAudioTrack(
                    normalizedUri = normalizedUri,
                    audioTrackIdx = audioTrackIdx,
                    startUs = 0L,
                    endUs = Long.MAX_VALUE,
                    totalDurationUs = totalDurationUs,
                    outFile = tempFile,
                    cancelFlag = cancelFlag,
                    reporter = reporter,
                    progressStart = 2,
                    progressEnd = 90
                )
                if (remuxRes == InternalResult.CANCELLED) {
                    return cancelledResult(safeExportId)
                }
                extracted = (remuxRes == InternalResult.SUCCESS && tempFile.exists() && tempFile.length() > 0L)
            }

            if (!extracted) {
                safeDelete(tempFile)
                if (cancelFlag.get()) return cancelledResult(safeExportId)
                modeUsed = MODE_TRANSCODE
                val transcodeRes = transcodeAudioTrackToMp4(
                    normalizedUri = normalizedUri,
                    audioTrackIdx = audioTrackIdx,
                    startUs = 0L,
                    endUs = Long.MAX_VALUE,
                    totalDurationUs = totalDurationUs,
                    outFile = tempFile,
                    cancelFlag = cancelFlag,
                    reporter = reporter,
                    progressStart = 2,
                    progressEnd = 90
                )
                if (transcodeRes == InternalResult.CANCELLED) {
                    return cancelledResult(safeExportId)
                }
                extracted = (transcodeRes == InternalResult.SUCCESS && tempFile.exists() && tempFile.length() > 0L)
            }

            if (!extracted || !tempFile.exists() || tempFile.length() <= 0L) {
                return errorResult(safeExportId, "audio_extract_failed")
            }
            if (cancelFlag.get()) {
                return cancelledResult(safeExportId)
            }

            reporter.emit(92, "saving", force = true)
            val savedUri = saveExtractedAudioToMusic(tempFile, safeName)
                ?: return errorResult(safeExportId, "save_failed")

            reporter.emit(100, "completed", force = true)
            mapOf(
                "success" to true,
                "cancelled" to false,
                "exportId" to safeExportId,
                "outputUri" to savedUri,
                "modeUsed" to modeUsed,
                "sizeBytes" to tempFile.length()
            )
        } catch (_: Throwable) {
            errorResult(safeExportId, "audio_extract_exception")
        } finally {
            activeCancels.remove(safeExportId)
            ClipExportForegroundService.finishExport(context, safeExportId)
            safeDeleteRecursively(workDir)
        }
    }

    /**
     * Extracts scaled JPEG frames directly to cacheDir files (zero Binder byte transfers).
     */
    fun exportGifFramesToDisk(
        exportId: String,
        uriString: String,
        startMs: Long,
        endMs: Long,
        fps: Int = 10,
        maxWidth: Int = 480,
        quality: String = "medium",
        onProgress: ((percent: Int, status: String, etaMs: Long) -> Unit)? = null
    ): Map<String, Any?> {
        val safeExportId = sanitizeExportId(exportId, "gif_frames")
        if (startMs < 0L || endMs <= startMs) {
            return errorResult(safeExportId, "invalid_range")
        }
        val normalizedUri = normalizeReadableUri(uriString)
            ?: return errorResult(safeExportId, "invalid_uri")

        val safeFps = fps.coerceIn(1, 20)
        val safeMaxW = maxWidth.coerceIn(120, 720)
        val jpegQuality = when (quality.lowercase()) {
            "low" -> 70
            "high" -> 90
            else -> 80
        }
        val stepMs = (1000.0 / safeFps).roundToInt().coerceAtLeast(50).toLong()
        val maxFrames = ((endMs - startMs) / stepMs).toInt().coerceIn(1, 240)

        val cancelFlag = registerCancelToken(safeExportId)
        val startedAtMs = System.currentTimeMillis()
        val reporter = ProgressReporter(context, safeExportId, "gif", startedAtMs, onProgress)
        ClipExportForegroundService.startExport(context, safeExportId, "gif")
        reporter.emit(0, "extracting_frames", force = true)

        val workDir = getExportWorkDir(safeExportId)
        val retriever = MediaMetadataRetriever()
        val framePaths = ArrayList<String>(maxFrames)
        var outWidth = 0
        var outHeight = 0

        return try {
            setRetrieverDataSource(retriever, normalizedUri)
            var tMs = startMs.coerceAtLeast(0L)
            var index = 0
            while (tMs <= endMs && index < maxFrames) {
                if (cancelFlag.get()) {
                    safeDeleteRecursively(workDir)
                    return cancelledResult(safeExportId)
                }
                val bmp = decodeScaledFrame(retriever, tMs * 1000L, safeMaxW)
                if (bmp != null) {
                    try {
                        if (outWidth == 0) {
                            outWidth = bmp.width
                            outHeight = bmp.height
                        }
                        val frameFile = File(workDir, String.format("frame_%04d.jpg", index))
                        FileOutputStream(frameFile).use { fos ->
                            bmp.compress(Bitmap.CompressFormat.JPEG, jpegQuality, fos)
                        }
                        framePaths.add(frameFile.absolutePath)
                    } finally {
                        bmp.recycle()
                    }
                }
                index++
                tMs += stepMs
                val pct = ((index * 98) / maxFrames).coerceIn(1, 98)
                reporter.emit(pct, "extracting_frames")
            }

            if (framePaths.isEmpty()) {
                safeDeleteRecursively(workDir)
                return errorResult(safeExportId, "no_frames_decoded")
            }

            reporter.emit(100, "completed", force = true)
            mapOf(
                "success" to true,
                "cancelled" to false,
                "exportId" to safeExportId,
                "workDir" to workDir.absolutePath,
                "framePaths" to framePaths,
                "frameCount" to framePaths.size,
                "fps" to safeFps,
                "width" to outWidth,
                "height" to outHeight
            )
        } catch (_: Throwable) {
            safeDeleteRecursively(workDir)
            errorResult(safeExportId, "gif_frames_exception")
        } finally {
            runCatching { retriever.release() }
            activeCancels.remove(safeExportId)
            ClipExportForegroundService.finishExport(context, safeExportId)
        }
    }

    /**
     * Native streaming GIF89a + LZW exporter writing directly to [outputPath] inside cacheDir.
     * Decodes and encodes one frame at a time with minimal peak memory and zero Binder arrays.
     */
    fun exportGifToFile(
        exportId: String,
        uriString: String,
        startMs: Long,
        endMs: Long,
        outputPath: String,
        fps: Int = 10,
        maxWidth: Int = 480,
        quality: String = "medium",
        onProgress: ((percent: Int, status: String, etaMs: Long) -> Unit)? = null
    ): Map<String, Any?> {
        val safeExportId = sanitizeExportId(exportId, "gif")
        if (startMs < 0L || endMs <= startMs || outputPath.isBlank()) {
            return errorResult(safeExportId, "invalid_range")
        }
        val normalizedUri = normalizeReadableUri(uriString)
            ?: return errorResult(safeExportId, "invalid_uri")
        if (!UriSafetyGuard.isInsideCacheDir(context, outputPath)) {
            return errorResult(safeExportId, "invalid_output_path")
        }

        val safeFps = fps.coerceIn(1, 20)
        val safeMaxW = maxWidth.coerceIn(120, 640)
        val useDither = !quality.equals("low", ignoreCase = true)
        val stepMs = (1000.0 / safeFps).roundToInt().coerceAtLeast(50).toLong()
        val delayCs = (100.0 / safeFps).roundToInt().coerceIn(5, 100)
        val maxFrames = ((endMs - startMs) / stepMs).toInt().coerceIn(1, 1200)

        val cancelFlag = registerCancelToken(safeExportId)
        val startedAtMs = System.currentTimeMillis()
        val reporter = ProgressReporter(context, safeExportId, "gif", startedAtMs, onProgress)
        ClipExportForegroundService.startExport(context, safeExportId, "gif")
        reporter.emit(0, "encoding_gif", force = true)

        val outFile = File(outputPath)
        outFile.parentFile?.mkdirs()
        if (outFile.exists()) outFile.delete()

        val retriever = MediaMetadataRetriever()
        var encoder: StreamingGif89aEncoder? = null
        var fos: BufferedOutputStream? = null
        var encodedFrames = 0
        var targetW = 0
        var targetH = 0

        return try {
            setRetrieverDataSource(retriever, normalizedUri)
            var tMs = startMs.coerceAtLeast(0L)
            var index = 0
            while (tMs <= endMs && index < maxFrames) {
                if (cancelFlag.get()) {
                    runCatching { fos?.close() }
                    safeDelete(outFile)
                    return cancelledResult(safeExportId)
                }
                val rawBmp = decodeScaledFrame(retriever, tMs * 1000L, safeMaxW)
                if (rawBmp != null) {
                    var frameBmp = rawBmp
                    try {
                        if (encoder == null) {
                            targetW = rawBmp.width.coerceAtLeast(2)
                            targetH = rawBmp.height.coerceAtLeast(2)
                            val stream = BufferedOutputStream(FileOutputStream(outFile), 32 * 1024)
                            fos = stream
                            val gifEncoder = StreamingGif89aEncoder(stream, targetW, targetH, useDither)
                            gifEncoder.writeHeader()
                            encoder = gifEncoder
                        } else if (rawBmp.width != targetW || rawBmp.height != targetH) {
                            frameBmp = Bitmap.createScaledBitmap(rawBmp, targetW, targetH, true)
                        }
                        encoder.writeFrame(frameBmp, delayCs)
                        encodedFrames++
                    } finally {
                        if (frameBmp !== rawBmp) frameBmp.recycle()
                        rawBmp.recycle()
                    }
                }
                index++
                tMs += stepMs
                val pct = ((index * 98) / maxFrames).coerceIn(1, 98)
                reporter.emit(pct, "encoding_gif")
            }

            val finalEncoder = encoder
            if (finalEncoder == null || encodedFrames == 0) {
                runCatching { fos?.close() }
                safeDelete(outFile)
                ClipExportForegroundService.finishExport(context, safeExportId, "gif", false, "no_frames_decoded")
                return errorResult(safeExportId, "no_frames_decoded")
            }

            finalEncoder.finish()
            fos?.flush()
            fos?.close()
            fos = null

            val fileSize = outFile.length()
            val savedName = UriSafetyGuard.sanitizeFileName(outFile.name).ifBlank { "oh_clip_${System.currentTimeMillis()}.gif" }
            val mediaStoreUri = saveGifToPictures(outFile, savedName)
            if (mediaStoreUri != null) {
                safeDelete(outFile)
            }

            reporter.emit(100, "completed", force = true)
            ClipExportForegroundService.finishExport(context, safeExportId, "gif", true)
            mapOf(
                "success" to true,
                "cancelled" to false,
                "exportId" to safeExportId,
                "outputPath" to (mediaStoreUri ?: outFile.absolutePath),
                "outputUri" to mediaStoreUri,
                "frameCount" to encodedFrames,
                "fps" to safeFps,
                "width" to targetW,
                "height" to targetH,
                "sizeBytes" to fileSize
            )
        } catch (_: Throwable) {
            runCatching { fos?.close() }
            safeDelete(outFile)
            ClipExportForegroundService.finishExport(context, safeExportId, "gif", false, "gif_encode_exception")
            errorResult(safeExportId, "gif_encode_exception")
        } finally {
            runCatching { fos?.close() }
            runCatching { retriever.release() }
            activeCancels.remove(safeExportId)
            ClipExportForegroundService.finishExport(context, safeExportId)
        }
    }

    /**
     * Legacy bounded frame extraction kept for backward compatibility with existing
     * MethodChannel code; now guarded by [UriSafetyGuard].
     */
    fun extractClipFrames(
        uriString: String,
        startMs: Long,
        endMs: Long,
        fps: Int,
        maxWidth: Int
    ): List<ByteArray> {
        if (endMs <= startMs) return emptyList()
        val normalizedUri = normalizeReadableUri(uriString) ?: return emptyList()
        val safeFps = fps.coerceIn(1, 15)
        val safeMaxW = maxWidth.coerceIn(120, 640)
        val stepMs = (1000.0 / safeFps).roundToInt().coerceAtLeast(66).toLong()
        val retriever = MediaMetadataRetriever()
        val frames = ArrayList<ByteArray>()
        try {
            setRetrieverDataSource(retriever, normalizedUri)
            var tMs = startMs.coerceAtLeast(0L)
            val maxFrames = ((endMs - tMs) / stepMs).toInt().coerceIn(1, 96)
            var count = 0
            while (tMs <= endMs && count < maxFrames) {
                val bmp = decodeScaledFrame(retriever, tMs * 1000L, safeMaxW)
                if (bmp != null) {
                    val out = ByteArrayOutputStream()
                    bmp.compress(Bitmap.CompressFormat.JPEG, 78, out)
                    bmp.recycle()
                    frames.add(out.toByteArray())
                }
                tMs += stepMs
                count++
            }
        } catch (_: Throwable) {
            // Return whatever frames were decoded cleanly
        } finally {
            runCatching { retriever.release() }
        }
        return frames
    }

    // -------------------------------------------------------------------------
    // Internal MP4 Fast Remux
    // -------------------------------------------------------------------------

    private fun fastRemuxMp4Internal(
        normalizedUri: String,
        startMs: Long,
        endMs: Long,
        outFile: File,
        cancelFlag: AtomicBoolean,
        reporter: ProgressReporter
    ): InternalResult {
        val extractor = MediaExtractor()
        var muxer: MediaMuxer? = null
        var muxerStarted = false
        var muxerStopped = false
        return try {
            setExtractorDataSource(extractor, normalizedUri)

            val trackIndexMap = HashMap<Int, Int>()
            val supportedTracks = mutableListOf<Int>()
            var videoSrcTrack = -1
            var maxBufferSize = 2 * 1024 * 1024
            var orientationHint = 0
            var pickedVideo = false
            var pickedAudio = false

            for (i in 0 until extractor.trackCount) {
                val fmt = extractor.getTrackFormat(i)
                val mime = fmt.getString(MediaFormat.KEY_MIME).orEmpty()
                val isVideo = mime.startsWith("video/")
                val isAudio = mime.startsWith("audio/")
                if ((isVideo && !pickedVideo) || (isAudio && !pickedAudio)) {
                    supportedTracks.add(i)
                    if (isVideo) {
                        pickedVideo = true
                        videoSrcTrack = i
                        if (fmt.containsKey(MediaFormat.KEY_ROTATION)) {
                            orientationHint = fmt.getInteger(MediaFormat.KEY_ROTATION)
                        }
                    }
                    if (isAudio) pickedAudio = true
                    if (fmt.containsKey(MediaFormat.KEY_MAX_INPUT_SIZE)) {
                        val sz = fmt.getInteger(MediaFormat.KEY_MAX_INPUT_SIZE)
                        if (sz > maxBufferSize) maxBufferSize = sz
                    }
                }
            }
            if (supportedTracks.isEmpty()) return InternalResult.FAILED

            muxer = MediaMuxer(outFile.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            if (orientationHint != 0) {
                muxer.setOrientationHint(orientationHint)
            }

            for (srcIdx in supportedTracks) {
                val fmt = extractor.getTrackFormat(srcIdx)
                val dstIdx = runCatching { muxer.addTrack(fmt) }.getOrNull() ?: return InternalResult.FAILED
                extractor.selectTrack(srcIdx)
                trackIndexMap[srcIdx] = dstIdx
            }
            if (trackIndexMap.isEmpty()) return InternalResult.FAILED

            muxer.start()
            muxerStarted = true

            val startUs = startMs.coerceAtLeast(0L) * 1000L
            val endUs = endMs * 1000L
            val spanUs = (endUs - startUs).coerceAtLeast(1L)
            extractor.seekTo(startUs, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)

            val buffer = ByteBuffer.allocate(maxBufferSize.coerceAtLeast(2 * 1024 * 1024))
            val info = MediaCodec.BufferInfo()
            val lastAudioPtsUs = HashMap<Int, Long>()
            val lastVideoPtsUs = HashMap<Int, Long>()
            val finishedTracks = HashSet<Int>()
            var basePtsUs = -1L
            var sawVideoKeyFrame = (videoSrcTrack < 0)
            var wroteAny = false

            while (true) {
                if (cancelFlag.get()) return InternalResult.CANCELLED
                val srcTrack = extractor.sampleTrackIndex
                if (srcTrack < 0) break
                val dstTrack = trackIndexMap[srcTrack]
                if (dstTrack == null || finishedTracks.contains(srcTrack)) {
                    if (!extractor.advance()) break
                    continue
                }
                val ptsUs = extractor.sampleTime
                if (ptsUs < 0L) {
                    if (!extractor.advance()) break
                    continue
                }
                if (ptsUs > endUs) {
                    finishedTracks.add(srcTrack)
                    if (finishedTracks.size >= trackIndexMap.size) break
                    if (!extractor.advance()) break
                    continue
                }

                val flags = extractor.sampleFlags
                val isSync = (flags and MediaExtractor.SAMPLE_FLAG_SYNC) != 0
                if (srcTrack == videoSrcTrack && !sawVideoKeyFrame) {
                    if (!isSync) {
                        if (!extractor.advance()) break
                        continue
                    }
                    sawVideoKeyFrame = true
                }

                buffer.clear()
                val sampleSize = extractor.readSampleData(buffer, 0)
                if (sampleSize < 0) break

                if (basePtsUs < 0L) {
                    basePtsUs = ptsUs
                }
                val rawRelPts = (ptsUs - basePtsUs).coerceAtLeast(0L)
                val finalPtsUs = if (srcTrack == videoSrcTrack) {
                    // Preserve B-frame presentation timestamp ordering; only avoid exact duplicate PTS.
                    val prev = lastVideoPtsUs[dstTrack] ?: -1L
                    val adjusted = if (rawRelPts == prev) rawRelPts + 1L else rawRelPts
                    lastVideoPtsUs[dstTrack] = adjusted
                    adjusted
                } else {
                    // Audio tracks have no B-frames; guarantee strictly monotonic timestamps.
                    val prev = lastAudioPtsUs[dstTrack] ?: -1L
                    val adjusted = maxOf(rawRelPts, prev + 1L)
                    lastAudioPtsUs[dstTrack] = adjusted
                    adjusted
                }

                info.offset = 0
                info.size = sampleSize
                info.presentationTimeUs = finalPtsUs
                info.flags = if (isSync) MediaCodec.BUFFER_FLAG_KEY_FRAME else 0
                muxer.writeSampleData(dstTrack, buffer, info)
                wroteAny = true

                val pct = (((ptsUs - startUs).coerceAtLeast(0L) * 98L) / spanUs)
                    .toInt()
                    .coerceIn(1, 98)
                reporter.emit(pct, "remuxing")

                if (!extractor.advance()) break
            }

            if (cancelFlag.get()) return InternalResult.CANCELLED
            muxer.stop()
            muxerStopped = true
            if (wroteAny && outFile.exists() && outFile.length() > 0L) {
                InternalResult.SUCCESS
            } else {
                InternalResult.FAILED
            }
        } catch (_: Throwable) {
            InternalResult.FAILED
        } finally {
            if (muxerStarted && !muxerStopped) {
                runCatching { muxer?.stop() }
            }
            runCatching { muxer?.release() }
            runCatching { extractor.release() }
        }
    }

    // -------------------------------------------------------------------------
    // Internal Universal MediaCodec Transcode Fallback (H.264 + AAC -> MP4)
    // -------------------------------------------------------------------------

    private fun transcodeMp4Internal(
        exportId: String,
        normalizedUri: String,
        probe: MediaProbe,
        startMs: Long,
        endMs: Long,
        outFile: File,
        maxHeight: Int,
        videoBitrateMbps: Double,
        targetFpsOverride: Int,
        cancelFlag: AtomicBoolean,
        reporter: ProgressReporter
    ): InternalResult {
        val startUs = startMs.coerceAtLeast(0L) * 1000L
        val endUs = endMs * 1000L
        val workDir = getExportWorkDir("${exportId}_tx")
        val tempVideoFile = File(workDir, "video_track.mp4")
        val tempAudioFile = File(workDir, "audio_track.mp4")

        return try {
            val hasVideo = probe.videoTrackIndex >= 0
            val hasAudio = probe.audioTrackIndex >= 0
            if (!hasVideo && !hasAudio) return InternalResult.FAILED

            var producedVideo = false
            var producedAudio = false

            // Stage 1: Video transcode (H.264 AVC)
            if (hasVideo) {
                val videoTarget = if (hasAudio) tempVideoFile else outFile
                val videoEndPct = if (hasAudio) 72 else 98
                val videoRes = transcodeVideoTrackToMp4(
                    normalizedUri = normalizedUri,
                    videoTrackIdx = probe.videoTrackIndex,
                    startUs = startUs,
                    endUs = endUs,
                    outFile = videoTarget,
                    orientationHint = if (hasAudio) 0 else probe.rotation,
                    maxHeight = maxHeight,
                    videoBitrateMbps = videoBitrateMbps,
                    targetFpsOverride = targetFpsOverride,
                    cancelFlag = cancelFlag,
                    reporter = reporter,
                    progressStart = 2,
                    progressEnd = videoEndPct
                )
                if (videoRes == InternalResult.CANCELLED) return InternalResult.CANCELLED
                if (videoRes != InternalResult.SUCCESS || !videoTarget.exists() || videoTarget.length() <= 0L) {
                    return InternalResult.FAILED
                }
                producedVideo = true
                if (!hasAudio) {
                    return InternalResult.SUCCESS
                }
            }

            if (cancelFlag.get()) return InternalResult.CANCELLED

            // Stage 2: Audio passthrough remux or PCM->AAC transcode
            if (hasAudio) {
                val audioTarget = if (producedVideo) tempAudioFile else outFile
                val audioStartPct = if (producedVideo) 72 else 2
                val audioEndPct = if (producedVideo) 92 else 98
                val audioSpanUs = (endUs - startUs).coerceAtLeast(1L)

                var audioRes = InternalResult.FAILED
                if (probe.isAudioMp4Compatible()) {
                    audioRes = remuxSingleAudioTrack(
                        normalizedUri = normalizedUri,
                        audioTrackIdx = probe.audioTrackIndex,
                        startUs = startUs,
                        endUs = endUs,
                        totalDurationUs = audioSpanUs,
                        outFile = audioTarget,
                        cancelFlag = cancelFlag,
                        reporter = reporter,
                        progressStart = audioStartPct,
                        progressEnd = audioEndPct
                    )
                }
                if (audioRes == InternalResult.CANCELLED) return InternalResult.CANCELLED
                if (audioRes != InternalResult.SUCCESS) {
                    safeDelete(audioTarget)
                    audioRes = transcodeAudioTrackToMp4(
                        normalizedUri = normalizedUri,
                        audioTrackIdx = probe.audioTrackIndex,
                        startUs = startUs,
                        endUs = endUs,
                        totalDurationUs = audioSpanUs,
                        outFile = audioTarget,
                        cancelFlag = cancelFlag,
                        reporter = reporter,
                        progressStart = audioStartPct,
                        progressEnd = audioEndPct
                    )
                }
                if (audioRes == InternalResult.CANCELLED) return InternalResult.CANCELLED
                producedAudio = (audioRes == InternalResult.SUCCESS && audioTarget.exists() && audioTarget.length() > 0L)
                if (!producedVideo) {
                    return if (producedAudio) InternalResult.SUCCESS else InternalResult.FAILED
                }
            }

            if (cancelFlag.get()) return InternalResult.CANCELLED

            // Stage 3: Combine transcoded video + audio into final MP4
            reporter.emit(94, "muxing", force = true)
            if (producedVideo && producedAudio) {
                val merged = mergeSingleTrackMp4s(
                    videoFile = tempVideoFile,
                    audioFile = tempAudioFile,
                    outFile = outFile,
                    orientationHint = probe.rotation,
                    cancelFlag = cancelFlag
                )
                if (merged == InternalResult.CANCELLED) return InternalResult.CANCELLED
                if (merged == InternalResult.SUCCESS && outFile.exists() && outFile.length() > 0L) {
                    return InternalResult.SUCCESS
                }
            }

            // Graceful fallback: if audio codec was unsupported (e.g. DTS/AC3 without decoder),
            // preserve the transcoded video track rather than failing the entire clip export.
            if (producedVideo && tempVideoFile.exists() && tempVideoFile.length() > 0L) {
                val copied = remuxSingleVideoWithOrientation(
                    videoFile = tempVideoFile,
                    outFile = outFile,
                    orientationHint = probe.rotation
                )
                if (copied && outFile.exists() && outFile.length() > 0L) {
                    return InternalResult.SUCCESS
                }
            }
            InternalResult.FAILED
        } catch (_: Throwable) {
            InternalResult.FAILED
        } finally {
            safeDeleteRecursively(workDir)
        }
    }

    private fun transcodeVideoTrackToMp4(
        normalizedUri: String,
        videoTrackIdx: Int,
        startUs: Long,
        endUs: Long,
        outFile: File,
        orientationHint: Int,
        maxHeight: Int,
        videoBitrateMbps: Double,
        targetFpsOverride: Int,
        cancelFlag: AtomicBoolean,
        reporter: ProgressReporter,
        progressStart: Int,
        progressEnd: Int
    ): InternalResult {
        val extractor = MediaExtractor()
        var decoder: MediaCodec? = null
        var encoder: MediaCodec? = null
        var muxer: MediaMuxer? = null
        var muxerStarted = false
        var muxerStopped = false
        return try {
            setExtractorDataSource(extractor, normalizedUri)
            val srcFormat = extractor.getTrackFormat(videoTrackIdx)
            val srcMime = srcFormat.getString(MediaFormat.KEY_MIME) ?: return InternalResult.FAILED
            val srcWidth = srcFormat.getInteger(MediaFormat.KEY_WIDTH)
            val srcHeight = srcFormat.getInteger(MediaFormat.KEY_HEIGHT)
            val srcRotation = if (srcFormat.containsKey(MediaFormat.KEY_ROTATION)) {
                srcFormat.getInteger(MediaFormat.KEY_ROTATION)
            } else {
                0
            }
            val srcFps = runCatching { srcFormat.getInteger(MediaFormat.KEY_FRAME_RATE) }
                .getOrElse {
                    runCatching { srcFormat.getFloat(MediaFormat.KEY_FRAME_RATE).roundToInt() }
                        .getOrDefault(30)
                }
                .coerceIn(15, 60)

            val (targetW, targetH) = computeTargetDimensions(srcWidth, srcHeight, srcRotation, maxHeight)
            val targetFps = if (targetFpsOverride > 0) targetFpsOverride.coerceIn(10, 60) else srcFps
            val minFrameGapUs = if (targetFpsOverride > 0) {
                (1_000_000L / targetFps) * 9L / 10L
            } else {
                0L
            }
            val targetBitrate = computeTargetBitrate(targetW, targetH, videoBitrateMbps)

            val encFormat = MediaFormat.createVideoFormat(
                MediaFormat.MIMETYPE_VIDEO_AVC,
                targetW,
                targetH
            ).apply {
                setInteger(
                    MediaFormat.KEY_COLOR_FORMAT,
                    MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible
                )
                setInteger(MediaFormat.KEY_BIT_RATE, targetBitrate)
                setInteger(MediaFormat.KEY_FRAME_RATE, targetFps)
                setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 2)
            }

            encoder = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC).apply {
                configure(encFormat, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
                start()
            }
            decoder = MediaCodec.createDecoderByType(srcMime).apply {
                configure(srcFormat, null, null, 0)
                start()
            }

            extractor.selectTrack(videoTrackIdx)
            extractor.seekTo(startUs, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)

            muxer = MediaMuxer(outFile.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            if (orientationHint != 0) {
                muxer.setOrientationHint(orientationHint)
            }

            val decInfo = MediaCodec.BufferInfo()
            val encInfo = MediaCodec.BufferInfo()
            var extractorDone = false
            var decoderDone = false
            var encoderDone = false
            var encoderEosSent = false
            var muxerTrackIdx = -1
            var wroteAny = false
            var basePtsUs = -1L
            var lastEncodedPtsUs = -1L
            var lastMuxedPtsUs = -1L
            var idleLoops = 0
            val spanUs = (endUs - startUs).coerceAtLeast(1L)

            while (!encoderDone) {
                if (cancelFlag.get()) return InternalResult.CANCELLED
                var progressed = false

                // 1. Feed compressed samples into decoder
                if (!extractorDone) {
                    val inIdx = decoder.dequeueInputBuffer(TIMEOUT_US)
                    if (inIdx >= 0) {
                        progressed = true
                        val inBuf = decoder.getInputBuffer(inIdx)
                        if (inBuf != null) {
                            inBuf.clear()
                            val sampleSize = extractor.readSampleData(inBuf, 0)
                            val sampleTime = extractor.sampleTime
                            if (sampleSize < 0 || sampleTime > endUs + 500_000L) {
                                decoder.queueInputBuffer(
                                    inIdx, 0, 0, 0L, MediaCodec.BUFFER_FLAG_END_OF_STREAM
                                )
                                extractorDone = true
                            } else {
                                val flags = if ((extractor.sampleFlags and MediaExtractor.SAMPLE_FLAG_SYNC) != 0) {
                                    MediaCodec.BUFFER_FLAG_KEY_FRAME
                                } else {
                                    0
                                }
                                decoder.queueInputBuffer(inIdx, 0, sampleSize, sampleTime.coerceAtLeast(0L), flags)
                                if (!extractor.advance()) {
                                    extractorDone = true
                                }
                            }
                        }
                    }
                }

                // 2. Drain decoded YUV frames and feed into H.264 encoder
                if (!decoderDone) {
                    val outIdx = decoder.dequeueOutputBuffer(decInfo, TIMEOUT_US)
                    when {
                        outIdx >= 0 -> {
                            progressed = true
                            val isEos = (decInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0
                            val ptsUs = decInfo.presentationTimeUs
                            val inWindow = decInfo.size > 0 && ptsUs >= startUs && ptsUs <= endUs
                            val passesFps = minFrameGapUs <= 0L ||
                                lastEncodedPtsUs < 0L ||
                                (ptsUs - lastEncodedPtsUs) >= minFrameGapUs

                            if (inWindow && passesFps) {
                                val srcImage = runCatching { decoder.getOutputImage(outIdx) }.getOrNull()
                                if (srcImage != null) {
                                    try {
                                        if (basePtsUs < 0L) basePtsUs = ptsUs
                                        val relPtsUs = (ptsUs - basePtsUs).coerceAtLeast(0L)
                                        val queued = feedImageToEncoder(
                                            encoder = encoder,
                                            srcImage = srcImage,
                                            presentationTimeUs = relPtsUs,
                                            cancelFlag = cancelFlag
                                        )
                                        if (queued == InternalResult.CANCELLED) {
                                            return InternalResult.CANCELLED
                                        }
                                        if (queued == InternalResult.SUCCESS) {
                                            lastEncodedPtsUs = ptsUs
                                        }
                                    } finally {
                                        srcImage.close()
                                    }
                                }
                            }
                            decoder.releaseOutputBuffer(outIdx, false)

                            if (ptsUs >= startUs) {
                                val frac = ((ptsUs - startUs).coerceIn(0L, spanUs).toDouble() / spanUs)
                                val pct = progressStart + ((progressEnd - progressStart) * frac).roundToInt()
                                reporter.emit(pct.coerceIn(progressStart, progressEnd), "transcoding")
                            }

                            if (isEos || ptsUs > endUs) {
                                decoderDone = true
                            }
                        }
                        outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> progressed = true
                    }
                }

                if (decoderDone && !encoderEosSent) {
                    val encInIdx = encoder.dequeueInputBuffer(TIMEOUT_US)
                    if (encInIdx >= 0) {
                        encoder.queueInputBuffer(
                            encInIdx, 0, 0, 0L, MediaCodec.BUFFER_FLAG_END_OF_STREAM
                        )
                        encoderEosSent = true
                        progressed = true
                    }
                }

                // 3. Drain encoded H.264 NAL units into muxer
                var draining = true
                while (draining) {
                    val encOutIdx = encoder.dequeueOutputBuffer(encInfo, if (encoderEosSent) TIMEOUT_US else 0L)
                    when {
                        encOutIdx == MediaCodec.INFO_TRY_AGAIN_LATER -> draining = false
                        encOutIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                            progressed = true
                            if (!muxerStarted) {
                                muxerTrackIdx = muxer.addTrack(encoder.outputFormat)
                                muxer.start()
                                muxerStarted = true
                            }
                        }
                        encOutIdx >= 0 -> {
                            progressed = true
                            val encodedBuf = encoder.getOutputBuffer(encOutIdx)
                            val isConfig = (encInfo.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) != 0
                            if (!isConfig && encInfo.size > 0 && muxerStarted && encodedBuf != null) {
                                encodedBuf.position(encInfo.offset)
                                encodedBuf.limit(encInfo.offset + encInfo.size)
                                if (encInfo.presentationTimeUs == lastMuxedPtsUs) {
                                    encInfo.presentationTimeUs = lastMuxedPtsUs + 1L
                                }
                                lastMuxedPtsUs = encInfo.presentationTimeUs
                                muxer.writeSampleData(muxerTrackIdx, encodedBuf, encInfo)
                                wroteAny = true
                            }
                            encoder.releaseOutputBuffer(encOutIdx, false)
                            if ((encInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                                encoderDone = true
                                draining = false
                            }
                        }
                        else -> draining = false
                    }
                }

                if (progressed) {
                    idleLoops = 0
                } else {
                    idleLoops++
                    if (encoderEosSent && idleLoops > 250) break
                    if (idleLoops > 1000) break
                }
            }

            if (cancelFlag.get()) return InternalResult.CANCELLED
            if (muxerStarted) {
                muxer.stop()
                muxerStopped = true
            }
            if (wroteAny && outFile.exists() && outFile.length() > 0L) {
                InternalResult.SUCCESS
            } else {
                InternalResult.FAILED
            }
        } catch (_: Throwable) {
            InternalResult.FAILED
        } finally {
            if (muxerStarted && !muxerStopped) {
                runCatching { muxer?.stop() }
            }
            runCatching { muxer?.release() }
            runCatching { encoder?.stop() }
            runCatching { encoder?.release() }
            runCatching { decoder?.stop() }
            runCatching { decoder?.release() }
            runCatching { extractor.release() }
        }
    }

    private fun feedImageToEncoder(
        encoder: MediaCodec,
        srcImage: Image,
        presentationTimeUs: Long,
        cancelFlag: AtomicBoolean
    ): InternalResult {
        var attempts = 0
        while (attempts < 400) {
            if (cancelFlag.get()) return InternalResult.CANCELLED
            val inIdx = encoder.dequeueInputBuffer(TIMEOUT_US)
            if (inIdx >= 0) {
                val dstImage = runCatching { encoder.getInputImage(inIdx) }.getOrNull()
                if (dstImage != null) {
                    try {
                        copyAndScaleYuvImage(srcImage, dstImage)
                        val bytesWritten = dstImage.width * dstImage.height * 3 / 2
                        encoder.queueInputBuffer(inIdx, 0, bytesWritten, presentationTimeUs, 0)
                        return InternalResult.SUCCESS
                    } finally {
                        dstImage.close()
                    }
                } else {
                    val dstBuf = encoder.getInputBuffer(inIdx)
                    if (dstBuf != null) {
                        val encFormat = encoder.inputFormat
                        val targetW = encFormat.getInteger(MediaFormat.KEY_WIDTH)
                        val targetH = encFormat.getInteger(MediaFormat.KEY_HEIGHT)
                        @Suppress("DEPRECATION")
                        val defaultSemiPlanar = MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420SemiPlanar
                        val colorFmt = if (encFormat.containsKey(MediaFormat.KEY_COLOR_FORMAT)) {
                            encFormat.getInteger(MediaFormat.KEY_COLOR_FORMAT)
                        } else {
                            defaultSemiPlanar
                        }
                        @Suppress("DEPRECATION")
                        val semiPlanar = colorFmt == MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420SemiPlanar ||
                            colorFmt == MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420PackedSemiPlanar
                        val bytesWritten = copyYuvImageToBuffer(srcImage, dstBuf, targetW, targetH, semiPlanar)
                        encoder.queueInputBuffer(inIdx, 0, bytesWritten, presentationTimeUs, 0)
                        return InternalResult.SUCCESS
                    }
                    encoder.queueInputBuffer(inIdx, 0, 0, presentationTimeUs, 0)
                    return InternalResult.FAILED
                }
            }
            attempts++
        }
        return InternalResult.FAILED
    }

    /**
     * Stride-safe, planar/semi-planar agnostic YUV_420_888 copy with optional downscaling.
     */
    private fun copyAndScaleYuvImage(src: Image, dst: Image) {
        val srcW = src.width
        val srcH = src.height
        val dstW = dst.width
        val dstH = dst.height
        val srcPlanes = src.planes
        val dstPlanes = dst.planes

        for (planeIdx in 0 until 3) {
            val isLuma = (planeIdx == 0)
            val sW = if (isLuma) srcW else srcW / 2
            val sH = if (isLuma) srcH else srcH / 2
            val dW = if (isLuma) dstW else dstW / 2
            val dH = if (isLuma) dstH else dstH / 2

            val sPlane = srcPlanes[planeIdx]
            val dPlane = dstPlanes[planeIdx]
            val sBuf = sPlane.buffer
            val dBuf = dPlane.buffer
            val sRowStride = sPlane.rowStride
            val sPixStride = sPlane.pixelStride
            val dRowStride = dPlane.rowStride
            val dPixStride = dPlane.pixelStride

            if (sW == dW && sH == dH && sPixStride == 1 && dPixStride == 1) {
                val rowBytes = ByteArray(dW)
                for (y in 0 until dH) {
                    sBuf.position(y * sRowStride)
                    sBuf.get(rowBytes, 0, dW)
                    dBuf.position(y * dRowStride)
                    dBuf.put(rowBytes, 0, dW)
                }
            } else {
                for (y in 0 until dH) {
                    val sy = if (sH == dH) y else ((y.toLong() * sH) / dH).toInt().coerceIn(0, sH - 1)
                    val sRowOffset = sy * sRowStride
                    val dRowOffset = y * dRowStride
                    for (x in 0 until dW) {
                        val sx = if (sW == dW) x else ((x.toLong() * sW) / dW).toInt().coerceIn(0, sW - 1)
                        val v = sBuf.get(sRowOffset + sx * sPixStride)
                        dBuf.put(dRowOffset + x * dPixStride, v)
                    }
                }
            }
        }
    }

    private fun copyYuvImageToBuffer(
        src: Image,
        dstBuf: ByteBuffer,
        dstW: Int,
        dstH: Int,
        semiPlanar: Boolean
    ): Int {
        dstBuf.clear()
        val srcW = src.width
        val srcH = src.height
        val yPlane = src.planes[0]
        val uPlane = src.planes[1]
        val vPlane = src.planes[2]

        val yBuf = yPlane.buffer
        val uBuf = uPlane.buffer
        val vBuf = vPlane.buffer

        // Y plane
        for (y in 0 until dstH) {
            val sy = if (srcH == dstH) y else ((y.toLong() * srcH) / dstH).toInt().coerceIn(0, srcH - 1)
            val sRow = sy * yPlane.rowStride
            for (x in 0 until dstW) {
                val sx = if (srcW == dstW) x else ((x.toLong() * srcW) / dstW).toInt().coerceIn(0, srcW - 1)
                dstBuf.put(yBuf.get(sRow + sx * yPlane.pixelStride))
            }
        }

        val cSrcW = srcW / 2
        val cSrcH = srcH / 2
        val cDstW = dstW / 2
        val cDstH = dstH / 2
        if (semiPlanar) {
            // Interleaved NV12 (UVUV...)
            for (y in 0 until cDstH) {
                val sy = if (cSrcH == cDstH) y else ((y.toLong() * cSrcH) / cDstH).toInt().coerceIn(0, cSrcH - 1)
                val uRow = sy * uPlane.rowStride
                val vRow = sy * vPlane.rowStride
                for (x in 0 until cDstW) {
                    val sx = if (cSrcW == cDstW) x else ((x.toLong() * cSrcW) / cDstW).toInt().coerceIn(0, cSrcW - 1)
                    dstBuf.put(uBuf.get(uRow + sx * uPlane.pixelStride))
                    dstBuf.put(vBuf.get(vRow + sx * vPlane.pixelStride))
                }
            }
        } else {
            // Planar I420 (U then V)
            for (y in 0 until cDstH) {
                val sy = if (cSrcH == cDstH) y else ((y.toLong() * cSrcH) / cDstH).toInt().coerceIn(0, cSrcH - 1)
                val uRow = sy * uPlane.rowStride
                for (x in 0 until cDstW) {
                    val sx = if (cSrcW == cDstW) x else ((x.toLong() * cSrcW) / cDstW).toInt().coerceIn(0, cSrcW - 1)
                    dstBuf.put(uBuf.get(uRow + sx * uPlane.pixelStride))
                }
            }
            for (y in 0 until cDstH) {
                val sy = if (cSrcH == cDstH) y else ((y.toLong() * cSrcH) / cDstH).toInt().coerceIn(0, cSrcH - 1)
                val vRow = sy * vPlane.rowStride
                for (x in 0 until cDstW) {
                    val sx = if (cSrcW == cDstW) x else ((x.toLong() * cSrcW) / cDstW).toInt().coerceIn(0, cSrcW - 1)
                    dstBuf.put(vBuf.get(vRow + sx * vPlane.pixelStride))
                }
            }
        }
        return dstBuf.position()
    }

    private fun remuxSingleAudioTrack(
        normalizedUri: String,
        audioTrackIdx: Int,
        startUs: Long,
        endUs: Long,
        totalDurationUs: Long,
        outFile: File,
        cancelFlag: AtomicBoolean,
        reporter: ProgressReporter,
        progressStart: Int,
        progressEnd: Int
    ): InternalResult {
        val extractor = MediaExtractor()
        var muxer: MediaMuxer? = null
        var muxerStarted = false
        var muxerStopped = false
        return try {
            setExtractorDataSource(extractor, normalizedUri)
            val audioFmt = extractor.getTrackFormat(audioTrackIdx)
            val maxSize = if (audioFmt.containsKey(MediaFormat.KEY_MAX_INPUT_SIZE)) {
                audioFmt.getInteger(MediaFormat.KEY_MAX_INPUT_SIZE).coerceAtLeast(1024 * 1024)
            } else {
                1024 * 1024
            }
            outFile.parentFile?.mkdirs()
            if (outFile.exists()) outFile.delete()

            muxer = MediaMuxer(outFile.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            val dstTrack = muxer.addTrack(audioFmt)
            extractor.selectTrack(audioTrackIdx)
            if (startUs > 0L) {
                extractor.seekTo(startUs, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)
            }
            muxer.start()
            muxerStarted = true

            val buffer = ByteBuffer.allocate(maxSize)
            val info = MediaCodec.BufferInfo()
            val spanUs = (if (endUs < Long.MAX_VALUE) endUs - startUs else totalDurationUs).coerceAtLeast(1L)
            var basePtsUs = -1L
            var lastPtsUs = -1L
            var wroteAny = false

            while (true) {
                if (cancelFlag.get()) return InternalResult.CANCELLED
                if (extractor.sampleTrackIndex != audioTrackIdx) {
                    if (!extractor.advance()) break
                    continue
                }
                val ptsUs = extractor.sampleTime
                if (ptsUs < 0L) {
                    if (!extractor.advance()) break
                    continue
                }
                if (ptsUs > endUs) break
                if (ptsUs < startUs) {
                    if (!extractor.advance()) break
                    continue
                }
                buffer.clear()
                val sampleSize = extractor.readSampleData(buffer, 0)
                if (sampleSize < 0) break

                if (basePtsUs < 0L) basePtsUs = ptsUs
                val monotonicPts = maxOf((ptsUs - basePtsUs).coerceAtLeast(0L), lastPtsUs + 1L)
                lastPtsUs = monotonicPts
                info.offset = 0
                info.size = sampleSize
                info.presentationTimeUs = monotonicPts
                info.flags = if ((extractor.sampleFlags and MediaExtractor.SAMPLE_FLAG_SYNC) != 0) {
                    MediaCodec.BUFFER_FLAG_KEY_FRAME
                } else {
                    0
                }
                muxer.writeSampleData(dstTrack, buffer, info)
                wroteAny = true

                val frac = ((ptsUs - startUs).coerceIn(0L, spanUs).toDouble() / spanUs)
                val pct = progressStart + ((progressEnd - progressStart) * frac).roundToInt()
                reporter.emit(pct.coerceIn(progressStart, progressEnd), "processing_audio")

                if (!extractor.advance()) break
            }

            if (cancelFlag.get()) return InternalResult.CANCELLED
            muxer.stop()
            muxerStopped = true
            if (wroteAny && outFile.exists() && outFile.length() > 0L) {
                InternalResult.SUCCESS
            } else {
                InternalResult.FAILED
            }
        } catch (_: Throwable) {
            InternalResult.FAILED
        } finally {
            if (muxerStarted && !muxerStopped) {
                runCatching { muxer?.stop() }
            }
            runCatching { muxer?.release() }
            runCatching { extractor.release() }
        }
    }

    private fun transcodeAudioTrackToMp4(
        normalizedUri: String,
        audioTrackIdx: Int,
        startUs: Long,
        endUs: Long,
        totalDurationUs: Long,
        outFile: File,
        cancelFlag: AtomicBoolean,
        reporter: ProgressReporter,
        progressStart: Int,
        progressEnd: Int
    ): InternalResult {
        val extractor = MediaExtractor()
        var decoder: MediaCodec? = null
        var encoder: MediaCodec? = null
        var muxer: MediaMuxer? = null
        var muxerStarted = false
        var muxerStopped = false
        return try {
            setExtractorDataSource(extractor, normalizedUri)
            val srcFormat = extractor.getTrackFormat(audioTrackIdx)
            val srcMime = srcFormat.getString(MediaFormat.KEY_MIME) ?: return InternalResult.FAILED
            var sampleRate = runCatching { srcFormat.getInteger(MediaFormat.KEY_SAMPLE_RATE) }
                .getOrDefault(48_000)
                .coerceIn(8_000, 96_000)
            var channelCount = runCatching { srcFormat.getInteger(MediaFormat.KEY_CHANNEL_COUNT) }
                .getOrDefault(2)
                .coerceIn(1, 2)

            decoder = MediaCodec.createDecoderByType(srcMime).apply {
                configure(srcFormat, null, null, 0)
                start()
            }
            extractor.selectTrack(audioTrackIdx)
            if (startUs > 0L) {
                extractor.seekTo(startUs, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)
            }

            outFile.parentFile?.mkdirs()
            if (outFile.exists()) outFile.delete()
            muxer = MediaMuxer(outFile.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)

            val decInfo = MediaCodec.BufferInfo()
            val encInfo = MediaCodec.BufferInfo()
            val spanUs = (if (endUs < Long.MAX_VALUE) endUs - startUs else totalDurationUs).coerceAtLeast(1L)

            var extractorDone = false
            var decoderDone = false
            var encoderDone = false
            var encoderEosSent = false
            var muxerTrackIdx = -1
            var wroteAny = false
            var totalSamplesEncoded = 0L
            var lastMuxedPtsUs = -1L
            var idleLoops = 0

            fun ensureAudioEncoderStarted(): MediaCodec {
                encoder?.let { return it }
                val bitrate = if (channelCount >= 2 && sampleRate >= 44_100) 160_000 else 128_000
                val aacFmt = MediaFormat.createAudioFormat(
                    MediaFormat.MIMETYPE_AUDIO_AAC,
                    sampleRate,
                    channelCount
                ).apply {
                    setInteger(MediaFormat.KEY_AAC_PROFILE, MediaCodecInfo.CodecProfileLevel.AACObjectLC)
                    setInteger(MediaFormat.KEY_BIT_RATE, bitrate)
                    setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, 64 * 1024)
                }
                val created = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC).apply {
                    configure(aacFmt, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
                    start()
                }
                encoder = created
                return created
            }

            fun drainAudioEncoder(blocking: Boolean): Boolean {
                val enc = encoder ?: return false
                var anyProgress = false
                while (true) {
                    val outIdx = enc.dequeueOutputBuffer(encInfo, if (blocking) TIMEOUT_US else 0L)
                    when {
                        outIdx == MediaCodec.INFO_TRY_AGAIN_LATER -> break
                        outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                            anyProgress = true
                            if (!muxerStarted) {
                                muxerTrackIdx = muxer.addTrack(enc.outputFormat)
                                muxer.start()
                                muxerStarted = true
                            }
                        }
                        outIdx >= 0 -> {
                            anyProgress = true
                            val outBuf = enc.getOutputBuffer(outIdx)
                            val isConfig = (encInfo.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG) != 0
                            if (!isConfig && encInfo.size > 0 && muxerStarted && outBuf != null) {
                                outBuf.position(encInfo.offset)
                                outBuf.limit(encInfo.offset + encInfo.size)
                                val pts = maxOf(encInfo.presentationTimeUs.coerceAtLeast(0L), lastMuxedPtsUs + 1L)
                                lastMuxedPtsUs = pts
                                encInfo.presentationTimeUs = pts
                                muxer.writeSampleData(muxerTrackIdx, outBuf, encInfo)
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
                return anyProgress
            }

            while (!encoderDone) {
                if (cancelFlag.get()) return InternalResult.CANCELLED
                var progressed = false

                // 1. Feed compressed audio to decoder
                if (!extractorDone) {
                    val inIdx = decoder.dequeueInputBuffer(TIMEOUT_US)
                    if (inIdx >= 0) {
                        progressed = true
                        val inBuf = decoder.getInputBuffer(inIdx)
                        if (inBuf != null) {
                            inBuf.clear()
                            val sampleSize = extractor.readSampleData(inBuf, 0)
                            val sampleTime = extractor.sampleTime
                            if (sampleSize < 0 || (endUs < Long.MAX_VALUE && sampleTime > endUs + 200_000L)) {
                                decoder.queueInputBuffer(
                                    inIdx, 0, 0, 0L, MediaCodec.BUFFER_FLAG_END_OF_STREAM
                                )
                                extractorDone = true
                            } else {
                                decoder.queueInputBuffer(inIdx, 0, sampleSize, sampleTime.coerceAtLeast(0L), 0)
                                if (!extractor.advance()) {
                                    extractorDone = true
                                }
                            }
                        }
                    }
                }

                // 2. Drain decoded PCM and feed AAC encoder in buffer-sized chunks
                if (!decoderDone) {
                    val outIdx = decoder.dequeueOutputBuffer(decInfo, TIMEOUT_US)
                    when {
                        outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                            progressed = true
                            val outFmt = decoder.outputFormat
                            if (outFmt.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
                                sampleRate = outFmt.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                                    .coerceIn(8_000, 96_000)
                            }
                            if (outFmt.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
                                channelCount = outFmt.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                                    .coerceIn(1, 2)
                            }
                        }
                        outIdx >= 0 -> {
                            progressed = true
                            val isEos = (decInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0
                            val ptsUs = decInfo.presentationTimeUs
                            val pcmBuf = decoder.getOutputBuffer(outIdx)
                            if (pcmBuf != null && decInfo.size > 0 && ptsUs >= startUs && ptsUs <= endUs) {
                                val enc = ensureAudioEncoderStarted()
                                val bytesPerFrame = (channelCount * 2).coerceAtLeast(2)
                                val pcmBytes = ByteArray(decInfo.size)
                                pcmBuf.position(decInfo.offset)
                                pcmBuf.get(pcmBytes, 0, decInfo.size)
                                var offset = 0
                                while (offset < pcmBytes.size && !cancelFlag.get()) {
                                    drainAudioEncoder(false)
                                    val encInIdx = enc.dequeueInputBuffer(TIMEOUT_US)
                                    if (encInIdx >= 0) {
                                        val encInBuf = enc.getInputBuffer(encInIdx)
                                        if (encInBuf != null) {
                                            encInBuf.clear()
                                            val chunk = min(encInBuf.remaining(), pcmBytes.size - offset)
                                            encInBuf.put(pcmBytes, offset, chunk)
                                            val chunkPtsUs = (totalSamplesEncoded * 1_000_000L) / sampleRate
                                            enc.queueInputBuffer(encInIdx, 0, chunk, chunkPtsUs, 0)
                                            totalSamplesEncoded += chunk / bytesPerFrame
                                            offset += chunk
                                        }
                                    }
                                }
                            }
                            decoder.releaseOutputBuffer(outIdx, false)

                            if (ptsUs >= startUs) {
                                val frac = ((ptsUs - startUs).coerceIn(0L, spanUs).toDouble() / spanUs)
                                val pct = progressStart + ((progressEnd - progressStart) * frac).roundToInt()
                                reporter.emit(pct.coerceIn(progressStart, progressEnd), "transcoding_audio")
                            }

                            if (isEos || (endUs < Long.MAX_VALUE && ptsUs > endUs)) {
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
                        val encInIdx = enc.dequeueInputBuffer(TIMEOUT_US)
                        if (encInIdx >= 0) {
                            enc.queueInputBuffer(
                                encInIdx, 0, 0, 0L, MediaCodec.BUFFER_FLAG_END_OF_STREAM
                            )
                            encoderEosSent = true
                            progressed = true
                        }
                    }
                }

                if (drainAudioEncoder(encoderEosSent)) {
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

            if (cancelFlag.get()) return InternalResult.CANCELLED
            if (muxerStarted) {
                muxer.stop()
                muxerStopped = true
            }
            if (wroteAny && outFile.exists() && outFile.length() > 0L) {
                InternalResult.SUCCESS
            } else {
                InternalResult.FAILED
            }
        } catch (_: Throwable) {
            InternalResult.FAILED
        } finally {
            if (muxerStarted && !muxerStopped) {
                runCatching { muxer?.stop() }
            }
            runCatching { muxer?.release() }
            runCatching { encoder?.stop() }
            runCatching { encoder?.release() }
            runCatching { decoder?.stop() }
            runCatching { decoder?.release() }
            runCatching { extractor.release() }
        }
    }

    private fun mergeSingleTrackMp4s(
        videoFile: File,
        audioFile: File,
        outFile: File,
        orientationHint: Int,
        cancelFlag: AtomicBoolean
    ): InternalResult {
        val vExt = MediaExtractor()
        val aExt = MediaExtractor()
        var muxer: MediaMuxer? = null
        var muxerStarted = false
        var muxerStopped = false
        return try {
            vExt.setDataSource(videoFile.absolutePath)
            aExt.setDataSource(audioFile.absolutePath)
            if (vExt.trackCount < 1 || aExt.trackCount < 1) return InternalResult.FAILED

            val vFmt = vExt.getTrackFormat(0)
            val aFmt = aExt.getTrackFormat(0)
            outFile.parentFile?.mkdirs()
            if (outFile.exists()) outFile.delete()

            muxer = MediaMuxer(outFile.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            if (orientationHint != 0) muxer.setOrientationHint(orientationHint)

            val vDst = muxer.addTrack(vFmt)
            val aDst = muxer.addTrack(aFmt)
            vExt.selectTrack(0)
            aExt.selectTrack(0)
            muxer.start()
            muxerStarted = true

            val buf = ByteBuffer.allocate(2 * 1024 * 1024)
            val info = MediaCodec.BufferInfo()

            if (!copyExtractorTrack(vExt, 0, muxer, vDst, buf, info, cancelFlag)) {
                return if (cancelFlag.get()) InternalResult.CANCELLED else InternalResult.FAILED
            }
            if (!copyExtractorTrack(aExt, 0, muxer, aDst, buf, info, cancelFlag)) {
                return if (cancelFlag.get()) InternalResult.CANCELLED else InternalResult.FAILED
            }

            muxer.stop()
            muxerStopped = true
            InternalResult.SUCCESS
        } catch (_: Throwable) {
            InternalResult.FAILED
        } finally {
            if (muxerStarted && !muxerStopped) runCatching { muxer?.stop() }
            runCatching { muxer?.release() }
            runCatching { vExt.release() }
            runCatching { aExt.release() }
        }
    }

    private fun remuxSingleVideoWithOrientation(
        videoFile: File,
        outFile: File,
        orientationHint: Int
    ): Boolean {
        if (orientationHint == 0) {
            return runCatching {
                outFile.parentFile?.mkdirs()
                if (outFile.exists()) outFile.delete()
                videoFile.copyTo(outFile, overwrite = true)
                true
            }.getOrDefault(false)
        }
        val ext = MediaExtractor()
        var muxer: MediaMuxer? = null
        var muxerStarted = false
        var muxerStopped = false
        return try {
            ext.setDataSource(videoFile.absolutePath)
            if (ext.trackCount < 1) return false
            val fmt = ext.getTrackFormat(0)
            outFile.parentFile?.mkdirs()
            if (outFile.exists()) outFile.delete()
            muxer = MediaMuxer(outFile.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            muxer.setOrientationHint(orientationHint)
            val dst = muxer.addTrack(fmt)
            ext.selectTrack(0)
            muxer.start()
            muxerStarted = true
            val buf = ByteBuffer.allocate(2 * 1024 * 1024)
            val info = MediaCodec.BufferInfo()
            val ok = copyExtractorTrack(ext, 0, muxer, dst, buf, info, AtomicBoolean(false))
            muxer.stop()
            muxerStopped = true
            ok
        } catch (_: Throwable) {
            false
        } finally {
            if (muxerStarted && !muxerStopped) runCatching { muxer?.stop() }
            runCatching { muxer?.release() }
            runCatching { ext.release() }
        }
    }

    private fun copyExtractorTrack(
        extractor: MediaExtractor,
        srcTrack: Int,
        muxer: MediaMuxer,
        dstTrack: Int,
        buf: ByteBuffer,
        info: MediaCodec.BufferInfo,
        cancelFlag: AtomicBoolean
    ): Boolean {
        var wroteAny = false
        while (true) {
            if (cancelFlag.get()) return false
            if (extractor.sampleTrackIndex != srcTrack) {
                if (!extractor.advance()) break
                continue
            }
            buf.clear()
            val size = extractor.readSampleData(buf, 0)
            if (size < 0) break
            val pts = extractor.sampleTime
            if (pts >= 0L) {
                info.offset = 0
                info.size = size
                info.presentationTimeUs = pts
                info.flags = if ((extractor.sampleFlags and MediaExtractor.SAMPLE_FLAG_SYNC) != 0) {
                    MediaCodec.BUFFER_FLAG_KEY_FRAME
                } else {
                    0
                }
                muxer.writeSampleData(dstTrack, buf, info)
                wroteAny = true
            }
            if (!extractor.advance()) break
        }
        return wroteAny
    }

    // -------------------------------------------------------------------------
    // Helpers
    // -------------------------------------------------------------------------

    private fun probeTracks(normalizedUri: String): MediaProbe? {
        val extractor = MediaExtractor()
        return try {
            setExtractorDataSource(extractor, normalizedUri)
            var videoIdx = -1
            var videoMime = ""
            var videoDurationUs = 0L
            var rotation = 0
            var audioIdx = -1
            var audioMime = ""
            var audioDurationUs = 0L

            for (i in 0 until extractor.trackCount) {
                val fmt = extractor.getTrackFormat(i)
                val mime = fmt.getString(MediaFormat.KEY_MIME).orEmpty()
                if (mime.startsWith("video/") && videoIdx < 0) {
                    videoIdx = i
                    videoMime = mime
                    if (fmt.containsKey(MediaFormat.KEY_DURATION)) {
                        videoDurationUs = fmt.getLong(MediaFormat.KEY_DURATION)
                    }
                    if (fmt.containsKey(MediaFormat.KEY_ROTATION)) {
                        rotation = fmt.getInteger(MediaFormat.KEY_ROTATION)
                    }
                } else if (mime.startsWith("audio/") && audioIdx < 0) {
                    audioIdx = i
                    audioMime = mime
                    if (fmt.containsKey(MediaFormat.KEY_DURATION)) {
                        audioDurationUs = fmt.getLong(MediaFormat.KEY_DURATION)
                    }
                }
            }
            if (videoIdx < 0 && audioIdx < 0) null
            else MediaProbe(
                videoTrackIndex = videoIdx,
                videoMime = videoMime,
                videoDurationUs = videoDurationUs,
                rotation = rotation,
                audioTrackIndex = audioIdx,
                audioMime = audioMime,
                audioDurationUs = audioDurationUs
            )
        } catch (_: Throwable) {
            null
        } finally {
            runCatching { extractor.release() }
        }
    }

    private fun computeTargetDimensions(
        srcW: Int,
        srcH: Int,
        rotation: Int,
        maxHeight: Int
    ): Pair<Int, Int> {
        val safeSrcW = srcW.coerceAtLeast(16)
        val safeSrcH = srcH.coerceAtLeast(16)
        if (maxHeight <= 0) {
            return makeEven(safeSrcW) to makeEven(safeSrcH)
        }
        val rotated = (rotation == 90 || rotation == 270)
        val displayHeight = if (rotated) safeSrcW else safeSrcH
        if (displayHeight <= maxHeight) {
            return makeEven(safeSrcW) to makeEven(safeSrcH)
        }
        val scale = maxHeight.toDouble() / displayHeight.toDouble()
        val w = makeEven((safeSrcW * scale).roundToInt())
        val h = makeEven((safeSrcH * scale).roundToInt())
        return w to h
    }

    private fun makeEven(value: Int): Int = max(16, (value / 2) * 2)

    private fun computeTargetBitrate(width: Int, height: Int, bitrateMbps: Double): Int {
        if (bitrateMbps > 0.0) {
            return (bitrateMbps * 1_000_000.0).roundToInt().coerceIn(500_000, 35_000_000)
        }
        val pixels = width.toLong() * height.toLong()
        return when {
            pixels >= 1920L * 1080L -> 8_000_000
            pixels >= 1280L * 720L -> 4_500_000
            pixels >= 854L * 480L -> 2_200_000
            else -> 1_200_000
        }
    }

    private fun decodeScaledFrame(
        retriever: MediaMetadataRetriever,
        timeUs: Long,
        maxWidth: Int
    ): Bitmap? {
        val raw = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            retriever.getScaledFrameAtTime(
                timeUs,
                MediaMetadataRetriever.OPTION_CLOSEST,
                maxWidth,
                maxWidth
            ) ?: retriever.getScaledFrameAtTime(
                timeUs,
                MediaMetadataRetriever.OPTION_CLOSEST_SYNC,
                maxWidth,
                maxWidth
            )
        } else {
            val full = retriever.getFrameAtTime(timeUs, MediaMetadataRetriever.OPTION_CLOSEST)
                ?: retriever.getFrameAtTime(timeUs, MediaMetadataRetriever.OPTION_CLOSEST_SYNC)
            if (full != null && (full.width > maxWidth || full.height > maxWidth)) {
                val scale = min(maxWidth.toFloat() / full.width, maxWidth.toFloat() / full.height)
                val sw = (full.width * scale).roundToInt().coerceAtLeast(2)
                val sh = (full.height * scale).roundToInt().coerceAtLeast(2)
                val scaled = Bitmap.createScaledBitmap(full, sw, sh, true)
                full.recycle()
                scaled
            } else {
                full
            }
        }
        return raw
    }

    private fun saveVideoToMovies(tempFile: File, rawName: String): String? {
        val base = UriSafetyGuard.sanitizeFileName(rawName.substringBeforeLast('.')).ifBlank { "oh_clip" }
        val ext = "mp4"
        val safeName = "$base.$ext"
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val resolver = context.contentResolver
            val values = ContentValues().apply {
                put(MediaStore.Video.Media.DISPLAY_NAME, safeName)
                put(MediaStore.Video.Media.MIME_TYPE, "video/mp4")
                put(MediaStore.Video.Media.RELATIVE_PATH, "${Environment.DIRECTORY_MOVIES}/OH Player")
                put(MediaStore.Video.Media.IS_PENDING, 1)
            }
            val inserted = resolver.insert(MediaStore.Video.Media.EXTERNAL_CONTENT_URI, values)
            if (inserted != null) {
                val copied = runCatching {
                    resolver.openOutputStream(inserted)?.use { out ->
                        tempFile.inputStream().use { inp -> inp.copyTo(out) }
                    }
                    values.clear()
                    values.put(MediaStore.Video.Media.IS_PENDING, 0)
                    resolver.update(inserted, values, null, null)
                    true
                }.getOrDefault(false)
                if (copied) inserted.toString() else {
                    runCatching { resolver.delete(inserted, null, null) }
                    null
                }
            } else null
        } else {
            val dir = context.getExternalFilesDir(Environment.DIRECTORY_MOVIES) ?: context.cacheDir
            val folder = File(dir, "OH Player").apply { mkdirs() }
            val destFile = resolveUniqueFile(folder, base, ext)
            tempFile.copyTo(destFile, overwrite = true)
            MediaScannerConnection.scanFile(context, arrayOf(destFile.absolutePath), arrayOf("video/mp4"), null)
            destFile.absolutePath
        }
    }

    private fun saveGifToPictures(tempFile: File, rawName: String): String? {
        val base = UriSafetyGuard.sanitizeFileName(rawName.substringBeforeLast('.')).ifBlank { "oh_clip" }
        val ext = "gif"
        val safeName = "$base.$ext"
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val resolver = context.contentResolver
            val values = ContentValues().apply {
                put(MediaStore.Images.Media.DISPLAY_NAME, safeName)
                put(MediaStore.Images.Media.MIME_TYPE, "image/gif")
                put(MediaStore.Images.Media.RELATIVE_PATH, "${Environment.DIRECTORY_PICTURES}/OH Player")
                put(MediaStore.Images.Media.IS_PENDING, 1)
            }
            val inserted = resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
            if (inserted != null) {
                val copied = runCatching {
                    resolver.openOutputStream(inserted)?.use { out ->
                        tempFile.inputStream().use { inp -> inp.copyTo(out) }
                    }
                    values.clear()
                    values.put(MediaStore.Images.Media.IS_PENDING, 0)
                    resolver.update(inserted, values, null, null)
                    true
                }.getOrDefault(false)
                if (copied) inserted.toString() else {
                    runCatching { resolver.delete(inserted, null, null) }
                    null
                }
            } else null
        } else {
            val dir = context.getExternalFilesDir(Environment.DIRECTORY_PICTURES) ?: context.cacheDir
            val folder = File(dir, "OH Player").apply { mkdirs() }
            val destFile = resolveUniqueFile(folder, base, ext)
            tempFile.copyTo(destFile, overwrite = true)
            MediaScannerConnection.scanFile(context, arrayOf(destFile.absolutePath), arrayOf("image/gif"), null)
            destFile.absolutePath
        }
    }

    private fun resolveUniqueFile(dir: File, baseName: String, ext: String): File {
        var dest = File(dir, "$baseName.$ext")
        var counter = 1
        while (dest.exists() && counter < 1000) {
            dest = File(dir, "$baseName ($counter).$ext")
            counter++
        }
        return dest
    }

    private fun verifyOutputPlayable(file: File): Boolean {
        if (!file.exists() || file.length() <= 0L) return false
        val retriever = MediaMetadataRetriever()
        return try {
            retriever.setDataSource(file.absolutePath)
            val dur = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull() ?: 0L
            dur > 0L
        } catch (_: Throwable) {
            false
        } finally {
            runCatching { retriever.release() }
        }
    }

    private fun saveExtractedAudioToMusic(tempFile: File, safeName: String): String? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.Audio.Media.DISPLAY_NAME, safeName)
                put(MediaStore.Audio.Media.MIME_TYPE, "audio/mp4")
                put(MediaStore.Audio.Media.RELATIVE_PATH, "${Environment.DIRECTORY_MUSIC}/OH Player")
                put(MediaStore.Audio.Media.IS_PENDING, 1)
            }
            val resolver = context.contentResolver
            val inserted = resolver.insert(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, values)
            if (inserted != null) {
                val copied = runCatching {
                    resolver.openOutputStream(inserted)?.use { out ->
                        tempFile.inputStream().use { inp -> inp.copyTo(out) }
                    }
                    values.clear()
                    values.put(MediaStore.Audio.Media.IS_PENDING, 0)
                    resolver.update(inserted, values, null, null)
                    true
                }.getOrDefault(false)
                if (copied) {
                    inserted.toString()
                } else {
                    runCatching { resolver.delete(inserted, null, null) }
                    null
                }
            } else {
                null
            }
        } else {
            val musicDir = context.getExternalFilesDir(Environment.DIRECTORY_MUSIC) ?: context.cacheDir
            musicDir.mkdirs()
            var destFile = File(musicDir, safeName)
            var counter = 1
            val baseName = safeName.substringBeforeLast('.')
            while (destFile.exists() && counter < 100) {
                destFile = File(musicDir, "$baseName ($counter).m4a")
                counter++
            }
            tempFile.copyTo(destFile, overwrite = true)
            MediaScannerConnection.scanFile(
                context,
                arrayOf(destFile.absolutePath),
                arrayOf("audio/mp4"),
                null
            )
            destFile.absolutePath
        }
    }

    private fun normalizeReadableUri(rawUri: String): String? {
        val trimmed = rawUri.trim()
        if (trimmed.isEmpty()) return null
        val candidate = if (
            trimmed.startsWith("content://", ignoreCase = true) ||
            trimmed.startsWith("file://", ignoreCase = true)
        ) {
            trimmed
        } else {
            Uri.fromFile(File(trimmed)).toString()
        }
        return if (UriSafetyGuard.isPlayableOrReadableUri(context, candidate)) candidate else null
    }

    private fun setExtractorDataSource(extractor: MediaExtractor, normalizedUri: String) {
        if (normalizedUri.startsWith("content://", ignoreCase = true)) {
            extractor.setDataSource(context, Uri.parse(normalizedUri), null)
        } else {
            val path = Uri.parse(normalizedUri).path
                ?: throw IllegalArgumentException("Missing file path")
            extractor.setDataSource(path)
        }
    }

    private fun setRetrieverDataSource(retriever: MediaMetadataRetriever, normalizedUri: String) {
        if (normalizedUri.startsWith("content://", ignoreCase = true)) {
            retriever.setDataSource(context, Uri.parse(normalizedUri))
        } else {
            val path = Uri.parse(normalizedUri).path
                ?: throw IllegalArgumentException("Missing file path")
            retriever.setDataSource(path)
        }
    }

    private fun getExportWorkDir(subName: String): File {
        val root = File(context.cacheDir, EXPORT_CACHE_SUBDIR)
        val safeSub = UriSafetyGuard.sanitizeFileName(subName).ifBlank { "job_${System.currentTimeMillis()}" }
        val dir = File(root, safeSub)
        if (!UriSafetyGuard.isInsideCacheDir(context, dir.absolutePath)) {
            throw SecurityException("Export work directory outside cacheDir")
        }
        dir.mkdirs()
        return dir
    }

    private fun registerCancelToken(exportId: String): AtomicBoolean {
        val flag = AtomicBoolean(false)
        activeCancels[exportId] = flag
        return flag
    }

    private fun sanitizeExportId(raw: String, prefix: String): String {
        val cleaned = UriSafetyGuard.sanitizeFileName(raw).replace(" ", "_")
        return if (cleaned.isNotBlank()) cleaned else "${prefix}_${System.currentTimeMillis()}"
    }

    private fun safeDelete(file: File) {
        runCatching {
            if (file.exists() && UriSafetyGuard.isInsideCacheDir(context, file.absolutePath)) {
                file.delete()
            }
        }
    }

    private fun safeDeleteRecursively(dir: File) {
        runCatching {
            if (dir.exists() && UriSafetyGuard.isInsideCacheDir(context, dir.absolutePath)) {
                dir.deleteRecursively()
            }
        }
    }

    private fun cancelledResult(exportId: String): Map<String, Any?> = mapOf(
        "success" to false,
        "cancelled" to true,
        "exportId" to exportId,
        "errorCode" to "cancelled"
    )

    private fun errorResult(exportId: String, code: String): Map<String, Any?> = mapOf(
        "success" to false,
        "cancelled" to false,
        "exportId" to exportId,
        "errorCode" to code
    )

    private enum class InternalResult { SUCCESS, CANCELLED, FAILED }

    private data class MediaProbe(
        val videoTrackIndex: Int,
        val videoMime: String,
        val videoDurationUs: Long,
        val rotation: Int,
        val audioTrackIndex: Int,
        val audioMime: String,
        val audioDurationUs: Long
    ) {
        fun isVideoMp4Compatible(): Boolean {
            if (videoTrackIndex < 0) return true
            return videoMime.lowercase() in MP4_COMPATIBLE_VIDEO_MIMES
        }

        fun isAudioMp4Compatible(): Boolean {
            if (audioTrackIndex < 0) return true
            return audioMime.lowercase() in MP4_COMPATIBLE_AUDIO_MIMES
        }

        fun isMp4RemuxCompatible(): Boolean = isVideoMp4Compatible() && isAudioMp4Compatible()
    }

    private class ProgressReporter(
        private val context: Context,
        private val exportId: String,
        private val format: String,
        private val startedAtMs: Long,
        private val callback: ((Int, String, Long) -> Unit)?
    ) {
        private var lastPercent = -1
        private var lastEmitMs = 0L

        fun emit(percent: Int, status: String, force: Boolean = false) {
            val clamped = percent.coerceIn(0, 100)
            val now = System.currentTimeMillis()
            if (!force && clamped == lastPercent && (now - lastEmitMs) < 180L) return
            if (!force && abs(clamped - lastPercent) < 1 && (now - lastEmitMs) < 180L) return
            lastPercent = clamped
            lastEmitMs = now

            val elapsedMs = (now - startedAtMs).coerceAtLeast(1L)
            val etaMs = if (clamped in 2..99) {
                ((elapsedMs * (100 - clamped)) / clamped).coerceAtLeast(0L)
            } else {
                0L
            }
            ClipExportForegroundService.updateProgress(context, exportId, format, clamped)
            runCatching { callback?.invoke(clamped, status, etaMs) }
        }
    }

    // -------------------------------------------------------------------------
    // Pure-Kotlin Streaming GIF89a + LZW Encoder (256-color 6x7x6 RGB palette)
    // -------------------------------------------------------------------------

    private class StreamingGif89aEncoder(
        private val out: OutputStream,
        private val width: Int,
        private val height: Int,
        private val enableDither: Boolean
    ) {
        private val pixels = IntArray(width * height)
        private val indexed = ByteArray(width * height)
        private val hashKeys = IntArray(HASH_SIZE)
        private val hashCodes = IntArray(HASH_SIZE)
        private val subBlock = ByteArray(256)
        private var subBlockLen = 0
        private var bitAccum = 0
        private var bitCount = 0

        fun writeHeader() {
            // GIF89a Signature & Version
            out.write("GIF89a".toByteArray(Charsets.US_ASCII))
            // Logical Screen Descriptor
            writeShortLE(width)
            writeShortLE(height)
            out.write(0xF7) // GCT flag=1, color res=7 (8-bit), sort=0, size=7 (256 entries)
            out.write(0)    // Background color index
            out.write(0)    // Pixel aspect ratio

            // 256-entry Global Color Table: 6x7x6 uniform RGB cube (252) + 4 neutral pad
            for (r in 0 until 6) {
                val rv = (r * 255) / 5
                for (g in 0 until 7) {
                    val gv = (g * 255) / 6
                    for (b in 0 until 6) {
                        val bv = (b * 255) / 5
                        out.write(rv)
                        out.write(gv)
                        out.write(bv)
                    }
                }
            }
            repeat(4) {
                out.write(0)
                out.write(0)
                out.write(0)
            }

            // NETSCAPE2.0 Application Extension (infinite loop)
            out.write(0x21)
            out.write(0xFF)
            out.write(0x0B)
            out.write("NETSCAPE2.0".toByteArray(Charsets.US_ASCII))
            out.write(0x03)
            out.write(0x01)
            writeShortLE(0) // Loop count = 0 (infinite)
            out.write(0x00)
        }

        fun writeFrame(bitmap: Bitmap, delayCs: Int) {
            bitmap.getPixels(pixels, 0, width, 0, 0, width, height)
            quantizeToIndexed()

            // Graphic Control Extension
            out.write(0x21)
            out.write(0xF9)
            out.write(0x04)
            out.write(0x04) // Disposal=1 (do not dispose), no user input, no transparency
            writeShortLE(delayCs.coerceIn(2, 65535))
            out.write(0x00) // Transparent color index (unused)
            out.write(0x00) // Block terminator

            // Image Descriptor
            out.write(0x2C)
            writeShortLE(0) // Left
            writeShortLE(0) // Top
            writeShortLE(width)
            writeShortLE(height)
            out.write(0x00) // Uses Global Color Table, not interlaced

            // LZW Compressed Image Data
            encodeLzwData()
        }

        fun finish() {
            out.write(0x3B) // GIF Trailer
        }

        private fun quantizeToIndexed() {
            // Pass 1: build adaptive 256-color median-cut palette from frame pixels
            val palette = buildMedianCutPalette(pixels, 256)
            // Pass 2: map pixels to nearest palette entry with optional Floyd-Steinberg error diffusion
            val n = width * height
            if (!enableDither) {
                for (i in 0 until n) {
                    val argb = pixels[i]
                    indexed[i] = findNearestPaletteIndex(
                        palette,
                        (argb ushr 16) and 0xFF,
                        (argb ushr 8) and 0xFF,
                        argb and 0xFF
                    ).toByte()
                }
                return
            }

            val errR = FloatArray(n)
            val errG = FloatArray(n)
            val errB = FloatArray(n)
            for (i in 0 until n) {
                val argb = pixels[i]
                errR[i] = ((argb ushr 16) and 0xFF).toFloat()
                errG[i] = ((argb ushr 8) and 0xFF).toFloat()
                errB[i] = (argb and 0xFF).toFloat()
            }

            for (y in 0 until height) {
                val row = y * width
                for (x in 0 until width) {
                    val idx = row + x
                    val oldR = errR[idx].coerceIn(0f, 255f)
                    val oldG = errG[idx].coerceIn(0f, 255f)
                    val oldB = errB[idx].coerceIn(0f, 255f)
                    val pIdx = findNearestPaletteIndex(palette, oldR.toInt(), oldG.toInt(), oldB.toInt())
                    indexed[idx] = pIdx.toByte()

                    val pColor = palette[pIdx]
                    val dR = oldR - ((pColor ushr 16) and 0xFF)
                    val dG = oldG - ((pColor ushr 8) and 0xFF)
                    val dB = oldB - (pColor and 0xFF)

                    if (x + 1 < width) {
                        val right = idx + 1
                        errR[right] += dR * (7f / 16f)
                        errG[right] += dG * (7f / 16f)
                        errB[right] += dB * (7f / 16f)
                    }
                    if (y + 1 < height) {
                        if (x > 0) {
                            val bl = idx + width - 1
                            errR[bl] += dR * (3f / 16f)
                            errG[bl] += dG * (3f / 16f)
                            errB[bl] += dB * (3f / 16f)
                        }
                        val b = idx + width
                        errR[b] += dR * (5f / 16f)
                        errG[b] += dG * (5f / 16f)
                        errB[b] += dB * (5f / 16f)
                        if (x + 1 < width) {
                            val br = idx + width + 1
                            errR[br] += dR * (1f / 16f)
                            errG[br] += dG * (1f / 16f)
                            errB[br] += dB * (1f / 16f)
                        }
                    }
                }
            }
        }

        private fun buildMedianCutPalette(srcPixels: IntArray, maxColors: Int): IntArray {
            // Sample pixels deterministically to keep per-frame median-cut fast
            val step = (srcPixels.size / 4096).coerceAtLeast(1)
            val sample = ArrayList<Int>(srcPixels.size / step + 1)
            var i = 0
            while (i < srcPixels.size) {
                sample.add(srcPixels[i])
                i += step
            }
            if (sample.isEmpty()) return IntArray(maxColors)

            val boxes = ArrayList<MutableList<Int>>(maxColors)
            boxes.add(sample)
            while (boxes.size < maxColors) {
                var splitIdx = -1
                var maxRange = -1
                var splitChannel = 0
                for (bIdx in boxes.indices) {
                    val box = boxes[bIdx]
                    if (box.size < 2) continue
                    var minR = 255; var maxR = 0
                    var minG = 255; var maxG = 0
                    var minB = 255; var maxB = 0
                    for (c in box) {
                        val r = (c ushr 16) and 0xFF
                        val g = (c ushr 8) and 0xFF
                        val b = c and 0xFF
                        if (r < minR) minR = r; if (r > maxR) maxR = r
                        if (g < minG) minG = g; if (g > maxG) maxG = g
                        if (b < minB) minB = b; if (b > maxB) maxB = b
                    }
                    val rRange = maxR - minR
                    val gRange = maxG - minG
                    val bRange = maxB - minB
                    val bestRange = maxOf(rRange, gRange, bRange)
                    if (bestRange > maxRange) {
                        maxRange = bestRange
                        splitIdx = bIdx
                        splitChannel = when {
                            rRange >= gRange && rRange >= bRange -> 16
                            gRange >= bRange -> 8
                            else -> 0
                        }
                    }
                }
                if (splitIdx < 0 || maxRange <= 0) break
                val box = boxes.removeAt(splitIdx)
                box.sortBy { (it ushr splitChannel) and 0xFF }
                val mid = box.size / 2
                boxes.add(box.subList(0, mid).toMutableList())
                boxes.add(box.subList(mid, box.size).toMutableList())
            }

            val palette = IntArray(maxColors)
            for (bIdx in boxes.indices) {
                val box = boxes[bIdx]
                if (box.isEmpty()) continue
                var sumR = 0L; var sumG = 0L; var sumB = 0L
                for (c in box) {
                    sumR += (c ushr 16) and 0xFF
                    sumG += (c ushr 8) and 0xFF
                    sumB += c and 0xFF
                }
                val r = (sumR / box.size).toInt().coerceIn(0, 255)
                val g = (sumG / box.size).toInt().coerceIn(0, 255)
                val b = (sumB / box.size).toInt().coerceIn(0, 255)
                palette[bIdx] = (r shl 16) or (g shl 8) or b
            }
            return palette
        }

        private fun findNearestPaletteIndex(palette: IntArray, r: Int, g: Int, b: Int): Int {
            var bestIdx = 0
            var bestDist = Int.MAX_VALUE
            for (i in palette.indices) {
                val p = palette[i]
                val dr = r - ((p ushr 16) and 0xFF)
                val dg = g - ((p ushr 8) and 0xFF)
                val db = b - (p and 0xFF)
                val dist = dr * dr + dg * dg + db * db
                if (dist < bestDist) {
                    bestDist = dist
                    bestIdx = i
                    if (dist == 0) break
                }
            }
            return bestIdx
        }

        private fun encodeLzwData() {
            val minCodeSize = 8
            val clearCode = 1 shl minCodeSize // 256
            val eoiCode = clearCode + 1       // 257

            out.write(minCodeSize)
            subBlockLen = 0
            bitAccum = 0
            bitCount = 0

            var codeSize = minCodeSize + 1 // 9
            var nextCode = eoiCode + 1     // 258
            hashKeys.fill(-1)

            emitCode(clearCode, codeSize)
            var prefix = indexed[0].toInt() and 0xFF

            for (i in 1 until indexed.size) {
                val k = indexed[i].toInt() and 0xFF
                val key = (prefix shl 8) or k
                var slot = (key * 37) % HASH_SIZE
                if (slot < 0) slot += HASH_SIZE
                var found = -1
                while (hashKeys[slot] != -1) {
                    if (hashKeys[slot] == key) {
                        found = hashCodes[slot]
                        break
                    }
                    slot++
                    if (slot == HASH_SIZE) slot = 0
                }

                if (found >= 0) {
                    prefix = found
                } else {
                    emitCode(prefix, codeSize)
                    if (nextCode < 4096) {
                        if (nextCode == (1 shl codeSize) && codeSize < 12) {
                            codeSize++
                        }
                        hashKeys[slot] = key
                        hashCodes[slot] = nextCode
                        nextCode++
                    } else {
                        emitCode(clearCode, codeSize)
                        hashKeys.fill(-1)
                        codeSize = minCodeSize + 1
                        nextCode = eoiCode + 1
                    }
                    prefix = k
                }
            }

            emitCode(prefix, codeSize)
            if (nextCode == (1 shl codeSize) && codeSize < 12) {
                codeSize++
            }
            emitCode(eoiCode, codeSize)
            flushBitsAndBlocks()
            out.write(0x00) // Data sub-block terminator
        }

        private fun emitCode(code: Int, bits: Int) {
            bitAccum = bitAccum or (code shl bitCount)
            bitCount += bits
            while (bitCount >= 8) {
                subBlock[subBlockLen++] = (bitAccum and 0xFF).toByte()
                bitAccum = bitAccum ushr 8
                bitCount -= 8
                if (subBlockLen == 255) {
                    out.write(255)
                    out.write(subBlock, 0, 255)
                    subBlockLen = 0
                }
            }
        }

        private fun flushBitsAndBlocks() {
            if (bitCount > 0) {
                subBlock[subBlockLen++] = (bitAccum and 0xFF).toByte()
                bitAccum = 0
                bitCount = 0
            }
            if (subBlockLen > 0) {
                out.write(subBlockLen)
                out.write(subBlock, 0, subBlockLen)
                subBlockLen = 0
            }
        }

        private fun writeShortLE(value: Int) {
            out.write(value and 0xFF)
            out.write((value ushr 8) and 0xFF)
        }

        companion object {
            private const val HASH_SIZE = 5003
            private val BAYER_2X2 = intArrayOf(-16, 8, 16, -8)
        }
    }

    companion object {
        const val MODE_FAST_REMUX = "fast_remux"
        const val MODE_TRANSCODE = "transcode"
        const val EXPORT_CACHE_SUBDIR = "clip_export"

        private const val TIMEOUT_US = 10_000L
        private const val DEFAULT_STALE_AGE_MS = 30L * 60L * 1000L

        private val MP4_COMPATIBLE_VIDEO_MIMES = setOf(
            MediaFormat.MIMETYPE_VIDEO_AVC,
            MediaFormat.MIMETYPE_VIDEO_HEVC,
            MediaFormat.MIMETYPE_VIDEO_MPEG4
        )
        private val MP4_COMPATIBLE_AUDIO_MIMES = setOf(
            MediaFormat.MIMETYPE_AUDIO_AAC,
            MediaFormat.MIMETYPE_AUDIO_MPEG
        )

        private val activeCancels = ConcurrentHashMap<String, AtomicBoolean>()

        fun cancelExportStatic(exportId: String): Boolean {
            val token = activeCancels[exportId] ?: return false
            token.set(true)
            return true
        }

        fun cancelAllExportsStatic() {
            for (token in activeCancels.values) {
                token.set(true)
            }
        }

        /**
         * Safely removes stale clip export work directories and temporary files inside
         * `cacheDir` only (validated via [UriSafetyGuard.isInsideCacheDir]).
         */
        fun cleanupStaleExportTempFiles(
            context: Context,
            forceAll: Boolean = false,
            maxAgeMs: Long = DEFAULT_STALE_AGE_MS
        ): Int {
            var deleted = 0
            val now = System.currentTimeMillis()
            val exportRoot = File(context.cacheDir, EXPORT_CACHE_SUBDIR)
            if (exportRoot.exists() && UriSafetyGuard.isInsideCacheDir(context, exportRoot.absolutePath)) {
                val activeIds = activeCancels.keys.toSet()
                exportRoot.listFiles()?.forEach { entry ->
                    val isActive = !forceAll && activeIds.any { entry.name == it || entry.name == "${it}_tx" }
                    val isStale = forceAll || (now - entry.lastModified()) > maxAgeMs
                    if (!isActive && isStale && UriSafetyGuard.isInsideCacheDir(context, entry.absolutePath)) {
                        val removed = runCatching {
                            if (entry.isDirectory) entry.deleteRecursively() else entry.delete()
                        }.getOrDefault(false)
                        if (removed) deleted++
                    }
                }
            }

            // Sweep legacy top-level clip/gif/audio temp files in cacheDir
            val cacheFiles = context.cacheDir.listFiles().orEmpty()
            for (f in cacheFiles) {
                val name = f.name
                val matchesTemp = name.startsWith("OHPlayer_clip_") ||
                    name.startsWith("OHPlayer_gif_") ||
                    name.startsWith("audio_extract_") ||
                    name.startsWith("clip_export_")
                if (matchesTemp &&
                    (forceAll || (now - f.lastModified()) > maxAgeMs) &&
                    UriSafetyGuard.isInsideCacheDir(context, f.absolutePath)
                ) {
                    val removed = runCatching {
                        if (f.isDirectory) f.deleteRecursively() else f.delete()
                    }.getOrDefault(false)
                    if (removed) deleted++
                }
            }
            return deleted
        }
    }
}
