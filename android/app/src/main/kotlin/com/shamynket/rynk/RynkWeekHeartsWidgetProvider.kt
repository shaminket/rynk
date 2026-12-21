package com.shamynket.rynk

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Color
import android.os.Bundle
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONArray

/**
 * Widget 3: Semana en Corazones (7 días: L M M J V S D) respetando el color de calendario
 * elegido por el usuario (nunca rojo) y destacando fechas festivas con destello `✦`.
 */
class RynkWeekHeartsWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { widgetId ->
            updateSingle(context, appWidgetManager, widgetId, widgetData)
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        updateSingle(context, appWidgetManager, appWidgetId, HomeWidgetPlugin.getData(context))
    }

    private fun updateSingle(
        context: Context,
        appWidgetManager: AppWidgetManager,
        widgetId: Int,
        widgetData: SharedPreferences
    ) {
        val colorHex = widgetData.getString("rynk_calendar_heart_color_hex", "#8B5CF6") ?: "#8B5CF6"
        val activeColor = try {
            Color.parseColor(colorHex)
        } catch (_: Exception) {
            Color.parseColor("#8B5CF6")
        }

        val rawJson = widgetData.getString("rynk_week_hearts_json", "") ?: ""
        val defaultLabels = listOf("L", "M", "M", "J", "V", "S", "D")
        val cells = mutableListOf<RynkWidgetGraphicsHelper.WeekDayCell>()

        try {
            if (rawJson.isNotBlank()) {
                val arr = JSONArray(rawJson)
                for (i in 0 until arr.length()) {
                    val o = arr.optJSONObject(i) ?: continue
                    cells.add(
                        RynkWidgetGraphicsHelper.WeekDayCell(
                            label = o.optString("label", defaultLabels.getOrElse(i) { "·" }),
                            completed = o.optBoolean("completed", false),
                            isSpecial = o.optBoolean("isSpecial", false),
                            isToday = o.optBoolean("isToday", false)
                        )
                    )
                }
            }
        } catch (_: Exception) {
        }

        if (cells.size != 7) {
            cells.clear()
            defaultLabels.forEach {
                cells.add(RynkWidgetGraphicsHelper.WeekDayCell(it, false, false, false))
            }
        }

        val completedCount = cells.count { it.completed }
        val stripBmp = RynkWidgetGraphicsHelper.drawWeekHeartsStrip(
            days = cells,
            activeColor = activeColor,
            widthPx = 720,
            heightPx = 152
        )

        val views = RemoteViews(context.packageName, R.layout.rynk_week_hearts_widget).apply {
            setImageViewBitmap(R.id.iv_week_hearts_strip, stripBmp)
            setTextViewText(R.id.tv_week_hearts_summary, "$completedCount/7 ✦")

            val openIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra(RynkCaptureWidgetProvider.EXTRA_WIDGET_ACTION, "open_calendar")
            }
            val pi = PendingIntent.getActivity(
                context,
                301,
                openIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            setOnClickPendingIntent(R.id.rynk_week_hearts_root, pi)
        }

        appWidgetManager.updateAppWidget(widgetId, views)
    }
}
