package com.ohplayer.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.res.ColorStateList
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Process
import android.util.Size
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.io.FileOutputStream
import java.util.Locale
import java.util.concurrent.Executors

class ContinueWatchingWidgetProvider : AppWidgetProvider() {

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        val delta = when (intent.action) {
            ACTION_WIDGET_PREV -> -1
            ACTION_WIDGET_NEXT -> 1
            else -> return
        }
        val expectedToken = getOrCreateWidgetAuthToken(context.applicationContext)
        if (intent.getStringExtra(EXTRA_WIDGET_AUTH_TOKEN) != expectedToken) return
        val appCtx = context.applicationContext
        val pendingResult = goAsync()
        widgetExecutor.execute {
            try {
                cycleItem(appCtx, delta = delta)
            } finally {
                pendingResult.finish()
            }
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            updateSingleWidget(context, appWidgetManager, appWidgetId, null)
        }
        // If a user pinned the widget after playback had already persisted
        // metadata (when 0 widgets were pinned), extract the missing thumbnail
        // lazily on the background-priority worker and refresh cleanly.
        val appCtx = context.applicationContext
        runCatching {
            widgetExecutor.execute {
                runCatching { backfillMissingActiveThumbnail(appCtx) }
            }
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        updateSingleWidget(context, appWidgetManager, appWidgetId, newOptions)
    }

    private data class WidgetItem(
        val uri: String,
        val title: String,
        val positionMs: Long,
        val durationMs: Long,
        val folderName: String,
        val mediaType: String,
        val thumbFile: String
    ) {
        val isAudio: Boolean get() = mediaType.equals("audio", ignoreCase = true)

        fun toJson(): JSONObject = JSONObject().apply {
            put("uri", uri)
            put("title", title)
            put("positionMs", positionMs)
            put("durationMs", durationMs)
            put("folderName", folderName)
            put("mediaType", mediaType)
            put("thumbFile", thumbFile)
        }
    }

