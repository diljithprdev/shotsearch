package com.shotsearch.shotsearch

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var pendingAction: Map<String, Any?>? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        pendingAction = WidgetIntents.fromIntent(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        channel = methodChannel
        methodChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getPendingAction" -> {
                    val action = pendingAction
                    pendingAction = null
                    result.success(action)
                }
                "updateWidget" -> {
                    val payload = call.argument<String>("payload")
                    if (payload == null) {
                        result.error("bad_args", "payload is required", null)
                    } else {
                        WidgetStore.save(applicationContext, payload)
                        ShotsearchWidgetProvider.updateAll(applicationContext)
                        result.success(true)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val action = WidgetIntents.fromIntent(intent) ?: return
        pendingAction = action
        channel?.invokeMethod("onWidgetAction", action)
    }

    companion object {
        private const val CHANNEL = "com.shotsearch.shotsearch/widget"
    }
}
