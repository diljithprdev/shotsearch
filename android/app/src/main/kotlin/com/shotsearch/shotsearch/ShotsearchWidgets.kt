package com.shotsearch.shotsearch

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context

class SearchBarWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (widgetId in appWidgetIds) {
            appWidgetManager.updateAppWidget(widgetId, WidgetRender.searchBar(context, widgetId))
        }
    }
}

class RecentWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        val data = WidgetData(WidgetStore.load(context))
        for (widgetId in appWidgetIds) {
            appWidgetManager.updateAppWidget(widgetId, WidgetRender.recent(context, widgetId, data))
        }
    }
}

class QuickFindsWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        val data = WidgetData(WidgetStore.load(context))
        for (widgetId in appWidgetIds) {
            appWidgetManager.updateAppWidget(
                widgetId,
                WidgetRender.quickFinds(context, widgetId, data),
            )
        }
    }
}

class OneTapWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (widgetId in appWidgetIds) {
            appWidgetManager.updateAppWidget(widgetId, WidgetRender.oneTap(context, widgetId))
        }
    }
}
