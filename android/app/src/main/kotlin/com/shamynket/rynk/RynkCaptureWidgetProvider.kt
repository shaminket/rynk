package com.shamynket.rynk

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * Widget "Capturar instante" (1x1 mínimo, redimensionable a 1x2, 2x1, 4x4 o cualquier
 * tamaño sin márgenes muertos) que muestra al astronauta personalizado del usuario
 * sosteniendo una cámara espacial y abre automáticamente la cámara en vivo de Rynk.
 */
class RynkCaptureWidgetProvider : HomeWidgetProvider() {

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

    companion object {
        const val EXTRA_WIDGET_ACTION = "rynk_widget_action"
        const val ACTION_CAPTURE_LIVE = "capture_live"

        private fun updateSingleWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            widgetId: Int,
            widgetData: SharedPreferences,
            options: Bundle?
        ) {
            val minWidthDp = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 60) ?: 60
            val minHeightDp = options?.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 60) ?: 60

            // En 1x1 muy pequeño dejamos el astronauta con cámara ocupando el 100% del cuadro
            val isTiny = minWidthDp < 95 && minHeightDp < 95
            val showSubtitle = minWidthDp >= 120 && minHeightDp >= 105

            val mood = widgetData.getString("rynk_astronaut_mood", "normal") ?: "normal"
            val astronautWithCamera = RynkAstronautBitmapHelper.renderPersonalizedAstronaut(
                context = context,
                prefs = widgetData,
                mood = mood,
                withCamera = true,
                sizePx = 400
            )

            val views = RemoteViews(context.packageName, R.layout.rynk_capture_widget).apply {
                setImageViewBitmap(R.id.iv_capture_astronaut, astronautWithCamera)
                setViewVisibility(R.id.tv_capture_title, if (isTiny) View.GONE else View.VISIBLE)
                setViewVisibility(
                    R.id.tv_capture_subtitle,
                    if (showSubtitle) View.VISIBLE else View.GONE
                )

                val launchIntent = Intent(context, MainActivity::class.java).apply {
                    action = Intent.ACTION_VIEW
                    data = Uri.parse("rynk://capture-live")
                    putExtra(EXTRA_WIDGET_ACTION, ACTION_CAPTURE_LIVE)
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                }
                val pendingIntent = PendingIntent.getActivity(
                    context,
                    1001 + widgetId,
                    launchIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                setOnClickPendingIntent(R.id.rynk_capture_widget_root, pendingIntent)
            }

            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
