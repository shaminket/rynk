package com.shamynket.rynk

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONArray

/**
 * Widget 2: Carrusel de Recuerdos en formato de corazón a pantalla casi completa,
 * con fecha y flecha siguiente flotando de manera mínima y translúcida en las esquinas inferiores.
 */
class RynkCarouselWidgetProvider : HomeWidgetProvider() {

    companion object {
        const val ACTION_CAROUSEL_NEXT = "com.shamynket.rynk.ACTION_CAROUSEL_NEXT"
        private const val PREF_LOCAL_STATE = "rynk_carousel_local_state"
        private const val KEY_INDEX = "current_index"
        private const val KEY_LAST_ADVANCE_MS = "last_advance_ms"
        private const val AUTO_ROTATE_INTERVAL_MS = 25 * 60 * 1000L
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_CAROUSEL_NEXT) {
            val localPrefs = context.getSharedPreferences(PREF_LOCAL_STATE, Context.MODE_PRIVATE)
            val nextIndex = localPrefs.getInt(KEY_INDEX, 0) + 1
            localPrefs.edit()
                .putInt(KEY_INDEX, nextIndex)
                .putLong(KEY_LAST_ADVANCE_MS, System.currentTimeMillis())
                .apply()

            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, RynkCarouselWidgetProvider::class.java)
            )
            val widgetData = HomeWidgetPlugin.getData(context)
            ids.forEach { id ->
                updateSingle(context, manager, id, widgetData, allowAutoRotate = false)
            }
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { widgetId ->
            updateSingle(context, appWidgetManager, widgetId, widgetData, allowAutoRotate = true)
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        updateSingle(
            context,
            appWidgetManager,
            appWidgetId,
            HomeWidgetPlugin.getData(context),
            allowAutoRotate = false
        )
    }

    private fun updateSingle(
        context: Context,
        appWidgetManager: AppWidgetManager,
        widgetId: Int,
        widgetData: SharedPreferences,
        allowAutoRotate: Boolean
    ) {
        val rawJson = widgetData.getString("rynk_carousel_items_json", "[]") ?: "[]"
        val array = try {
            JSONArray(rawJson)
        } catch (_: Exception) {
            JSONArray()
        }

        val localPrefs = context.getSharedPreferences(PREF_LOCAL_STATE, Context.MODE_PRIVATE)
        var currentIndex = localPrefs.getInt(KEY_INDEX, 0)

        if (allowAutoRotate && array.length() > 1) {
            val lastMs = localPrefs.getLong(KEY_LAST_ADVANCE_MS, 0L)
            val nowMs = System.currentTimeMillis()
            if (lastMs > 0L && nowMs - lastMs >= AUTO_ROTATE_INTERVAL_MS) {
                currentIndex += 1
                localPrefs.edit()
                    .putInt(KEY_INDEX, currentIndex)
                    .putLong(KEY_LAST_ADVANCE_MS, nowMs)
                    .apply()
            } else if (lastMs == 0L) {
                localPrefs.edit().putLong(KEY_LAST_ADVANCE_MS, nowMs).apply()
            }
        }

        var memoryId = ""
        var photoPath: String? = null
        var dateLabel = "Sin recuerdos aún"

        if (array.length() > 0) {
            val safeIdx = ((currentIndex % array.length()) + array.length()) % array.length()
            val obj = array.optJSONObject(safeIdx)
            if (obj != null) {
                memoryId = obj.optString("id", "")
                photoPath = obj.optString("photoPath", "")
                dateLabel = obj.optString("dateLabel", "Recuerdo")
            }
        }

        val heartPhotoBmp = RynkWidgetGraphicsHelper.drawHeartCroppedPhoto(
            photoPath = photoPath,
            sizePx = 480
        )

        val views = RemoteViews(context.packageName, R.layout.rynk_carousel_widget).apply {
            setImageViewBitmap(R.id.iv_carousel_heart_photo, heartPhotoBmp)
            setTextViewText(R.id.tv_carousel_date, dateLabel)
            setViewVisibility(
                R.id.btn_carousel_next,
                if (array.length() > 1) View.VISIBLE else View.GONE
            )

            // Deep link exacto al recuerdo al tocar el corazón
            val openIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                if (memoryId.isNotEmpty()) {
                    putExtra(
                        RynkCaptureWidgetProvider.EXTRA_WIDGET_ACTION,
                        "open_moment:$memoryId"
                    )
                }
            }
            val openPi = PendingIntent.getActivity(
                context,
                200 + widgetId,
                openIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            setOnClickPendingIntent(R.id.rynk_carousel_root, openPi)
            setOnClickPendingIntent(R.id.iv_carousel_heart_photo, openPi)

            // Flecha manual flotante para pasar al siguiente recuerdo
            val nextIntent = Intent(context, RynkCarouselWidgetProvider::class.java).apply {
                action = ACTION_CAROUSEL_NEXT
            }
            val nextPi = PendingIntent.getBroadcast(
                context,
                250 + widgetId,
                nextIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            setOnClickPendingIntent(R.id.btn_carousel_next, nextPi)
        }

        appWidgetManager.updateAppWidget(widgetId, views)
    }
}
