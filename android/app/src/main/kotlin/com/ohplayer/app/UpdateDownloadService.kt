package com.ohplayer.app

import android.app.Notification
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
import org.json.JSONObject
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.min
import kotlin.math.pow

/**
 * `dataSync` foreground service for resilient background APK update downloads.
 *
 * Features:
 * - HTTP `Range` pause/resume
 * - Exponential-backoff retry on transient network drops
 * - `StatFs` free-space pre-check (`contentLength + 32MB` -> `insufficient_storage`)
 * - Live byte progress, speed (bytes/sec), and ETA via callback & notification
 * - Duplicate-download prevention
 * - Temp `.part` cleanup on cancel/error
 * - Streaming SHA-256 verification before `readyToInstall`
 * - Completion notification with Install tap action
 * - Persistent download state in `SharedPreferences` (`oh_update_download_state`)
 */
class UpdateDownloadService : Service() {

    private val executor = Executors.newSingleThreadExecutor()
    private val cancelRequested = AtomicBoolean(false)
    private val pauseRequested = AtomicBoolean(false)
    private var activeUrl: String = ""
    private var activeVersion: String = ""
    private var activeFileName: String = ""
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
                val url = intent.getStringExtra(EXTRA_URL).orEmpty()
                val version = intent.getStringExtra(EXTRA_VERSION).orEmpty()
                val fileName = intent.getStringExtra(EXTRA_FILE_NAME).orEmpty()
                    .ifBlank { "OH-Player-v$version.apk" }
                val expectedSha256 = intent.getStringExtra(EXTRA_SHA256)
                if (url.isBlank()) {
                    stopCleanly()
                    return START_NOT_STICKY
                }
                if (isDownloading.get() && activeUrl == url) {
                    // Duplicate-download prevention
                    return START_NOT_STICKY
                }
                activeUrl = url
                activeVersion = version
                activeFileName = fileName
                activeSha256 = expectedSha256
                cancelRequested.set(false)
                pauseRequested.set(false)
                isDownloading.set(true)
                promoteForeground(0, 0L, 0L, 0.0, paused = false)
                executor.execute { runDownloadLoop(url, version, fileName, expectedSha256) }
            }
            ACTION_PAUSE_DOWNLOAD -> {
                pauseRequested.set(true)
            }
            ACTION_RESUME_DOWNLOAD -> {
                val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                val raw = prefs.getString(PREF_KEY_STATE, null)
                val obj = runCatching { JSONObject(raw ?: "{}") }.getOrNull()
                val url = intent.getStringExtra(EXTRA_URL)?.takeIf { it.isNotBlank() }
                    ?: obj?.optString("url").orEmpty().ifBlank { activeUrl }
                val version = intent.getStringExtra(EXTRA_VERSION)?.takeIf { it.isNotBlank() }
                    ?: obj?.optString("version").orEmpty().ifBlank { activeVersion }
                val fileName = intent.getStringExtra(EXTRA_FILE_NAME)?.takeIf { it.isNotBlank() }
                    ?: obj?.optString("fileName").orEmpty().ifBlank { activeFileName.ifBlank { "OH-Player-v$version.apk" } }
                val expectedSha256 = intent.getStringExtra(EXTRA_SHA256)
                    ?: obj?.optString("sha256")?.takeIf { it.isNotBlank() } ?: activeSha256
                if (url.isNotBlank() && !isDownloading.get()) {
                    activeUrl = url
                    activeVersion = version
                    activeFileName = fileName
                    activeSha256 = expectedSha256
                    cancelRequested.set(false)
                    pauseRequested.set(false)
                    isDownloading.set(true)
                    promoteForeground(0, 0L, 0L, 0.0, paused = false)
                    executor.execute { runDownloadLoop(url, version, fileName, expectedSha256) }
                }
            }
            ACTION_CANCEL_DOWNLOAD -> {
                cancelRequested.set(true)
                pauseRequested.set(false)
                val updatesDir = File(cacheDir, "updates")
                val safeName = activeFileName.replace(Regex("[^a-zA-Z0-9._-]"), "_")
                if (safeName.isNotBlank()) {
                    File(updatesDir, "$safeName.part").delete()
                }
                clearPersistedState(this)
                emitEvent(mapOf("type" to "updateDownloadCancelled", "version" to activeVersion))
                stopCleanly()
            }
            else -> {
                if (!isDownloading.get()) stopSelf()
            }
        }
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        isDownloading.set(false)
        executor.shutdownNow()
        super.onDestroy()
    }

    private fun runDownloadLoop(
        url: String,
        version: String,
        fileName: String,
        expectedSha256: String?
    ) {
        val safeName = fileName.replace(Regex("[^a-zA-Z0-9._-]"), "_")
        val updatesDir = File(cacheDir, "updates").apply { mkdirs() }
        val partFile = File(updatesDir, "$safeName.part")
        val targetFile = File(updatesDir, safeName)

        var attempt = 0
        var totalBytes = 0L
        var downloadedBytes = if (partFile.exists()) partFile.length() else 0L

        while (attempt <= MAX_RETRIES) {
            if (cancelRequested.get()) {
                partFile.delete()
                clearPersistedState(this)
                emitEvent(mapOf("type" to "updateDownloadCancelled", "version" to version))
                stopCleanly()
                return
            }
            if (pauseRequested.get()) {
                persistState(this, "paused", version, url, fileName, expectedSha256, downloadedBytes, totalBytes, null, null)
                emitEvent(
                    mapOf(
                        "type" to "updateDownloadPaused",
                        "version" to version,
                        "downloadedBytes" to downloadedBytes,
                        "totalBytes" to totalBytes
                    )
                )
                promoteForeground(
                    percent = if (totalBytes > 0L) ((downloadedBytes * 100L) / totalBytes).toInt() else 0,
                    downloaded = downloadedBytes,
                    total = totalBytes,
                    speedBytesPerSec = 0.0,
                    paused = true
                )
                isDownloading.set(false)
                return
            }

            var conn: HttpURLConnection? = null
            try {
                conn = (URL(url).openConnection() as HttpURLConnection).apply {
                    connectTimeout = 15_000
                    readTimeout = 30_000
                    instanceFollowRedirects = true
                    setRequestProperty("User-Agent", "OHPlayer-Updater")
                    if (downloadedBytes > 0L) {
                        setRequestProperty("Range", "bytes=$downloadedBytes-")
                    }
                }
                val code = conn.responseCode
                val isPartial = code == HttpURLConnection.HTTP_PARTIAL
                if (code != HttpURLConnection.HTTP_OK && !isPartial) {
                    throw IllegalStateException("HTTP $code")
                }
                if (!isPartial && downloadedBytes > 0L) {
                    downloadedBytes = 0L
                    partFile.delete()
                }
                val contentLength = conn.contentLengthLong
                if (contentLength > 0L) {
                    totalBytes = if (isPartial) downloadedBytes + contentLength else contentLength
                    // StatFs free-space pre-check: require remaining + 32MB headroom
                    val remaining = (totalBytes - downloadedBytes).coerceAtLeast(0L)
                    val required = remaining + FREE_SPACE_BUFFER_BYTES
                    val available = getAvailableBytes(updatesDir)
                    if (available in 1 until required) {
                        partFile.delete()
                        persistState(
                            this, "error", version, url, fileName, expectedSha256,
                            0L, totalBytes, null, "insufficient_storage"
                        )
                        emitEvent(
                            mapOf(
                                "type" to "updateDownloadError",
                                "version" to version,
                                "errorCode" to "insufficient_storage",
                                "insufficientStorage" to true
                            )
                        )
                        showCompletionNotification(
                            title = "Update download failed",
                            text = "Insufficient storage space",
                            apkPath = null
                        )
                        stopCleanly()
                        return
                    }
                }

                val buffer = ByteArray(16 * 1024)
                var lastSampleAt = System.currentTimeMillis()
                var lastSampleBytes = downloadedBytes
                var speed = 0.0
                var lastNotifAt = 0L

                conn.inputStream.use { input ->
                    FileOutputStream(partFile, isPartial).use { out ->
                        while (true) {
                            if (cancelRequested.get()) {
                                out.flush()
                                partFile.delete()
                                clearPersistedState(this)
                                emitEvent(mapOf("type" to "updateDownloadCancelled", "version" to version))
                                stopCleanly()
                                return
                            }
                            if (pauseRequested.get()) {
                                out.flush()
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
                                promoteForeground(
                                    percent = if (totalBytes > 0L) ((downloadedBytes * 100L) / totalBytes).toInt() else 0,
                                    downloaded = downloadedBytes,
                                    total = totalBytes,
                                    speedBytesPerSec = 0.0,
                                    paused = true
                                )
                                isDownloading.set(false)
                                return
                            }
                            val read = input.read(buffer)
                            if (read == -1) break
                            out.write(buffer, 0, read)
                            downloadedBytes += read

                            val now = System.currentTimeMillis()
                            val dt = now - lastSampleAt
                            if (dt >= 300L) {
                                val dBytes = (downloadedBytes - lastSampleBytes).coerceAtLeast(0L)
                                speed = (dBytes * 1000.0) / dt.toDouble()
                                lastSampleAt = now
                                lastSampleBytes = downloadedBytes
                            }
                            if (now - lastNotifAt >= 350L) {
                                lastNotifAt = now
                                val pct = if (totalBytes > 0L) {
                                    ((downloadedBytes * 100L) / totalBytes).toInt().coerceIn(0, 100)
                                } else 0
                                val etaMs = if (totalBytes > downloadedBytes && speed > 0.0) {
                                    (((totalBytes - downloadedBytes) * 1000.0) / speed).toLong()
                                } else 0L
                                persistState(
                                    this, "downloading", version, url, fileName, expectedSha256,
                                    downloadedBytes, totalBytes, null, null
                                )
                                promoteForeground(pct, downloadedBytes, totalBytes, speed, paused = false)
                                emitEvent(
                                    mapOf(
                                        "type" to "updateDownloadProgress",
                                        "version" to version,
                                        "downloadedBytes" to downloadedBytes,
                                        "totalBytes" to totalBytes,
                                        "progress" to (if (totalBytes > 0L) downloadedBytes.toDouble() / totalBytes else 0.0),
                                        "speedBytesPerSec" to speed,
                                        "etaMs" to etaMs
                                    )
                                )
                            }
                        }
                        out.flush()
                    }
                }

                // SHA-256 verification before readyToInstall
                if (!expectedSha256.isNullOrBlank()) {
                    val actual = computeFileSha256Hex(partFile)
                    if (!actual.equals(expectedSha256.trim(), ignoreCase = true)) {
                        partFile.delete()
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
                        stopCleanly()
                        return
                    }
                }

                if (targetFile.exists()) targetFile.delete()
                if (!partFile.renameTo(targetFile)) {
                    partFile.copyTo(targetFile, overwrite = true)
                    partFile.delete()
                }
                persistState(
                    this, "readyToInstall", version, url, fileName, expectedSha256,
                    totalBytes.coerceAtLeast(targetFile.length()),
                    totalBytes.coerceAtLeast(targetFile.length()),
                    targetFile.absolutePath, null
                )
                emitEvent(
                    mapOf(
                        "type" to "updateDownloadReady",
                        "version" to version,
                        "apkPath" to targetFile.absolutePath
                    )
                )
                showCompletionNotification(
                    title = "Update ready to install",
                    text = "Tap to install OH Player v$version",
                    apkPath = targetFile.absolutePath
                )
                stopCleanly()
                return
            } catch (t: Throwable) {
                attempt++
                if (attempt > MAX_RETRIES || cancelRequested.get()) {
                    partFile.delete()
                    persistState(
                        this, "error", version, url, fileName, expectedSha256,
                        0L, totalBytes, null, "download_failed"
                    )
                    emitEvent(
                        mapOf(
                            "type" to "updateDownloadError",
                            "version" to version,
                            "errorCode" to "download_failed"
                        )
                    )
                    showCompletionNotification(
                        title = "Update download failed",
                        text = "Tap to retry OH Player v$version",
                        apkPath = null
                    )
                    stopCleanly()
                    return
                }
                val backoffMs = min(15_000L, (1000L * 2.0.pow(attempt.toDouble())).toLong())
                runCatching { Thread.sleep(backoffMs) }
            } finally {
                runCatching { conn?.disconnect() }
            }
        }
    }

    private fun computeFileSha256Hex(file: File): String {
        val digest = MessageDigest.getInstance("SHA-256")
        file.inputStream().use { input ->
            val buf = ByteArray(16 * 1024)
            while (true) {
                val read = input.read(buf)
                if (read == -1) break
                digest.update(buf, 0, read)
            }
        }
        return digest.digest().joinToString("") { "%02x".format(it) }
    }

    private fun getAvailableBytes(dir: File): Long {
        return runCatching {
            val stat = StatFs(dir.absolutePath)
            stat.availableBytes
        }.getOrDefault(0L)
    }

    private fun stopCleanly() {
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
            "Downloading $percent% • %.1f MB/s".format(mbps)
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
        private const val MAX_RETRIES = 4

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

        fun resumeDownload(context: Context) {
            val intent = Intent(context, UpdateDownloadService::class.java).apply {
                action = ACTION_RESUME_DOWNLOAD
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
                val obj = JSONObject().apply {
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
                    if (!apkPath.isNullOrBlank()) put("downloadedApkPath", apkPath)
                    if (!errorMessage.isNullOrBlank()) put("errorMessage", errorMessage)
                }
                context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                    .edit()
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
