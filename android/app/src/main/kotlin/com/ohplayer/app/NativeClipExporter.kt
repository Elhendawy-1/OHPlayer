package com.ohplayer.app

import android.content.Context
import android.graphics.Bitmap
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMetadataRetriever
import android.media.MediaMuxer
import android.net.Uri
import android.os.Build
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
