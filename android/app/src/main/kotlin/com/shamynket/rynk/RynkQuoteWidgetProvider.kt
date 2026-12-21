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

/**
 * Widget "Frase del Astronauta":
 * Astronauta personalizado con frases dinámicas (sarcásticas, graciosas o de gratitud)
 * que rotan automáticamente cada ~2 horas y cambian al instante al tocar el widget.
 */
class RynkQuoteWidgetProvider : HomeWidgetProvider() {

    companion object {
        const val ACTION_QUOTE_NEXT = "com.shamynket.rynk.ACTION_QUOTE_NEXT"
        private const val PREF_LOCAL_STATE = "rynk_quote_widget_state"
        private const val KEY_QUOTE_INDEX = "quote_index"
        private const val KEY_LAST_ROTATE_MS = "last_rotate_ms"
        private const val AUTO_ROTATE_MS = 2 * 60 * 60 * 1000L

        private val QUOTES = listOf(
            "Respira hondo: sobrevivir a hoy ya cuenta como hazaña espacial ✦",
            "¿Otra vez mirando el teléfono? Mejor captura un recuerdo de verdad.",
            "Agradece ese pequeño instante que casi pasa desapercibido hoy ✦",
            "Tu yo del futuro va a sonreír mucho al ver lo que guardaste esta semana.",
            "Gravedad al 100%, drama al 0%. Sigue brillando en tu órbita ✦",
            "Si hoy fue caótico, perfecto: las mejores historias nunca son aburridas.",
            "No hace falta un viaje a Marte para tener un día digno de recordar ✦",
            "Te estoy vigilando desde el casco… ¿ya tomaste tu foto de hoy?",
            "Cada corazón guardado es una prueba de que sí estuviste ahí ✦",
            "Un minuto de gratitud vale más que mil horas haciendo scroll infinito.",
            "Spoiler galáctico: hoy tiene al menos un detalle que merece ser eterno ✦",
            "Si dudas si vale la pena guardar el momento, la respuesta siempre es sí."
        )
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_QUOTE_NEXT) {
            val localPrefs = context.getSharedPreferences(PREF_LOCAL_STATE, Context.MODE_PRIVATE)
            val nextIdx = (localPrefs.getInt(KEY_QUOTE_INDEX, 0) + 1) % QUOTES.size
            localPrefs.edit()
                .putInt(KEY_QUOTE_INDEX, nextIdx)
                .putLong(KEY_LAST_ROTATE_MS, System.currentTimeMillis())
                .apply()

            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, RynkQuoteWidgetProvider::class.java)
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
        val localPrefs = context.getSharedPreferences(PREF_LOCAL_STATE, Context.MODE_PRIVATE)
        var quoteIdx = localPrefs.getInt(KEY_QUOTE_INDEX, 0)

        if (allowAutoRotate) {
            val nowMs = System.currentTimeMillis()
            val lastMs = localPrefs.getLong(KEY_LAST_ROTATE_MS, 0L)
            if (lastMs > 0L && nowMs - lastMs >= AUTO_ROTATE_MS) {
                quoteIdx = (quoteIdx + 1) % QUOTES.size
                localPrefs.edit()
                    .putInt(KEY_QUOTE_INDEX, quoteIdx)
                    .putLong(KEY_LAST_ROTATE_MS, nowMs)
                    .apply()
            } else if (lastMs == 0L) {
                localPrefs.edit().putLong(KEY_LAST_ROTATE_MS, nowMs).apply()
            }
        }

        val safeIdx = ((quoteIdx % QUOTES.size) + QUOTES.size) % QUOTES.size
        val quote = QUOTES[safeIdx]
        val mood = widgetData.getString("rynk_astronaut_mood", "normal") ?: "normal"

        val astronautBmp = RynkAstronautBitmapHelper.renderPersonalizedAstronaut(
            context = context,
            prefs = widgetData,
            mood = mood,
            withCamera = false,
            sizePx = 220
        )

        val views = RemoteViews(context.packageName, R.layout.rynk_quote_widget).apply {
            setImageViewBitmap(R.id.iv_quote_astronaut, astronautBmp)
            setTextViewText(R.id.tv_quote_text, quote)

            // Tocar el widget cambia la frase inmediatamente
            val nextIntent = Intent(context, RynkQuoteWidgetProvider::class.java).apply {
                action = ACTION_QUOTE_NEXT
            }
            val nextPi = PendingIntent.getBroadcast(
                context,
                600 + widgetId,
                nextIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            setOnClickPendingIntent(R.id.rynk_quote_root, nextPi)
        }

        appWidgetManager.updateAppWidget(widgetId, views)
    }
}
