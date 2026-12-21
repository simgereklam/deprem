package com.simgereklam.deprem_uyari_sistemi

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.widget.RemoteViews

/**
 * Android Ana Ekran Canlı Deprem Widget'ı.
 * Son depremi büyüklük rengi, konum, derinlik ve saat bilgisiyle ana ekranda gösterir.
 */
class DepremWidgetProvider : AppWidgetProvider() {

    companion object {
        private const val WIDGET_PREFS = "deprem_home_widget_prefs"

        fun updateLatest(
            context: Context,
            title: String,
            magnitude: Double,
            meta: String
        ) {
            val prefs = context.getSharedPreferences(WIDGET_PREFS, Context.MODE_PRIVATE)
            prefs.edit()
                .putString("title", title)
                .putFloat("mag", magnitude.toFloat())
                .putString("meta", meta)
                .apply()

            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, DepremWidgetProvider::class.java))
            if (ids.isNotEmpty()) {
                for (id in ids) {
                    updateSingleWidget(context, manager, id)
                }
            }
        }

        private fun updateSingleWidget(
            context: Context,
            manager: AppWidgetManager,
            widgetId: Int
        ) {
            val prefs = context.getSharedPreferences(WIDGET_PREFS, Context.MODE_PRIVATE)
            val title = prefs.getString("title", "Canlı veri bekleniyor...") ?: "Canlı veri bekleniyor..."
            val mag = prefs.getFloat("mag", -1f).toDouble()
            val meta = prefs.getString("meta", "Dokunarak Anadolu Radar'ı aç") ?: "Dokunarak Anadolu Radar'ı aç"

            val views = RemoteViews(context.packageName, R.layout.widget_deprem)
            val magText = if (mag > 0) String.format(java.util.Locale.US, "%.1f", mag) else "--"
            val magColor = when {
                mag >= 5.0 -> Color.parseColor("#FF1E56")
                mag >= 4.0 -> Color.parseColor("#FF5A36")
                mag >= 3.0 -> Color.parseColor("#FFB020")
                mag > 0.0 -> Color.parseColor("#00D9FF")
                else -> Color.parseColor("#00F5A0")
            }

            views.setTextViewText(R.id.widget_mag, magText)
            views.setTextColor(R.id.widget_mag, magColor)
            views.setTextViewText(R.id.widget_title, title)
            views.setTextViewText(R.id.widget_meta, meta)

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pending = PendingIntent.getActivity(
                context,
                9001,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_root, pending)
            manager.updateAppWidget(widgetId, views)
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (id in appWidgetIds) {
            updateSingleWidget(context, appWidgetManager, id)
        }
    }
}
