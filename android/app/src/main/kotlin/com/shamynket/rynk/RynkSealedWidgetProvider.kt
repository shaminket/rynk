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
 * Widget "Revelado Espacial":
 * Muestra cuántas fotos selladas quedan por descubrir y la cuenta regresiva/fecha
 * del próximo revelado; tocarlo abre directamente la Galería de Rynk.
 */
class RynkSealedWidgetProvider : HomeWidgetProvider() {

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
        val sealedCount = widgetData.getInt("rynk_sealed_count", 0)
        val readyCount = widgetData.getInt("rynk_sealed_ready_count", 0)
        val nextLabel = widgetData.getString(
            "rynk_sealed_next_label",
            "Sin fotos selladas ahora"
        ) ?: "Sin fotos selladas ahora"
        val nextDate = widgetData.getString(
            "rynk_sealed_next_date",
            "La próxima sorpresa llegará pronto ✦"
        ) ?: "La próxima sorpresa llegará pronto ✦"

        val emblemBmp = RynkWidgetGraphicsHelper.drawSealedEmblemBitmap(
            hasReady = readyCount > 0,
            sizePx = 150
        )

        val countText = when {
            sealedCount == 0 -> "0 selladas"
            sealedCount == 1 -> "1 foto sellada"
            else -> "$sealedCount fotos selladas"
        }

        val views = RemoteViews(context.packageName, R.layout.rynk_sealed_widget).apply {
            setImageViewBitmap(R.id.iv_sealed_emblem, emblemBmp)
            setTextViewText(R.id.tv_sealed_count, countText)
            setTextViewText(R.id.tv_sealed_next_label, nextLabel)
            setTextViewText(R.id.tv_sealed_next_date, nextDate)

            // Tocar el widget abre directamente la Galería de Corazones
            val openGalleryIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra(RynkCaptureWidgetProvider.EXTRA_WIDGET_ACTION, "open_gallery")
            }
            val pi = PendingIntent.getActivity(
                context,
                800 + widgetId,
                openGalleryIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            setOnClickPendingIntent(R.id.rynk_sealed_root, pi)
        }

        appWidgetManager.updateAppWidget(widgetId, views)
    }
}
