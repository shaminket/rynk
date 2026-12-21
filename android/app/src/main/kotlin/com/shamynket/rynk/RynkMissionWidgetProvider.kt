package com.shamynket.rynk

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Bundle
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * Widget 5: Misión Semanal con el astronauta personalizado, progreso y recordatorio
 * del impulso de +3 días de oxígeno antes del domingo.
 */
class RynkMissionWidgetProvider : HomeWidgetProvider() {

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
        val title = widgetData.getString(
            "rynk_mission_title",
            "Registra tus momentos de la semana en Rynk"
        ) ?: "Registra tus momentos de la semana en Rynk"
        val progress = widgetData.getInt("rynk_mission_progress", 0)
        val target = widgetData.getInt("rynk_mission_target", 3).coerceAtLeast(1)
        val completed = widgetData.getBoolean("rynk_mission_completed", false)
        val mood = if (completed) "celebrando" else (widgetData.getString("rynk_astronaut_mood", "normal") ?: "normal")

        val pct = ((progress.toFloat() / target.toFloat()) * 100f).toInt().coerceIn(0, 100)

        val astronautBmp = RynkAstronautBitmapHelper.renderPersonalizedAstronaut(
            context = context,
            prefs = widgetData,
            mood = mood,
            withCamera = false,
            sizePx = 240
        )

        val views = RemoteViews(context.packageName, R.layout.rynk_mission_widget).apply {
            setImageViewBitmap(R.id.iv_mission_astronaut, astronautBmp)
            setTextViewText(R.id.tv_mission_title, title)
            setTextViewText(R.id.tv_mission_ratio, if (completed) "✦ $progress/$target" else "$progress/$target")
            setProgressBar(R.id.pb_mission_progress, 100, pct, false)
            setTextViewText(
                R.id.tv_mission_reward,
                if (completed) "¡Misión cumplida! +3 días de O₂ ganados ✦"
                else "Complétala antes del domingo (+3d O₂)"
            )

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pi = PendingIntent.getActivity(
                context,
                501,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            setOnClickPendingIntent(R.id.rynk_mission_root, pi)
        }

        appWidgetManager.updateAppWidget(widgetId, views)
    }
}
