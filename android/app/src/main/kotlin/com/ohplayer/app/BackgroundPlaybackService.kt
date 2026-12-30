package com.ohplayer.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.Process
import android.os.SystemClock
import android.support.v4.media.MediaMetadataCompat
import android.support.v4.media.session.MediaSessionCompat
import android.support.v4.media.session.PlaybackStateCompat
import android.util.Size
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import androidx.media.app.NotificationCompat as MediaNotificationCompat
import java.io.File
import java.util.concurrent.Executors

/**
 * Foreground media playback service with full Android MediaSessionCompat,
 * MediaStyle lockscreen/system media controls, AudioFocus management, and
 * ACTION_AUDIO_BECOMING_NOISY headphone/Bluetooth disconnect protection.
 */
class BackgroundPlaybackService : Service() {

    private var mediaSession: MediaSessionCompat? = null
    private var audioManager: AudioManager? = null
    private var audioFocusRequest: AudioFocusRequest? = null
    private var hasAudioFocus: Boolean = false
    private var resumeOnFocusGain: Boolean = false
    private var noisyReceiverRegistered: Boolean = false

    private val mainHandler = Handler(Looper.getMainLooper())
    private val artworkExecutor = Executors.newSingleThreadExecutor { runnable ->
        Thread({
            runCatching { Process.setThreadPriority(Process.THREAD_PRIORITY_BACKGROUND) }
            runnable.run()
        }, "oh-bg-art").apply {
            isDaemon = true
        }
    }

    private var currentTitle: String = "OH Player"
    private var currentArtist: String = ""
    private var currentAlbum: String = ""
    private var currentUri: String = ""
    private var currentMediaType: String = "audio"
    private var currentIsPlaying: Boolean = false
    private var currentPositionMs: Long = 0L
    private var currentDurationMs: Long = 0L
    private var currentSpeed: Float = 1.0f
    private var currentHasPrev: Boolean = true
    private var currentHasNext: Boolean = true
    private var currentArtworkUri: String = ""
    private var currentCustomCoverPath: String = ""
    private var cachedArtworkKey: String = ""
    private var cachedArtworkBitmap: Bitmap? = null

    private var isFavorite: Boolean = defaultIsFavorite
    private var shuffleEnabled: Boolean = defaultShuffleEnabled
    private var repeatMode: String = defaultRepeatMode
    private var showFavoriteAction: Boolean = defaultShowFavoriteAction
    private var showShuffleAction: Boolean = defaultShowShuffleAction
    private var showRepeatAction: Boolean = defaultShowRepeatAction

