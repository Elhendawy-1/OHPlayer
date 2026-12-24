package com.ohplayer.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat

class BackgroundPlaybackService : Service() {

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        ensureNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        ensureNotificationChannel()
        when (intent?.action) {
            ACTION_TOGGLE_PLAY -> {
                commandListener?.invoke("togglePlayPause")
                return START_STICKY
            }
            ACTION_STOP -> {
                isRunning = false
                commandListener?.invoke("stop")
                ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
                stopSelf()
                return START_NOT_STICKY
            }
            ACTION_START, ACTION_UPDATE -> {
                isRunning = true
                val title = intent.getStringExtra(EXTRA_TITLE)?.takeIf { it.isNotBlank() } ?: "OH Player"
                val isPlaying = intent.getBooleanExtra(EXTRA_IS_PLAYING, true)
                promoteToForeground(title, isPlaying)
            }
            else -> {
                if (!isRunning) {
                    stopSelf()
                    return START_NOT_STICKY
                }
            }
        }
        return START_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        isRunning = false
        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        stopSelf()
        super.onTaskRemoved(rootIntent)
    }

    override fun onDestroy() {
        isRunning = false
        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        super.onDestroy()
    }

    private fun ensureNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(NotificationManager::class.java) ?: return
            if (manager.getNotificationChannel(CHANNEL_ID) == null) {
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    "OH Player Playback",
                    NotificationManager.IMPORTANCE_LOW
                ).apply {
                    description = "Background audio playback controls"
                    setShowBadge(false)
                }
                manager.createNotificationChannel(channel)
            }
        }
    }

    private fun buildNotification(title: String, isPlaying: Boolean): Notification {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val contentPending = PendingIntent.getActivity(
            this,
            0,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val toggleIntent = Intent(this, BackgroundPlaybackService::class.java).apply {
            action = ACTION_TOGGLE_PLAY
        }
        val togglePending = PendingIntent.getService(
            this,
            1,
            toggleIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val stopIntent = Intent(this, BackgroundPlaybackService::class.java).apply {
            action = ACTION_STOP
        }
        val stopPending = PendingIntent.getService(
            this,
            2,
            stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val statusText = if (isPlaying) "Playing in background" else "Paused"
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(statusText)
            .setContentIntent(contentPending)
            .addAction(0, if (isPlaying) "Pause" else "Play", togglePending)
            .addAction(0, "Stop", stopPending)
            .setOngoing(isPlaying)
            .setSilent(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_TRANSPORT)
            .build()
    }

    private fun promoteToForeground(title: String, isPlaying: Boolean) {
        runCatching {
            val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
            } else {
                0
            }
            ServiceCompat.startForeground(this, NOTIFICATION_ID, buildNotification(title, isPlaying), type)
        }
    }

    companion object {
        const val CHANNEL_ID = "oh_player_playback"
        const val NOTIFICATION_ID = 1001
        const val ACTION_START = "com.ohplayer.app.ACTION_START_BG"
        const val ACTION_UPDATE = "com.ohplayer.app.ACTION_UPDATE_BG"
        const val ACTION_TOGGLE_PLAY = "com.ohplayer.app.ACTION_TOGGLE_PLAY"
        const val ACTION_STOP = "com.ohplayer.app.ACTION_STOP_BG"
        const val EXTRA_TITLE = "title"
        const val EXTRA_IS_PLAYING = "isPlaying"

        @Volatile
        var isRunning: Boolean = false

        @Volatile
        var commandListener: ((String) -> Unit)? = null
    }
}
