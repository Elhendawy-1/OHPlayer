package com.ohplayer.app

import android.content.ContentValues
import android.content.Context
import android.graphics.Bitmap
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMetadataRetriever
import android.media.MediaMuxer
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import java.io.ByteArrayOutputStream
import java.io.File
import java.nio.ByteBuffer
import kotlin.math.roundToInt

/**
 * Pure Android SDK offline clip trimmer (`MediaExtractor` + `MediaMuxer`) and
 * frame extractor (`MediaMetadataRetriever`) for MP4 & animated GIF export.
 */
class NativeClipExporter(private val context: Context) {

    fun trimVideoClip(
        uriString: String,
        startMs: Long,
        endMs: Long,
        outputPath: String
    ): String? {
        if (startMs < 0 || endMs <= startMs || outputPath.isBlank()) return null
        if (!UriSafetyGuard.isPlayableOrReadableUri(context, uriString)) return null
        if (!UriSafetyGuard.isInsideCacheDir(context, outputPath)) return null
        val extractor = MediaExtractor()
        var muxer: MediaMuxer? = null
        return try {
            if (uriString.startsWith("content://", ignoreCase = true)) {
                extractor.setDataSource(context, Uri.parse(uriString), null)
            } else if (uriString.startsWith("file://", ignoreCase = true)) {
                val path = Uri.parse(uriString).path ?: return null
                extractor.setDataSource(path)
            } else {
                extractor.setDataSource(uriString)
            }

            val trackIndexMap = HashMap<Int, Int>()
            val supportedTracks = mutableListOf<Int>()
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
                    if (isVideo) pickedVideo = true
                    if (isAudio) pickedAudio = true
                    if (fmt.containsKey(MediaFormat.KEY_MAX_INPUT_SIZE)) {
                        val sz = fmt.getInteger(MediaFormat.KEY_MAX_INPUT_SIZE)
                        if (sz > maxBufferSize) maxBufferSize = sz
                    }
                    if (isVideo && fmt.containsKey(MediaFormat.KEY_ROTATION)) {
                        orientationHint = fmt.getInteger(MediaFormat.KEY_ROTATION)
                    }
                }
            }
            if (supportedTracks.isEmpty()) return null

            val outFile = File(outputPath)
            outFile.parentFile?.mkdirs()
            if (outFile.exists()) outFile.delete()

