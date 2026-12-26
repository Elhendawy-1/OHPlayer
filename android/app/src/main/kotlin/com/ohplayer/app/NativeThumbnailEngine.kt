package com.ohplayer.app

import android.content.Context
import android.graphics.Bitmap
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Build
import android.util.LruCache
import android.util.Size
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Semaphore

class NativeThumbnailEngine(private val context: Context) {

    private val maxCacheBytes = 16 * 1024 * 1024 // 16 MB cap
    private val cache = object : LruCache<String, ByteArray>(maxCacheBytes) {
        override fun sizeOf(key: String, value: ByteArray): Int = value.size
    }
    private val semaphore = Semaphore(3)

    fun getThumbnailBytes(
        uriString: String,
        timeMs: Long,
        width: Int,
        height: Int
    ): ByteArray? {
        val normalized = normalizeUri(uriString)
        if (!UriSafetyGuard.isPlayableOrReadableUri(context, normalized)) return null

        val safeW = width.coerceIn(64, 640)
        val safeH = height.coerceIn(64, 480)
        val bucketSec = (timeMs.coerceAtLeast(0L) / 1000L)
        val key = "${normalized}_${bucketSec}_${safeW}x$safeH"
        cache.get(key)?.let { return it }

        semaphore.acquire()
        return try {
            cache.get(key)?.let { return it }
            val uri = Uri.parse(normalized)
            val bitmap: Bitmap? = if (
                timeMs <= 1000L &&
                Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
                normalized.startsWith("content://", ignoreCase = true)
            ) {
                runCatching {
                    context.contentResolver.loadThumbnail(uri, Size(safeW, safeH), null)
                }.getOrNull() ?: extractFrame(normalized, uri, bucketSec * 1_000_000L, safeW, safeH)
            } else {
                extractFrame(normalized, uri, bucketSec * 1_000_000L, safeW, safeH)
            }
            if (bitmap != null) {
                val out = ByteArrayOutputStream()
                bitmap.compress(Bitmap.CompressFormat.JPEG, 80, out)
                bitmap.recycle()
                val bytes = out.toByteArray()
                cache.put(key, bytes)
                bytes
            } else {
                null
            }
        } catch (_: Throwable) {
            null
        } finally {
            semaphore.release()
        }
    }

    private fun normalizeUri(raw: String): String {
        val trimmed = raw.trim()
        return if (trimmed.startsWith("/")) Uri.fromFile(File(trimmed)).toString() else trimmed
    }

    private fun extractFrame(
        uriString: String,
        uri: Uri,
        timeUs: Long,
        width: Int,
        height: Int
    ): Bitmap? {
        val retriever = MediaMetadataRetriever()
        return try {
            if (uriString.startsWith("content://", ignoreCase = true)) {
                retriever.setDataSource(context, uri)
            } else if (uriString.startsWith("file://", ignoreCase = true)) {
                val path = uri.path ?: return null
                retriever.setDataSource(path)
            } else {
                retriever.setDataSource(uriString)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
                retriever.getScaledFrameAtTime(
                    timeUs,
                    MediaMetadataRetriever.OPTION_CLOSEST_SYNC,
                    width,
                    height
                )
            } else {
                retriever.getFrameAtTime(timeUs, MediaMetadataRetriever.OPTION_CLOSEST_SYNC)
            }
        } catch (_: Throwable) {
            null
        } finally {
            runCatching { retriever.release() }
        }
    }

    fun trimMemory(fractionToKeep: Float = 0.25f) {
        val targetBytes = (maxCacheBytes * fractionToKeep.coerceIn(0f, 1f)).toInt()
        if (targetBytes <= 0) {
            cache.evictAll()
        } else {
            cache.trimToSize(targetBytes)
        }
    }

    fun clear() {
        cache.evictAll()
    }
}
