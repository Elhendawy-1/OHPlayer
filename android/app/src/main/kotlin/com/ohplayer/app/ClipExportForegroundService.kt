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
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat

/**
 * Lightweight foreground notification service (`dataSync`) that keeps active
 * offline MP4/GIF/Audio clip exports alive when the app moves to background,
 * displays real-time 0..100% progress, and provides a one-tap Cancel button.
 */
class ClipExportForegroundService : Service() {

    private var activeExportId: String = ""
    private var activeFormat: String = "mp4"
    private var lastPercent: Int = -1

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        ensureChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        ensureChannel()
        when (intent?.action) {
            ACTION_START_EXPORT -> {
                val exportId = intent.getStringExtra(EXTRA_EXPORT_ID).orEmpty()
                val format = intent.getStringExtra(EXTRA_FORMAT)?.lowercase() ?: "mp4"
                activeExportId = exportId
                activeFormat = format
                lastPercent = -1
                isRunning = true
                promoteForeground(exportId, format, percent = -1)
            }
            ACTION_UPDATE_PROGRESS -> {
                if (!isRunning) {
                    stopSelf()
                    return START_NOT_STICKY
                }
                val exportId = intent.getStringExtra(EXTRA_EXPORT_ID).orEmpty()
                val format = intent.getStringExtra(EXTRA_FORMAT)?.lowercase() ?: activeFormat
                val percent = intent.getIntExtra(EXTRA_PERCENT, 0).coerceIn(0, 100)
                if (exportId.isNotEmpty() && activeExportId.isNotEmpty() && exportId != activeExportId) {
                    return START_NOT_STICKY
                }
                activeExportId = exportId.ifEmpty { activeExportId }
                activeFormat = format
                if (percent != lastPercent) {
                    lastPercent = percent
                    promoteForeground(activeExportId, activeFormat, percent)
                }
            }
            ACTION_CANCEL_EXPORT -> {
                val exportId = intent.getStringExtra(EXTRA_EXPORT_ID)
                    ?.takeIf { it.isNotBlank() } ?: activeExportId
                if (exportId.isNotBlank()) {
                    NativeClipExporter.cancelExportStatic(exportId)
                    cancelListener?.invoke(exportId)
                } else {
                    NativeClipExporter.cancelAllExportsStatic()
                }
                stopCleanly()
            }
            ACTION_FINISH_EXPORT -> {
                val exportId = intent.getStringExtra(EXTRA_EXPORT_ID).orEmpty()
                val hasResult = intent.hasExtra(EXTRA_SUCCESS)
                val success = intent.getBooleanExtra(EXTRA_SUCCESS, true)
                val errorMessage = intent.getStringExtra(EXTRA_ERROR_MESSAGE)
                val format = intent.getStringExtra(EXTRA_FORMAT)?.lowercase() ?: activeFormat
                if (exportId.isEmpty() || exportId == activeExportId) {
                    if (hasResult) {
                        postCompletionNotification(format, success, errorMessage)
                    }
                    stopCleanly()
                }
            }
            else -> {
                if (!isRunning) {
                    stopSelf()
                }
            }
        }
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        isRunning = false
        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        super.onDestroy()
    }

    private fun stopCleanly() {
        isRunning = false
        activeExportId = ""
        lastPercent = -1
        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(NotificationManager::class.java) ?: return
            if (manager.getNotificationChannel(CHANNEL_ID) == null) {
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    getString(R.string.notif_export_channel_name),
                    NotificationManager.IMPORTANCE_LOW
                ).apply {
                    description = getString(R.string.notif_export_channel_desc)
                    setShowBadge(false)
                }
                manager.createNotificationChannel(channel)
            }
        }
    }

    private fun buildNotification(exportId: String, format: String, percent: Int): Notification {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val openPending = PendingIntent.getActivity(
            this,
            20,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val cancelIntent = Intent(this, ClipExportForegroundService::class.java).apply {
            action = ACTION_CANCEL_EXPORT
            putExtra(EXTRA_EXPORT_ID, exportId)
        }
        val cancelPending = PendingIntent.getService(
            this,
            21,
            cancelIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val titleRes = when (format) {
            "gif" -> R.string.notif_export_gif_title
            "audio", "m4a" -> R.string.notif_export_audio_title
            else -> R.string.notif_export_mp4_title
        }
        val statusText = if (percent < 0) {
            getString(R.string.notif_export_preparing)
        } else {
            getString(R.string.notif_export_progress, percent)
        }

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_clip_export)
            .setContentTitle(getString(titleRes))
            .setContentText(statusText)
            .setContentIntent(openPending)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_PROGRESS)
            .setProgress(100, percent.coerceIn(0, 100), percent < 0)
            .addAction(
                R.drawable.ic_media_stop,
                getString(R.string.notif_export_cancel),
                cancelPending
            )
            .build()
    }

    private fun postCompletionNotification(
        format: String,
        success: Boolean,
        errorMessage: String?
    ) {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val openPending = PendingIntent.getActivity(
            this,
            22,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val label = when (format) {
            "gif" -> "GIF"
            "audio", "m4a" -> "Audio"
            else -> "MP4"
        }
        val title = if (success) "$label export complete" else "$label export failed"
        val body = if (success) {
            "Saved to your device gallery"
        } else {
            errorMessage?.takeIf { it.isNotBlank() } ?: "Export could not be completed"
        }
        val notification = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_clip_export)
            .setContentTitle(title)
            .setContentText(body)
            .setContentIntent(openPending)
            .setAutoCancel(true)
            .setOngoing(false)
            .setPriority(NotificationCompat.PRIORITY_DEFAULT)
            .build()
        val manager = getSystemService(NotificationManager::class.java)
        manager?.notify(COMPLETION_NOTIFICATION_ID, notification)
    }

    private fun promoteForeground(exportId: String, format: String, percent: Int) {
        runCatching {
            val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC
            } else {
                0
            }
            ServiceCompat.startForeground(
                this,
                NOTIFICATION_ID,
                buildNotification(exportId, format, percent),
                type
            )
        }
    }

    companion object {
        const val CHANNEL_ID = "oh_player_clip_export"
        const val NOTIFICATION_ID = 1002
        const val COMPLETION_NOTIFICATION_ID = 1005
        const val ACTION_START_EXPORT = "com.ohplayer.app.ACTION_START_CLIP_EXPORT"
        const val ACTION_UPDATE_PROGRESS = "com.ohplayer.app.ACTION_UPDATE_CLIP_EXPORT"
        const val ACTION_CANCEL_EXPORT = "com.ohplayer.app.ACTION_CANCEL_CLIP_EXPORT"
        const val ACTION_FINISH_EXPORT = "com.ohplayer.app.ACTION_FINISH_CLIP_EXPORT"
        const val EXTRA_EXPORT_ID = "exportId"
        const val EXTRA_FORMAT = "format"
        const val EXTRA_PERCENT = "percent"
        const val EXTRA_SUCCESS = "success"
        const val EXTRA_ERROR_MESSAGE = "errorMessage"

        @Volatile
        var isRunning: Boolean = false

        @Volatile
        var cancelListener: ((String) -> Unit)? = null

        fun startExport(context: Context, exportId: String, format: String) {
            runCatching {
                val intent = Intent(context, ClipExportForegroundService::class.java).apply {
                    action = ACTION_START_EXPORT
                    putExtra(EXTRA_EXPORT_ID, exportId)
                    putExtra(EXTRA_FORMAT, format)
                }
                ContextCompat.startForegroundService(context, intent)
            }
        }

        fun updateProgress(context: Context, exportId: String, format: String, percent: Int) {
            if (!isRunning) return
            runCatching {
                val intent = Intent(context, ClipExportForegroundService::class.java).apply {
                    action = ACTION_UPDATE_PROGRESS
                    putExtra(EXTRA_EXPORT_ID, exportId)
                    putExtra(EXTRA_FORMAT, format)
                    putExtra(EXTRA_PERCENT, percent.coerceIn(0, 100))
                }
                context.startService(intent)
            }
        }

        fun finishExport(
            context: Context,
            exportId: String,
            format: String? = null,
            success: Boolean? = null,
            errorMessage: String? = null
        ) {
            if (!isRunning) return
            runCatching {
                val intent = Intent(context, ClipExportForegroundService::class.java).apply {
                    action = ACTION_FINISH_EXPORT
                    putExtra(EXTRA_EXPORT_ID, exportId)
                    if (!format.isNullOrBlank()) putExtra(EXTRA_FORMAT, format)
                    if (success != null) putExtra(EXTRA_SUCCESS, success)
                    if (!errorMessage.isNullOrBlank()) putExtra(EXTRA_ERROR_MESSAGE, errorMessage)
                }
                context.startService(intent)
            }
        }
    }
}
