package com.shotsearch.shotsearch

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import org.json.JSONObject

object WidgetIntents {
    const val EXTRA_ID = "shotsearch_widget_id"
    const val EXTRA_ACTION = "shotsearch_widget_action"
    const val EXTRA_QUERY = "shotsearch_widget_query"
    const val EXTRA_ASSET_ID = "shotsearch_widget_asset_id"

    fun open(
        context: Context,
        widgetId: Int,
        slot: Int,
        action: String,
        query: String? = null,
        assetId: String? = null,
    ): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            data = Uri.parse("shotsearch://widget/$widgetId/$slot")
            putExtra(EXTRA_ID, "${System.currentTimeMillis()}-$widgetId-$slot")
            putExtra(EXTRA_ACTION, action)
            if (query != null) putExtra(EXTRA_QUERY, query)
            if (assetId != null) putExtra(EXTRA_ASSET_ID, assetId)
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP,
            )
        }
        return PendingIntent.getActivity(
            context,
            widgetId * 100 + slot,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    fun fromIntent(intent: Intent?): Map<String, Any?>? {
        if (intent == null || !intent.hasExtra(EXTRA_ACTION)) return null
        val action = intent.getStringExtra(EXTRA_ACTION) ?: return null
        val result = HashMap<String, Any?>()
        result["id"] = intent.getStringExtra(EXTRA_ID) ?: ""
        result["action"] = action
        intent.getStringExtra(EXTRA_QUERY)?.let { result["query"] = it }
        intent.getStringExtra(EXTRA_ASSET_ID)?.let { result["assetId"] = it }
        return result
    }
}

object WidgetStore {
    private const val PREFS = "shotsearch_widget"
    private const val KEY_PAYLOAD = "payload"
    private const val KEY_SAVED_AT = "saved_at"

    fun save(context: Context, payload: String) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_PAYLOAD, payload)
            .putLong(KEY_SAVED_AT, System.currentTimeMillis())
            .apply()
    }

    fun load(context: Context): JSONObject? {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(KEY_PAYLOAD, null) ?: return null
        return try {
            JSONObject(raw)
        } catch (_: Exception) {
            null
        }
    }
}

data class WidgetRecent(
    val assetId: String,
    val title: String,
    val takenAt: Long,
    val thumbPath: String?,
)

class WidgetData(json: JSONObject?) {
    val permissionGranted: Boolean = json?.optBoolean("permissionGranted", false) ?: false
    val indexing: Boolean = json?.optBoolean("indexing", false) ?: false
    val importing: Boolean = json?.optBoolean("importing", false) ?: false
    val indexed: Int = json?.optInt("indexed", 0) ?: 0
    val total: Int = json?.optInt("total", 0) ?: 0
    val failed: Int = json?.optInt("failed", 0) ?: 0
    val pending: Int = json?.optInt("pending", 0) ?: 0
    val suggestions: List<String> = json?.optJSONArray("suggestions")?.let { arr ->
        (0 until arr.length()).mapNotNull { i ->
            arr.optString(i).takeIf { it.isNotBlank() }
        }
    } ?: emptyList()
    val recent: List<WidgetRecent> = json?.optJSONArray("recent")?.let { arr ->
        (0 until arr.length()).mapNotNull { i ->
            val obj = arr.optJSONObject(i) ?: return@mapNotNull null
            val assetId = obj.optString("assetId").takeIf { it.isNotBlank() } ?: return@mapNotNull null
            WidgetRecent(
                assetId = assetId,
                title = obj.optString("title"),
                takenAt = obj.optLong("takenAt", 0L),
                thumbPath = obj.optString("thumbPath").takeIf { it.isNotBlank() },
            )
        }
    } ?: emptyList()

    val statusText: String
        get() = when {
            !permissionGranted -> "Tap to allow photos"
            indexing && total > 0 -> "Indexing $indexed of $total"
            indexed == 0 -> "No screenshots indexed yet"
            pending > 0 -> "$indexed indexed \u00b7 $pending pending"
            else -> "$indexed indexed"
        }
}
