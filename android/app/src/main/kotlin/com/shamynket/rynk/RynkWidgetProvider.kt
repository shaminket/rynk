package com.shamynket.rynk

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider

class RynkWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { widgetId ->
            val options = appWidgetManager.getAppWidgetOptions(widgetId)
            updateSingleWidget(context, appWidgetManager, widgetId, widgetData, options)
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        val widgetData = HomeWidgetPlugin.getData(context)
        updateSingleWidget(context, appWidgetManager, appWidgetId, widgetData, newOptions)
    }

    private fun updateSingleWidget(
        context: Context,
        appWidgetManager: AppWidgetManager,
        widgetId: Int,
        widgetData: SharedPreferences,
        options: Bundle?
    ) {
        val minWidthDp = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 180) ?: 180
        val minHeightDp = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 100) ?: 100
        val isCompactWidth = minWidthDp < 150
        val isCompactHeight = minHeightDp < 85

        val streak = widgetData.getInt("rynk_streak", 0)
        val mood = widgetData.getString("rynk_astronaut_mood", "normal") ?: "normal"
        val stage = widgetData.getString("rynk_constellation_stage", "Chispa") ?: "Chispa"
        val heartsCount = widgetData.getInt("rynk_stars_count", 0)
        val message = widgetData.getString(
            "rynk_widget_message",
            "Tu astronauta sigue esperando tu foto de hoy."
        ) ?: "Tu astronauta sigue esperando tu foto de hoy."
        val todayLogged = widgetData.getBoolean("rynk_today_logged", false)

        val astronautBitmap = RynkAstronautBitmapHelper.renderPersonalizedAstronaut(
            context = context,
            prefs = widgetData,
            mood = mood,
            withCamera = false,
            sizePx = 360
        )

        val views = RemoteViews(context.packageName, R.layout.rynk_home_widget).apply {
            setImageViewBitmap(R.id.iv_widget_astronaut, astronautBitmap)
            setTextViewText(R.id.tv_widget_streak, "$streak d")
            setTextViewText(
                R.id.tv_widget_status,
                if (todayLogged) "✦ Hoy registrado · $stage ($heartsCount)"
                else "Pendiente hoy · $stage ($heartsCount ✦)"
            )
            setTextViewText(R.id.tv_widget_message, message)

            setViewVisibility(
                R.id.tv_widget_status,
                if (isCompactHeight) View.GONE else View.VISIBLE
            )
            setViewVisibility(
                R.id.tv_widget_message,
                if (isCompactWidth && isCompactHeight) View.GONE else View.VISIBLE
            )

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pendingIntent = PendingIntent.getActivity(
                context,
                0,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            setOnClickPendingIntent(R.id.rynk_widget_root, pendingIntent)
        }

        appWidgetManager.updateAppWidget(widgetId, views)
    }
}