    companion object {
        const val PREFS_NAME = "oh_widget_prefs"
        const val KEY_URI = "uri"
        const val KEY_TITLE = "title"
        const val KEY_POSITION_MS = "position_ms"
        const val KEY_DURATION_MS = "duration_ms"
        const val KEY_FOLDER = "folder_name"
        const val KEY_MEDIA_TYPE = "media_type"
        const val KEY_ACCENT_COLOR = "accent_color"
        const val KEY_THUMB_CACHE_KEY = "thumb_cache_key"
        const val KEY_ITEMS_JSON = "items_json"
        const val KEY_CURRENT_INDEX = "current_index"
        const val KEY_MAX_ITEMS = "max_items"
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

        const val EXTRA_WIDGET_URI = "oh_widget_uri"
        const val EXTRA_WIDGET_MEDIA_TYPE = "oh_widget_media_type"
        const val EXTRA_WIDGET_TITLE = "oh_widget_title"
        const val EXTRA_WIDGET_POSITION_MS = "oh_widget_position_ms"

        const val ACTION_WIDGET_PREV = "com.ohplayer.app.WIDGET_PREV"
        const val ACTION_WIDGET_NEXT = "com.ohplayer.app.WIDGET_NEXT"

        private const val DEFAULT_ACCENT_COLOR = 0xFF4C9AFF.toInt()
        private const val DEFAULT_MAX_ITEMS = 5
        private const val THUMB_CACHE_FILE = "oh_widget_thumb.jpg"
        private const val WIDGET_THUMBS_DIR = "widget_thumbs"
        private const val THUMB_WIDTH = 320
        private const val THUMB_HEIGHT = 180

        /**
         * Legacy single-item update API kept fully backward-compatible for existing
         * MethodChannel callers; merges into the multi-item Continue Watching queue.
         */
        fun updateWidgetState(
            context: Context,
            uri: String,
            title: String,
            positionMs: Long,
            durationMs: Long,
            folderName: String
        ) {
            saveAndRefresh(
                context = context,
                uri = uri,
                title = title,
                positionMs = positionMs,
                durationMs = durationMs,
                folderName = folderName,
                mediaType = "video"
            )
        }

        /**
         * Saves or updates a single video/audio item at the head of the Continue Watching
         * widget queue and refreshes all pinned home screen widgets.
         */
        fun saveAndRefresh(
            context: Context,
            uri: String,
            title: String,
            positionMs: Long,
            durationMs: Long,
            folderName: String,
            mediaType: String = "video"
        ) {
            if (uri.isBlank() || title.isBlank()) {
                clearWidget(context)
                return
            }
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val maxItems = prefs.getInt(KEY_MAX_ITEMS, DEFAULT_MAX_ITEMS).coerceIn(1, 10)
            val safePos = positionMs.coerceAtLeast(0L)
            val safeDur = durationMs.coerceAtLeast(0L)
            val normalizedType = if (mediaType.equals("audio", ignoreCase = true)) "audio" else "video"

            val existing = loadStoredItems(prefs).filterNot { it.uri == uri }
            val thumbFileName = thumbFileNameFor(uri)
            val updatedItem = WidgetItem(
                uri = uri,
                title = title,
                positionMs = safePos,
                durationMs = safeDur,
                folderName = folderName,
                mediaType = normalizedType,
                thumbFile = thumbFileName
            )
            val merged = (listOf(updatedItem) + existing).take(maxItems)

            persistItemsAndThumbnails(
                context = context,
                prefs = prefs,
                items = merged,
                maxItems = maxItems,
                accentColorInt = null
            )
            refreshAllWidgets(context)
        }

        /**
         * Replaces the entire Continue Watching widget queue from a JSON array of
         * video + audio items (up to [maxItems], clamped 1..10) and refreshes all widgets.
         */
        fun saveItemsAndRefresh(
            context: Context,
            itemsJson: String,
            maxItems: Int = DEFAULT_MAX_ITEMS,
            accentColorInt: Int? = null
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val safeMax = maxItems.coerceIn(1, 10)
            val parsed = parseItemsArray(itemsJson, safeMax)

            if (accentColorInt != null) {
                prefs.edit().putInt(KEY_ACCENT_COLOR, accentColorInt).apply()
            }
            prefs.edit().putInt(KEY_MAX_ITEMS, safeMax).apply()

            if (parsed.isEmpty()) {
                clearWidget(context)
                return
            }

            persistItemsAndThumbnails(
                context = context,
                prefs = prefs,
                items = parsed,
                maxItems = safeMax,
                accentColorInt = accentColorInt
            )
            refreshAllWidgets(context)
        }

        /**
         * Updates the maximum number of items retained by the widget (1..10) and refreshes.
         */
        fun setMaxItems(context: Context, maxItems: Int) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val safeMax = maxItems.coerceIn(1, 10)
            val currentItems = loadStoredItems(prefs).take(safeMax)
            val curIndex = prefs.getInt(KEY_CURRENT_INDEX, 0)
            val clampedIndex = if (currentItems.isEmpty()) 0 else curIndex.coerceIn(0, currentItems.lastIndex)

            val editor = prefs.edit()
                .putInt(KEY_MAX_ITEMS, safeMax)
                .putInt(KEY_CURRENT_INDEX, clampedIndex)
            if (currentItems.isNotEmpty()) {
                editor.putString(KEY_ITEMS_JSON, serializeItems(currentItems))
            }
            editor.apply()
            pruneOrphanedThumbnails(context, currentItems)
            refreshAllWidgets(context)
        }

        /**
         * Clears all Continue Watching widget state & cached thumbnails and refreshes
         * widgets to the clean empty state.
         */
        fun clearWidget(context: Context) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit()
                .remove(KEY_ITEMS_JSON)
                .remove(KEY_URI)
                .remove(KEY_TITLE)
                .remove(KEY_POSITION_MS)
                .remove(KEY_DURATION_MS)
                .remove(KEY_FOLDER)
                .remove(KEY_MEDIA_TYPE)
                .remove(KEY_THUMB_CACHE_KEY)
                .putInt(KEY_CURRENT_INDEX, 0)
                .apply()

