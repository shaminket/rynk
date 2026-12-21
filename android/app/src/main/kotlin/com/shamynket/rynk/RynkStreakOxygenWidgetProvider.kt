package com.shamynket.rynk

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Color
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * Widget 1: Racha + Tanque de Oxígeno (morado metálico y azul eléctrico, cero rojo).
 */
class RynkStreakOxygenWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { widgetId ->
            val options = appWidgetManager.getAppWidgetOptions(widgetId)
            updateSingle(context, appWidgetManager, widgetId, widgetData, options)
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        updateSingle(context, appWidgetManager, appWidgetId, HomeWidgetPlugin.getData(context), newOptions)
    }

    private fun updateSingle(
        context: Context,
        appWidgetManager: AppWidgetManager,
        widgetId: Int,
        widgetData: SharedPreferences,
        options: Bundle?
    ) {
        val minHeightDp = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 110) ?: 110
        val compact = minHeightDp < 88

        val streak = widgetData.getInt("rynk_streak", 0)
        val todayLogged = widgetData.getBoolean("rynk_today_logged", false)
        val tanks = widgetData.getInt("rynk_oxygen_tanks", 0)
        val maxTanks = widgetData.getInt("rynk_oxygen_max", 2)
        val pct = widgetData.getInt("rynk_oxygen_progress_pct", 0)
        val locked = widgetData.getBoolean("rynk_oxygen_locked", false)

        val heartBmp = RynkWidgetGraphicsHelper.drawMetallicHeartBitmap(
            sizePx = 110,
            baseColor = Color.parseColor("#8B5CF6"),
            filled = true,
            sparkle = todayLogged
        )
        val tankBmp = RynkWidgetGraphicsHelper.drawOxygenTankBitmap(
            fillLevel = pct / 100f,
            hasActiveTank = tanks > 0 && !locked,
            locked = locked,
            widthPx = 100,
            heightPx = 140
        )

        val statusText = when {
            locked && !todayLogged -> "25–31 dic · ¡Salva tu racha!"
            todayLogged -> "Foto de hoy lista ✦"
            else -> "¡Salva tu racha hoy!"
        }

        val views = RemoteViews(context.packageName, R.layout.rynk_streak_oxygen_widget).apply {
            setImageViewBitmap(R.id.iv_so_heart, heartBmp)
            setImageViewBitmap(R.id.iv_so_tank, tankBmp)
            setTextViewText(R.id.tv_so_streak, "$streak d")
            setTextViewText(R.id.tv_so_status, statusText)
            setTextViewText(
                R.id.tv_so_oxygen_count,
                if (locked) "O₂ PAUSA" else "O₂ $tanks/$maxTanks"
            )
            setTextViewText(
                R.id.tv_so_oxygen_pct,
                if (locked) "25–31 dic" else if (tanks >= maxTanks) "100% ✦" else "$pct%"
            )
            setViewVisibility(R.id.tv_so_oxygen_pct, if (compact) View.GONE else View.VISIBLE)

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pi = PendingIntent.getActivity(
                context,
                101,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            setOnClickPendingIntent(R.id.rynk_streak_ox_root, pi)
        }

        appWidgetManager.updateAppWidget(widgetId, views)
    }
}
