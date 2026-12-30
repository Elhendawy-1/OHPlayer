package com.ohplayer.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.ColorStateList
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Build
import android.os.Process
import android.util.Size
import android.view.View
import android.widget.RemoteViews
import androidx.core.content.ContextCompat
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.Executors

/**
 * Pure #000000 OLED Home Screen Audio Player Widget.
 *
 * Displays rounded album artwork (with wave icon fallback), track title, artist,
 * playback progress bar, favorite heart toggle, and Prev / Play-Pause / Next
 * controls dispatched cleanly to [BackgroundPlaybackService]. Tapping the widget
 * body opens [MainActivity] straight into the Audio tab.
 */
class OHAudioWidgetProvider : AppWidgetProvider() {

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        val action = intent.action ?: return
        if (action !in SUPPORTED_WIDGET_ACTIONS) return
        val expectedToken = getOrCreateWidgetAuthToken(context.applicationContext)
        if (intent.getStringExtra(EXTRA_WIDGET_AUTH_TOKEN) != expectedToken) return

        val appCtx = context.applicationContext
        when (action) {
            ACTION_WIDGET_PREV -> dispatchTransportAction(
                appCtx,
                serviceAction = BackgroundPlaybackService.ACTION_PREV,
                richCommand = "previous",
                isFavoriteToggle = false
            )
            ACTION_WIDGET_PLAY_PAUSE -> dispatchTransportAction(
                appCtx,
                serviceAction = BackgroundPlaybackService.ACTION_TOGGLE_PLAY,
                richCommand = "togglePlayPause",
                isFavoriteToggle = false
            )
            ACTION_WIDGET_NEXT -> dispatchTransportAction(
                appCtx,
                serviceAction = BackgroundPlaybackService.ACTION_NEXT,
                richCommand = "next",
                isFavoriteToggle = false
            )
            ACTION_WIDGET_FAVORITE -> dispatchTransportAction(
                appCtx,
                serviceAction = BackgroundPlaybackService.ACTION_TOGGLE_FAVORITE,
                richCommand = "toggleFavorite",
                isFavoriteToggle = true
            )
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            updateSingleWidget(context, appWidgetManager, appWidgetId)
        }
        val appCtx = context.applicationContext
        runCatching {
            widgetExecutor.execute {
                runCatching { backfillMissingArtwork(appCtx) }
            }
        }
    }

    private fun dispatchTransportAction(
        context: Context,
        serviceAction: String,
        richCommand: String,
        isFavoriteToggle: Boolean
    ) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val savedUri = prefs.getString(KEY_URI, "").orEmpty().trim()

        // Guard against ghost favorite hearts when no track is loaded in the widget
        if (isFavoriteToggle && savedUri.isEmpty()) {
            return
        }

        if (BackgroundPlaybackService.isRunning) {
            val svcIntent = Intent(context, BackgroundPlaybackService::class.java).apply {
                action = serviceAction
            }
            val started = runCatching {
                context.startService(svcIntent)
                true
            }.getOrDefault(false)
            if (!started) {
                svcIntent.putExtra(BackgroundPlaybackService.EXTRA_STARTED_FOREGROUND, true)
                runCatching { ContextCompat.startForegroundService(context, svcIntent) }
            }
            return
        }

        val listener = BackgroundPlaybackService.richCommandListener
        if (listener != null) {
            if (isFavoriteToggle) {
                val nextFav = !prefs.getBoolean(KEY_IS_FAVORITE, false)
                prefs.edit()
                    .putBoolean(KEY_IS_FAVORITE, nextFav)
                    .remove(KEY_PENDING_FAVORITE_URI)
                    .remove(KEY_PENDING_FAVORITE_VALUE)
                    .apply()
                listener.invoke(
                    mapOf(
                        "command" to richCommand,
                        "uri" to savedUri,
                        "isFavorite" to nextFav
                    )
                )
            } else {
                listener.invoke(mapOf("command" to richCommand))
            }
            refreshAllWidgets(context)
            return
        }

        // Cold process (no active audio service): persist pending favorite toggle for startup sync
        if (isFavoriteToggle) {
            val nextFav = !prefs.getBoolean(KEY_IS_FAVORITE, false)
            prefs.edit()
                .putBoolean(KEY_IS_FAVORITE, nextFav)
                .putString(KEY_PENDING_FAVORITE_URI, savedUri)
                .putBoolean(KEY_PENDING_FAVORITE_VALUE, nextFav)
                .apply()
            refreshAllWidgets(context)
            return
        }

        val savedTitle = prefs.getString(KEY_TITLE, "").orEmpty().trim()
        val savedPos = prefs.getLong(KEY_POSITION_MS, 0L).coerceAtLeast(0L)
        val openIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_SINGLE_TOP or
                Intent.FLAG_ACTIVITY_CLEAR_TOP
            if (serviceAction == BackgroundPlaybackService.ACTION_TOGGLE_PLAY &&
                savedUri.isNotEmpty() &&
                UriSafetyGuard.isPlayableOrReadableUri(context, savedUri)
            ) {
                putExtra(ContinueWatchingWidgetProvider.EXTRA_WIDGET_URI, savedUri)
                putExtra(ContinueWatchingWidgetProvider.EXTRA_WIDGET_MEDIA_TYPE, "audio")
                putExtra(ContinueWatchingWidgetProvider.EXTRA_WIDGET_TITLE, savedTitle)
                putExtra(ContinueWatchingWidgetProvider.EXTRA_WIDGET_POSITION_MS, savedPos)
            } else {
                putExtra(MainActivity.EXTRA_SHORTCUT_TYPE, SHORTCUT_TYPE_AUDIO_PLAYER)
                putExtra(MainActivity.EXTRA_SHORTCUT_ID, SHORTCUT_TYPE_AUDIO_PLAYER)
                putExtra(MainActivity.EXTRA_SHORTCUT_LABEL, "Audio")
            }
        }
        runCatching { context.startActivity(openIntent) }
    }

    companion object {
        const val PREFS_NAME = "oh_audio_widget_prefs"
        const val KEY_URI = "uri"
        const val KEY_TITLE = "title"
        const val KEY_ARTIST = "artist"
        const val KEY_ALBUM = "album"
        const val KEY_IS_PLAYING = "is_playing"
        const val KEY_IS_FAVORITE = "is_favorite"
        const val KEY_SHUFFLE_ENABLED = "shuffle_enabled"
        const val KEY_REPEAT_MODE = "repeat_mode"
        const val KEY_POSITION_MS = "position_ms"
        const val KEY_DURATION_MS = "duration_ms"
        const val KEY_ART_CACHE_KEY = "art_cache_key"
        const val KEY_CUSTOM_COVER_PATH = "custom_cover_path"
        const val KEY_PENDING_FAVORITE_URI = "pending_favorite_uri"
        const val KEY_PENDING_FAVORITE_VALUE = "pending_favorite_value"

        const val ACTION_WIDGET_PREV = "com.ohplayer.app.AUDIO_WIDGET_PREV"
        const val ACTION_WIDGET_PLAY_PAUSE = "com.ohplayer.app.AUDIO_WIDGET_PLAY_PAUSE"
        const val ACTION_WIDGET_NEXT = "com.ohplayer.app.AUDIO_WIDGET_NEXT"
        const val ACTION_WIDGET_FAVORITE = "com.ohplayer.app.AUDIO_WIDGET_FAVORITE"

        const val SHORTCUT_TYPE_AUDIO_PLAYER = "audio_player"

        private const val ART_CACHE_FILE = "oh_audio_widget_art.jpg"
        private const val ART_SIZE_PX = 160
        private const val DEFAULT_ACCENT_COLOR = 0xFF4C9AFF.toInt()

        private val SUPPORTED_WIDGET_ACTIONS = setOf(
            ACTION_WIDGET_PREV,
            ACTION_WIDGET_PLAY_PAUSE,
            ACTION_WIDGET_NEXT,
            ACTION_WIDGET_FAVORITE
        )

        private val widgetExecutor = Executors.newSingleThreadExecutor { runnable ->
            Thread({
                runCatching { Process.setThreadPriority(Process.THREAD_PRIORITY_BACKGROUND) }
                runnable.run()
            }, "oh-audio-widget").apply {
                isDaemon = true
            }
        }

        private fun backfillMissingArtwork(context: Context) {
            if (!hasPinnedWidgets(context)) return
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val uri = prefs.getString(KEY_URI, "").orEmpty().trim()
            val customCover = prefs.getString(KEY_CUSTOM_COVER_PATH, "").orEmpty().trim()
            if (uri.isEmpty() && customCover.isEmpty()) return
            val artFile = File(context.cacheDir, ART_CACHE_FILE)
            val artCacheKey = buildArtCacheKey(context, uri, customCover)
            val prevArtKey = prefs.getString(KEY_ART_CACHE_KEY, "").orEmpty()
            if (artFile.exists() && artCacheKey == prevArtKey) return
            val extracted = extractAndCacheArtwork(context, uri, customCover, artFile)
            prefs.edit().putString(KEY_ART_CACHE_KEY, artCacheKey).apply()
            if (extracted) {
                refreshAllWidgets(context)
            }
        }

        /**
         * Reads and atomically clears any pending cold-process widget favorite toggle
         * so Flutter can reconcile it with its persisted metadata store on startup.
         */
        fun consumePendingFavorite(context: Context): Map<String, Any>? {
            val prefs = context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val pendingUri = prefs.getString(KEY_PENDING_FAVORITE_URI, "").orEmpty().trim()
            if (pendingUri.isEmpty()) return null
            val pendingVal = prefs.getBoolean(KEY_PENDING_FAVORITE_VALUE, false)
            prefs.edit()
                .remove(KEY_PENDING_FAVORITE_URI)
                .remove(KEY_PENDING_FAVORITE_VALUE)
                .apply()
            return mapOf(
                "uri" to pendingUri,
                "isFavorite" to pendingVal
            )
        }

        /**
         * Persists audio playback state, refreshes cached album artwork when track URI
         * or custom cover changes, and updates every pinned [OHAudioWidgetProvider] instance.
         * Safe to call from background IO executor (MethodChannel).
         */
        fun saveAndRefresh(
            context: Context,
            uri: String,
            title: String,
            artist: String,
            album: String,
            isPlaying: Boolean,
            isFavorite: Boolean,
            shuffleEnabled: Boolean,
            repeatMode: String,
            positionMs: Long,
            durationMs: Long,
            customCoverPath: String? = null
        ) {
            val appCtx = context.applicationContext
            val prefs = appCtx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val prevArtKey = prefs.getString(KEY_ART_CACHE_KEY, "").orEmpty()
            val normalizedUri = uri.trim()
            val normalizedCover = customCoverPath?.trim().orEmpty()

            val editor = prefs.edit()
                .putString(KEY_URI, normalizedUri)
                .putString(KEY_TITLE, title.trim())
                .putString(KEY_ARTIST, artist.trim())
                .putString(KEY_ALBUM, album.trim())
                .putBoolean(KEY_IS_PLAYING, isPlaying)
                .putBoolean(KEY_IS_FAVORITE, if (normalizedUri.isEmpty()) false else isFavorite)
                .putBoolean(KEY_SHUFFLE_ENABLED, shuffleEnabled)
                .putString(KEY_REPEAT_MODE, repeatMode.ifBlank { "off" })
                .putLong(KEY_POSITION_MS, positionMs.coerceAtLeast(0L))
                .putLong(KEY_DURATION_MS, durationMs.coerceAtLeast(0L))
                .putString(KEY_CUSTOM_COVER_PATH, normalizedCover)

            // Clear pending cold-process favorite once the synced URI matches
            val pendingUri = prefs.getString(KEY_PENDING_FAVORITE_URI, "").orEmpty().trim()
            if (pendingUri.isNotEmpty() && pendingUri == normalizedUri) {
                editor.remove(KEY_PENDING_FAVORITE_URI).remove(KEY_PENDING_FAVORITE_VALUE)
            }
            editor.apply()

            // Fast path: if the user has zero home-screen audio widgets pinned,
            // skip MediaMetadataRetriever artwork extraction and JPEG disk I/O
            // completely so track changes never contend with playback/scrolling.
            if (!hasPinnedWidgets(appCtx)) {
                return
            }

            val artFile = File(appCtx.cacheDir, ART_CACHE_FILE)
            val artCacheKey = buildArtCacheKey(appCtx, normalizedUri, normalizedCover)
            if (normalizedUri.isEmpty() && normalizedCover.isEmpty()) {
                if (artFile.exists() && UriSafetyGuard.isInsideCacheDir(appCtx, artFile.absolutePath)) {
                    runCatching { artFile.delete() }
                }
                prefs.edit().remove(KEY_ART_CACHE_KEY).apply()
            } else if (artCacheKey != prevArtKey || !artFile.exists()) {
                val extracted = extractAndCacheArtwork(appCtx, normalizedUri, normalizedCover, artFile)
                if (!extracted) {
                    if (artFile.exists() && UriSafetyGuard.isInsideCacheDir(appCtx, artFile.absolutePath)) {
                        runCatching { artFile.delete() }
                    }
                }
                prefs.edit().putString(KEY_ART_CACHE_KEY, artCacheKey).apply()
            }

            refreshAllWidgets(appCtx)
        }

        fun hasPinnedWidgets(context: Context): Boolean {
            val manager = AppWidgetManager.getInstance(context) ?: return false
            val component = ComponentName(context, OHAudioWidgetProvider::class.java)
            return manager.getAppWidgetIds(component).isNotEmpty()
        }

        /**
         * Non-blocking entry point invoked by [BackgroundPlaybackService] whenever
         * audio playback state updates.
         */
        fun syncFromService(
            context: Context,
            uri: String,
            title: String,
            artist: String,
            album: String,
            isPlaying: Boolean,
            isFavorite: Boolean,
            shuffleEnabled: Boolean,
            repeatMode: String,
            positionMs: Long,
            durationMs: Long,
            customCoverPath: String? = null
        ) {
            val appCtx = context.applicationContext
            runCatching {
                widgetExecutor.execute {
                    runCatching {
                        saveAndRefresh(
                            context = appCtx,
                            uri = uri,
                            title = title,
                            artist = artist,
                            album = album,
                            isPlaying = isPlaying,
                            isFavorite = isFavorite,
                            shuffleEnabled = shuffleEnabled,
                            repeatMode = repeatMode,
                            positionMs = positionMs,
                            durationMs = durationMs,
                            customCoverPath = customCoverPath
                        )
                    }
                }
            }
        }

        fun requestPinWidget(context: Context): Boolean {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
            val manager = AppWidgetManager.getInstance(context) ?: return false
            if (!manager.isRequestPinAppWidgetSupported) return false
            val provider = ComponentName(context, OHAudioWidgetProvider::class.java)
            return runCatching {
                manager.requestPinAppWidget(provider, null, null)
            }.getOrDefault(false)
        }

        fun refreshAllWidgets(context: Context) {
            val manager = AppWidgetManager.getInstance(context) ?: return
            val component = ComponentName(context, OHAudioWidgetProvider::class.java)
            val ids = manager.getAppWidgetIds(component)
            if (ids.isEmpty()) return
            for (id in ids) {
                updateSingleWidget(context, manager, id)
            }
        }

        private fun updateSingleWidget(
            context: Context,
            manager: AppWidgetManager,
            appWidgetId: Int
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val cwPrefs = context.getSharedPreferences(
                ContinueWatchingWidgetProvider.PREFS_NAME,
                Context.MODE_PRIVATE
            )
            val accentColor = cwPrefs.getInt(
                ContinueWatchingWidgetProvider.KEY_ACCENT_COLOR,
                DEFAULT_ACCENT_COLOR
            )

            val uri = prefs.getString(KEY_URI, "").orEmpty().trim()
            val title = prefs.getString(KEY_TITLE, "").orEmpty().trim()
            val artist = prefs.getString(KEY_ARTIST, "").orEmpty().trim()
            val isPlaying = prefs.getBoolean(KEY_IS_PLAYING, false)
            val isFavorite = uri.isNotEmpty() && prefs.getBoolean(KEY_IS_FAVORITE, false)
            val posMs = prefs.getLong(KEY_POSITION_MS, 0L).coerceAtLeast(0L)
            val durMs = prefs.getLong(KEY_DURATION_MS, 0L).coerceAtLeast(0L)
            val hasTrack = title.isNotEmpty() && uri.isNotEmpty()

            val views = RemoteViews(context.packageName, R.layout.widget_audio_player)

            // Title & artist
            views.setTextViewText(
                R.id.audio_widget_title,
                if (hasTrack) title else context.getString(R.string.widget_audio_empty_title)
            )
            views.setTextViewText(
                R.id.audio_widget_artist,
                when {
                    artist.isNotEmpty() -> artist
                    hasTrack -> context.getString(R.string.widget_audio_badge_label)
                    else -> context.getString(R.string.widget_audio_empty_artist)
                }
            )
            views.setTextColor(R.id.audio_widget_badge, accentColor)

            // Album art (rounded bitmap) or wave icon fallback
            val artFile = File(context.cacheDir, ART_CACHE_FILE)
            val roundedArt = if (hasTrack) loadRoundedArt(context, artFile) else null
            if (roundedArt != null) {
                views.setImageViewBitmap(R.id.audio_widget_art, roundedArt)
                views.setViewVisibility(R.id.audio_widget_art, View.VISIBLE)
                views.setViewVisibility(R.id.audio_widget_art_placeholder, View.GONE)
            } else {
                views.setViewVisibility(R.id.audio_widget_art, View.GONE)
                views.setViewVisibility(R.id.audio_widget_art_placeholder, View.VISIBLE)
                views.setImageViewResource(
                    R.id.audio_widget_art_placeholder,
                    R.drawable.ic_widget_audio_wave
                )
            }

            // Progress bar
            if (hasTrack && durMs > 0L) {
                val pct = ((posMs * 100L) / durMs).coerceIn(0L, 100L).toInt()
                views.setViewVisibility(R.id.audio_widget_progress, View.VISIBLE)
                views.setProgressBar(R.id.audio_widget_progress, 100, pct, false)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    views.setColorStateList(
                        R.id.audio_widget_progress,
                        "setProgressTintList",
                        ColorStateList.valueOf(accentColor)
                    )
                }
            } else {
                views.setViewVisibility(R.id.audio_widget_progress, View.GONE)
            }

            // Transport & favorite button icons
            views.setImageViewResource(
                R.id.audio_widget_play_pause_icon,
                if (isPlaying) R.drawable.ic_widget_pause_dark else R.drawable.ic_widget_play_dark
            )
            views.setImageViewResource(
                R.id.audio_widget_fav_icon,
                if (isFavorite) R.drawable.ic_widget_fav_on else R.drawable.ic_media_fav_off
            )

            val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE

            // Body tap -> open MainActivity straight into Audio tab
            val openAudioIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
                action = "com.ohplayer.app.AUDIO_WIDGET_OPEN_$appWidgetId"
                putExtra(MainActivity.EXTRA_SHORTCUT_TYPE, SHORTCUT_TYPE_AUDIO_PLAYER)
                putExtra(MainActivity.EXTRA_SHORTCUT_ID, SHORTCUT_TYPE_AUDIO_PLAYER)
                putExtra(MainActivity.EXTRA_SHORTCUT_LABEL, "Audio")
            }
            val openPending = PendingIntent.getActivity(
                context,
                appWidgetId * 20 + 1,
                openAudioIntent,
                piFlags
            )
            views.setOnClickPendingIntent(R.id.audio_widget_root, openPending)
            views.setOnClickPendingIntent(R.id.audio_widget_art_container, openPending)
            views.setOnClickPendingIntent(R.id.audio_widget_info_container, openPending)

            // Transport buttons & Favorite toggle -> explicit broadcast to OHAudioWidgetProvider
            views.setOnClickPendingIntent(
                R.id.audio_widget_prev_button,
                buildBroadcastPendingIntent(context, ACTION_WIDGET_PREV, appWidgetId * 20 + 2, piFlags)
            )
            views.setOnClickPendingIntent(
                R.id.audio_widget_play_pause_button,
                buildBroadcastPendingIntent(context, ACTION_WIDGET_PLAY_PAUSE, appWidgetId * 20 + 3, piFlags)
            )
            views.setOnClickPendingIntent(
                R.id.audio_widget_next_button,
                buildBroadcastPendingIntent(context, ACTION_WIDGET_NEXT, appWidgetId * 20 + 4, piFlags)
            )
            views.setOnClickPendingIntent(
                R.id.audio_widget_fav_button,
                buildBroadcastPendingIntent(context, ACTION_WIDGET_FAVORITE, appWidgetId * 20 + 5, piFlags)
            )

            manager.updateAppWidget(appWidgetId, views)
        }

        private fun buildBroadcastPendingIntent(
            context: Context,
            actionName: String,
            requestCode: Int,
            flags: Int
        ): PendingIntent {
            val intent = Intent(context, OHAudioWidgetProvider::class.java).apply {
                action = actionName
                putExtra(EXTRA_WIDGET_AUTH_TOKEN, getOrCreateWidgetAuthToken(context))
            }
            return PendingIntent.getBroadcast(context, requestCode, intent, flags)
        }

        private const val KEY_WIDGET_AUTH_TOKEN = "widget_internal_auth_token"
        private const val EXTRA_WIDGET_AUTH_TOKEN = "oh_widget_auth_token"

        private fun getOrCreateWidgetAuthToken(context: Context): String {
            synchronized(this) {
                val prefs = context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                val existing = prefs.getString(KEY_WIDGET_AUTH_TOKEN, null)
                if (!existing.isNullOrEmpty()) return existing
                val token = java.util.UUID.randomUUID().toString()
                prefs.edit().putString(KEY_WIDGET_AUTH_TOKEN, token).apply()
                return token
            }
        }

        private fun buildArtCacheKey(context: Context, rawUri: String, customCoverPath: String): String {
            val coverStamp = if (customCoverPath.isNotEmpty()) {
                val f = resolveReadableCoverFile(context, customCoverPath)
                if (f != null) "$customCoverPath@${f.lastModified()}_${f.length()}" else customCoverPath
            } else ""
            return if (rawUri.isEmpty() && coverStamp.isEmpty()) "" else "$rawUri|$coverStamp"
        }

        private fun resolveReadableCoverFile(context: Context, rawPath: String): File? {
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
            val allowed = UriSafetyGuard.isSafeExternalFilePath(context, path) ||
                UriSafetyGuard.isInsideCacheDir(context, path) ||
                isInsideAppAudioCoversDir(context, path)
            return if (allowed) file else null
        }

        private fun isInsideAppAudioCoversDir(context: Context, rawPath: String): Boolean {
            val targetCanonical = UriSafetyGuard.canonicalOrNull(rawPath) ?: return false
            val coversRoots = buildList {
                UriSafetyGuard.canonicalOrNull(File(context.filesDir, "audio_covers").absolutePath)
                    ?.let { add(it) }
                context.getExternalFilesDir(null)?.let { ext ->
                    UriSafetyGuard.canonicalOrNull(File(ext, "audio_covers").absolutePath)?.let { add(it) }
                }
            }
            return coversRoots.any { root -> targetCanonical.startsWith("$root/") }
        }

        private fun decodeCustomCoverBitmap(context: Context, rawPath: String): Bitmap? {
            val trimmed = rawPath.trim()
            if (trimmed.isEmpty()) return null
            if (trimmed.startsWith("content://", ignoreCase = true)) {
                if (!UriSafetyGuard.isPlayableOrReadableUri(context, trimmed)) return null
                val bytes = runCatching {
                    context.contentResolver.openInputStream(Uri.parse(trimmed))?.use { it.readBytes() }
                }.getOrNull() ?: return null
                if (bytes.isEmpty()) return null
                return decodeBoundedBitmap(bytes, ART_SIZE_PX)
            }
            val file = resolveReadableCoverFile(context, trimmed) ?: return null
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(file.absolutePath, bounds)
            if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
            var inSample = 1
            while (bounds.outWidth / inSample > ART_SIZE_PX * 2 &&
                bounds.outHeight / inSample > ART_SIZE_PX * 2
            ) {
                inSample *= 2
            }
            val opts = BitmapFactory.Options().apply {
                inSampleSize = inSample
                inPreferredConfig = Bitmap.Config.RGB_565
            }
            return runCatching { BitmapFactory.decodeFile(file.absolutePath, opts) }.getOrNull()
        }

        private fun extractAndCacheArtwork(
            context: Context,
            rawUri: String,
            customCoverPath: String,
            outFile: File
        ): Boolean {
            if (!UriSafetyGuard.isInsideCacheDir(context, outFile.absolutePath)) return false

            var bmp: Bitmap? = decodeCustomCoverBitmap(context, customCoverPath)

            if (bmp == null && rawUri.isNotBlank()) {
                val normalized = if (rawUri.startsWith("/")) {
                    Uri.fromFile(File(rawUri)).toString()
                } else rawUri
                if (UriSafetyGuard.isPlayableOrReadableUri(context, normalized)) {
                    val retriever = MediaMetadataRetriever()
                    try {
                        val uri = Uri.parse(normalized)
                        if (normalized.startsWith("content://", ignoreCase = true)) {
                            retriever.setDataSource(context, uri)
                        } else {
                            val path = uri.path
                            if (!path.isNullOrBlank()) {
                                retriever.setDataSource(path)
                            }
                        }
                        val embedded = retriever.embeddedPicture
                        if (embedded != null && embedded.isNotEmpty()) {
                            bmp = decodeBoundedBitmap(embedded, ART_SIZE_PX)
                        }
                    } catch (_: Throwable) {
                        bmp = null
                    } finally {
                        runCatching { retriever.release() }
                    }

                    if (bmp == null &&
                        Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
                        normalized.startsWith("content://", ignoreCase = true)
                    ) {
                        bmp = runCatching {
                            context.contentResolver.loadThumbnail(
                                Uri.parse(normalized),
                                Size(ART_SIZE_PX, ART_SIZE_PX),
                                null
                            )
                        }.getOrNull()
                    }
                }
            }

            val finalBmp = bmp ?: return false
            return try {
                FileOutputStream(outFile).use { fos ->
                    finalBmp.compress(Bitmap.CompressFormat.JPEG, 88, fos)
                }
                true
            } catch (_: Throwable) {
                false
            } finally {
                finalBmp.recycle()
            }
        }

        private fun decodeBoundedBitmap(bytes: ByteArray, reqSide: Int): Bitmap? {
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
            if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
            var inSample = 1
            while (bounds.outWidth / inSample > reqSide * 2 &&
                bounds.outHeight / inSample > reqSide * 2
            ) {
                inSample *= 2
            }
            val opts = BitmapFactory.Options().apply {
                inSampleSize = inSample
                inPreferredConfig = Bitmap.Config.RGB_565
            }
            return runCatching { BitmapFactory.decodeByteArray(bytes, 0, bytes.size, opts) }.getOrNull()
        }

        private fun loadRoundedArt(context: Context, file: File): Bitmap? {
            if (!file.exists() || !UriSafetyGuard.isInsideCacheDir(context, file.absolutePath)) {
                return null
            }
            val src = runCatching { BitmapFactory.decodeFile(file.absolutePath) }.getOrNull()
                ?: return null
            return try {
                val side = ART_SIZE_PX
                val radius = 26f
                val out = Bitmap.createBitmap(side, side, Bitmap.Config.ARGB_8888)
                val canvas = Canvas(out)
                val scale = maxOf(
                    side.toFloat() / src.width.coerceAtLeast(1),
                    side.toFloat() / src.height.coerceAtLeast(1)
                )
                val dx = (side - src.width * scale) * 0.5f
                val dy = (side - src.height * scale) * 0.5f
                val matrix = Matrix().apply {
                    setScale(scale, scale)
                    postTranslate(dx, dy)
                }
                val shader = BitmapShader(src, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP)
                shader.setLocalMatrix(matrix)
                val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { this.shader = shader }
                val rect = RectF(0f, 0f, side.toFloat(), side.toFloat())
                canvas.drawRoundRect(rect, radius, radius, paint)

                val border = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    style = Paint.Style.STROKE
                    strokeWidth = 2f
                    color = 0x2EFFFFFF
                }
                canvas.drawRoundRect(
                    RectF(1f, 1f, side - 1f, side - 1f),
                    radius,
                    radius,
                    border
                )
                out
            } catch (_: Throwable) {
                null
            } finally {
                src.recycle()
            }
        }
    }
}