            muxer = MediaMuxer(outFile.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            if (orientationHint != 0) {
                muxer.setOrientationHint(orientationHint)
            }

            var muxerStarted = false
            var muxerStopped = false
            try {
                for (srcIdx in supportedTracks) {
                    val fmt = extractor.getTrackFormat(srcIdx)
                    val dstIdx = runCatching { muxer.addTrack(fmt) }.getOrNull()
                    if (dstIdx != null) {
                        extractor.selectTrack(srcIdx)
                        trackIndexMap[srcIdx] = dstIdx
                    }
                }
                if (trackIndexMap.isEmpty()) {
                    outFile.delete()
                    return null
                }
                muxer.start()
                muxerStarted = true

                val startUs = startMs.coerceAtLeast(0L) * 1000L
                val endUs = endMs * 1000L
                extractor.seekTo(startUs, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)

                val buffer = ByteBuffer.allocate(maxBufferSize.coerceAtLeast(2 * 1024 * 1024))
                val info = MediaCodec.BufferInfo()
                val lastPtsUs = HashMap<Int, Long>()
                var basePtsUs = -1L
                var wroteAny = false

                while (true) {
                    val srcTrack = extractor.sampleTrackIndex
                    if (srcTrack < 0) break
                    val dstTrack = trackIndexMap[srcTrack]
                    if (dstTrack == null) {
                        extractor.advance()
                        continue
                    }
                    buffer.clear()
                    val sampleSize = extractor.readSampleData(buffer, 0)
                    if (sampleSize < 0) break
                    val ptsUs = extractor.sampleTime
                    if (ptsUs > endUs) break
                    if (ptsUs < 0L) {
                        extractor.advance()
                        continue
                    }
                    if (basePtsUs < 0L) {
                        basePtsUs = ptsUs
                    }
                    val rawRelPts = (ptsUs - basePtsUs).coerceAtLeast(0L)
                    val monotonicPts = maxOf(rawRelPts, (lastPtsUs[dstTrack] ?: -1L) + 1L)
                    lastPtsUs[dstTrack] = monotonicPts
                    info.offset = 0
                    info.size = sampleSize
                    info.presentationTimeUs = monotonicPts
                    val flags = extractor.sampleFlags
                    info.flags = if ((flags and MediaExtractor.SAMPLE_FLAG_SYNC) != 0) {
                        MediaCodec.BUFFER_FLAG_KEY_FRAME
                    } else {
                        0
                    }
                    muxer.writeSampleData(dstTrack, buffer, info)
                    wroteAny = true
                    extractor.advance()
                }

                if (muxerStarted) {
                    muxer.stop()
                    muxerStopped = true
                }
                if (wroteAny && outFile.exists() && outFile.length() > 0L) {
                    outFile.absolutePath
                } else {
                    outFile.delete()
                    null
                }
            } finally {
                if (muxerStarted && !muxerStopped) {
                    runCatching { muxer.stop() }
                }
            }
        } catch (_: Throwable) {
            runCatching { File(outputPath).delete() }
            null
        } finally {
            runCatching { muxer?.release() }
            runCatching { extractor.release() }
        }
    }

    fun extractAudioTrack(
        uriString: String,
        outputFileName: String
    ): String? {
        if (!UriSafetyGuard.isPlayableOrReadableUri(context, uriString)) return null
        val sanitizedRaw = UriSafetyGuard.sanitizeFileName(outputFileName)
            .ifBlank { "extracted_audio.m4a" }
        val safeName = if (sanitizedRaw.lowercase().endsWith(".m4a")) {
            sanitizedRaw
        } else {
            "${sanitizedRaw.substringBeforeLast('.')}.m4a"
        }
        val tempFile = File(context.cacheDir, "audio_extract_${System.currentTimeMillis()}.m4a")
        val extractor = MediaExtractor()
        var muxer: MediaMuxer? = null
        var muxerStarted = false
        var muxerStopped = false
        return try {
            if (uriString.startsWith("content://", ignoreCase = true)) {
                extractor.setDataSource(context, Uri.parse(uriString), null)
            } else if (uriString.startsWith("file://", ignoreCase = true)) {
                val path = Uri.parse(uriString).path ?: return null
                extractor.setDataSource(path)
            } else {
                extractor.setDataSource(uriString)
            }

            var audioSrcIdx = -1
            var maxBufferSize = 1024 * 1024
            for (i in 0 until extractor.trackCount) {
                val fmt = extractor.getTrackFormat(i)
                val mime = fmt.getString(MediaFormat.KEY_MIME).orEmpty()
                if (mime.startsWith("audio/")) {
                    audioSrcIdx = i
                    if (fmt.containsKey(MediaFormat.KEY_MAX_INPUT_SIZE)) {
                        val sz = fmt.getInteger(MediaFormat.KEY_MAX_INPUT_SIZE)
                        if (sz > maxBufferSize) maxBufferSize = sz
                    }
                    break
                }
            }
            if (audioSrcIdx < 0) return null

            tempFile.parentFile?.mkdirs()
            if (tempFile.exists()) tempFile.delete()

            muxer = MediaMuxer(tempFile.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
            val audioFmt = extractor.getTrackFormat(audioSrcIdx)
            val dstTrack = muxer.addTrack(audioFmt)
            extractor.selectTrack(audioSrcIdx)
            muxer.start()
            muxerStarted = true

            val buffer = ByteBuffer.allocate(maxBufferSize.coerceAtLeast(1024 * 1024))
            val info = MediaCodec.BufferInfo()
            var basePtsUs = -1L
            var lastPtsUs = -1L
            var wroteAny = false

            while (true) {
                if (extractor.sampleTrackIndex != audioSrcIdx) {
                    if (!extractor.advance()) break
                    continue
                }
                buffer.clear()
                val sampleSize = extractor.readSampleData(buffer, 0)
                if (sampleSize < 0) break
                val ptsUs = extractor.sampleTime
                if (ptsUs < 0L) {
                    extractor.advance()
                    continue
                }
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
                extractor.advance()
            }

            muxer.stop()
            muxerStopped = true
            if (!wroteAny || !tempFile.exists() || tempFile.length() <= 0L) {
                tempFile.delete()
                return null
            }

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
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
        } catch (_: Throwable) {
            null
        } finally {
            if (muxerStarted && !muxerStopped) {
                runCatching { muxer?.stop() }
            }
            runCatching { muxer?.release() }
            runCatching { extractor.release() }
            runCatching { if (tempFile.exists()) tempFile.delete() }
        }
    }

    fun extractClipFrames(
        uriString: String,
        startMs: Long,
        endMs: Long,
        fps: Int,
        maxWidth: Int
    ): List<ByteArray> {
        if (endMs <= startMs) return emptyList()
        val safeFps = fps.coerceIn(1, 15)
        val safeMaxW = maxWidth.coerceIn(120, 640)
        val stepMs = (1000.0 / safeFps).roundToInt().coerceAtLeast(66).toLong()
        val retriever = MediaMetadataRetriever()
        val frames = ArrayList<ByteArray>()
        try {
            if (uriString.startsWith("content://", ignoreCase = true)) {
                retriever.setDataSource(context, Uri.parse(uriString))
            } else if (uriString.startsWith("file://", ignoreCase = true)) {
                val path = Uri.parse(uriString).path ?: return emptyList()
                retriever.setDataSource(path)
            } else {
                retriever.setDataSource(uriString)
            }

            val maxH = safeMaxW
            var tMs = startMs.coerceAtLeast(0L)
            val maxFrames = ((endMs - tMs) / stepMs).toInt().coerceIn(1, 96)
            var count = 0
            while (tMs <= endMs && count < maxFrames) {
                val timeUs = tMs * 1000L
                val bmp: Bitmap? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
                    retriever.getScaledFrameAtTime(
                        timeUs,
                        MediaMetadataRetriever.OPTION_CLOSEST,
                        safeMaxW,
                        maxH
                    ) ?: retriever.getScaledFrameAtTime(
                        timeUs,
                        MediaMetadataRetriever.OPTION_CLOSEST_SYNC,
                        safeMaxW,
                        maxH
                    )
                } else {
                    retriever.getFrameAtTime(timeUs, MediaMetadataRetriever.OPTION_CLOSEST)
                        ?: retriever.getFrameAtTime(timeUs, MediaMetadataRetriever.OPTION_CLOSEST_SYNC)
                }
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
}
