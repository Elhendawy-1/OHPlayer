package com.ohplayer.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.widget.RemoteViews

class ContinueWatchingWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            updateSingleWidget(context, appWidgetManager, appWidgetId)
        }
    }

    companion object {
        const val PREFS_NAME = "oh_widget_prefs"
        const val KEY_URI = "uri"
        const val KEY_TITLE = "title"
        const val KEY_POSITION_MS = "position_ms"
        const val KEY_DURATION_MS = "duration_ms"
        const val KEY_FOLDER = "folder_name"
        const val EXTRA_WIDGET_URI = "oh_widget_uri"

        fun updateWidgetState(
            context: Context,
            uri: String,
            title: String,
            positionMs: Long,
            durationMs: Long,
            folderName: String
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit()
                .putString(KEY_URI, uri)
                .putString(KEY_TITLE, title)
                .putLong(KEY_POSITION_MS, positionMs.coerceAtLeast(0L))
                .putLong(KEY_DURATION_MS, durationMs.coerceAtLeast(0L))
                .putString(KEY_FOLDER, folderName)
                .apply()

            val manager = AppWidgetManager.getInstance(context)
            val component = ComponentName(context, ContinueWatchingWidgetProvider::class.java)
            val ids = manager.getAppWidgetIds(component)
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
            val uri = prefs.getString(KEY_URI, "").orEmpty()
            val title = prefs.getString(KEY_TITLE, "").orEmpty()
            val posMs = prefs.getLong(KEY_POSITION_MS, 0L)
            val durMs = prefs.getLong(KEY_DURATION_MS, 0L)
            val folder = prefs.getString(KEY_FOLDER, "").orEmpty()

            val views = RemoteViews(context.packageName, R.layout.widget_continue_watching)
            if (title.isNotBlank()) {
                views.setTextViewText(R.id.widget_title, title)
                val subtitle = if (durMs > 0L) {
                    val pct = ((posMs * 100L) / durMs).coerceIn(0L, 100L)
                    views.setProgressBar(R.id.widget_progress, 100, pct.toInt(), false)
                    if (folder.isNotBlank()) "$folder · $pct%" else "$pct%"
                } else {
                    views.setProgressBar(R.id.widget_progress, 100, 0, false)
                    folder
                }
                views.setTextViewText(R.id.widget_subtitle, subtitle)
            } else {
                views.setTextViewText(
                    R.id.widget_title,
                    context.getString(R.string.widget_continue_empty)
                )
                views.setTextViewText(R.id.widget_subtitle, "")
                views.setProgressBar(R.id.widget_progress, 100, 0, false)
            }

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
                if (uri.isNotBlank()) {
                    putExtra(EXTRA_WIDGET_URI, uri)
                } else {
                    putExtra("oh_quick_action", "resume_last")
                }
            }
            val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
            val pendingIntent = PendingIntent.getActivity(context, appWidgetId, launchIntent, flags)
            views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)

            manager.updateAppWidget(appWidgetId, views)
        }
    }
}