    private val becomingNoisyReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action != AudioManager.ACTION_AUDIO_BECOMING_NOISY) return
            if (currentIsPlaying) {
                currentIsPlaying = false
                resumeOnFocusGain = false
                emitRichCommand(
                    command = "audio_becoming_noisy",
                    extras = mapOf("reason" to "becomingNoisy")
                )
                updateSessionAndNotification()
            }
        }
    }

    private val audioFocusListener = AudioManager.OnAudioFocusChangeListener { focusChange ->
        when (focusChange) {
            AudioManager.AUDIOFOCUS_LOSS -> {
                hasAudioFocus = false
                resumeOnFocusGain = false
                if (currentIsPlaying) {
                    currentIsPlaying = false
                    emitRichCommand(
                        command = "audio_focus_loss",
                        extras = mapOf("focusEvent" to "loss")
                    )
                    updateSessionAndNotification()
                }
            }
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT -> {
                resumeOnFocusGain = currentIsPlaying
                if (currentIsPlaying) {
                    currentIsPlaying = false
                    emitRichCommand(
                        command = "audio_focus_transient_loss",
                        extras = mapOf("focusEvent" to "lossTransient")
                    )
                    updateSessionAndNotification()
                }
            }
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK -> {
                emitRichCommand(
                    command = "audio_focus_duck",
                    extras = mapOf(
                        "ducking" to true,
                        "volumeMultiplier" to 0.25,
                        "focusEvent" to "duck"
                    ),
                    emitLegacy = false
                )
            }
            AudioManager.AUDIOFOCUS_GAIN -> {
                hasAudioFocus = true
                val shouldResume = resumeOnFocusGain
                resumeOnFocusGain = false
                if (shouldResume) {
                    currentIsPlaying = true
                }
                emitRichCommand(
                    command = "audio_focus_gain",
                    extras = mapOf(
                        "ducking" to false,
                        "volumeMultiplier" to 1.0,
                        "focusEvent" to if (shouldResume) "gainResume" else "gain",
                        "resume" to shouldResume
                    ),
                    emitLegacy = false
                )
                if (shouldResume) {
                    updateSessionAndNotification()
                }
            }
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        ensureNotificationChannel()
        initMediaSession()
    }

    private fun initMediaSession() {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val sessionActivity = PendingIntent.getActivity(
            this,
            10,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val session = MediaSessionCompat(this, "OHPlayerMediaSession").apply {
            setSessionActivity(sessionActivity)
            setCallback(object : MediaSessionCompat.Callback() {
                override fun onPlay() {
                    requestAudioFocusIfNeeded()
                    currentIsPlaying = true
                    emitRichCommand("play")
                    updateSessionAndNotification()
                }

                override fun onPause() {
                    resumeOnFocusGain = false
                    currentIsPlaying = false
                    emitRichCommand("pause")
                    updateSessionAndNotification()
                }

                override fun onSkipToNext() {
                    emitRichCommand("next")
                }

                override fun onSkipToPrevious() {
                    emitRichCommand("previous")
                }

                override fun onFastForward() {
                    emitRichCommand("skipForward")
                }

                override fun onRewind() {
                    emitRichCommand("skipBackward")
                }

                override fun onSeekTo(pos: Long) {
                    val safePos = pos.coerceAtLeast(0L)
                    currentPositionMs = safePos
                    emitRichCommand(
                        command = "seekTo",
                        extras = mapOf("positionMs" to safePos)
                    )
                    updatePlaybackState()
                }

                override fun onStop() {
                    stopServiceCleanly(notifyDart = true)
                }

                override fun onCustomAction(action: String?, extras: Bundle?) {
                    when (action) {
                        CUSTOM_ACTION_FAVORITE -> handleToggleFavorite()
                        CUSTOM_ACTION_SHUFFLE -> handleToggleShuffle()
                        CUSTOM_ACTION_REPEAT -> handleCycleRepeat()
                    }
                }
            })
            isActive = true
        }
        mediaSession = session
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        ensureNotificationChannel()
        val startedInForeground = intent?.getBooleanExtra(EXTRA_STARTED_FOREGROUND, false) == true
        when (intent?.action) {
            ACTION_TOGGLE_PLAY -> {
                if (currentIsPlaying) {
                    resumeOnFocusGain = false
                    currentIsPlaying = false
                } else {
                    requestAudioFocusIfNeeded()
                    currentIsPlaying = true
                }
                emitRichCommand("togglePlayPause")
                if (isRunning) {
                    updateSessionAndNotification()
                } else if (startedInForeground) {
                    promoteToForeground()
                    stopServiceCleanly(notifyDart = false)
                    return START_NOT_STICKY
                }
                return START_STICKY
            }
            ACTION_PLAY -> {
                requestAudioFocusIfNeeded()
                currentIsPlaying = true
                emitRichCommand("play")
                if (isRunning) {
                    updateSessionAndNotification()
                } else if (startedInForeground) {
                    promoteToForeground()
                    stopServiceCleanly(notifyDart = false)
                    return START_NOT_STICKY
                }
                return START_STICKY
            }
            ACTION_PAUSE -> {
                resumeOnFocusGain = false
                currentIsPlaying = false
                emitRichCommand("pause")
                if (isRunning) {
                    updateSessionAndNotification()
                } else if (startedInForeground) {
                    promoteToForeground()
                    stopServiceCleanly(notifyDart = false)
                    return START_NOT_STICKY
                }
                return START_STICKY
            }
            ACTION_PREV -> {
                if (isRunning || startedInForeground) {
                    promoteToForeground()
                }
                emitRichCommand("previous")
                if (!isRunning && startedInForeground) {
                    stopServiceCleanly(notifyDart = false)
                    return START_NOT_STICKY
                }
                return START_STICKY
            }
            ACTION_NEXT -> {
                if (isRunning || startedInForeground) {
                    promoteToForeground()
                }
                emitRichCommand("next")
                if (!isRunning && startedInForeground) {
                    stopServiceCleanly(notifyDart = false)
                    return START_NOT_STICKY
                }
                return START_STICKY
            }
            ACTION_TOGGLE_FAVORITE -> {
                if (isRunning || startedInForeground) {
                    promoteToForeground()
                }
                handleToggleFavorite()
                if (!isRunning && startedInForeground) {
                    stopServiceCleanly(notifyDart = false)
                    return START_NOT_STICKY
                }
                return START_STICKY
            }
            ACTION_TOGGLE_SHUFFLE -> {
                if (isRunning || startedInForeground) {
                    promoteToForeground()
                }
                handleToggleShuffle()
                if (!isRunning && startedInForeground) {
                    stopServiceCleanly(notifyDart = false)
                    return START_NOT_STICKY
                }
                return START_STICKY
            }
            ACTION_CYCLE_REPEAT -> {
                if (isRunning || startedInForeground) {
                    promoteToForeground()
                }
                handleCycleRepeat()
                if (!isRunning && startedInForeground) {
                    stopServiceCleanly(notifyDart = false)
                    return START_NOT_STICKY
                }
                return START_STICKY
            }
            ACTION_UPDATE_CUSTOM_ACTIONS -> {
                val changed = applyCustomActionExtras(intent)
                if (isRunning && changed) {
                    updateSessionAndNotification()
                } else if (!isRunning && startedInForeground) {
                    promoteToForeground()
                    stopServiceCleanly(notifyDart = false)
                    return START_NOT_STICKY
                }
                return if (isRunning) START_STICKY else START_NOT_STICKY
            }
            ACTION_STOP -> {
                if (startedInForeground) {
                    promoteToForeground()
                }
                stopServiceCleanly(notifyDart = true)
                return START_NOT_STICKY
            }
            ACTION_START, ACTION_UPDATE -> {
                isRunning = true
                applyIntentMetadata(intent)
                if (currentIsPlaying) {
                    requestAudioFocusIfNeeded()
                    registerNoisyReceiver()
                } else {
                    unregisterNoisyReceiver()
                }
                mediaSession?.isActive = true
                updateMediaMetadata()
                updatePlaybackState()
                promoteToForeground()
                syncAudioWidgetIfNeeded()
                maybeLoadArtworkAsync(currentArtworkUri, currentCustomCoverPath, currentMediaType)
            }
            else -> {
                if (startedInForeground) {
                    promoteToForeground()
                }
                if (!isRunning) {
                    stopSelf()
                    return START_NOT_STICKY
                }
            }
        }
        return START_STICKY
    }

    private fun applyIntentMetadata(intent: Intent) {
        intent.getStringExtra(EXTRA_TITLE)?.takeIf { it.isNotBlank() }?.let {
            currentTitle = it
        }
        if (intent.hasExtra(EXTRA_ARTIST)) {
            currentArtist = intent.getStringExtra(EXTRA_ARTIST).orEmpty()
        }
        if (intent.hasExtra(EXTRA_ALBUM)) {
            currentAlbum = intent.getStringExtra(EXTRA_ALBUM).orEmpty()
        }
        if (intent.hasExtra(EXTRA_MEDIA_TYPE)) {
            currentMediaType = intent.getStringExtra(EXTRA_MEDIA_TYPE)
                ?.takeIf { it.isNotBlank() } ?: "audio"
        }
        if (intent.hasExtra(EXTRA_IS_PLAYING)) {
            currentIsPlaying = intent.getBooleanExtra(EXTRA_IS_PLAYING, true)
        }
        if (intent.hasExtra(EXTRA_POSITION_MS)) {
            currentPositionMs = intent.getLongExtra(EXTRA_POSITION_MS, currentPositionMs)
                .coerceAtLeast(0L)
        }
        if (intent.hasExtra(EXTRA_DURATION_MS)) {
            currentDurationMs = intent.getLongExtra(EXTRA_DURATION_MS, currentDurationMs)
                .coerceAtLeast(0L)
        }
        if (intent.hasExtra(EXTRA_SPEED)) {
            currentSpeed = intent.getFloatExtra(EXTRA_SPEED, 1.0f).coerceIn(0.25f, 4.0f)
        }
        if (intent.hasExtra(EXTRA_HAS_PREV)) {
            currentHasPrev = intent.getBooleanExtra(EXTRA_HAS_PREV, true)
        }
        if (intent.hasExtra(EXTRA_HAS_NEXT)) {
            currentHasNext = intent.getBooleanExtra(EXTRA_HAS_NEXT, true)
        }
        if (intent.hasExtra(EXTRA_ARTWORK_URI)) {
            val nextArt = intent.getStringExtra(EXTRA_ARTWORK_URI).orEmpty()
            if (nextArt != currentArtworkUri) {
                currentArtworkUri = nextArt
            }
        }
        if (intent.hasExtra(EXTRA_CUSTOM_COVER_PATH)) {
            val nextCover = intent.getStringExtra(EXTRA_CUSTOM_COVER_PATH).orEmpty().trim()
            if (nextCover != currentCustomCoverPath) {
                currentCustomCoverPath = nextCover
            }
        }
        if (currentArtworkUri.isBlank() && currentCustomCoverPath.isBlank()) {
            cachedArtworkKey = ""
            cachedArtworkBitmap = null
        }
        if (intent.hasExtra(EXTRA_URI)) {
            currentUri = intent.getStringExtra(EXTRA_URI).orEmpty()
        }
        applyCustomActionExtras(intent)
    }

    private fun applyCustomActionExtras(intent: Intent): Boolean {
        var changed = false
        if (intent.hasExtra(EXTRA_IS_FAVORITE)) {
            val next = intent.getBooleanExtra(EXTRA_IS_FAVORITE, isFavorite)
            if (next != isFavorite) changed = true
            isFavorite = next
            defaultIsFavorite = isFavorite
        }
        if (intent.hasExtra(EXTRA_SHUFFLE_ENABLED)) {
            val next = intent.getBooleanExtra(EXTRA_SHUFFLE_ENABLED, shuffleEnabled)
            if (next != shuffleEnabled) changed = true
            shuffleEnabled = next
            defaultShuffleEnabled = shuffleEnabled
        }
        if (intent.hasExtra(EXTRA_REPEAT_MODE)) {
            val next = normalizeRepeatMode(intent.getStringExtra(EXTRA_REPEAT_MODE))
            if (next != repeatMode) changed = true
            repeatMode = next
            defaultRepeatMode = repeatMode
        }
        if (intent.hasExtra(EXTRA_SHOW_FAVORITE)) {
            val next = intent.getBooleanExtra(EXTRA_SHOW_FAVORITE, showFavoriteAction)
            if (next != showFavoriteAction) changed = true
            showFavoriteAction = next
            defaultShowFavoriteAction = showFavoriteAction
        }
        if (intent.hasExtra(EXTRA_SHOW_SHUFFLE)) {
            val next = intent.getBooleanExtra(EXTRA_SHOW_SHUFFLE, showShuffleAction)
            if (next != showShuffleAction) changed = true
            showShuffleAction = next
            defaultShowShuffleAction = showShuffleAction
        }
        if (intent.hasExtra(EXTRA_SHOW_REPEAT)) {
            val next = intent.getBooleanExtra(EXTRA_SHOW_REPEAT, showRepeatAction)
            if (next != showRepeatAction) changed = true
            showRepeatAction = next
            defaultShowRepeatAction = showRepeatAction
        }
        return changed
    }

    private fun handleToggleFavorite() {
        isFavorite = !isFavorite
        defaultIsFavorite = isFavorite
        emitRichCommand(
            command = "toggleFavorite",
            extras = mapOf("isFavorite" to isFavorite)
        )
        if (isRunning) {
            updateSessionAndNotification()
        } else {
            syncAudioWidgetIfNeeded()
        }
    }

    private fun handleToggleShuffle() {
        shuffleEnabled = !shuffleEnabled
        defaultShuffleEnabled = shuffleEnabled
        emitRichCommand(
            command = "toggleShuffle",
            extras = mapOf("shuffleEnabled" to shuffleEnabled)
        )
        if (isRunning) {
            updateSessionAndNotification()
        } else {
            syncAudioWidgetIfNeeded()
        }
    }

    private fun handleCycleRepeat() {
        repeatMode = when (repeatMode) {
            "off" -> "all"
            "all" -> "one"
            else -> "off"
        }
        defaultRepeatMode = repeatMode
        emitRichCommand(
            command = "cycleRepeat",
            extras = mapOf("repeatMode" to repeatMode)
        )
        if (isRunning) {
            updateSessionAndNotification()
        } else {
            syncAudioWidgetIfNeeded()
        }
    }

    private fun normalizeRepeatMode(raw: String?): String = when (raw?.lowercase()) {
        "all" -> "all"
        "one" -> "one"
        else -> "off"
    }

    private fun syncAudioWidgetIfNeeded() {
        if (currentMediaType != "audio") return
        if (!OHAudioWidgetProvider.hasPinnedWidgets(applicationContext)) return
        val effectiveUri = currentUri.ifBlank { currentArtworkUri }
        OHAudioWidgetProvider.syncFromService(
            context = applicationContext,
            uri = effectiveUri,
            title = currentTitle,
            artist = currentArtist,
            album = currentAlbum,
            isPlaying = currentIsPlaying,
            isFavorite = isFavorite,
            shuffleEnabled = shuffleEnabled,
            repeatMode = repeatMode,
            positionMs = currentPositionMs,
            durationMs = currentDurationMs,
            customCoverPath = currentCustomCoverPath.ifBlank { null }
        )
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        // Keep active playing background audio alive if the user swipes Recents;
        // only tear down cleanly when paused or idle.
        if (!currentIsPlaying) {
            stopServiceCleanly(notifyDart = false)
        }
        super.onTaskRemoved(rootIntent)
    }

    override fun onDestroy() {
        isRunning = false
        currentIsPlaying = false
        unregisterNoisyReceiver()
        abandonAudioFocus()
        runCatching {
            mediaSession?.isActive = false
            mediaSession?.release()
        }
        mediaSession = null
        runCatching { artworkExecutor.shutdownNow() }
        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        super.onDestroy()
    }

    private fun stopServiceCleanly(notifyDart: Boolean) {
        isRunning = false
        currentIsPlaying = false
        resumeOnFocusGain = false
        unregisterNoisyReceiver()
        abandonAudioFocus()
        syncAudioWidgetIfNeeded()
        if (notifyDart) {
            emitRichCommand("stop")
        }
        runCatching { mediaSession?.isActive = false }
        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    private fun emitRichCommand(
        command: String,
        extras: Map<String, Any> = emptyMap(),
        emitLegacy: Boolean = true
    ) {
        val rich = richCommandListener
        if (rich != null) {
            val payload = HashMap<String, Any>(extras.size + 1)
            payload.putAll(extras)
            payload["command"] = command
            rich.invoke(payload)
        } else if (emitLegacy) {
            commandListener?.invoke(command)
        }
    }

    private fun requestAudioFocusIfNeeded(): Boolean {
        val am = audioManager ?: return true
        if (hasAudioFocus) return true
        val result = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val attrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_MEDIA)
                .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                .build()
            val req = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
                .setAudioAttributes(attrs)
                .setAcceptsDelayedFocusGain(true)
                .setWillPauseWhenDucked(false)
                .setOnAudioFocusChangeListener(audioFocusListener, mainHandler)
                .build()
            audioFocusRequest = req
            am.requestAudioFocus(req)
        } else {
            @Suppress("DEPRECATION")
            am.requestAudioFocus(
                audioFocusListener,
                AudioManager.STREAM_MUSIC,
                AudioManager.AUDIOFOCUS_GAIN
            )
        }
        hasAudioFocus = result == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        return hasAudioFocus
    }

    private fun abandonAudioFocus() {
        val am = audioManager ?: return
        hasAudioFocus = false
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            audioFocusRequest?.let { req ->
                runCatching { am.abandonAudioFocusRequest(req) }
            }
            audioFocusRequest = null
        } else {
            @Suppress("DEPRECATION")
            runCatching { am.abandonAudioFocus(audioFocusListener) }
        }
    }

    private fun registerNoisyReceiver() {
        if (noisyReceiverRegistered) return
        val filter = IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY)
        runCatching {
            ContextCompat.registerReceiver(
                this,
                becomingNoisyReceiver,
                filter,
                ContextCompat.RECEIVER_NOT_EXPORTED
            )
            noisyReceiverRegistered = true
        }
    }

    private fun unregisterNoisyReceiver() {
        if (!noisyReceiverRegistered) return
        runCatching { unregisterReceiver(becomingNoisyReceiver) }
        noisyReceiverRegistered = false
    }

    private fun ensureNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(NotificationManager::class.java) ?: return
            if (manager.getNotificationChannel(CHANNEL_ID) == null) {
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    getString(R.string.notif_playback_channel_name),
                    NotificationManager.IMPORTANCE_LOW
                ).apply {
                    description = getString(R.string.notif_playback_channel_desc)
                    setShowBadge(false)
                    lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                }
                manager.createNotificationChannel(channel)
            }
        }
    }

    private fun updateMediaMetadata() {
        val session = mediaSession ?: return
        val subtitle = currentArtist.takeIf { it.isNotBlank() }
            ?: getString(
                if (currentIsPlaying) R.string.notif_playback_playing
                else R.string.notif_playback_paused
            )
        val builder = MediaMetadataCompat.Builder()
            .putString(MediaMetadataCompat.METADATA_KEY_TITLE, currentTitle)
            .putString(MediaMetadataCompat.METADATA_KEY_ARTIST, subtitle)
            .putString(MediaMetadataCompat.METADATA_KEY_ALBUM, currentAlbum)
            .putLong(MediaMetadataCompat.METADATA_KEY_DURATION, currentDurationMs)
        cachedArtworkBitmap?.takeIf { !it.isRecycled }?.let { bmp ->
            builder.putBitmap(MediaMetadataCompat.METADATA_KEY_ALBUM_ART, bmp)
            builder.putBitmap(MediaMetadataCompat.METADATA_KEY_ART, bmp)
        }
        session.setMetadata(builder.build())
    }

    private fun updatePlaybackState() {
        val session = mediaSession ?: return
        var actions = PlaybackStateCompat.ACTION_PLAY or
            PlaybackStateCompat.ACTION_PAUSE or
            PlaybackStateCompat.ACTION_PLAY_PAUSE or
            PlaybackStateCompat.ACTION_STOP or
            PlaybackStateCompat.ACTION_FAST_FORWARD or
            PlaybackStateCompat.ACTION_REWIND
        if (currentDurationMs > 0L) {
            actions = actions or PlaybackStateCompat.ACTION_SEEK_TO
        }
        if (currentHasPrev) {
            actions = actions or PlaybackStateCompat.ACTION_SKIP_TO_PREVIOUS
        }
        if (currentHasNext) {
            actions = actions or PlaybackStateCompat.ACTION_SKIP_TO_NEXT
        }
        val stateCode = if (currentIsPlaying) {
            PlaybackStateCompat.STATE_PLAYING
        } else {
            PlaybackStateCompat.STATE_PAUSED
        }
        val speed = if (currentIsPlaying) currentSpeed else 0f
        val stateBuilder = PlaybackStateCompat.Builder()
            .setActions(actions)
            .setState(stateCode, currentPositionMs, speed, SystemClock.elapsedRealtime())

        if (currentMediaType == "audio") {
            if (showFavoriteAction) {
                stateBuilder.addCustomAction(
                    PlaybackStateCompat.CustomAction.Builder(
                        CUSTOM_ACTION_FAVORITE,
                        getString(R.string.notif_action_favorite),
                        if (isFavorite) R.drawable.ic_media_fav_on else R.drawable.ic_media_fav_off
                    ).build()
                )
            }
            if (showShuffleAction) {
                stateBuilder.addCustomAction(
                    PlaybackStateCompat.CustomAction.Builder(
                        CUSTOM_ACTION_SHUFFLE,
                        getString(R.string.notif_action_shuffle),
                        R.drawable.ic_media_shuffle
                    ).build()
                )
            }
            if (showRepeatAction) {
                stateBuilder.addCustomAction(
                    PlaybackStateCompat.CustomAction.Builder(
                        CUSTOM_ACTION_REPEAT,
                        getString(R.string.notif_action_repeat),
                        R.drawable.ic_media_repeat
                    ).build()
                )
            }
        }
        session.setPlaybackState(stateBuilder.build())
    }

    private fun updateSessionAndNotification() {
        if (!isRunning) return
        if (currentIsPlaying) {
            registerNoisyReceiver()
        } else {
            unregisterNoisyReceiver()
        }
        updateMediaMetadata()
        updatePlaybackState()
        promoteToForeground()
        syncAudioWidgetIfNeeded()
    }

    private fun buildServicePendingIntent(actionName: String, reqCode: Int): PendingIntent {
        val intent = Intent(this, BackgroundPlaybackService::class.java).apply {
            action = actionName
        }
        return PendingIntent.getService(
            this,
            reqCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private fun buildNotification(): Notification {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val contentPending = PendingIntent.getActivity(
            this,
            0,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val prevPending = buildServicePendingIntent(ACTION_PREV, 1)
        val togglePending = buildServicePendingIntent(ACTION_TOGGLE_PLAY, 2)
        val nextPending = buildServicePendingIntent(ACTION_NEXT, 3)
        val stopPending = buildServicePendingIntent(ACTION_STOP, 4)

        val subtitle = currentArtist.takeIf { it.isNotBlank() }
            ?: getString(
                if (currentIsPlaying) R.string.notif_playback_playing
                else R.string.notif_playback_paused
            )

        val mediaStyle = MediaNotificationCompat.MediaStyle()
            .setShowActionsInCompactView(0, 1, 2)
            .setShowCancelButton(true)
            .setCancelButtonIntent(stopPending)
        mediaSession?.sessionToken?.let { token ->
            mediaStyle.setMediaSession(token)
        }

        val builder = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(currentTitle)
            .setContentText(subtitle)
            .setSubText(currentAlbum.takeIf { it.isNotBlank() })
            .setContentIntent(contentPending)
            .setDeleteIntent(stopPending)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setOngoing(currentIsPlaying)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_TRANSPORT)
            .setStyle(mediaStyle)
            .addAction(
                R.drawable.ic_media_prev,
                getString(R.string.notif_action_prev),
                prevPending
            )
            .addAction(
                if (currentIsPlaying) R.drawable.ic_media_pause else R.drawable.ic_media_play,
                getString(
                    if (currentIsPlaying) R.string.notif_action_pause
                    else R.string.notif_action_play
                ),
                togglePending
            )
            .addAction(
                R.drawable.ic_media_next,
                getString(R.string.notif_action_next),
                nextPending
            )

        if (currentMediaType == "audio") {
            val customActions = ArrayList<Triple<Int, String, PendingIntent>>(3)
            if (showFavoriteAction) {
                customActions.add(
                    Triple(
                        if (isFavorite) R.drawable.ic_media_fav_on else R.drawable.ic_media_fav_off,
                        getString(R.string.notif_action_favorite),
                        buildServicePendingIntent(ACTION_TOGGLE_FAVORITE, 5)
                    )
                )
            }
            if (showShuffleAction) {
                customActions.add(
                    Triple(
                        R.drawable.ic_media_shuffle,
                        getString(R.string.notif_action_shuffle),
                        buildServicePendingIntent(ACTION_TOGGLE_SHUFFLE, 6)
                    )
                )
            }
            if (showRepeatAction) {
                customActions.add(
                    Triple(
                        R.drawable.ic_media_repeat,
                        getString(R.string.notif_action_repeat),
                        buildServicePendingIntent(ACTION_CYCLE_REPEAT, 7)
                    )
                )
            }

            // Respect Android's 5-action notification limit cleanly alongside Prev / PlayPause / Next
            val maxCustom = 2
            var addedCount = 0
            for (actionSpec in customActions) {
                if (addedCount >= maxCustom) break
                builder.addAction(actionSpec.first, actionSpec.second, actionSpec.third)
                addedCount++
            }
            if (3 + addedCount < 5) {
                builder.addAction(
                    R.drawable.ic_media_stop,
                    getString(R.string.notif_action_stop),
                    stopPending
                )
            }
        } else {
            builder.addAction(
                R.drawable.ic_media_stop,
                getString(R.string.notif_action_stop),
                stopPending
            )
        }

        cachedArtworkBitmap?.takeIf { !it.isRecycled }?.let { bmp ->
            builder.setLargeIcon(bmp)
        }
        return builder.build()
    }

    private fun promoteToForeground() {
        runCatching {
            val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
            } else {
                0
            }
            ServiceCompat.startForeground(this, NOTIFICATION_ID, buildNotification(), type)
        }
    }

    private fun maybeLoadArtworkAsync(uriString: String, customCoverPath: String, mediaType: String) {
        val coverKey = buildArtworkCacheKey(uriString, customCoverPath)
        if (coverKey.isBlank() || coverKey == cachedArtworkKey) return

        runCatching {
            artworkExecutor.execute {
                val customBmp = decodeCustomCoverBitmap(customCoverPath, maxSide = 256)
                val bmp = customBmp ?: run {
                    if (uriString.isBlank()) return@run null
                    val normalized = normalizeLocalUri(uriString)
                    if (!UriSafetyGuard.isPlayableOrReadableUri(applicationContext, normalized)) {
                        return@run null
                    }
                    decodeBoundedArtwork(normalized, mediaType)
                }
                mainHandler.post {
                    if (!isRunning ||
                        buildArtworkCacheKey(currentArtworkUri, currentCustomCoverPath) != coverKey
                    ) {
                        bmp?.recycle()
                        return@post
                    }
                    cachedArtworkKey = coverKey
                    cachedArtworkBitmap = bmp
                    updateMediaMetadata()
                    promoteToForeground()
                }
            }
        }
    }

    private fun buildArtworkCacheKey(uriString: String, customCoverPath: String): String {
        val cleanCover = customCoverPath.trim()
        val coverStamp = if (cleanCover.isNotEmpty()) {
            val f = resolveReadableCoverFile(cleanCover)
            if (f != null) "$cleanCover@${f.lastModified()}_${f.length()}" else cleanCover
        } else ""
        val cleanUri = uriString.trim()
        return if (cleanUri.isEmpty() && coverStamp.isEmpty()) "" else "$cleanUri|$coverStamp"
    }

    private fun resolveReadableCoverFile(rawPath: String): File? {
        val trimmed = rawPath.trim()
        if (trimmed.isEmpty() ||
            UriSafetyGuard.hasControlChars(trimmed) ||
            UriSafetyGuard.hasTraversalSegment(trimmed)
        ) {
            return null
        }
        val path = if (trimmed.startsWith("file://", ignoreCase = true)) {
            runCatching { Uri.parse(trimmed).path }.getOrNull().orEmpty()
        } else trimmed
        if (path.isEmpty()) return null
        val file = File(path)
        if (!file.exists() || !file.isFile || !file.canRead()) return null
        val allowed = UriSafetyGuard.isSafeExternalFilePath(applicationContext, path) ||
            UriSafetyGuard.isInsideCacheDir(applicationContext, path) ||
            isInsideAppAudioCoversDir(path)
        return if (allowed) file else null
    }

    private fun isInsideAppAudioCoversDir(rawPath: String): Boolean {
        val targetCanonical = UriSafetyGuard.canonicalOrNull(rawPath) ?: return false
        val coversRoots = buildList {
            UriSafetyGuard.canonicalOrNull(File(applicationContext.filesDir, "audio_covers").absolutePath)
                ?.let { add(it) }
            applicationContext.getExternalFilesDir(null)?.let { ext ->
                UriSafetyGuard.canonicalOrNull(File(ext, "audio_covers").absolutePath)?.let { add(it) }
            }
        }
        return coversRoots.any { root -> targetCanonical.startsWith("$root/") }
    }

    private fun decodeCustomCoverBitmap(rawPath: String, maxSide: Int): Bitmap? {
        val trimmed = rawPath.trim()
        if (trimmed.isEmpty()) return null
        if (trimmed.startsWith("content://", ignoreCase = true)) {
            if (!UriSafetyGuard.isPlayableOrReadableUri(applicationContext, trimmed)) return null
            val bytes = runCatching {
                contentResolver.openInputStream(Uri.parse(trimmed))?.use { it.readBytes() }
            }.getOrNull() ?: return null
            if (bytes.isEmpty()) return null
            val opts = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size, opts)
            if (opts.outWidth <= 0 || opts.outHeight <= 0) return null
            val decodeOpts = BitmapFactory.Options().apply {
                inSampleSize = computeInSampleSize(opts.outWidth, opts.outHeight, maxSide)
                inPreferredConfig = Bitmap.Config.RGB_565
            }
            return runCatching {
                BitmapFactory.decodeByteArray(bytes, 0, bytes.size, decodeOpts)
            }.getOrNull()?.let { scaleDownIfNeeded(it, maxSide) }
        }

        val file = resolveReadableCoverFile(trimmed) ?: return null
        val opts = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(file.absolutePath, opts)
        if (opts.outWidth <= 0 || opts.outHeight <= 0) return null
        val decodeOpts = BitmapFactory.Options().apply {
            inSampleSize = computeInSampleSize(opts.outWidth, opts.outHeight, maxSide)
            inPreferredConfig = Bitmap.Config.RGB_565
        }
        return runCatching {
            BitmapFactory.decodeFile(file.absolutePath, decodeOpts)
        }.getOrNull()?.let { scaleDownIfNeeded(it, maxSide) }
    }

    private fun normalizeLocalUri(raw: String): String {
        val trimmed = raw.trim()
        return if (trimmed.startsWith("/")) Uri.fromFile(File(trimmed)).toString() else trimmed
    }

    private fun decodeBoundedArtwork(uriString: String, mediaType: String): Bitmap? {
        val maxSide = 256
        val uri = runCatching { Uri.parse(uriString) }.getOrNull() ?: return null
        val retriever = MediaMetadataRetriever()
        var decoded: Bitmap? = null
        try {
            if (uriString.startsWith("content://", ignoreCase = true)) {
                retriever.setDataSource(applicationContext, uri)
            } else if (uriString.startsWith("file://", ignoreCase = true)) {
                val path = uri.path ?: return null
                retriever.setDataSource(path)
            } else {
                retriever.setDataSource(uriString)
            }

            // 1. Embedded album art (audio files or tagged MP4/MKV)
            val embedded = retriever.embeddedPicture
            if (embedded != null && embedded.isNotEmpty()) {
                val opts = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                BitmapFactory.decodeByteArray(embedded, 0, embedded.size, opts)
                val sample = computeInSampleSize(opts.outWidth, opts.outHeight, maxSide)
                val decodeOpts = BitmapFactory.Options().apply {
                    inSampleSize = sample
                    inPreferredConfig = Bitmap.Config.RGB_565
                }
                decoded = BitmapFactory.decodeByteArray(embedded, 0, embedded.size, decodeOpts)
            }

            // 2. Video frame fallback
            if (decoded == null && mediaType != "audio") {
                decoded = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
                    retriever.getScaledFrameAtTime(
                        1_500_000L,
                        MediaMetadataRetriever.OPTION_CLOSEST_SYNC,
                        maxSide,
                        maxSide
                    )
                } else {
                    retriever.getFrameAtTime(
                        1_500_000L,
                        MediaMetadataRetriever.OPTION_CLOSEST_SYNC
                    )
                }
            }
        } catch (_: Throwable) {
            decoded = null
        } finally {
            runCatching { retriever.release() }
        }

        // 3. ContentResolver.loadThumbnail fallback on Android 10+
        if (decoded == null &&
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
            uriString.startsWith("content://", ignoreCase = true)
        ) {
            decoded = runCatching {
                contentResolver.loadThumbnail(uri, Size(maxSide, maxSide), null)
            }.getOrNull()
        }

        return decoded?.let { scaleDownIfNeeded(it, maxSide) }
    }

    private fun computeInSampleSize(width: Int, height: Int, maxSide: Int): Int {
        var sample = 1
        var w = width
        var h = height
        while (w / 2 >= maxSide && h / 2 >= maxSide) {
            w /= 2
            h /= 2
            sample *= 2
        }
        return sample.coerceAtLeast(1)
    }

    private fun scaleDownIfNeeded(src: Bitmap, maxSide: Int): Bitmap {
        val largest = maxOf(src.width, src.height)
        if (largest <= maxSide || largest <= 0) return src
        val ratio = maxSide.toFloat() / largest.toFloat()
        val dstW = (src.width * ratio).toInt().coerceAtLeast(1)
        val dstH = (src.height * ratio).toInt().coerceAtLeast(1)
        val scaled = Bitmap.createScaledBitmap(src, dstW, dstH, true)
        if (scaled !== src) {
            src.recycle()
        }
        return scaled
    }

    companion object {
        const val CHANNEL_ID = "oh_player_playback"
        const val NOTIFICATION_ID = 1001
        const val ACTION_START = "com.ohplayer.app.ACTION_START_BG"
        const val ACTION_UPDATE = "com.ohplayer.app.ACTION_UPDATE_BG"
        const val ACTION_TOGGLE_PLAY = "com.ohplayer.app.ACTION_TOGGLE_PLAY"
        const val ACTION_PLAY = "com.ohplayer.app.ACTION_PLAY_BG"
        const val ACTION_PAUSE = "com.ohplayer.app.ACTION_PAUSE_BG"
        const val ACTION_PREV = "com.ohplayer.app.ACTION_PREV_BG"
        const val ACTION_NEXT = "com.ohplayer.app.ACTION_NEXT_BG"
        const val ACTION_STOP = "com.ohplayer.app.ACTION_STOP_BG"
        const val ACTION_TOGGLE_FAVORITE = "com.ohplayer.app.ACTION_TOGGLE_FAVORITE"
        const val ACTION_TOGGLE_SHUFFLE = "com.ohplayer.app.ACTION_TOGGLE_SHUFFLE"
        const val ACTION_CYCLE_REPEAT = "com.ohplayer.app.ACTION_CYCLE_REPEAT"
        const val ACTION_UPDATE_CUSTOM_ACTIONS = "com.ohplayer.app.ACTION_UPDATE_CUSTOM_ACTIONS"

        const val CUSTOM_ACTION_FAVORITE = "com.ohplayer.app.CUSTOM_FAVORITE"
        const val CUSTOM_ACTION_SHUFFLE = "com.ohplayer.app.CUSTOM_SHUFFLE"
        const val CUSTOM_ACTION_REPEAT = "com.ohplayer.app.CUSTOM_REPEAT"

        const val EXTRA_TITLE = "title"
        const val EXTRA_ARTIST = "artist"
        const val EXTRA_ALBUM = "album"
        const val EXTRA_URI = "uri"
        const val EXTRA_MEDIA_TYPE = "mediaType"
        const val EXTRA_IS_PLAYING = "isPlaying"
        const val EXTRA_POSITION_MS = "positionMs"
        const val EXTRA_DURATION_MS = "durationMs"
        const val EXTRA_SPEED = "speed"
        const val EXTRA_ARTWORK_URI = "artworkUri"
        const val EXTRA_CUSTOM_COVER_PATH = "customCoverPath"
        const val EXTRA_STARTED_FOREGROUND = "startedForeground"
        const val EXTRA_HAS_PREV = "hasPrev"
        const val EXTRA_HAS_NEXT = "hasNext"
        const val EXTRA_IS_FAVORITE = "isFavorite"
        const val EXTRA_SHUFFLE_ENABLED = "shuffleEnabled"
        const val EXTRA_REPEAT_MODE = "repeatMode"
        const val EXTRA_SHOW_FAVORITE = "showFavorite"
        const val EXTRA_SHOW_SHUFFLE = "showShuffle"
        const val EXTRA_SHOW_REPEAT = "showRepeat"

        @Volatile
        var isRunning: Boolean = false

        @Volatile
        var defaultIsFavorite: Boolean = false

        @Volatile
        var defaultShuffleEnabled: Boolean = false

        @Volatile
        var defaultRepeatMode: String = "off"

        @Volatile
        var defaultShowFavoriteAction: Boolean = true

        @Volatile
        var defaultShowShuffleAction: Boolean = true

        @Volatile
        var defaultShowRepeatAction: Boolean = false

        fun updateCustomActionConfig(
            context: Context,
            isFavorite: Boolean,
            shuffleEnabled: Boolean,
            repeatMode: String,
            showFavorite: Boolean,
            showShuffle: Boolean,
            showRepeat: Boolean
        ): Boolean {
            val normalizedRepeat = when (repeatMode.lowercase()) {
                "all" -> "all"
                "one" -> "one"
                else -> "off"
            }
            val changed = defaultIsFavorite != isFavorite ||
                defaultShuffleEnabled != shuffleEnabled ||
                defaultRepeatMode != normalizedRepeat ||
                defaultShowFavoriteAction != showFavorite ||
                defaultShowShuffleAction != showShuffle ||
                defaultShowRepeatAction != showRepeat

            defaultIsFavorite = isFavorite
            defaultShuffleEnabled = shuffleEnabled
            defaultRepeatMode = normalizedRepeat
            defaultShowFavoriteAction = showFavorite
            defaultShowShuffleAction = showShuffle
            defaultShowRepeatAction = showRepeat

            if (isRunning && changed) {
                val intent = Intent(context, BackgroundPlaybackService::class.java).apply {
                    action = ACTION_UPDATE_CUSTOM_ACTIONS
                    putExtra(EXTRA_IS_FAVORITE, defaultIsFavorite)
                    putExtra(EXTRA_SHUFFLE_ENABLED, defaultShuffleEnabled)
                    putExtra(EXTRA_REPEAT_MODE, defaultRepeatMode)
                    putExtra(EXTRA_SHOW_FAVORITE, defaultShowFavoriteAction)
                    putExtra(EXTRA_SHOW_SHUFFLE, defaultShowShuffleAction)
                    putExtra(EXTRA_SHOW_REPEAT, defaultShowRepeatAction)
                }
                runCatching { context.startService(intent) }
            }
            return true
        }

        @Volatile
        var commandListener: ((String) -> Unit)? = null

        @Volatile
        var richCommandListener: ((Map<String, Any>) -> Unit)? = null
    }
}
