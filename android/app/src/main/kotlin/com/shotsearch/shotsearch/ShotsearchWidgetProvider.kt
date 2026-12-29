package com.shotsearch.shotsearch

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.graphics.BitmapFactory
import android.view.View
import android.widget.RemoteViews
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class ShotsearchWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        val data = WidgetData(WidgetStore.load(context))
        for (widgetId in appWidgetIds) {
            appWidgetManager.updateAppWidget(widgetId, buildViews(context, widgetId, data))
        }
    }

    companion object {
        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, ShotsearchWidgetProvider::class.java),
            )
            if (ids.isEmpty()) return
            val data = WidgetData(WidgetStore.load(context))
            for (widgetId in ids) {
                manager.updateAppWidget(widgetId, buildViews(context, widgetId, data))
            }
        }

        private fun viewId(context: Context, name: String): Int =
            context.resources.getIdentifier(name, "id", context.packageName)

        private fun buildViews(
            context: Context,
            widgetId: Int,
            data: WidgetData,
        ): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.shotsearch_widget)

            fun setText(name: String, value: CharSequence) {
                val id = viewId(context, name)
                if (id != 0) views.setTextViewText(id, value)
            }

            fun setClick(
                name: String,
                slot: Int,
                action: String,
                query: String? = null,
                assetId: String? = null,
            ) {
                val id = viewId(context, name)
                if (id == 0) return
                views.setOnClickPendingIntent(
                    id,
                    WidgetIntents.open(context, widgetId, slot, action, query, assetId),
                )
            }

            setText("widget_title", "Shotsearch")
            setText("widget_status", data.statusText)
            setClick("widget_root", 0, "open")
            setClick("widget_open", 0, "open")
            setClick("widget_search", 1, "focus_search")
            setClick("widget_camera", 2, "camera")
            setClick("widget_upload", 3, "upload")
            setClick("widget_settings", 4, "settings")

            for (i in 0 until 8) {
                val id = viewId(context, "widget_chip_${i + 1}")
                if (id == 0) continue
                val query = data.suggestions.getOrNull(i)
                if (query == null) {
                    views.setViewVisibility(id, View.GONE)
                    continue
                }
                views.setViewVisibility(id, View.VISIBLE)
                views.setTextViewText(id, query)
                views.setOnClickPendingIntent(
                    id,
                    WidgetIntents.open(context, widgetId, 10 + i, "search", query = query),
                )
            }

            val dateFormat = SimpleDateFormat("d MMM", Locale.getDefault())
            for (i in 0 until 6) {
                val item = data.recent.getOrNull(i)
                val thumbId = viewId(context, "widget_thumb_${i + 1}")
                if (thumbId != 0) {
                    val bitmap = item?.thumbPath?.let { path ->
                        if (File(path).exists()) BitmapFactory.decodeFile(path) else null
                    }
                    if (bitmap == null) {
                        views.setViewVisibility(thumbId, View.GONE)
                    } else {
                        views.setViewVisibility(thumbId, View.VISIBLE)
                        views.setImageViewBitmap(thumbId, bitmap)
                        views.setOnClickPendingIntent(
                            thumbId,
                            WidgetIntents.open(
                                context,
                                widgetId,
                                20 + i,
                                "detail",
                                assetId = item?.assetId,
                            ),
                        )
                    }
                }
                val title = item?.title?.takeIf { it.isNotBlank() } ?: "Screenshot"
                setText("widget_recent_title_${i + 1}", title)
                setText(
                    "widget_recent_date_${i + 1}",
                    if (item != null && item.takenAt > 0) dateFormat.format(Date(item.takenAt)) else "",
                )
                if (item != null) {
                    setClick("widget_recent_title_${i + 1}", 30 + i, "detail", assetId = item.assetId)
                }
            }

            return views
        }
    }
}
