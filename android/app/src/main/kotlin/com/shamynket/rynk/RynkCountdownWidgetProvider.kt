package com.shamynket.rynk

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Bundle
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import java.util.Calendar
import java.util.concurrent.TimeUnit

/**
 * Widget 4: Cuenta Regresiva minimalista para Cápsula del Tiempo (1 de enero) o
 * Regalo Navideño (25 de diciembre), mostrando el evento más próximo o alternando con un toque.
 */
class RynkCountdownWidgetProvider : HomeWidgetProvider() {

    companion object {
        const val ACTION_COUNTDOWN_TOGGLE = "com.shamynket.rynk.ACTION_COUNTDOWN_TOGGLE"
        private const val PREF_LOCAL = "rynk_countdown_local_state"
        private const val KEY_MODE = "mode" // "auto", "capsule", "christmas"
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_COUNTDOWN_TOGGLE) {
            val prefs = context.getSharedPreferences(PREF_LOCAL, Context.MODE_PRIVATE)
            val current = prefs.getString(KEY_MODE, "auto") ?: "auto"
            val next = when (current) {
                "capsule" -> "christmas"
                "christmas" -> "capsule"
                else -> {
                    // Si estaba en auto, alterna al opuesto del más próximo
                    val (capDays, xmasDays) = computeFallbackDays()
                    if (capDays <= xmasDays) "christmas" else "capsule"
                }
            }
            prefs.edit().putString(KEY_MODE, next).apply()

            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, RynkCountdownWidgetProvider::class.java)
            )
            val widgetData = HomeWidgetPlugin.getData(context)
            ids.forEach { id -> updateSingle(context, manager, id, widgetData) }
        }
    }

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

    private fun computeFallbackDays(): Pair<Int, Int> {
        val now = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
        val year = now.get(Calendar.YEAR)

        val nextJan1 = Calendar.getInstance().apply {
            set(year + 1, Calendar.JANUARY, 1, 0, 0, 0)
            set(Calendar.MILLISECOND, 0)
        }
        val capsuleDays = if (now.get(Calendar.MONTH) == Calendar.JANUARY && now.get(Calendar.DAY_OF_MONTH) == 1) {
            0
        } else {
            TimeUnit.MILLISECONDS.toDays(nextJan1.timeInMillis - now.timeInMillis).toInt().coerceAtLeast(0)
        }

        val xmasTarget = Calendar.getInstance().apply {
            set(year, Calendar.DECEMBER, 25, 0, 0, 0)
            set(Calendar.MILLISECOND, 0)
            if (timeInMillis < now.timeInMillis) {
                set(year + 1, Calendar.DECEMBER, 25, 0, 0, 0)
            }
        }
        val xmasDays = TimeUnit.MILLISECONDS.toDays(xmasTarget.timeInMillis - now.timeInMillis).toInt().coerceAtLeast(0)
        return Pair(capsuleDays, xmasDays)
    }

    private fun updateSingle(
        context: Context,
        appWidgetManager: AppWidgetManager,
        widgetId: Int,
        widgetData: SharedPreferences
    ) {
        val (fallbackCap, fallbackXmas) = computeFallbackDays()
        val capsuleDays = if (widgetData.contains("rynk_countdown_capsule_days")) {
            widgetData.getInt("rynk_countdown_capsule_days", fallbackCap)
        } else fallbackCap
        val xmasDays = if (widgetData.contains("rynk_countdown_christmas_days")) {
            widgetData.getInt("rynk_countdown_christmas_days", fallbackXmas)
        } else fallbackXmas

        val localPrefs = context.getSharedPreferences(PREF_LOCAL, Context.MODE_PRIVATE)
        val mode = localPrefs.getString(KEY_MODE, "auto") ?: "auto"
        val showCapsule = when (mode) {
            "capsule" -> true
            "christmas" -> false
            else -> capsuleDays <= xmasDays
        }

        val eyebrow = if (showCapsule) "CÁPSULA DEL TIEMPO" else "REGALO NAVIDEÑO"
        val days = if (showCapsule) capsuleDays else xmasDays
        val unitText = when (days) {
            0 -> "¡ES HOY! ✦"
            1 -> "día restante"
            else -> "días restantes"
        }
        val subtitle = if (showCapsule) {
            if (days == 0) "Abre tu cápsula hoy en Rynk ✦" else "Apertura el 1 de enero ✦"
        } else {
            if (days == 0) "Semana de Supervivencia activa (25–31 dic)" else "Inicio de supervivencia: 25 de diciembre ✦"
        }

        val views = RemoteViews(context.packageName, R.layout.rynk_countdown_widget).apply {
            setTextViewText(R.id.tv_cd_eyebrow, eyebrow)
            setTextViewText(R.id.tv_cd_days, if (days == 0) "✦" else "$days")
            setTextViewText(R.id.tv_cd_unit, unitText)
            setTextViewText(R.id.tv_cd_subtitle, subtitle)

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val openPi = PendingIntent.getActivity(
                context,
                401,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            setOnClickPendingIntent(R.id.rynk_countdown_root, openPi)

            val toggleIntent = Intent(context, RynkCountdownWidgetProvider::class.java).apply {
                action = ACTION_COUNTDOWN_TOGGLE
            }
            val togglePi = PendingIntent.getBroadcast(
                context,
                450 + widgetId,
                toggleIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            setOnClickPendingIntent(R.id.btn_cd_toggle, togglePi)
        }

        appWidgetManager.updateAppWidget(widgetId, views)
    }
}
