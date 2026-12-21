package com.shamynket.rynk

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.KeyEvent
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val WIDGET_CHANNEL = "com.shamynket.rynk/widget_launch"
        private const val VOLUME_SHUTTER_CHANNEL = "com.shamynket.rynk/volume_shutter"
    }

    private var methodChannel: MethodChannel? = null
    private var volumeShutterChannel: MethodChannel? = null
    private var pendingWidgetAction: String? = null
    private var isCameraVolumeShutterEnabled: Boolean = false

    private val allWidgetProviders: Map<String, Class<*>> = mapOf(
        "RynkWidgetProvider" to RynkWidgetProvider::class.java,
        "RynkCaptureWidgetProvider" to RynkCaptureWidgetProvider::class.java,
        "RynkStreakOxygenWidgetProvider" to RynkStreakOxygenWidgetProvider::class.java,
        "RynkCarouselWidgetProvider" to RynkCarouselWidgetProvider::class.java,
        "RynkWeekHeartsWidgetProvider" to RynkWeekHeartsWidgetProvider::class.java,
        "RynkCountdownWidgetProvider" to RynkCountdownWidgetProvider::class.java,
        "RynkMissionWidgetProvider" to RynkMissionWidgetProvider::class.java,
        "RynkQuoteWidgetProvider" to RynkQuoteWidgetProvider::class.java,
        "RynkMiniUniverseWidgetProvider" to RynkMiniUniverseWidgetProvider::class.java,
        "RynkSealedWidgetProvider" to RynkSealedWidgetProvider::class.java
    )

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        extractWidgetAction(intent)?.let { pendingWidgetAction = it }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        methodChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            WIDGET_CHANNEL
        ).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "consumePendingAction" -> {
                        val action = pendingWidgetAction
                        pendingWidgetAction = null
                        result.success(action)
                    }
                    "isPinWidgetSupported" -> {
                        val supported = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                            AppWidgetManager.getInstance(this@MainActivity).isRequestPinAppWidgetSupported
                        result.success(supported)
                    }
                    "hasAnyPinnedWidget" -> {
                        val manager = AppWidgetManager.getInstance(this@MainActivity)
                        val anyPinned = allWidgetProviders.values.any { cls ->
                            manager.getAppWidgetIds(ComponentName(this@MainActivity, cls)).isNotEmpty()
                        }
                        result.success(anyPinned)
                    }
                    "requestPinWidget" -> {
                        val providerName = call.argument<String>("providerName")
                        val providerClass = providerName?.let { allWidgetProviders[it] }
                        if (providerClass == null || Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        val manager = AppWidgetManager.getInstance(this@MainActivity)
                        if (!manager.isRequestPinAppWidgetSupported) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        val component = ComponentName(this@MainActivity, providerClass)
                        val requested = manager.requestPinAppWidget(component, null, null)
                        result.success(requested)
                    }
                    else -> result.notImplemented()
                }
            }
        }

        volumeShutterChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            VOLUME_SHUTTER_CHANNEL
        ).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "setEnabled" -> {
                        isCameraVolumeShutterEnabled = (call.arguments as? Boolean) ?: false
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onKeyDown(keyCode: Int, event: KeyEvent?): Boolean {
        if (isCameraVolumeShutterEnabled &&
            (keyCode == KeyEvent.KEYCODE_VOLUME_UP || keyCode == KeyEvent.KEYCODE_VOLUME_DOWN)
        ) {
            if (event?.repeatCount == 0) {
                volumeShutterChannel?.invokeMethod("onVolumeShutterPressed", null)
            }
            return true
        }
        return super.onKeyDown(keyCode, event)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val action = extractWidgetAction(intent)
        if (action != null) {
            if (methodChannel != null) {
                methodChannel?.invokeMethod("onWidgetAction", action)
            } else {
                pendingWidgetAction = action
            }
        }
    }

    private fun extractWidgetAction(intent: Intent?): String? {
        if (intent == null) return null
        val extra = intent.getStringExtra(RynkCaptureWidgetProvider.EXTRA_WIDGET_ACTION)
        if (!extra.isNullOrBlank()) return extra
        val data = intent.data
        if (data?.scheme == "rynk") {
            if (data.host == "capture-live") {
                return RynkCaptureWidgetProvider.ACTION_CAPTURE_LIVE
            }
            if (data.host == "moment") {
                val id = data.lastPathSegment
                if (!id.isNullOrBlank()) return "open_moment:$id"
            }
            if (data.host == "calendar") {
                return "open_calendar"
            }
            if (data.host == "gallery") {
                return "open_gallery"
            }
        }
        return null
    }
}
