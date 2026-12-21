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

/**
 * Widget "Mini Universo":
 * Tarjeta puramente estética en negro espacial (#0B0914) con cero texto y cero botones,
 * mostrando los planetas-corazón actuales del usuario según su racha.
 */
class RynkMiniUniverseWidgetProvider : HomeWidgetProvider() {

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
        val streak = widgetData.getInt("rynk_streak", 0)
        val colorHex = widgetData.getString("rynk_calendar_heart_color_hex", "#8B5CF6") ?: "#8B5CF6"
        val activeColor = try {
            Color.parseColor(colorHex)
        } catch (_: Exception) {
            Color.parseColor("#8B5CF6")
        }

        val universeBmp = RynkWidgetGraphicsHelper.drawMiniUniverseBitmap(
            streak = streak,
            activeColor = activeColor,
            widthPx = 460,
            heightPx = 460
        )

        val views = RemoteViews(context.packageName, R.layout.rynk_mini_universe_widget).apply {
            setImageViewBitmap(R.id.iv_mini_universe_canvas, universeBmp)

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pi = PendingIntent.getActivity(
                context,
                700 + widgetId,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            setOnClickPendingIntent(R.id.rynk_mini_universe_root, pi)
        }

        appWidgetManager.updateAppWidget(widgetId, views)
    }
}
