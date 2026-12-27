package com.ohplayer.app

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.StatFs
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import org.json.JSONArray
import org.json.JSONObject
import java.io.BufferedOutputStream
import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.io.RandomAccessFile
import java.net.HttpURLConnection
import java.net.URI
import java.net.URL
import java.nio.ByteBuffer
import java.nio.channels.FileChannel
import java.security.MessageDigest
import java.util.ArrayDeque
import java.util.Locale
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors
import java.util.concurrent.Future
import java.util.concurrent.ScheduledExecutorService
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicLong
import java.util.concurrent.atomic.AtomicReference
import kotlin.math.min
import kotlin.math.pow

/**
 * High-throughput `dataSync` foreground service for resilient background APK updates.
 *
 * Architecture:
 * - Strict HTTPS + GitHub host allowlist validated on the initial URL and every redirect hop
 * - Single redirect resolution + `Range: bytes=0-0` probe for `Content-Length` & `206` support
 * - Parallel Multi-Connection Range Chunked Engine (4–6 concurrent HTTP Range streams for
 *   files >= 4 MB) writing directly to non-overlapping regions of one `.part` file via
 *   thread-safe positional `FileChannel.write(ByteBuffer, position)` with 256 KB buffers
 * - Sidecar `.chunks.json` checkpointing for exact zero-waste Pause & Resume across restarts
 * - Per-run `DownloadRunToken` isolation so Pause -> quick Resume never races or deletes `.part`
 * - Automatic single-stream optimized fallback (256 KB buffer, `Accept-Encoding: identity`)
 *   when the server does not advertise byte ranges or the file is < 4 MB
 * - Decoupled 500 ms progress/speed/ETA/notification/persistence scheduler with moving-average
 *   speed smoothing so socket read loops never block on IPC or `SharedPreferences`
 * - `StatFs` free-space pre-check (`remaining + 32 MB` -> `insufficient_storage`)
 * - Streaming 256 KB buffered SHA-256 verification (constant-time comparison) before rename
 */
class UpdateDownloadService : Service() {

    private class UntrustedUrlException(message: String) : IOException(message)
    private class RangeUnsupportedException : IOException("Server does not support byte ranges")

    /**
     * Per-run lifecycle isolation token. Prevents an unwinding Pause/Cancel run from
     * seeing flags reset by a newly queued Resume/Start run or calling `stopSelf()` on it.
     */
    private class DownloadRunToken(val runId: Long) {
        val cancelRequested = AtomicBoolean(false)
        val pauseRequested = AtomicBoolean(false)
        val activeConnections = ConcurrentHashMap<Int, HttpURLConnection>()

        fun disconnectAll() {
            for (conn in activeConnections.values) {
                runCatching { conn.disconnect() }
            }
        }
    }

    private data class ProbeResult(
        val finalUrl: String,
        val supportsRanges: Boolean,
        val totalBytes: Long,
        val etag: String?,
        val openSingleStreamConn: HttpURLConnection?
    )

    private class ChunkState(
        val index: Int,
        val start: Long,
        initialCurrent: Long,
        val end: Long
    ) {
        val current = AtomicLong(initialCurrent)

        fun isComplete(): Boolean = current.get() > end
        fun downloadedBytes(): Long = (current.get() - start).coerceAtLeast(0L)
    }

    private class SpeedTracker {
        private val samples = ArrayDeque<Pair<Long, Long>>()
        private var emaSpeed = 0.0

        @Synchronized
        fun reset(nowMs: Long, initialBytes: Long) {
            samples.clear()
            emaSpeed = 0.0
            samples.addLast(nowMs to initialBytes)
        }

        @Synchronized
        fun sample(nowMs: Long, totalDownloaded: Long): Double {
            samples.addLast(nowMs to totalDownloaded)
            while (samples.size > 2 && nowMs - samples.first.first > SPEED_WINDOW_MS) {
                samples.removeFirst()
            }
            if (samples.size < 2) return emaSpeed
            val oldest = samples.first
            val dtMs = nowMs - oldest.first
            if (dtMs <= 0L) return emaSpeed
            val dBytes = (totalDownloaded - oldest.second).coerceAtLeast(0L)
            val windowSpeed = (dBytes * 1000.0) / dtMs.toDouble()
            emaSpeed = if (emaSpeed <= 0.0) {
                windowSpeed
            } else {
                (SPEED_EMA_ALPHA * windowSpeed) + ((1.0 - SPEED_EMA_ALPHA) * emaSpeed)
            }
            return emaSpeed
        }
    }

    private val coordinatorExecutor = Executors.newSingleThreadExecutor()
    private val runIdGenerator = AtomicLong(0L)
    private val currentRunToken = AtomicReference<DownloadRunToken?>(null)
    private val urlRefreshLock = Any()

    @Volatile
    private var activeUrl: String = ""

    @Volatile
    private var activeVersion: String = ""

    @Volatile
    private var activeFileName: String = ""

