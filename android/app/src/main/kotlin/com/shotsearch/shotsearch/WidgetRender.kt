package com.shotsearch.shotsearch

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.view.View
import android.widget.RemoteViews
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

object WidgetRender {
    private fun viewId(context: Context, name: String): Int =
        context.resources.getIdentifier(name, "id", context.packageName)

    private fun setClick(
        context: Context,
        views: RemoteViews,
        widgetId: Int,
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

    fun searchBar(context: Context, widgetId: Int): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_search_bar)
        setClick(context, views, widgetId, "widget_root", 0, "focus_search")
        setClick(context, views, widgetId, "widget_search", 1, "focus_search")
        return views
    }

    fun recent(context: Context, widgetId: Int, data: WidgetData): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_recent)
        setClick(context, views, widgetId, "widget_root", 0, "open")
        setClick(context, views, widgetId, "widget_search", 1, "focus_search")
        for (i in 0 until 3) {
            val cardId = viewId(context, "widget_recent_card_${i + 1}")
            val item = data.recent.getOrNull(i)
            if (item == null) {
                if (cardId != 0) views.setViewVisibility(cardId, View.GONE)
                continue
            }
            if (cardId != 0) {
                views.setViewVisibility(cardId, View.VISIBLE)
                views.setOnClickPendingIntent(
                    cardId,
                    WidgetIntents.open(context, widgetId, 20 + i, "detail", assetId = item.assetId),
                )
            }
            val tagId = viewId(context, "widget_recent_tag_${i + 1}")
            if (tagId != 0) {
                val tag = item.tag.ifBlank { item.title.ifBlank { "Screenshot" } }
                views.setTextViewText(tagId, tag)
            }
            val dateId = viewId(context, "widget_recent_date_${i + 1}")
            if (dateId != 0) {
                views.setTextViewText(dateId, dateLabel(item.takenAt))
            }
        }
        return views
    }

    fun quickFinds(context: Context, widgetId: Int, data: WidgetData): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_quick_finds)
        setClick(context, views, widgetId, "widget_root", 0, "open")
        val suggestions = data.suggestions.take(6)
        val row2Id = viewId(context, "widget_chip_row_2")
        if (suggestions.isEmpty()) {
            if (row2Id != 0) views.setViewVisibility(row2Id, View.GONE)
            val first = viewId(context, "widget_chip_1")
            if (first != 0) {
                views.setViewVisibility(first, View.VISIBLE)
                views.setTextViewText(first, "Search screenshots")
                views.setOnClickPendingIntent(
                    first,
                    WidgetIntents.open(context, widgetId, 10, "focus_search"),
                )
            }
            for (i in 1 until 6) {
                val id = viewId(context, "widget_chip_${i + 1}")
                if (id != 0) views.setViewVisibility(id, View.GONE)
            }
            return views
        }
        if (row2Id != 0) {
            views.setViewVisibility(row2Id, if (suggestions.size > 3) View.VISIBLE else View.GONE)
        }
        for (i in 0 until 6) {
            val id = viewId(context, "widget_chip_${i + 1}")
            if (id == 0) continue
            val query = suggestions.getOrNull(i)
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
        return views
    }

    fun oneTap(context: Context, widgetId: Int): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_one_tap)
        setClick(context, views, widgetId, "widget_one_tap", 0, "focus_search")
        return views
    }

    fun dateLabel(takenAt: Long): String {
        if (takenAt <= 0L) return ""
        val today = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        val day = Calendar.getInstance().apply {
            timeInMillis = takenAt
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        var diff = 0
        val cursor = Calendar.getInstance().apply { timeInMillis = today.timeInMillis }
        while (cursor.after(day) && diff < 8) {
            cursor.add(Calendar.DAY_OF_YEAR, -1)
            diff++
        }
        return when {
            diff == 0 -> "Today"
            diff == 1 -> "Yesterday"
            diff in 2..6 -> SimpleDateFormat("EEEE", Locale.getDefault()).format(Date(takenAt))
            else -> SimpleDateFormat("d MMM", Locale.getDefault()).format(Date(takenAt))
        }
    }

    fun updateAll(context: Context) {
        update(context, SearchBarWidgetProvider::class.java) { id, _ -> searchBar(context, id) }
        update(context, RecentWidgetProvider::class.java) { id, data -> recent(context, id, data) }
        update(context, QuickFindsWidgetProvider::class.java) { id, data -> quickFinds(context, id, data) }
        update(context, OneTapWidgetProvider::class.java) { id, _ -> oneTap(context, id) }
    }

    private fun update(
        context: Context,
        provider: Class<out AppWidgetProvider>,
        builder: (Int, WidgetData) -> RemoteViews,
    ) {
        val manager = AppWidgetManager.getInstance(context)
        val ids = manager.getAppWidgetIds(ComponentName(context, provider))
        if (ids.isEmpty()) return
        val data = WidgetData(WidgetStore.load(context))
        for (id in ids) manager.updateAppWidget(id, builder(id, data))
    }
}
