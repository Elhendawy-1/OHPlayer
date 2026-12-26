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
 * `dataSync` foreground service keeping offline Whisper speech-to-text jobs
 * alive in the background with live progress and a Cancel action button.
 */
class TranscriptionForegroundService : Service() {

    private var activeJobId: String = ""
    private var activeTitle: String = "Transcribing audio..."
    private var lastPercent: Int = -1

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        ensureChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        ensureChannel()
        when (intent?.action) {
            ACTION_START -> {
                activeJobId = intent.getStringExtra(EXTRA_JOB_ID).orEmpty()
                activeTitle = intent.getStringExtra(EXTRA_TITLE)?.takeIf { it.isNotBlank() }
                    ?: "Transcribing audio..."
                lastPercent = -1
                isRunning = true
                promoteForeground(activeJobId, activeTitle, percent = -1, statusText = "Preparing...")
            }
            ACTION_PROGRESS -> {
                if (!isRunning) {
                    stopSelf()
                    return START_NOT_STICKY
                }
                val jobId = intent.getStringExtra(EXTRA_JOB_ID).orEmpty()
                if (jobId.isNotEmpty() && activeJobId.isNotEmpty() && jobId != activeJobId) {
                    return START_NOT_STICKY
                }
                val percent = intent.getIntExtra(EXTRA_PERCENT, 0).coerceIn(0, 100)
                val statusText = intent.getStringExtra(EXTRA_STATUS_TEXT)?.takeIf { it.isNotBlank() }
                    ?: "$percent%"
                if (percent != lastPercent) {
                    lastPercent = percent
                    promoteForeground(activeJobId, activeTitle, percent, statusText)
                }
            }
            ACTION_CANCEL -> {
                val jobId = intent.getStringExtra(EXTRA_JOB_ID)?.takeIf { it.isNotBlank() }
                    ?: activeJobId
                if (jobId.isNotBlank()) {
                    NativeSpeechTranscriber.cancel(jobId)
                    cancelListener?.invoke(jobId)
                } else {
                    NativeSpeechTranscriber.cancelAll()
                }
                stopCleanly()
            }
            ACTION_FINISH -> {
                val jobId = intent.getStringExtra(EXTRA_JOB_ID).orEmpty()
                if (jobId.isEmpty() || jobId == activeJobId) {
                    stopCleanly()
                }
            }
            else -> if (!isRunning) stopSelf()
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
        activeJobId = ""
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
                    "Offline Transcription",
                    NotificationManager.IMPORTANCE_LOW,
                ).apply {
                    description = "Shows progress for on-device speech-to-text transcription"
                    setShowBadge(false)
                }
                manager.createNotificationChannel(channel)
            }
        }
    }

    private fun buildNotification(
        jobId: String,
        title: String,
        percent: Int,
        statusText: String,
    ): Notification {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val openPending = PendingIntent.getActivity(
            this,
            30,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val cancelIntent = Intent(this, TranscriptionForegroundService::class.java).apply {
            action = ACTION_CANCEL
            putExtra(EXTRA_JOB_ID, jobId)
        }
        val cancelPending = PendingIntent.getService(
            this,
            31,
            cancelIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_clip_export)
            .setContentTitle(title)
            .setContentText(statusText)
            .setContentIntent(openPending)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setOngoing(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_PROGRESS)
            .setProgress(100, percent.coerceIn(0, 100), percent < 0)
            .addAction(R.drawable.ic_media_stop, "Cancel", cancelPending)
            .build()
    }

    private fun promoteForeground(jobId: String, title: String, percent: Int, statusText: String) {
        runCatching {
            val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC
            } else {
                0
            }
            ServiceCompat.startForeground(
                this,
                NOTIFICATION_ID,
                buildNotification(jobId, title, percent, statusText),
                type,
            )
        }
    }

    companion object {
        const val CHANNEL_ID = "oh_player_transcription"
        const val NOTIFICATION_ID = 1004
        const val ACTION_START = "com.ohplayer.app.ACTION_START_TRANSCRIPTION"
        const val ACTION_PROGRESS = "com.ohplayer.app.ACTION_PROGRESS_TRANSCRIPTION"
        const val ACTION_CANCEL = "com.ohplayer.app.ACTION_CANCEL_TRANSCRIPTION"
        const val ACTION_FINISH = "com.ohplayer.app.ACTION_FINISH_TRANSCRIPTION"
        const val EXTRA_JOB_ID = "jobId"
        const val EXTRA_TITLE = "title"
        const val EXTRA_PERCENT = "percent"
        const val EXTRA_STATUS_TEXT = "statusText"

        @Volatile
        var isRunning: Boolean = false

        @Volatile
        var cancelListener: ((String) -> Unit)? = null

        fun start(context: Context, jobId: String, title: String) {
            runCatching {
                val intent = Intent(context, TranscriptionForegroundService::class.java).apply {
                    action = ACTION_START
                    putExtra(EXTRA_JOB_ID, jobId)
                    putExtra(EXTRA_TITLE, title)
                }
                ContextCompat.startForegroundService(context, intent)
            }
        }

        fun updateProgress(context: Context, jobId: String, percent: Int, statusText: String) {
            if (!isRunning) return
            runCatching {
                val intent = Intent(context, TranscriptionForegroundService::class.java).apply {
                    action = ACTION_PROGRESS
                    putExtra(EXTRA_JOB_ID, jobId)
                    putExtra(EXTRA_PERCENT, percent.coerceIn(0, 100))
                    putExtra(EXTRA_STATUS_TEXT, statusText)
                }
                context.startService(intent)
            }
        }

        fun finish(context: Context, jobId: String) {
            if (!isRunning) return
            runCatching {
                val intent = Intent(context, TranscriptionForegroundService::class.java).apply {
                    action = ACTION_FINISH
                    putExtra(EXTRA_JOB_ID, jobId)
                }
                context.startService(intent)
            }
        }
    }
}
