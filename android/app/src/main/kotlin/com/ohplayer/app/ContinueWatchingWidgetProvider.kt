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
import android.util.Size
import android.view.View
import android.widget.RemoteViews
import java.io.File
import java.io.FileOutputStream

class ContinueWatchingWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            updateSingleWidget(context, appWidgetManager, appWidgetId, null)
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

    companion object {
        const val PREFS_NAME = "oh_widget_prefs"
        const val KEY_URI = "uri"
        const val KEY_TITLE = "title"
        const val KEY_POSITION_MS = "position_ms"
        const val KEY_DURATION_MS = "duration_ms"
        const val KEY_FOLDER = "folder_name"
        const val KEY_ACCENT_COLOR = "accent_color"
        const val KEY_THUMB_CACHE_KEY = "thumb_cache_key"
        const val EXTRA_WIDGET_URI = "oh_widget_uri"

        private const val DEFAULT_ACCENT_COLOR = 0xFF4C9AFF.toInt()
        private const val THUMB_CACHE_FILE = "oh_widget_thumb.jpg"
        private const val THUMB_WIDTH = 320
        private const val THUMB_HEIGHT = 180

        fun updateWidgetState(
            context: Context,
            uri: String,
            title: String,
            positionMs: Long,
            durationMs: Long,
            folderName: String
        ) {
            val safePos = positionMs.coerceAtLeast(0L)
            val safeDur = durationMs.coerceAtLeast(0L)
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val prevThumbKey = prefs.getString(KEY_THUMB_CACHE_KEY, "").orEmpty()
            val thumbBucket = if (safePos > 2000L) (safePos / 15_000L) else 0L
            val nextThumbKey = "$uri#$thumbBucket"

            prefs.edit()
                .putString(KEY_URI, uri)
                .putString(KEY_TITLE, title)
                .putLong(KEY_POSITION_MS, safePos)
                .putLong(KEY_DURATION_MS, safeDur)
                .putString(KEY_FOLDER, folderName)
                .apply()

            if (uri.isNotBlank() &&
                (nextThumbKey != prevThumbKey || !File(context.cacheDir, THUMB_CACHE_FILE).exists())
            ) {
                val extracted = extractAndSaveThumbnail(context, uri, safePos)
                if (extracted) {
                    prefs.edit().putString(KEY_THUMB_CACHE_KEY, nextThumbKey).apply()
                }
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

        private fun refreshAllWidgets(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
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
            val uri = prefs.getString(KEY_URI, "").orEmpty()
            val title = prefs.getString(KEY_TITLE, "").orEmpty()
            val posMs = prefs.getLong(KEY_POSITION_MS, 0L)
            val durMs = prefs.getLong(KEY_DURATION_MS, 0L)
            val folder = prefs.getString(KEY_FOLDER, "").orEmpty()
            val accentColor = prefs.getInt(KEY_ACCENT_COLOR, DEFAULT_ACCENT_COLOR)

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

            val hasVideo = title.isNotBlank()
            val pct = if (hasVideo && durMs > 0L) {
                ((posMs * 100L) / durMs).coerceIn(0L, 100L).toInt()
            } else {
                0
            }

            // Rounded thumbnail bitmap (extracted from current video or clean placeholder)
            var roundedThumb: Bitmap? = null
            if (hasVideo) {
                roundedThumb = loadRoundedCachedThumbnail(
                    context = context,
                    widthPx = if (useCompact) 228 else 268,
                    heightPx = if (useCompact) 156 else 192,
                    radiusPx = if (useCompact) 24f else 28f
                )
            }

            if (roundedThumb != null) {
                views.setImageViewBitmap(R.id.widget_thumb, roundedThumb)
            } else {
                views.setImageViewResource(R.id.widget_thumb, R.drawable.widget_thumb_placeholder)
            }

            if (hasVideo) {
                views.setTextViewText(R.id.widget_title, title)
                val remainingStr = formatRemaining(context, posMs, durMs)
                val subtitle = buildSubtitle(folder, remainingStr)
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
                    views.setTextViewText(R.id.widget_percent_chip, "$pct%")
                    views.setTextColor(R.id.widget_percent_chip, accentColor)
                    views.setViewVisibility(
                        R.id.widget_percent_chip,
                        if (durMs > 0L) View.VISIBLE else View.GONE
                    )
                    val timeLabel = formatClockDuration(posMs)
                    views.setTextViewText(R.id.widget_time_chip, timeLabel)
                    views.setViewVisibility(
                        R.id.widget_time_chip,
                        if (posMs > 0L) View.VISIBLE else View.GONE
                    )
                    views.setTextViewText(
                        R.id.widget_cta,
                        context.getString(R.string.widget_continue_resume)
                    )
                    views.setViewVisibility(R.id.widget_cta_icon, View.VISIBLE)
                    views.setViewVisibility(R.id.widget_thumb_play_badge, View.VISIBLE)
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
                    views.setViewVisibility(R.id.widget_percent_chip, View.GONE)
                    views.setViewVisibility(R.id.widget_time_chip, View.GONE)
                    views.setViewVisibility(R.id.widget_cta_icon, View.GONE)
                    views.setTextViewText(
                        R.id.widget_cta,
                        context.getString(R.string.widget_continue_open_library)
                    )
                    views.setViewVisibility(R.id.widget_thumb_play_badge, View.VISIBLE)
                }
            }

            // Primary click: resume last video (or open library when empty)
            val resumeIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
                if (uri.isNotBlank()) {
                    putExtra(EXTRA_WIDGET_URI, uri)
                } else {
                    putExtra("oh_quick_action", "open_library")
                }
            }
            val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            val resumePending = PendingIntent.getActivity(
                context,
                appWidgetId * 10 + 1,
                resumeIntent,
                piFlags
            )
            views.setOnClickPendingIntent(R.id.widget_root, resumePending)
            views.setOnClickPendingIntent(R.id.widget_thumb_container, resumePending)
            views.setOnClickPendingIntent(R.id.widget_cta_button, resumePending)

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
                String.format("%d:%02d:%02d", hours, mins, secs)
            } else {
                String.format("%02d:%02d", mins, secs)
            }
        }

        private fun extractAndSaveThumbnail(
            context: Context,
            uriString: String,
            positionMs: Long
        ): Boolean {
            if (!UriSafetyGuard.isPlayableOrReadableUri(context, uriString)) return false
            val uri = Uri.parse(uriString)
            val targetTimeUs = (if (positionMs > 1500L) positionMs else 1500L) * 1000L
            var raw: Bitmap? = null
            val retriever = MediaMetadataRetriever()
            try {
                retriever.setDataSource(context, uri)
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
            } catch (_: Throwable) {
                raw = null
            } finally {
                runCatching { retriever.release() }
            }

            if (raw == null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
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
                val outFile = File(context.cacheDir, THUMB_CACHE_FILE)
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

        private fun loadRoundedCachedThumbnail(
            context: Context,
            widthPx: Int,
            heightPx: Int,
            radiusPx: Float
        ): Bitmap? {
            val file = File(context.cacheDir, THUMB_CACHE_FILE)
            if (!file.exists()) return null
            val source = runCatching { BitmapFactory.decodeFile(file.absolutePath) }.getOrNull()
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

                // Crisp 1px hairline border around thumbnail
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