    @Volatile
    private var activeSha256: String? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        ensureChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        ensureChannel()
        when (intent?.action) {
            ACTION_START_DOWNLOAD -> {
                val url = intent.getStringExtra(EXTRA_URL).orEmpty().trim()
                val version = intent.getStringExtra(EXTRA_VERSION).orEmpty().trim()
                val fileName = intent.getStringExtra(EXTRA_FILE_NAME).orEmpty().trim()
                    .ifBlank { "OH-Player-v$version.apk" }
                val expectedSha256 = intent.getStringExtra(EXTRA_SHA256)?.trim()?.takeIf { it.isNotEmpty() }

                promoteForeground(0, 0L, 0L, 0.0, paused = false)
                if (url.isBlank()) {
                    stopCleanlyIfCurrent(null)
                    return START_NOT_STICKY
                }
                val existing = currentRunToken.get()
                if (existing != null &&
                    !existing.pauseRequested.get() &&
                    !existing.cancelRequested.get() &&
                    activeUrl == url
                ) {
                    return START_NOT_STICKY
                }
                startOrResumeTask(
                    url = url,
                    version = version,
                    fileName = fileName,
                    expectedSha256 = expectedSha256,
                    isResume = false
                )
            }

            ACTION_PAUSE_DOWNLOAD -> {
                currentRunToken.get()?.let { token ->
                    token.pauseRequested.set(true)
                    token.disconnectAll()
                }
            }

            ACTION_RESUME_DOWNLOAD -> {
                promoteForeground(0, 0L, 0L, 0.0, paused = false)
                val saved = readSavedPrefs()
                val url = intent.getStringExtra(EXTRA_URL)?.trim()?.takeIf { it.isNotEmpty() }
                    ?: saved?.optString("url")?.trim()?.takeIf { it.isNotEmpty() }
                    ?: activeUrl
                val version = intent.getStringExtra(EXTRA_VERSION)?.trim()?.takeIf { it.isNotEmpty() }
                    ?: saved?.optString("version")?.trim()?.takeIf { it.isNotEmpty() }
                    ?: activeVersion
                val fileName = intent.getStringExtra(EXTRA_FILE_NAME)?.trim()?.takeIf { it.isNotEmpty() }
                    ?: saved?.optString("fileName")?.trim()?.takeIf { it.isNotEmpty() }
                    ?: activeFileName.ifBlank { "OH-Player-v$version.apk" }
                val expectedSha256 = intent.getStringExtra(EXTRA_SHA256)?.trim()?.takeIf { it.isNotEmpty() }
                    ?: saved?.optString("sha256")?.trim()?.takeIf { it.isNotEmpty() }
                    ?: activeSha256

                if (url.isBlank()) {
                    stopCleanlyIfCurrent(null)
                    return START_NOT_STICKY
                }
                val existing = currentRunToken.get()
                if (existing != null &&
                    !existing.pauseRequested.get() &&
                    !existing.cancelRequested.get()
                ) {
                    return START_NOT_STICKY
                }
                startOrResumeTask(
                    url = url,
                    version = version,
                    fileName = fileName,
                    expectedSha256 = expectedSha256,
                    isResume = true
                )
            }

            ACTION_CANCEL_DOWNLOAD -> {
                val prev = currentRunToken.getAndSet(null)
                if (prev != null) {
                    prev.cancelRequested.set(true)
                    prev.pauseRequested.set(false)
                    prev.disconnectAll()
                } else {
                    val saved = readSavedPrefs()
                    val fileName = activeFileName.ifBlank {
                        saved?.optString("fileName")?.trim().orEmpty()
                    }
                    val version = activeVersion.ifBlank {
                        saved?.optString("version")?.trim().orEmpty()
                    }
                    coordinatorExecutor.execute {
                        if (currentRunToken.get() != null) return@execute
                        cleanupTempArtifacts(fileName)
                        clearPersistedState(this)
                        emitEvent(mapOf("type" to "updateDownloadCancelled", "version" to version))
                        stopCleanlyIfCurrent(null)
                    }
                }
            }

            else -> {
                if (currentRunToken.get() == null && !isDownloading.get()) stopSelf()
            }
        }
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        currentRunToken.getAndSet(null)?.let { token ->
            token.cancelRequested.set(true)
            token.disconnectAll()
        }
        isDownloading.set(false)
        coordinatorExecutor.shutdown()
        super.onDestroy()
    }

    private fun startOrResumeTask(
        url: String,
        version: String,
        fileName: String,
        expectedSha256: String?,
        isResume: Boolean
    ) {
        activeUrl = url
        activeVersion = version
        activeFileName = fileName
        activeSha256 = expectedSha256
        val token = DownloadRunToken(runIdGenerator.incrementAndGet())
        val previous = currentRunToken.getAndSet(token)
        if (previous != null) {
            previous.pauseRequested.set(true)
            previous.disconnectAll()
        }
        isDownloading.set(true)
        coordinatorExecutor.execute {
            runDownloadCoordinator(
                token = token,
                originalUrl = url,
                version = version,
                fileName = fileName,
                expectedSha256 = expectedSha256,
                isResume = isResume
            )
        }
    }

    private fun runDownloadCoordinator(
        token: DownloadRunToken,
        originalUrl: String,
        version: String,
        fileName: String,
        expectedSha256: String?,
        isResume: Boolean
    ) {
        val safeName = sanitizeFileName(fileName)
        val updatesDir = File(cacheDir, "updates").apply { mkdirs() }
        val partFile = File(updatesDir, "$safeName.part")
        val chunksFile = File(updatesDir, "$safeName.chunks.json")
        val chunksTmpFile = File(updatesDir, "$safeName.chunks.json.tmp")
        val targetFile = File(updatesDir, safeName)

        if (!isAllowedUpdateUrl(originalUrl)) {
            emitErrorAndStop(
                token = token,
                version = version,
                url = originalUrl,
                fileName = fileName,
                expectedSha256 = expectedSha256,
                totalBytes = 0L,
                errorCode = "untrusted_url",
                notifTitle = "Update download blocked",
                notifText = "Untrusted update download URL"
            )
            return
        }

        if (!isResume) {
            partFile.delete()
            chunksFile.delete()
            chunksTmpFile.delete()
        }

        var probe: ProbeResult? = null
        var probeAttempt = 0
        while (probeAttempt <= MAX_RETRIES) {
            if (checkCancelBeforeWork(token, partFile, chunksFile, chunksTmpFile, version)) return
            if (token.pauseRequested.get()) {
                handlePausedExit(
                    token = token,
                    version = version,
                    url = originalUrl,
                    fileName = fileName,
                    expectedSha256 = expectedSha256,
                    downloadedBytes = 0L,
                    totalBytes = 0L
                )
                return
            }
            try {
                probe = resolveAndProbe(token, originalUrl)
                break
            } catch (_: UntrustedUrlException) {
                cleanupFiles(partFile, chunksFile, chunksTmpFile)
                emitErrorAndStop(
                    token = token,
                    version = version,
                    url = originalUrl,
                    fileName = fileName,
                    expectedSha256 = expectedSha256,
                    totalBytes = 0L,
                    errorCode = "untrusted_url",
                    notifTitle = "Update download blocked",
                    notifText = "Untrusted redirect target"
                )
                return
            } catch (_: Throwable) {
                probeAttempt++
                if (probeAttempt > MAX_RETRIES ||
                    token.cancelRequested.get() ||
                    token.pauseRequested.get()
                ) {
                    if (token.cancelRequested.get()) {
                        handleCancelledExit(token, partFile, chunksFile, chunksTmpFile, version)
                        return
                    }
                    if (token.pauseRequested.get()) {
                        handlePausedExit(token, version, originalUrl, fileName, expectedSha256, 0L, 0L)
                        return
                    }
                    cleanupFiles(partFile, chunksFile, chunksTmpFile)
                    emitErrorAndStop(
                        token = token,
                        version = version,
                        url = originalUrl,
                        fileName = fileName,
                        expectedSha256 = expectedSha256,
                        totalBytes = 0L,
                        errorCode = "download_failed",
                        notifTitle = "Update download failed",
                        notifText = "Tap to retry OH Player v$version"
                    )
                    return
                }
                sleepInterruptibly(token, computeBackoffMs(probeAttempt))
            }
        }

        val resolvedProbe = probe ?: return
        val totalBytes = resolvedProbe.totalBytes

        val useParallel = resolvedProbe.supportsRanges && totalBytes >= MIN_PARALLEL_SIZE_BYTES
        val downloadOutcome: DownloadOutcome = if (useParallel) {
            try {
                runParallelChunkedDownload(
                    token = token,
                    originalUrl = originalUrl,
                    initialResolvedUrl = resolvedProbe.finalUrl,
                    etag = resolvedProbe.etag,
                    version = version,
                    fileName = fileName,
                    expectedSha256 = expectedSha256,
                    totalBytes = totalBytes,
                    updatesDir = updatesDir,
                    partFile = partFile,
                    chunksFile = chunksFile,
                    chunksTmpFile = chunksTmpFile
                )
            } catch (_: RangeUnsupportedException) {
                // Graceful fallback to optimized single-stream if CDN unexpectedly responds 200
                cleanupFiles(partFile, chunksFile, chunksTmpFile)
                runSingleStreamDownload(
                    token = token,
                    originalUrl = originalUrl,
                    initialConn = null,
                    version = version,
                    fileName = fileName,
                    expectedSha256 = expectedSha256,
                    probedTotalBytes = totalBytes,
                    updatesDir = updatesDir,
                    partFile = partFile,
                    chunksFile = chunksFile,
                    chunksTmpFile = chunksTmpFile
                )
            }
        } else {
            chunksFile.delete()
            chunksTmpFile.delete()
            runSingleStreamDownload(
                token = token,
                originalUrl = originalUrl,
                initialConn = resolvedProbe.openSingleStreamConn,
                version = version,
                fileName = fileName,
                expectedSha256 = expectedSha256,
                probedTotalBytes = totalBytes,
                updatesDir = updatesDir,
                partFile = partFile,
                chunksFile = chunksFile,
                chunksTmpFile = chunksTmpFile
            )
        }

        when (downloadOutcome) {
            is DownloadOutcome.Completed -> {
                finalizeVerifiedApk(
                    token = token,
                    version = version,
                    url = originalUrl,
                    fileName = fileName,
                    expectedSha256 = expectedSha256,
                    totalBytes = downloadOutcome.finalBytes,
                    updatesDir = updatesDir,
                    partFile = partFile,
                    chunksFile = chunksFile,
                    chunksTmpFile = chunksTmpFile,
                    targetFile = targetFile
                )
            }

            is DownloadOutcome.Paused -> {
                handlePausedExit(
                    token = token,
                    version = version,
                    url = originalUrl,
                    fileName = fileName,
                    expectedSha256 = expectedSha256,
                    downloadedBytes = downloadOutcome.downloadedBytes,
                    totalBytes = downloadOutcome.totalBytes
                )
            }

            DownloadOutcome.Cancelled -> {
                handleCancelledExit(token, partFile, chunksFile, chunksTmpFile, version)
            }

            is DownloadOutcome.Failed -> {
                cleanupFiles(partFile, chunksFile, chunksTmpFile)
                emitErrorAndStop(
                    token = token,
                    version = version,
                    url = originalUrl,
                    fileName = fileName,
                    expectedSha256 = expectedSha256,
                    totalBytes = downloadOutcome.totalBytes,
                    errorCode = downloadOutcome.errorCode,
                    notifTitle = "Update download failed",
                    notifText = if (downloadOutcome.errorCode == "insufficient_storage") {
                        "Insufficient storage space"
                    } else {
                        "Tap to retry OH Player v$version"
                    }
                )
            }
        }
    }

    private sealed class DownloadOutcome {
        data class Completed(val finalBytes: Long) : DownloadOutcome()
        data class Paused(val downloadedBytes: Long, val totalBytes: Long) : DownloadOutcome()
        object Cancelled : DownloadOutcome()
        data class Failed(val errorCode: String, val totalBytes: Long) : DownloadOutcome()
    }

    private fun runParallelChunkedDownload(
        token: DownloadRunToken,
        originalUrl: String,
        initialResolvedUrl: String,
        etag: String?,
        version: String,
        fileName: String,
        expectedSha256: String?,
        totalBytes: Long,
        updatesDir: File,
        partFile: File,
        chunksFile: File,
        chunksTmpFile: File
    ): DownloadOutcome {
        val loadedChunks = loadChunkPlanIfValid(
            chunksFile = chunksFile,
            partFile = partFile,
            expectedUrl = originalUrl,
            expectedVersion = version,
            expectedTotalBytes = totalBytes,
            expectedEtag = etag
        )
        val chunks = loadedChunks ?: createFreshChunks(totalBytes)
        val alreadyDownloaded = chunks.sumOf { it.downloadedBytes() }

        // StatFs free-space pre-check before allocating/writing
        val existingDiskSize = if (loadedChunks != null && partFile.exists()) partFile.length() else 0L
        val neededDiskBytes = (totalBytes - existingDiskSize).coerceAtLeast(0L)
        if (!hasEnoughFreeSpace(updatesDir, neededDiskBytes)) {
            return DownloadOutcome.Failed("insufficient_storage", totalBytes)
        }

        if (loadedChunks == null) {
            partFile.delete()
            RandomAccessFile(partFile, "rw").use { raf ->
                raf.setLength(totalBytes)
            }
            saveChunkPlanAtomically(
                chunksFile = chunksFile,
                chunksTmpFile = chunksTmpFile,
                version = version,
                url = originalUrl,
                fileName = fileName,
                sha256 = expectedSha256,
                totalBytes = totalBytes,
                etag = etag,
                chunks = chunks
            )
        }

        val totalDownloadedAtomic = AtomicLong(alreadyDownloaded)
        val resolvedUrlRef = AtomicReference(initialResolvedUrl)
        val workerError = AtomicReference<Throwable?>(null)
        val rangeUnsupported = AtomicBoolean(false)
        val abortWorkers = AtomicBoolean(false)

        val pendingChunks = chunks.filter { !it.isComplete() }
        if (pendingChunks.isEmpty()) {
            return DownloadOutcome.Completed(totalBytes)
        }

        val speedTracker = SpeedTracker().apply {
            reset(System.currentTimeMillis(), alreadyDownloaded)
        }

        val reporter: ScheduledExecutorService = Executors.newSingleThreadScheduledExecutor()
        var tickCount = 0
        reporter.scheduleAtFixedRate(
            {
                if (token.cancelRequested.get() ||
                    token.pauseRequested.get() ||
                    abortWorkers.get()
                ) return@scheduleAtFixedRate
                runCatching {
                    val now = System.currentTimeMillis()
                    val downloaded = totalDownloadedAtomic.get().coerceAtMost(totalBytes)
                    val speed = speedTracker.sample(now, downloaded)
                    val pct = if (totalBytes > 0L) ((downloaded * 100L) / totalBytes).toInt().coerceIn(0, 100) else 0
                    val etaMs = if (totalBytes > downloaded && speed > 1.0) {
                        (((totalBytes - downloaded) * 1000.0) / speed).toLong()
                    } else 0L

                    emitProgressEvent(version, downloaded, totalBytes, speed, etaMs)
                    promoteForeground(pct, downloaded, totalBytes, speed, paused = false)

                    tickCount++
                    if (tickCount % PERSIST_EVERY_N_TICKS == 0) {
                        saveChunkPlanAtomically(
                            chunksFile = chunksFile,
                            chunksTmpFile = chunksTmpFile,
                            version = version,
                            url = originalUrl,
                            fileName = fileName,
                            sha256 = expectedSha256,
                            totalBytes = totalBytes,
                            etag = etag,
                            chunks = chunks
                        )
                        persistState(
                            this, "downloading", version, originalUrl, fileName, expectedSha256,
                            downloaded, totalBytes, null, null
                        )
                    }
                }
            },
            REPORT_INTERVAL_MS,
            REPORT_INTERVAL_MS,
            TimeUnit.MILLISECONDS
        )

        val workerPool = Executors.newFixedThreadPool(pendingChunks.size.coerceIn(1, MAX_PARALLEL_CONNECTIONS))
        try {
            RandomAccessFile(partFile, "rw").use { raf ->
                val channel = raf.channel
                val futures = ArrayList<Future<*>>(pendingChunks.size)
                for (chunk in pendingChunks) {
                    futures.add(
                        workerPool.submit {
                            try {
                                downloadSingleChunk(
                                    token = token,
                                    chunk = chunk,
                                    channel = channel,
                                    originalUrl = originalUrl,
                                    resolvedUrlRef = resolvedUrlRef,
                                    totalBytes = totalBytes,
                                    totalDownloadedAtomic = totalDownloadedAtomic,
                                    abortWorkers = abortWorkers
                                )
                            } catch (_: RangeUnsupportedException) {
                                rangeUnsupported.set(true)
                                abortWorkers.set(true)
                                token.disconnectAll()
                            } catch (t: Throwable) {
                                if (!token.cancelRequested.get() && !token.pauseRequested.get()) {
                                    workerError.compareAndSet(null, t)
                                    abortWorkers.set(true)
                                    token.disconnectAll()
                                }
                            }
                        }
                    )
                }

                // Wait cleanly without interrupting threads (interrupting NIO FileChannel closes it!)
                for (future in futures) {
                    runCatching { future.get() }
                }

                // Flush file contents to OS page cache before closing or writing final chunk checkpoint
                runCatching { channel.force(false) }
            }
        } finally {
            reporter.shutdown()
            runCatching { reporter.awaitTermination(1, TimeUnit.SECONDS) }
            workerPool.shutdown()
            runCatching { workerPool.awaitTermination(5, TimeUnit.SECONDS) }
            token.activeConnections.clear()
        }

        if (rangeUnsupported.get()) {
            throw RangeUnsupportedException()
        }
        if (token.cancelRequested.get()) {
            return DownloadOutcome.Cancelled
        }

        // Check completion before treating a late pause-at-100% as paused
        val allComplete = chunks.all { it.isComplete() } && partFile.length() == totalBytes
        if (allComplete) {
            emitProgressEvent(version, totalBytes, totalBytes, 0.0, 0L)
            return DownloadOutcome.Completed(totalBytes)
        }

        if (token.pauseRequested.get()) {
            val pausedDownloaded = chunks.sumOf { it.downloadedBytes() }.coerceAtMost(totalBytes)
            saveChunkPlanAtomically(
                chunksFile = chunksFile,
                chunksTmpFile = chunksTmpFile,
                version = version,
                url = originalUrl,
                fileName = fileName,
                sha256 = expectedSha256,
                totalBytes = totalBytes,
                etag = etag,
                chunks = chunks
            )
            return DownloadOutcome.Paused(pausedDownloaded, totalBytes)
        }

        val err = workerError.get()
        val errCode = if (err is UntrustedUrlException) "untrusted_url" else "download_failed"
        return DownloadOutcome.Failed(errCode, totalBytes)
    }

    private fun downloadSingleChunk(
        token: DownloadRunToken,
        chunk: ChunkState,
        channel: FileChannel,
        originalUrl: String,
        resolvedUrlRef: AtomicReference<String>,
        totalBytes: Long,
        totalDownloadedAtomic: AtomicLong,
        abortWorkers: AtomicBoolean
    ) {
        val buffer = ByteArray(CHUNK_IO_BUFFER_BYTES)
        var attempt = 0

        while (!chunk.isComplete()) {
            if (token.cancelRequested.get() ||
                token.pauseRequested.get() ||
                abortWorkers.get()
            ) return

            val startOffset = chunk.current.get()
            if (startOffset > chunk.end) return

            var conn: HttpURLConnection? = null
            val requestUrl = resolvedUrlRef.get()
            try {
                conn = openValidatedRangeConnection(
                    token = token,
                    initialUrl = requestUrl,
                    rangeStart = startOffset,
                    rangeEnd = chunk.end,
                    connKey = chunk.index
                )
                val code = conn.responseCode
                if (code == HttpURLConnection.HTTP_OK) {
                    throw RangeUnsupportedException()
                }
                if (code == HttpURLConnection.HTTP_FORBIDDEN ||
                    code == HttpURLConnection.HTTP_NOT_FOUND ||
                    code == HttpURLConnection.HTTP_GONE
                ) {
                    // Signed GitHub CDN URL may have expired; refresh redirect once and retry
                    refreshResolvedUrl(token, originalUrl, requestUrl, resolvedUrlRef)
                    throw IOException("Signed CDN URL expired (HTTP $code)")
                }
                if (code != HttpURLConnection.HTTP_PARTIAL) {
                    throw IOException("Chunk ${chunk.index} failed with HTTP $code")
                }

                validateContentRangeHeader(
                    header = conn.getHeaderField("Content-Range"),
                    expectedStart = startOffset,
                    expectedTotal = totalBytes
                )

                var writePos = startOffset
                conn.inputStream.use { input ->
                    while (writePos <= chunk.end) {
                        if (token.cancelRequested.get() ||
                            token.pauseRequested.get() ||
                            abortWorkers.get()
                        ) {
                            return
                        }
                        val remaining = chunk.end - writePos + 1L
                        val maxRead = min(buffer.size.toLong(), remaining).toInt()
                        val read = input.read(buffer, 0, maxRead)
                        if (read == -1) break
                        if (read == 0) continue

                        val bb = ByteBuffer.wrap(buffer, 0, read)
                        var pos = writePos
                        while (bb.hasRemaining()) {
                            val written = channel.write(bb, pos)
                            if (written <= 0) {
                                throw IOException("FileChannel positional write returned $written")
                            }
                            pos += written.toLong()
                        }
                        writePos = pos
                        chunk.current.set(writePos)
                        totalDownloadedAtomic.addAndGet(read.toLong())
                    }
                }

                if (chunk.isComplete()) {
                    return
                }

                // Connection ended cleanly before chunk.end -> retry from chunk.current
                throw IOException("Premature EOF on chunk ${chunk.index} at $writePos/${chunk.end}")
            } catch (e: RangeUnsupportedException) {
                throw e
            } catch (e: UntrustedUrlException) {
                throw e
            } catch (t: Throwable) {
                if (token.cancelRequested.get() ||
                    token.pauseRequested.get() ||
                    abortWorkers.get()
                ) {
                    return
                }
                attempt++
                if (attempt > MAX_CHUNK_RETRIES) {
                    throw t
                }
                sleepInterruptibly(token, computeBackoffMs(attempt))
            } finally {
                token.activeConnections.remove(chunk.index)
                runCatching { conn?.disconnect() }
            }
        }
    }

    private fun runSingleStreamDownload(
        token: DownloadRunToken,
        originalUrl: String,
        initialConn: HttpURLConnection?,
        version: String,
        fileName: String,
        expectedSha256: String?,
        probedTotalBytes: Long,
        updatesDir: File,
        partFile: File,
        chunksFile: File,
        chunksTmpFile: File
    ): DownloadOutcome {
        chunksFile.delete()
        chunksTmpFile.delete()

        var downloadedBytes = if (initialConn == null && partFile.exists()) partFile.length() else 0L
        var totalBytes = probedTotalBytes
        var attempt = 0
        var reusedConn = initialConn

        val totalDownloadedAtomic = AtomicLong(downloadedBytes)
        val totalBytesAtomic = AtomicLong(totalBytes)
        val speedTracker = SpeedTracker().apply {
            reset(System.currentTimeMillis(), downloadedBytes)
        }
        val reporterActive = AtomicBoolean(true)

        val reporter: ScheduledExecutorService = Executors.newSingleThreadScheduledExecutor()
        var tickCount = 0
        reporter.scheduleAtFixedRate(
            {
                if (!reporterActive.get() ||
                    token.cancelRequested.get() ||
                    token.pauseRequested.get()
                ) return@scheduleAtFixedRate
                runCatching {
                    val now = System.currentTimeMillis()
                    val dl = totalDownloadedAtomic.get()
                    val tot = totalBytesAtomic.get()
                    val speed = speedTracker.sample(now, dl)
                    val pct = if (tot > 0L) ((dl * 100L) / tot).toInt().coerceIn(0, 100) else 0
                    val etaMs = if (tot > dl && speed > 1.0) (((tot - dl) * 1000.0) / speed).toLong() else 0L

                    emitProgressEvent(version, dl, tot, speed, etaMs)
                    promoteForeground(pct, dl, tot, speed, paused = false)

                    tickCount++
                    if (tickCount % PERSIST_EVERY_N_TICKS == 0) {
                        persistState(
                            this, "downloading", version, originalUrl, fileName, expectedSha256,
                            dl, tot, null, null
                        )
                    }
                }
            },
            REPORT_INTERVAL_MS,
            REPORT_INTERVAL_MS,
            TimeUnit.MILLISECONDS
        )

        try {
            while (attempt <= MAX_RETRIES) {
                if (token.cancelRequested.get()) {
                    runCatching { reusedConn?.disconnect() }
                    return DownloadOutcome.Cancelled
                }
                if (token.pauseRequested.get()) {
                    runCatching { reusedConn?.disconnect() }
                    return DownloadOutcome.Paused(downloadedBytes, totalBytes)
                }

                var conn: HttpURLConnection? = null
                try {
                    val isReused = reusedConn != null
                    conn = reusedConn ?: openValidatedSingleConnection(token, originalUrl, downloadedBytes)
                    reusedConn = null
                    token.activeConnections[0] = conn

                    val code = conn.responseCode
                    val isPartial = code == HttpURLConnection.HTTP_PARTIAL
                    if (code != HttpURLConnection.HTTP_OK && !isPartial) {
                        throw IOException("HTTP $code")
                    }

                    if (!isPartial && (downloadedBytes > 0L || isReused)) {
                        downloadedBytes = 0L
                        partFile.delete()
                        totalDownloadedAtomic.set(0L)
                        speedTracker.reset(System.currentTimeMillis(), 0L)
                    }

                    val contentLength = conn.contentLengthLong
                    if (contentLength > 0L) {
                        totalBytes = if (isPartial) downloadedBytes + contentLength else contentLength
                        totalBytesAtomic.set(totalBytes)
                    }

                    if (totalBytes > 0L) {
                        val remaining = (totalBytes - downloadedBytes).coerceAtLeast(0L)
                        if (!hasEnoughFreeSpace(updatesDir, remaining)) {
                            return DownloadOutcome.Failed("insufficient_storage", totalBytes)
                        }
                    }

                    val buffer = ByteArray(SINGLE_STREAM_BUFFER_BYTES)
                    conn.inputStream.use { input ->
                        BufferedOutputStream(
                            FileOutputStream(partFile, isPartial),
                            SINGLE_STREAM_BUFFER_BYTES
                        ).use { out ->
                            while (true) {
                                if (token.cancelRequested.get()) {
                                    out.flush()
                                    return DownloadOutcome.Cancelled
                                }
                                if (token.pauseRequested.get()) {
                                    out.flush()
                                    if (totalBytes <= 0L || downloadedBytes < totalBytes) {
                                        return DownloadOutcome.Paused(downloadedBytes, totalBytes)
                                    }
                                    break
                                }
                                val read = input.read(buffer)
                                if (read == -1) break
                                if (read == 0) continue
                                out.write(buffer, 0, read)
                                downloadedBytes += read.toLong()
                                totalDownloadedAtomic.set(downloadedBytes)
                            }
                            out.flush()
                        }
                    }

                    if (totalBytes > 0L && downloadedBytes < totalBytes) {
                        throw IOException("Truncated single stream: $downloadedBytes / $totalBytes")
                    }
                    val finalTotal = if (totalBytes > 0L) totalBytes else downloadedBytes
                    emitProgressEvent(version, finalTotal, finalTotal, 0.0, 0L)
                    return DownloadOutcome.Completed(finalTotal)
                } catch (_: UntrustedUrlException) {
                    return DownloadOutcome.Failed("untrusted_url", totalBytes)
                } catch (_: Throwable) {
                    if (token.cancelRequested.get()) return DownloadOutcome.Cancelled
                    if (token.pauseRequested.get()) {
                        if (totalBytes > 0L && downloadedBytes >= totalBytes) {
                            return DownloadOutcome.Completed(totalBytes)
                        }
                        return DownloadOutcome.Paused(downloadedBytes, totalBytes)
                    }
                    attempt++
                    if (attempt > MAX_RETRIES) {
                        return DownloadOutcome.Failed("download_failed", totalBytes)
                    }
                    sleepInterruptibly(token, computeBackoffMs(attempt))
                } finally {
                    token.activeConnections.remove(0)
                    runCatching { conn?.disconnect() }
                }
            }
            return DownloadOutcome.Failed("download_failed", totalBytes)
        } finally {
            reporterActive.set(false)
            reporter.shutdown()
            runCatching { reporter.awaitTermination(1, TimeUnit.SECONDS) }
            runCatching { reusedConn?.disconnect() }
            token.activeConnections.clear()
        }
    }

    private fun finalizeVerifiedApk(
        token: DownloadRunToken,
        version: String,
        url: String,
        fileName: String,
        expectedSha256: String?,
        totalBytes: Long,
        updatesDir: File,
        partFile: File,
        chunksFile: File,
        chunksTmpFile: File,
        targetFile: File
    ) {
        if (!expectedSha256.isNullOrBlank()) {
            val verified = verifyFileSha256ConstantTime(partFile, expectedSha256)
            if (!verified) {
                cleanupFiles(partFile, chunksFile, chunksTmpFile)
                persistState(
                    this, "error", version, url, fileName, expectedSha256,
                    0L, totalBytes, null, "sha256_mismatch"
                )
                emitEvent(
                    mapOf(
                        "type" to "updateDownloadError",
                        "version" to version,
                        "errorCode" to "sha256_mismatch"
                    )
                )
                showCompletionNotification(
                    title = "Update verification failed",
                    text = "Please retry downloading OH Player v$version",
                    apkPath = null
                )
                stopCleanlyIfCurrent(token)
                return
            }
        }

        // Remove older APKs and stale sidecar files
        updatesDir.listFiles()?.forEach { f ->
            if (f.isFile && f.absolutePath != partFile.absolutePath && f.absolutePath != targetFile.absolutePath) {
                if (f.name.lowercase(Locale.US).endsWith(".apk") ||
                    f.name.lowercase(Locale.US).endsWith(".chunks.json") ||
                    f.name.lowercase(Locale.US).endsWith(".chunks.json.tmp")
                ) {
                    f.delete()
                }
            }
        }

        if (targetFile.exists()) targetFile.delete()
        if (!partFile.renameTo(targetFile)) {
            partFile.copyTo(targetFile, overwrite = true)
            partFile.delete()
        }
        chunksFile.delete()
        chunksTmpFile.delete()

        val finalSize = totalBytes.coerceAtLeast(targetFile.length())
        persistState(
            this, "readyToInstall", version, url, fileName, expectedSha256,
            finalSize, finalSize, targetFile.absolutePath, null
        )
        emitEvent(
            mapOf(
                "type" to "updateDownloadComplete",
                "version" to version,
                "apkPath" to targetFile.absolutePath,
                "filePath" to targetFile.absolutePath
            )
        )
        showCompletionNotification(
            title = "Update ready to install",
            text = "Tap to install OH Player v$version",
            apkPath = targetFile.absolutePath
        )
        stopCleanlyIfCurrent(token)
    }

    private fun resolveAndProbe(token: DownloadRunToken, originalUrl: String): ProbeResult {
        var currentUrl = originalUrl
        for (hop in 0..MAX_REDIRECTS) {
            if (!isAllowedUpdateUrl(currentUrl)) {
                throw UntrustedUrlException("Blocked untrusted update URL: $currentUrl")
            }
            val conn = (URL(currentUrl).openConnection() as HttpURLConnection).apply {
                connectTimeout = CONNECT_TIMEOUT_MS
                readTimeout = READ_TIMEOUT_MS
                instanceFollowRedirects = false
                setRequestProperty("User-Agent", USER_AGENT)
                setRequestProperty("Accept-Encoding", "identity")
                setRequestProperty("Connection", "keep-alive")
                setRequestProperty("Range", "bytes=0-0")
            }
            token.activeConnections[-1] = conn
            val code = try {
                conn.responseCode
            } catch (t: Throwable) {
                token.activeConnections.remove(-1)
                runCatching { conn.disconnect() }
                throw t
            }

            if (isRedirectCode(code)) {
                val location = conn.getHeaderField("Location")
                token.activeConnections.remove(-1)
                runCatching { conn.disconnect() }
                if (location.isNullOrBlank()) {
                    throw IOException("Redirect missing Location header")
                }
                currentUrl = URL(URL(currentUrl), location).toString()
                continue
            }

            val etag = conn.getHeaderField("ETag")?.trim()?.takeIf { it.isNotEmpty() }

            if (code == HttpURLConnection.HTTP_PARTIAL) {
                val parsedTotal = parseTotalFromContentRange(conn.getHeaderField("Content-Range"))
                token.activeConnections.remove(-1)
                runCatching { conn.inputStream?.close() }
                runCatching { conn.disconnect() }
                if (parsedTotal > 0L) {
                    return ProbeResult(
                        finalUrl = currentUrl,
                        supportsRanges = true,
                        totalBytes = parsedTotal,
                        etag = etag,
                        openSingleStreamConn = null
                    )
                }
                return ProbeResult(
                    finalUrl = currentUrl,
                    supportsRanges = false,
                    totalBytes = 0L,
                    etag = etag,
                    openSingleStreamConn = null
                )
            }

            if (code == HttpURLConnection.HTTP_OK) {
                val len = conn.contentLengthLong.coerceAtLeast(0L)
                token.activeConnections.remove(-1)
                return ProbeResult(
                    finalUrl = currentUrl,
                    supportsRanges = false,
                    totalBytes = len,
                    etag = etag,
                    openSingleStreamConn = conn
                )
            }

            if (code == 416) {
                token.activeConnections.remove(-1)
                runCatching { conn.disconnect() }
                return ProbeResult(
                    finalUrl = currentUrl,
                    supportsRanges = false,
                    totalBytes = 0L,
                    etag = etag,
                    openSingleStreamConn = null
                )
            }

            token.activeConnections.remove(-1)
            runCatching { conn.disconnect() }
            throw IOException("Probe failed with HTTP $code")
        }
        throw IOException("Too many redirects while resolving update URL")
    }

    private fun refreshResolvedUrl(
        token: DownloadRunToken,
        originalUrl: String,
        staleUrl: String,
        resolvedUrlRef: AtomicReference<String>
    ): String {
        synchronized(urlRefreshLock) {
            val current = resolvedUrlRef.get()
            if (current != staleUrl) return current
            val probe = resolveAndProbe(token, originalUrl)
            runCatching { probe.openSingleStreamConn?.disconnect() }
            resolvedUrlRef.set(probe.finalUrl)
            return probe.finalUrl
        }
    }

    private fun openValidatedRangeConnection(
        token: DownloadRunToken,
        initialUrl: String,
        rangeStart: Long,
        rangeEnd: Long,
        connKey: Int
    ): HttpURLConnection {
        var currentUrl = initialUrl
        for (hop in 0..MAX_REDIRECTS) {
            if (!isAllowedUpdateUrl(currentUrl)) {
                throw UntrustedUrlException("Blocked untrusted redirect URL: $currentUrl")
            }
            val conn = (URL(currentUrl).openConnection() as HttpURLConnection).apply {
                connectTimeout = CONNECT_TIMEOUT_MS
                readTimeout = READ_TIMEOUT_MS
                instanceFollowRedirects = false
                setRequestProperty("User-Agent", USER_AGENT)
                setRequestProperty("Accept-Encoding", "identity")
                setRequestProperty("Connection", "keep-alive")
                setRequestProperty("Range", "bytes=$rangeStart-$rangeEnd")
            }
            token.activeConnections[connKey] = conn
            val code = conn.responseCode
            if (isRedirectCode(code)) {
                val location = conn.getHeaderField("Location")
                token.activeConnections.remove(connKey)
                runCatching { conn.disconnect() }
                if (location.isNullOrBlank()) {
                    throw IOException("Redirect missing Location header")
                }
                currentUrl = URL(URL(currentUrl), location).toString()
                continue
            }
            return conn
        }
        throw IOException("Too many redirects on range connection")
    }

    private fun openValidatedSingleConnection(
        token: DownloadRunToken,
        initialUrl: String,
        resumeOffset: Long
    ): HttpURLConnection {
        var currentUrl = initialUrl
        for (hop in 0..MAX_REDIRECTS) {
            if (!isAllowedUpdateUrl(currentUrl)) {
                throw UntrustedUrlException("Blocked untrusted URL: $currentUrl")
            }
            val conn = (URL(currentUrl).openConnection() as HttpURLConnection).apply {
                connectTimeout = CONNECT_TIMEOUT_MS
                readTimeout = READ_TIMEOUT_MS
                instanceFollowRedirects = false
                setRequestProperty("User-Agent", USER_AGENT)
                setRequestProperty("Accept-Encoding", "identity")
                setRequestProperty("Connection", "keep-alive")
                if (resumeOffset > 0L) {
                    setRequestProperty("Range", "bytes=$resumeOffset-")
                }
            }
            token.activeConnections[0] = conn
            val code = conn.responseCode
            if (isRedirectCode(code)) {
                val location = conn.getHeaderField("Location")
                token.activeConnections.remove(0)
                runCatching { conn.disconnect() }
                if (location.isNullOrBlank()) {
                    throw IOException("Redirect missing Location header")
                }
                currentUrl = URL(URL(currentUrl), location).toString()
                continue
            }
            return conn
        }
        throw IOException("Too many redirects on single-stream download")
    }

    private fun createFreshChunks(totalBytes: Long): List<ChunkState> {
        val numChunks = if (totalBytes >= LARGE_FILE_THRESHOLD_BYTES) {
            MAX_PARALLEL_CONNECTIONS
        } else {
            DEFAULT_PARALLEL_CONNECTIONS
        }
        val chunkSize = totalBytes / numChunks
        val result = ArrayList<ChunkState>(numChunks)
        for (i in 0 until numChunks) {
            val start = i * chunkSize
            val end = if (i == numChunks - 1) totalBytes - 1L else (start + chunkSize - 1L)
            result.add(ChunkState(index = i, start = start, initialCurrent = start, end = end))
        }
        return result
    }

    private fun loadChunkPlanIfValid(
        chunksFile: File,
        partFile: File,
        expectedUrl: String,
        expectedVersion: String,
        expectedTotalBytes: Long,
        expectedEtag: String?
    ): List<ChunkState>? {
        if (!chunksFile.exists() || !partFile.exists()) return null
        if (partFile.length() != expectedTotalBytes) return null
        return runCatching {
            val json = JSONObject(chunksFile.readText(Charsets.UTF_8))
            if (json.optString("url") != expectedUrl) return null
            if (json.optString("version") != expectedVersion) return null
            if (json.optLong("totalBytes", -1L) != expectedTotalBytes) return null
            val savedEtag = json.optString("etag").trim().takeIf { it.isNotEmpty() }
            if (savedEtag != null && expectedEtag != null && savedEtag != expectedEtag) {
                return null
            }
            val arr = json.optJSONArray("chunks") ?: return null
            if (arr.length() == 0) return null
            val parsed = ArrayList<ChunkState>(arr.length())
            for (i in 0 until arr.length()) {
                val item = arr.getJSONObject(i)
                val start = item.getLong("start")
                val current = item.getLong("current")
                val end = item.getLong("end")
                if (start < 0L || end < start || current < start || current > end + 1L) {
                    return null
                }
                parsed.add(ChunkState(index = i, start = start, initialCurrent = current, end = end))
            }
            // Validate contiguous, non-overlapping full coverage of [0, expectedTotalBytes - 1]
            parsed.sortBy { it.start }
            if (parsed.first().start != 0L || parsed.last().end != expectedTotalBytes - 1L) {
                return null
            }
            for (i in 0 until parsed.size - 1) {
                if (parsed[i].end + 1L != parsed[i + 1].start) {
                    return null
                }
            }
            parsed
        }.getOrNull()
    }

    private fun saveChunkPlanAtomically(
        chunksFile: File,
        chunksTmpFile: File,
        version: String,
        url: String,
        fileName: String,
        sha256: String?,
        totalBytes: Long,
        etag: String?,
        chunks: List<ChunkState>
    ) {
        runCatching {
            val arr = JSONArray()
            for (chunk in chunks) {
                arr.put(
                    JSONObject().apply {
                        put("index", chunk.index)
                        put("start", chunk.start)
                        put("current", chunk.current.get())
                        put("end", chunk.end)
                    }
                )
            }
            val root = JSONObject().apply {
                put("version", version)
                put("url", url)
                put("fileName", fileName)
                if (!sha256.isNullOrBlank()) put("sha256", sha256)
                put("totalBytes", totalBytes)
                if (!etag.isNullOrBlank()) put("etag", etag)
                put("chunks", arr)
            }
            chunksTmpFile.writeText(root.toString(), Charsets.UTF_8)
            if (!chunksTmpFile.renameTo(chunksFile)) {
                chunksTmpFile.copyTo(chunksFile, overwrite = true)
                chunksTmpFile.delete()
            }
        }
    }

    private fun validateContentRangeHeader(
        header: String?,
        expectedStart: Long,
        expectedTotal: Long
    ) {
        if (header.isNullOrBlank()) return
        val match = CONTENT_RANGE_REGEX.matchEntire(header.trim()) ?: return
        val respStart = match.groupValues[1].toLongOrNull() ?: return
        val respTotal = match.groupValues[3].toLongOrNull()
        if (respStart != expectedStart) {
            throw IOException("Mismatched Content-Range start: expected $expectedStart, got $respStart")
        }
        if (respTotal != null && expectedTotal > 0L && respTotal != expectedTotal) {
            throw IOException("Mismatched Content-Range total: expected $expectedTotal, got $respTotal")
        }
    }

    private fun parseTotalFromContentRange(header: String?): Long {
        if (header.isNullOrBlank()) return -1L
        val match = CONTENT_RANGE_REGEX.matchEntire(header.trim()) ?: return -1L
        return match.groupValues[3].toLongOrNull() ?: -1L
    }

    private fun verifyFileSha256ConstantTime(file: File, expectedSha256: String): Boolean {
        val normalized = expectedSha256.trim().lowercase(Locale.US)
        if (!SHA256_HEX_REGEX.matches(normalized)) return false
        val actual = computeFileSha256Hex(file)
        return MessageDigest.isEqual(
            actual.toByteArray(Charsets.UTF_8),
            normalized.toByteArray(Charsets.UTF_8)
        )
    }

    private fun computeFileSha256Hex(file: File): String {
        val digest = MessageDigest.getInstance("SHA-256")
        file.inputStream().use { input ->
            val buf = ByteArray(SHA256_BUFFER_BYTES)
            while (true) {
                val read = input.read(buf)
                if (read == -1) break
                digest.update(buf, 0, read)
            }
        }
        return digest.digest().joinToString("") { "%02x".format(Locale.US, it) }
    }

    private fun hasEnoughFreeSpace(dir: File, requiredBytes: Long): Boolean {
        val available = getAvailableBytes(dir)
        val totalRequired = requiredBytes + FREE_SPACE_BUFFER_BYTES
        return !(available in 1 until totalRequired)
    }

    private fun getAvailableBytes(dir: File): Long {
        return runCatching {
            StatFs(dir.absolutePath).availableBytes
        }.getOrDefault(0L)
    }

    private fun checkCancelBeforeWork(
        token: DownloadRunToken,
        partFile: File,
        chunksFile: File,
        chunksTmpFile: File,
        version: String
    ): Boolean {
        if (!token.cancelRequested.get()) return false
        handleCancelledExit(token, partFile, chunksFile, chunksTmpFile, version)
        return true
    }

    private fun handleCancelledExit(
        token: DownloadRunToken,
        partFile: File,
        chunksFile: File,
        chunksTmpFile: File,
        version: String
    ) {
        // Only delete files and stop the service if no newer run superseded this cancelled run
        val superseded = currentRunToken.get() != null && currentRunToken.get() !== token
        if (superseded) return
        cleanupFiles(partFile, chunksFile, chunksTmpFile)
        clearPersistedState(this)
        emitEvent(mapOf("type" to "updateDownloadCancelled", "version" to version))
        stopCleanlyIfCurrent(token)
    }

    private fun handlePausedExit(
        token: DownloadRunToken,
        version: String,
        url: String,
        fileName: String,
        expectedSha256: String?,
        downloadedBytes: Long,
        totalBytes: Long
    ) {
        // If a newer Resume run already replaced `currentRunToken`, skip emitting stale pause state
        if (!currentRunToken.compareAndSet(token, null)) {
            return
        }
        persistState(
            this, "paused", version, url, fileName, expectedSha256,
            downloadedBytes, totalBytes, null, null
        )
        emitEvent(
            mapOf(
                "type" to "updateDownloadPaused",
                "version" to version,
                "downloadedBytes" to downloadedBytes,
                "totalBytes" to totalBytes
            )
        )
        val pct = if (totalBytes > 0L) ((downloadedBytes * 100L) / totalBytes).toInt().coerceIn(0, 100) else 0
        promoteForeground(
            percent = pct,
            downloaded = downloadedBytes,
            total = totalBytes,
            speedBytesPerSec = 0.0,
            paused = true
        )
        isDownloading.set(false)
    }

    private fun emitErrorAndStop(
        token: DownloadRunToken,
        version: String,
        url: String,
        fileName: String,
        expectedSha256: String?,
        totalBytes: Long,
        errorCode: String,
        notifTitle: String,
        notifText: String
    ) {
        if (currentRunToken.get() != null && currentRunToken.get() !== token) return
        persistState(
            this, "error", version, url, fileName, expectedSha256,
            0L, totalBytes, null, errorCode
        )
        emitEvent(
            mapOf(
                "type" to "updateDownloadError",
                "version" to version,
                "errorCode" to errorCode,
                "insufficientStorage" to (errorCode == "insufficient_storage")
            )
        )
        showCompletionNotification(title = notifTitle, text = notifText, apkPath = null)
        stopCleanlyIfCurrent(token)
    }

    private fun emitProgressEvent(
        version: String,
        downloadedBytes: Long,
        totalBytes: Long,
        speedBytesPerSec: Double,
        etaMs: Long
    ) {
        val progress = if (totalBytes > 0L) {
            (downloadedBytes.toDouble() / totalBytes.toDouble()).coerceIn(0.0, 1.0)
        } else 0.0
        emitEvent(
            mapOf(
                "type" to "updateDownloadProgress",
                "version" to version,
                "downloadedBytes" to downloadedBytes,
                "totalBytes" to totalBytes,
                "progress" to progress,
                "speedBytesPerSec" to speedBytesPerSec,
                "etaMs" to etaMs
            )
        )
    }

    private fun sleepInterruptibly(token: DownloadRunToken, totalMs: Long) {
        var remaining = totalMs
        while (remaining > 0L && !token.cancelRequested.get() && !token.pauseRequested.get()) {
            val step = min(100L, remaining)
            runCatching { Thread.sleep(step) }
            remaining -= step
        }
    }

    private fun computeBackoffMs(attempt: Int): Long {
        return min(MAX_BACKOFF_MS, (1000L * 2.0.pow((attempt - 1).toDouble())).toLong())
    }

    private fun cleanupTempArtifacts(fileName: String) {
        val safeName = sanitizeFileName(fileName)
        if (safeName.isBlank()) return
        val updatesDir = File(cacheDir, "updates")
        cleanupFiles(
            File(updatesDir, "$safeName.part"),
            File(updatesDir, "$safeName.chunks.json"),
            File(updatesDir, "$safeName.chunks.json.tmp")
        )
    }

    private fun cleanupFiles(vararg files: File) {
        for (f in files) {
            runCatching { if (f.exists()) f.delete() }
        }
    }

    private fun readSavedPrefs(): JSONObject? {
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val raw = prefs.getString(PREF_KEY_STATE, null) ?: return null
        return runCatching { JSONObject(raw) }.getOrNull()
    }

    private fun sanitizeFileName(raw: String): String {
        return raw.replace(Regex("[^a-zA-Z0-9._-]"), "_")
    }

    private fun isRedirectCode(code: Int): Boolean {
        return code == HttpURLConnection.HTTP_MOVED_PERM ||
            code == HttpURLConnection.HTTP_MOVED_TEMP ||
            code == HttpURLConnection.HTTP_SEE_OTHER ||
            code == 307 ||
            code == 308
    }

    /**
     * Stops the foreground service only when no newer download run has superseded [token].
     */
    private fun stopCleanlyIfCurrent(token: DownloadRunToken?) {
        if (token != null) {
            currentRunToken.compareAndSet(token, null)
        }
        if (currentRunToken.get() != null) {
            return
        }
        isDownloading.set(false)
        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(NotificationManager::class.java) ?: return
            if (manager.getNotificationChannel(CHANNEL_ID) == null) {
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    "App Updates",
                    NotificationManager.IMPORTANCE_LOW
                ).apply {
                    description = "Background APK update download progress"
                    setShowBadge(false)
                }
                manager.createNotificationChannel(channel)
            }
        }
    }

    private fun promoteForeground(
        percent: Int,
        downloaded: Long,
        total: Long,
        speedBytesPerSec: Double,
        paused: Boolean
    ) {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val openPending = PendingIntent.getActivity(
            this, 30, openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val cancelIntent = Intent(this, UpdateDownloadService::class.java).apply {
            action = ACTION_CANCEL_DOWNLOAD
        }
        val cancelPending = PendingIntent.getService(
            this, 31, cancelIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val toggleIntent = Intent(this, UpdateDownloadService::class.java).apply {
            action = if (paused) ACTION_RESUME_DOWNLOAD else ACTION_PAUSE_DOWNLOAD
        }
        val togglePending = PendingIntent.getService(
            this, 32, toggleIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val contentText = if (paused) {
            "Paused ($percent%)"
        } else if (speedBytesPerSec > 0.0) {
            val mbps = speedBytesPerSec / (1024.0 * 1024.0)
            if (mbps >= 1.0) {
                String.format(Locale.US, "Downloading %d%% • %.1f MB/s", percent, mbps)
            } else {
                val kbps = speedBytesPerSec / 1024.0
                String.format(Locale.US, "Downloading %d%% • %.0f KB/s", percent, kbps)
            }
        } else {
            "Downloading $percent%"
        }

        val notification = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_clip_export)
            .setContentTitle("OH Player Update")
            .setContentText(contentText)
            .setContentIntent(openPending)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setOngoing(!paused)
            .setProgress(100, percent.coerceIn(0, 100), total <= 0L && !paused)
            .addAction(
                R.drawable.ic_media_stop,
                if (paused) "Resume" else "Pause",
                togglePending
            )
            .addAction(R.drawable.ic_media_stop, "Cancel", cancelPending)
            .build()

        runCatching {
            val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC
            } else 0
            ServiceCompat.startForeground(this, NOTIFICATION_ID, notification, type)
        }
    }

    private fun showCompletionNotification(title: String, text: String, apkPath: String?) {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            if (!apkPath.isNullOrBlank()) {
                putExtra(EXTRA_INSTALL_APK_PATH, apkPath)
            }
        }
        val openPending = PendingIntent.getActivity(
            this, 33, openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val notification = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_clip_export)
            .setContentTitle(title)
            .setContentText(text)
            .setContentIntent(openPending)
            .setAutoCancel(true)
            .setOngoing(false)
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .build()
        val manager = getSystemService(NotificationManager::class.java)
        manager?.notify(COMPLETION_NOTIFICATION_ID, notification)
    }

    private fun emitEvent(payload: Map<String, Any?>) {
        runCatching { eventListener?.invoke(payload) }
    }

    companion object {
        const val CHANNEL_ID = "oh_player_update_download"
        const val NOTIFICATION_ID = 1003
        const val COMPLETION_NOTIFICATION_ID = 1004
        const val PREFS_NAME = "FlutterSharedPreferences"
        const val PREF_KEY_STATE = "flutter.oh_update_download_state"
        const val FREE_SPACE_BUFFER_BYTES = 32L * 1024L * 1024L

        private const val REPO_OWNER = "Elhendawy-1"
        private const val REPO_NAME = "OHPlayer"
        private const val USER_AGENT = "OHPlayer-Updater"

        private const val CONNECT_TIMEOUT_MS = 15_000
        private const val READ_TIMEOUT_MS = 30_000
        private const val MAX_REDIRECTS = 6
        private const val MAX_RETRIES = 4
        private const val MAX_CHUNK_RETRIES = 4
        private const val MAX_BACKOFF_MS = 15_000L

        private const val MIN_PARALLEL_SIZE_BYTES = 4L * 1024L * 1024L
        private const val LARGE_FILE_THRESHOLD_BYTES = 16L * 1024L * 1024L
        private const val DEFAULT_PARALLEL_CONNECTIONS = 4
        private const val MAX_PARALLEL_CONNECTIONS = 6

        private const val CHUNK_IO_BUFFER_BYTES = 256 * 1024
        private const val SINGLE_STREAM_BUFFER_BYTES = 256 * 1024
        private const val SHA256_BUFFER_BYTES = 256 * 1024

        private const val REPORT_INTERVAL_MS = 500L
        private const val PERSIST_EVERY_N_TICKS = 2
        private const val SPEED_WINDOW_MS = 3_000L
        private const val SPEED_EMA_ALPHA = 0.35

        private val CONTENT_RANGE_REGEX = Regex("""^bytes\s+(\d+)-(\d+)/(\d+|\*)$""", RegexOption.IGNORE_CASE)
        private val SHA256_HEX_REGEX = Regex("""^[0-9a-f]{64}$""")
        private val ALLOWED_CDN_HOSTS = setOf(
            "objects.githubusercontent.com",
            "release-assets.githubusercontent.com",
            "github-releases.githubusercontent.com"
        )

        const val ACTION_START_DOWNLOAD = "com.ohplayer.app.ACTION_START_UPDATE_DOWNLOAD"
        const val ACTION_PAUSE_DOWNLOAD = "com.ohplayer.app.ACTION_PAUSE_UPDATE_DOWNLOAD"
        const val ACTION_RESUME_DOWNLOAD = "com.ohplayer.app.ACTION_RESUME_UPDATE_DOWNLOAD"
        const val ACTION_CANCEL_DOWNLOAD = "com.ohplayer.app.ACTION_CANCEL_UPDATE_DOWNLOAD"

        const val EXTRA_URL = "url"
        const val EXTRA_VERSION = "version"
        const val EXTRA_FILE_NAME = "fileName"
        const val EXTRA_SHA256 = "sha256"
        const val EXTRA_INSTALL_APK_PATH = "installApkPath"

        val isDownloading = AtomicBoolean(false)

        @Volatile
        var eventListener: ((Map<String, Any?>) -> Unit)? = null

        /**
         * Strictly mirrors Dart `AppUpdateSecurity.isAllowedApkDownloadUrl`.
         * Rejects non-HTTPS, credentials, control characters, path traversal, and untrusted hosts.
         */
        fun isAllowedUpdateUrl(rawUrl: String): Boolean {
            val trimmed = rawUrl.trim()
            if (trimmed.isEmpty() || hasControlChars(trimmed)) return false
            val uri = runCatching { URI(trimmed) }.getOrNull() ?: return false
            if (!uri.scheme.equals("https", ignoreCase = true)) return false
            if (!uri.rawUserInfo.isNullOrEmpty()) return false
            val host = uri.host?.lowercase(Locale.US) ?: return false
            val path = uri.rawPath.orEmpty()
            if (path.contains("..")) return false
            if (host == "github.com") {
                return path.startsWith("/$REPO_OWNER/$REPO_NAME/releases/download/") &&
                    path.lowercase(Locale.US).endsWith(".apk")
            }
            if (host == "raw.githubusercontent.com") {
                return path.startsWith("/$REPO_OWNER/$REPO_NAME/") &&
                    path.lowercase(Locale.US).endsWith(".apk")
            }
            return host in ALLOWED_CDN_HOSTS
        }

        /**
         * Strictly mirrors Dart `AppUpdateSecurity.isAllowedBrowserUpdateUrl`.
         * Allows only verified OH Player APK URLs and GitHub releases pages over HTTPS.
         */
        fun isAllowedBrowserUpdateUrl(rawUrl: String): Boolean {
            val trimmed = rawUrl.trim()
            if (trimmed.isEmpty() || hasControlChars(trimmed)) return false
            if (isAllowedUpdateUrl(trimmed)) return true
            val uri = runCatching { URI(trimmed) }.getOrNull() ?: return false
            if (!uri.scheme.equals("https", ignoreCase = true)) return false
            if (!uri.rawUserInfo.isNullOrEmpty()) return false
            val host = uri.host?.lowercase(Locale.US) ?: return false
            val path = uri.rawPath.orEmpty()
            if (path.contains("..")) return false
            return host == "github.com" && (
                path == "/$REPO_OWNER/$REPO_NAME/releases" ||
                    path == "/$REPO_OWNER/$REPO_NAME/releases/latest" ||
                    path.startsWith("/$REPO_OWNER/$REPO_NAME/releases/tag/")
                )
        }

        private fun hasControlChars(raw: String): Boolean {
            for (ch in raw) {
                val code = ch.code
                if (code <= 0x1F || code == 0x7F) return true
            }
            return false
        }

        fun startDownload(
            context: Context,
            url: String,
            version: String,
            fileName: String,
            sha256: String?
        ) {
            val intent = Intent(context, UpdateDownloadService::class.java).apply {
                action = ACTION_START_DOWNLOAD
                putExtra(EXTRA_URL, url)
                putExtra(EXTRA_VERSION, version)
                putExtra(EXTRA_FILE_NAME, fileName)
                if (!sha256.isNullOrBlank()) putExtra(EXTRA_SHA256, sha256)
            }
            ContextCompat.startForegroundService(context, intent)
        }

        fun pauseDownload(context: Context) {
            val intent = Intent(context, UpdateDownloadService::class.java).apply {
                action = ACTION_PAUSE_DOWNLOAD
            }
            context.startService(intent)
        }

        fun resumeDownload(
            context: Context,
            url: String? = null,
            version: String? = null,
            fileName: String? = null,
            sha256: String? = null
        ) {
            val intent = Intent(context, UpdateDownloadService::class.java).apply {
                action = ACTION_RESUME_DOWNLOAD
                if (!url.isNullOrBlank()) putExtra(EXTRA_URL, url)
                if (!version.isNullOrBlank()) putExtra(EXTRA_VERSION, version)
                if (!fileName.isNullOrBlank()) putExtra(EXTRA_FILE_NAME, fileName)
                if (!sha256.isNullOrBlank()) putExtra(EXTRA_SHA256, sha256)
            }
            ContextCompat.startForegroundService(context, intent)
        }

        fun cancelDownload(context: Context) {
            val intent = Intent(context, UpdateDownloadService::class.java).apply {
                action = ACTION_CANCEL_DOWNLOAD
            }
            context.startService(intent)
        }

        fun persistState(
            context: Context,
            phase: String,
            version: String,
            url: String,
            fileName: String,
            sha256: String?,
            downloadedBytes: Long,
            totalBytes: Long,
            apkPath: String?,
            errorMessage: String?
        ) {
            runCatching {
                val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                val existing = prefs.getString(PREF_KEY_STATE, null)
                    ?.let { runCatching { JSONObject(it) }.getOrNull() }
                val obj = (existing ?: JSONObject()).apply {
                    put("phase", phase)
                    put("version", version)
                    put("url", url)
                    put("fileName", fileName)
                    if (!sha256.isNullOrBlank()) put("sha256", sha256)
                    put("downloadedBytes", downloadedBytes)
                    put("totalBytes", totalBytes)
                    put("downloadProgress", if (totalBytes > 0L) downloadedBytes.toDouble() / totalBytes else 0.0)
                    put("isPaused", phase == "paused")
                    put("insufficientStorage", errorMessage == "insufficient_storage")
                    if (!apkPath.isNullOrBlank()) {
                        put("downloadedApkPath", apkPath)
                    } else {
                        remove("downloadedApkPath")
                    }
                    if (!errorMessage.isNullOrBlank()) {
                        put("errorMessage", errorMessage)
                    } else {
                        remove("errorMessage")
                    }
                }
                prefs.edit()
                    .putString(PREF_KEY_STATE, obj.toString())
                    .apply()
            }
        }

        fun clearPersistedState(context: Context) {
            runCatching {
                context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                    .edit()
                    .remove(PREF_KEY_STATE)
                    .apply()
            }
        }
    }
}