            val thumbsDir = File(context.cacheDir, WIDGET_THUMBS_DIR)
            if (thumbsDir.exists() && UriSafetyGuard.isInsideCacheDir(context, thumbsDir.absolutePath)) {
                runCatching { thumbsDir.deleteRecursively() }
            }
            val legacyThumb = File(context.cacheDir, THUMB_CACHE_FILE)
            if (legacyThumb.exists() && UriSafetyGuard.isInsideCacheDir(context, legacyThumb.absolutePath)) {
                runCatching { legacyThumb.delete() }
            }
            refreshAllWidgets(context)
        }

        fun updateAccentColor(context: Context, accentColorInt: Int) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit().putInt(KEY_ACCENT_COLOR, accentColorInt).apply()
            refreshAllWidgets(context)
        }

        fun requestPinWidget(context: Context): Boolean {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
            val manager = AppWidgetManager.getInstance(context) ?: return false
            if (!manager.isRequestPinAppWidgetSupported) return false
            val provider = ComponentName(context, ContinueWatchingWidgetProvider::class.java)
            return runCatching {
                manager.requestPinAppWidget(provider, null, null)
            }.getOrDefault(false)
        }

        fun hasPinnedWidgets(context: Context): Boolean {
            val manager = AppWidgetManager.getInstance(context) ?: return false
            val component = ComponentName(context, ContinueWatchingWidgetProvider::class.java)
            return manager.getAppWidgetIds(component).isNotEmpty()
        }

        private val widgetExecutor = Executors.newSingleThreadExecutor { runnable ->
            Thread({
                runCatching { Process.setThreadPriority(Process.THREAD_PRIORITY_BACKGROUND) }
                runnable.run()
            }, "oh-cw-widget").apply {
                isDaemon = true
            }
        }

        private fun backfillMissingActiveThumbnail(context: Context) {
            if (!hasPinnedWidgets(context)) return
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val items = loadStoredItems(prefs)
            if (items.isEmpty()) return
            val idx = prefs.getInt(KEY_CURRENT_INDEX, 0).coerceIn(0, items.lastIndex)
            val active = items[idx]
            val targetFile = resolveThumbFile(context, active.thumbFile)
            if (targetFile.exists()) return
            val ok = extractAndSaveThumbnail(
                context = context,
                uriString = active.uri,
                positionMs = active.positionMs,
                isAudio = active.isAudio,
                outFile = targetFile
            )
            if (ok) {
                refreshAllWidgets(context)
            }
        }

        private fun cycleItem(context: Context, delta: Int) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val items = loadStoredItems(prefs)
            if (items.size <= 1) return

            val current = prefs.getInt(KEY_CURRENT_INDEX, 0).coerceIn(0, items.lastIndex)
            val next = ((current + delta) % items.size + items.size) % items.size
            prefs.edit().putInt(KEY_CURRENT_INDEX, next).apply()

            // Ensure thumbnail for newly focused item exists if missing
            val focused = items[next]
            val thumbFile = resolveThumbFile(context, focused.thumbFile)
            if (!thumbFile.exists()) {
                extractAndSaveThumbnail(
                    context = context,
                    uriString = focused.uri,
                    positionMs = focused.positionMs,
                    isAudio = focused.isAudio,
                    outFile = thumbFile
                )
            }
            refreshAllWidgets(context)
        }

        private fun persistItemsAndThumbnails(
            context: Context,
            prefs: SharedPreferences,
            items: List<WidgetItem>,
            maxItems: Int,
            accentColorInt: Int?
        ) {
            val head = items.first()
            val editor = prefs.edit()
                .putString(KEY_ITEMS_JSON, serializeItems(items))
                .putInt(KEY_MAX_ITEMS, maxItems)
                .putInt(KEY_CURRENT_INDEX, 0)
                .putString(KEY_URI, head.uri)
                .putString(KEY_TITLE, head.title)
                .putLong(KEY_POSITION_MS, head.positionMs)
                .putLong(KEY_DURATION_MS, head.durationMs)
                .putString(KEY_FOLDER, head.folderName)
                .putString(KEY_MEDIA_TYPE, head.mediaType)
            if (accentColorInt != null) {
                editor.putInt(KEY_ACCENT_COLOR, accentColorInt)
            }
            editor.apply()

            // Fast path: when 0 Continue Watching widgets are pinned, skip all
            // MediaMetadataRetriever decoding, JPEG disk writes, and pruning
            // so 15s active audio/video history syncs never cause I/O jank.
            if (!hasPinnedWidgets(context)) {
                return
            }

            val thumbsDir = File(context.cacheDir, WIDGET_THUMBS_DIR)
            if (UriSafetyGuard.isInsideCacheDir(context, thumbsDir.absolutePath)) {
                thumbsDir.mkdirs()
            }

            // Refresh head thumbnail whenever its 15s bucket changes (video only;
            // audio album art is static per track URI) or file is missing;
            // extract thumbnails for queued items only when missing.
            val prevHeadKey = prefs.getString(KEY_THUMB_CACHE_KEY, "").orEmpty()
            val headBucket = if (!head.isAudio && head.positionMs > 2000L) {
                head.positionMs / 15_000L
            } else {
                0L
            }
            val nextHeadKey = "${head.uri}#${head.mediaType}#$headBucket"

            items.forEachIndexed { idx, item ->
                val targetFile = resolveThumbFile(context, item.thumbFile)
                val needsExtract = if (idx == 0) {
                    nextHeadKey != prevHeadKey || !targetFile.exists()
                } else {
                    !targetFile.exists()
                }
                if (needsExtract) {
                    val ok = extractAndSaveThumbnail(
                        context = context,
                        uriString = item.uri,
                        positionMs = item.positionMs,
                        isAudio = item.isAudio,
                        outFile = targetFile
                    )
                    if (idx == 0 && ok) {
                        prefs.edit().putString(KEY_THUMB_CACHE_KEY, nextHeadKey).apply()
                        // Mirror head thumbnail to legacy path for compatibility
                        runCatching {
                            val legacyFile = File(context.cacheDir, THUMB_CACHE_FILE)
                            if (UriSafetyGuard.isInsideCacheDir(context, legacyFile.absolutePath)) {
                                targetFile.copyTo(legacyFile, overwrite = true)
                            }
                        }
                    }
                }
            }
            pruneOrphanedThumbnails(context, items)
        }

        private fun parseItemsArray(itemsJson: String, maxItems: Int): List<WidgetItem> {
            val arr = runCatching { JSONArray(itemsJson) }.getOrNull() ?: return emptyList()
            val out = ArrayList<WidgetItem>(minOf(arr.length(), maxItems))
            val seen = HashSet<String>()
            for (i in 0 until arr.length()) {
                if (out.size >= maxItems) break
                val obj = arr.optJSONObject(i) ?: continue
                val uri = obj.optString("uri").trim()
                val title = obj.optString("title").trim()
                if (uri.isEmpty() || title.isEmpty() || !seen.add(uri)) continue
                val posMs = obj.optLong("positionMs", 0L).coerceAtLeast(0L)
                val durMs = obj.optLong("durationMs", 0L).coerceAtLeast(0L)
                val folder = obj.optString("folderName", "").trim()
                val rawType = obj.optString("mediaType", "video").trim().lowercase(Locale.US)
                val mediaType = if (rawType == "audio") "audio" else "video"
                val thumbFile = obj.optString("thumbFile").ifBlank { thumbFileNameFor(uri) }
                out.add(
                    WidgetItem(
                        uri = uri,
                        title = title,
                        positionMs = posMs,
                        durationMs = durMs,
                        folderName = folder,
                        mediaType = mediaType,
                        thumbFile = thumbFile
                    )
                )
            }
            return out
        }

        private fun serializeItems(items: List<WidgetItem>): String {
            val arr = JSONArray()
            for (item in items) {
                arr.put(item.toJson())
            }
            return arr.toString()
        }

        private fun loadStoredItems(prefs: SharedPreferences): List<WidgetItem> {
            val maxItems = prefs.getInt(KEY_MAX_ITEMS, DEFAULT_MAX_ITEMS).coerceIn(1, 10)
            val rawJson = prefs.getString(KEY_ITEMS_JSON, "").orEmpty()
            if (rawJson.isNotBlank()) {
                val parsed = parseItemsArray(rawJson, maxItems)
                if (parsed.isNotEmpty()) return parsed
            }
            // Fallback to legacy single-item preference keys
            val uri = prefs.getString(KEY_URI, "").orEmpty().trim()
            val title = prefs.getString(KEY_TITLE, "").orEmpty().trim()
            if (uri.isEmpty() || title.isEmpty()) return emptyList()
            val mediaType = prefs.getString(KEY_MEDIA_TYPE, "video").orEmpty()
            return listOf(
                WidgetItem(
                    uri = uri,
                    title = title,
                    positionMs = prefs.getLong(KEY_POSITION_MS, 0L).coerceAtLeast(0L),
                    durationMs = prefs.getLong(KEY_DURATION_MS, 0L).coerceAtLeast(0L),
                    folderName = prefs.getString(KEY_FOLDER, "").orEmpty(),
                    mediaType = if (mediaType.equals("audio", ignoreCase = true)) "audio" else "video",
                    thumbFile = thumbFileNameFor(uri)
                )
            )
        }

        private fun thumbFileNameFor(uri: String): String {
            val hash = uri.hashCode().toUInt().toString(16)
            return "thumb_$hash.jpg"
        }

        private fun resolveThumbFile(context: Context, fileName: String): File {
            val safeName = UriSafetyGuard.sanitizeFileName(fileName).ifBlank { THUMB_CACHE_FILE }
            val dir = File(context.cacheDir, WIDGET_THUMBS_DIR)
            return File(dir, safeName)
        }

        private fun pruneOrphanedThumbnails(context: Context, activeItems: List<WidgetItem>) {
            val dir = File(context.cacheDir, WIDGET_THUMBS_DIR)
            if (!dir.exists() || !UriSafetyGuard.isInsideCacheDir(context, dir.absolutePath)) return
            val keep = activeItems.map { it.thumbFile }.toSet()
            dir.listFiles()?.forEach { file ->
                if (file.name !in keep && UriSafetyGuard.isInsideCacheDir(context, file.absolutePath)) {
                    runCatching { file.delete() }
                }
            }
        }

        private fun refreshAllWidgets(context: Context) {
            val manager = AppWidgetManager.getInstance(context) ?: return
            val component = ComponentName(context, ContinueWatchingWidgetProvider::class.java)
            val ids = manager.getAppWidgetIds(component)
            for (id in ids) {
                updateSingleWidget(context, manager, id, null)
            }
        }

        private fun updateSingleWidget(
            context: Context,
            manager: AppWidgetManager,
            appWidgetId: Int,
            explicitOptions: Bundle?
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val items = loadStoredItems(prefs)
            val accentColor = prefs.getInt(KEY_ACCENT_COLOR, DEFAULT_ACCENT_COLOR)
            val safeIndex = if (items.isEmpty()) {
                0
            } else {
                prefs.getInt(KEY_CURRENT_INDEX, 0).coerceIn(0, items.lastIndex)
            }
            val currentItem = items.getOrNull(safeIndex)

            val options = explicitOptions ?: runCatching {
                manager.getAppWidgetOptions(appWidgetId)
            }.getOrNull()
            val minWidthDp = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0) ?: 0
            val minHeightDp = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0) ?: 0
            val useCompact = (minWidthDp in 1..235) || (minHeightDp in 1..84)

            val layoutRes = if (useCompact) {
                R.layout.widget_continue_watching_compact
            } else {
                R.layout.widget_continue_watching
            }
            val views = RemoteViews(context.packageName, layoutRes)

            val hasItem = currentItem != null
            val posMs = currentItem?.positionMs ?: 0L
            val durMs = currentItem?.durationMs ?: 0L
            val isAudio = currentItem?.isAudio == true
            val pct = if (hasItem && durMs > 0L) {
                ((posMs * 100L) / durMs).coerceIn(0L, 100L).toInt()
            } else {
                0
            }

            // Rounded thumbnail bitmap (extracted from current video/audio or clean placeholder)
            var roundedThumb: Bitmap? = null
            if (currentItem != null) {
                val perItemFile = resolveThumbFile(context, currentItem.thumbFile)
                val cacheFile = if (perItemFile.exists()) {
                    perItemFile
                } else {
                    File(context.cacheDir, THUMB_CACHE_FILE)
                }
                roundedThumb = loadRoundedCachedThumbnail(
                    context = context,
                    widthPx = if (useCompact) 228 else 268,
                    heightPx = if (useCompact) 156 else 192,
                    radiusPx = if (useCompact) 24f else 28f,
                    thumbFile = cacheFile
                )
            }

            if (roundedThumb != null) {
                views.setImageViewBitmap(R.id.widget_thumb, roundedThumb)
            } else {
                views.setImageViewResource(R.id.widget_thumb, R.drawable.widget_thumb_placeholder)
            }

            // Center badge icon adapts to audio vs video in both standard and compact layouts
            views.setImageViewResource(
                R.id.widget_thumb_play_icon,
                if (hasItem && isAudio) R.drawable.ic_widget_audio_wave else R.drawable.ic_widget_play
            )

            val hasMultiple = items.size > 1
            val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE

            if (currentItem != null) {
                views.setTextViewText(R.id.widget_title, currentItem.title)
                val remainingStr = formatRemaining(context, posMs, durMs)
                val subtitle = buildSubtitle(currentItem.folderName, remainingStr)
                views.setTextViewText(R.id.widget_subtitle, subtitle)
                views.setViewVisibility(R.id.widget_progress, View.VISIBLE)
                views.setProgressBar(R.id.widget_progress, 100, pct, false)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    views.setColorStateList(
                        R.id.widget_progress,
                        "setProgressTintList",
                        ColorStateList.valueOf(accentColor)
                    )
                }

                if (!useCompact) {
                    views.setViewVisibility(
                        R.id.widget_media_type_chip,
                        if (isAudio) View.VISIBLE else View.GONE
                    )
                    if (isAudio) {
                        views.setTextViewText(
                            R.id.widget_media_type_chip,
                            context.getString(R.string.widget_audio_badge)
                        )
                        views.setTextColor(R.id.widget_media_type_chip, accentColor)
                    }

                    views.setTextViewText(R.id.widget_percent_chip, "$pct%")
                    views.setTextColor(R.id.widget_percent_chip, accentColor)
                    views.setViewVisibility(
                        R.id.widget_percent_chip,
                        if (durMs > 0L) View.VISIBLE else View.GONE
                    )

                    if (hasMultiple) {
                        views.setTextViewText(
                            R.id.widget_counter_chip,
                            "${safeIndex + 1}/${items.size}"
                        )
                        views.setViewVisibility(R.id.widget_counter_chip, View.VISIBLE)
                        views.setViewVisibility(R.id.widget_prev_button, View.VISIBLE)
                        views.setViewVisibility(R.id.widget_next_button, View.VISIBLE)
                    } else {
                        views.setViewVisibility(R.id.widget_counter_chip, View.GONE)
                        views.setViewVisibility(R.id.widget_prev_button, View.GONE)
                        views.setViewVisibility(R.id.widget_next_button, View.GONE)
                    }

                    val timeLabel = formatClockDuration(posMs)
                    views.setTextViewText(R.id.widget_time_chip, timeLabel)
                    views.setViewVisibility(
                        R.id.widget_time_chip,
                        if (posMs > 0L) View.VISIBLE else View.GONE
                    )
                    views.setTextViewText(
                        R.id.widget_cta,
                        context.getString(
                            if (isAudio) R.string.widget_continue_audio_resume
                            else R.string.widget_continue_resume
                        )
                    )
                    views.setViewVisibility(R.id.widget_cta_icon, View.VISIBLE)
                    views.setViewVisibility(R.id.widget_thumb_play_badge, View.VISIBLE)
                } else {
                    views.setViewVisibility(
                        R.id.widget_next_button,
                        if (hasMultiple) View.VISIBLE else View.GONE
                    )
                }
            } else {
                views.setTextViewText(
                    R.id.widget_title,
                    context.getString(R.string.widget_continue_empty)
                )
                views.setTextViewText(
                    R.id.widget_subtitle,
                    context.getString(R.string.widget_continue_empty_sub)
                )
                views.setViewVisibility(R.id.widget_progress, View.GONE)
                if (!useCompact) {
                    views.setViewVisibility(R.id.widget_media_type_chip, View.GONE)
                    views.setViewVisibility(R.id.widget_counter_chip, View.GONE)
                    views.setViewVisibility(R.id.widget_prev_button, View.GONE)
                    views.setViewVisibility(R.id.widget_next_button, View.GONE)
                    views.setViewVisibility(R.id.widget_percent_chip, View.GONE)
                    views.setViewVisibility(R.id.widget_time_chip, View.GONE)
                    views.setViewVisibility(R.id.widget_cta_icon, View.GONE)
                    views.setTextViewText(
                        R.id.widget_cta,
                        context.getString(R.string.widget_continue_open_library)
                    )
                    views.setViewVisibility(R.id.widget_thumb_play_badge, View.VISIBLE)
                } else {
                    views.setViewVisibility(R.id.widget_next_button, View.GONE)
                }
            }

            // Primary click: resume active item (video or audio), or open library when empty
            val resumeIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
                action = "com.ohplayer.app.WIDGET_RESUME_${appWidgetId}_$safeIndex"
                if (currentItem != null) {
                    putExtra(EXTRA_WIDGET_URI, currentItem.uri)
                    putExtra(EXTRA_WIDGET_MEDIA_TYPE, currentItem.mediaType)
                    putExtra(EXTRA_WIDGET_TITLE, currentItem.title)
                    putExtra(EXTRA_WIDGET_POSITION_MS, currentItem.positionMs)
                } else {
                    putExtra("oh_quick_action", "open_library")
                }
            }
            val resumePending = PendingIntent.getActivity(
                context,
                appWidgetId * 10 + 1,
                resumeIntent,
                piFlags
            )
            views.setOnClickPendingIntent(R.id.widget_root, resumePending)
            views.setOnClickPendingIntent(R.id.widget_thumb_container, resumePending)
            views.setOnClickPendingIntent(R.id.widget_cta_button, resumePending)

            // Queue browsing broadcast PendingIntents
            if (hasMultiple) {
                val nextIntent = Intent(context, ContinueWatchingWidgetProvider::class.java).apply {
                    action = ACTION_WIDGET_NEXT
                    putExtra(EXTRA_WIDGET_AUTH_TOKEN, getOrCreateWidgetAuthToken(context))
                }
                val nextPending = PendingIntent.getBroadcast(
                    context,
                    appWidgetId * 10 + 4,
                    nextIntent,
                    piFlags
                )
                views.setOnClickPendingIntent(R.id.widget_next_button, nextPending)

                if (!useCompact) {
                    val prevIntent = Intent(context, ContinueWatchingWidgetProvider::class.java).apply {
                        action = ACTION_WIDGET_PREV
                        putExtra(EXTRA_WIDGET_AUTH_TOKEN, getOrCreateWidgetAuthToken(context))
                    }
                    val prevPending = PendingIntent.getBroadcast(
                        context,
                        appWidgetId * 10 + 3,
                        prevIntent,
                        piFlags
                    )
                    views.setOnClickPendingIntent(R.id.widget_prev_button, prevPending)
                }
            }

            // Secondary click (standard layout): open library directly
            if (!useCompact) {
                val libraryIntent = Intent(context, MainActivity::class.java).apply {
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
                    putExtra("oh_quick_action", "open_library")
                }
                val libraryPending = PendingIntent.getActivity(
                    context,
                    appWidgetId * 10 + 2,
                    libraryIntent,
                    piFlags
                )
                views.setOnClickPendingIntent(R.id.widget_library_button, libraryPending)
            }

            manager.updateAppWidget(appWidgetId, views)
        }

        private fun buildSubtitle(folder: String, remaining: String): String {
            val cleanFolder = folder.trim()
            val cleanRem = remaining.trim()
            return when {
                cleanFolder.isNotEmpty() && cleanRem.isNotEmpty() -> "$cleanFolder · $cleanRem"
                cleanRem.isNotEmpty() -> cleanRem
                cleanFolder.isNotEmpty() -> cleanFolder
                else -> ""
            }
        }

        private fun formatRemaining(context: Context, posMs: Long, durMs: Long): String {
            if (durMs <= 0L) return ""
            val remMs = (durMs - posMs).coerceAtLeast(0L)
            if (remMs < 5_000L) return context.getString(R.string.widget_almost_done)
            val totalSec = (remMs / 1000L).toInt()
            val hours = totalSec / 3600
            val mins = (totalSec % 3600) / 60
            return when {
                hours > 0 -> context.getString(R.string.widget_time_left_hours, hours, mins)
                mins > 0 -> context.getString(R.string.widget_time_left_mins, mins)
                else -> context.getString(R.string.widget_time_left_secs, totalSec.coerceAtLeast(1))
            }
        }

        private fun formatClockDuration(ms: Long): String {
            val totalSec = (ms.coerceAtLeast(0L) / 1000L).toInt()
            val hours = totalSec / 3600
            val mins = (totalSec % 3600) / 60
            val secs = totalSec % 60
            return if (hours > 0) {
                String.format(Locale.US, "%d:%02d:%02d", hours, mins, secs)
            } else {
                String.format(Locale.US, "%02d:%02d", mins, secs)
            }
        }

        private fun extractAndSaveThumbnail(
            context: Context,
            uriString: String,
            positionMs: Long,
            isAudio: Boolean = false,
            outFile: File = File(context.cacheDir, THUMB_CACHE_FILE)
        ): Boolean {
            val normalizedUri = normalizeReadableUri(context, uriString) ?: return false
            if (!UriSafetyGuard.isPlayableOrReadableUri(context, normalizedUri)) return false
            if (!UriSafetyGuard.isInsideCacheDir(context, outFile.absolutePath)) return false

            val uri = Uri.parse(normalizedUri)
            var raw: Bitmap? = null
            val retriever = MediaMetadataRetriever()
            try {
                if (normalizedUri.startsWith("content://", ignoreCase = true)) {
                    retriever.setDataSource(context, uri)
                } else {
                    val path = uri.path ?: return false
                    retriever.setDataSource(path)
                }

                if (isAudio) {
                    val artBytes = retriever.embeddedPicture
                    if (artBytes != null && artBytes.isNotEmpty()) {
                        raw = decodeBoundedBitmap(artBytes, THUMB_WIDTH, THUMB_HEIGHT)
                    }
                } else {
                    val targetTimeUs = (if (positionMs > 1500L) positionMs else 1500L) * 1000L
                    raw = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
                        retriever.getScaledFrameAtTime(
                            targetTimeUs,
                            MediaMetadataRetriever.OPTION_CLOSEST_SYNC,
                            THUMB_WIDTH,
                            THUMB_HEIGHT
                        )
                    } else {
                        retriever.getFrameAtTime(
                            targetTimeUs,
                            MediaMetadataRetriever.OPTION_CLOSEST_SYNC
                        )
                    }
                }
            } catch (_: Throwable) {
                raw = null
            } finally {
                runCatching { retriever.release() }
            }

            if (raw == null &&
                Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
                normalizedUri.startsWith("content://", ignoreCase = true)
            ) {
                raw = runCatching {
                    context.contentResolver.loadThumbnail(
                        uri,
                        Size(THUMB_WIDTH, THUMB_HEIGHT),
                        null
                    )
                }.getOrNull()
            }

            val bmp = raw ?: return false
            return try {
                outFile.parentFile?.mkdirs()
                FileOutputStream(outFile).use { fos ->
                    bmp.compress(Bitmap.CompressFormat.JPEG, 86, fos)
                }
                true
            } catch (_: Throwable) {
                false
            } finally {
                bmp.recycle()
            }
        }

        private fun normalizeReadableUri(context: Context, rawUri: String): String? {
            val trimmed = rawUri.trim()
            if (trimmed.isEmpty()) return null
            val candidate = if (
                trimmed.startsWith("content://", ignoreCase = true) ||
                trimmed.startsWith("file://", ignoreCase = true)
            ) {
                trimmed
            } else {
                Uri.fromFile(File(trimmed)).toString()
            }
            return if (UriSafetyGuard.isPlayableOrReadableUri(context, candidate)) candidate else null
        }

        private fun decodeBoundedBitmap(bytes: ByteArray, reqW: Int, reqH: Int): Bitmap? {
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
            if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
            var inSampleSize = 1
            while ((bounds.outWidth / inSampleSize) > reqW * 2 &&
                (bounds.outHeight / inSampleSize) > reqH * 2
            ) {
                inSampleSize *= 2
            }
            val opts = BitmapFactory.Options().apply {
                this.inSampleSize = inSampleSize
                inPreferredConfig = Bitmap.Config.RGB_565
            }
            return runCatching { BitmapFactory.decodeByteArray(bytes, 0, bytes.size, opts) }.getOrNull()
        }

        private fun loadRoundedCachedThumbnail(
            context: Context,
            widthPx: Int,
            heightPx: Int,
            radiusPx: Float,
            thumbFile: File = File(context.cacheDir, THUMB_CACHE_FILE)
        ): Bitmap? {
            if (!thumbFile.exists()) return null
            if (!UriSafetyGuard.isInsideCacheDir(context, thumbFile.absolutePath)) return null
            val source = runCatching { BitmapFactory.decodeFile(thumbFile.absolutePath) }.getOrNull()
                ?: return null
            return try {
                val out = Bitmap.createBitmap(widthPx, heightPx, Bitmap.Config.ARGB_8888)
                val canvas = Canvas(out)

                // Center-crop transform into rounded rectangle
                val scale = maxOf(
                    widthPx.toFloat() / source.width.coerceAtLeast(1),
                    heightPx.toFloat() / source.height.coerceAtLeast(1)
                )
                val dx = (widthPx - source.width * scale) * 0.5f
                val dy = (heightPx - source.height * scale) * 0.5f
                val matrix = Matrix().apply {
                    setScale(scale, scale)
                    postTranslate(dx, dy)
                }
                val shader = BitmapShader(source, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP)
                shader.setLocalMatrix(matrix)

                val rect = RectF(0f, 0f, widthPx.toFloat(), heightPx.toFloat())
                val imgPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    this.shader = shader
                }
                canvas.drawRoundRect(rect, radiusPx, radiusPx, imgPaint)

                // Subtle bottom cinema vignette for crisp play/time legibility
                val scrimPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    this.shader = LinearGradient(
                        0f,
                        heightPx * 0.35f,
                        0f,
                        heightPx.toFloat(),
                        Color.TRANSPARENT,
                        0x9E000000.toInt(),
                        Shader.TileMode.CLAMP
                    )
                }
                canvas.drawRoundRect(rect, radiusPx, radiusPx, scrimPaint)

                // Crisp hairline border around thumbnail
                val borderPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    style = Paint.Style.STROKE
                    strokeWidth = 2f
                    color = 0x2EFFFFFF
                }
                canvas.drawRoundRect(
                    RectF(1f, 1f, widthPx - 1f, heightPx - 1f),
                    radiusPx,
                    radiusPx,
                    borderPaint
                )
                out
            } catch (_: Throwable) {
                null
            } finally {
                source.recycle()
            }
        }
    }
}
