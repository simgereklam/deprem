package com.simgereklam.deprem_uyari_sistemi

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

/**
 * Cihaz yeniden başlatıldığında 7/24 deprem izleme servisini otomatik başlatır.
 */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        if (action != Intent.ACTION_BOOT_COMPLETED &&
            action != Intent.ACTION_MY_PACKAGE_REPLACED
        ) {
            return
        }

        val prefs = context.getSharedPreferences(
            EarthquakeMonitorService.PREFS_NAME,
            Context.MODE_PRIVATE
        )
        val enabled = prefs.getBoolean("backgroundEnabled", true)
        if (!enabled) return

        val serviceIntent = Intent(context, EarthquakeMonitorService::class.java).apply {
            this.action = EarthquakeMonitorService.ACTION_START_OR_UPDATE
        }
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(serviceIntent)
            } else {
                context.startService(serviceIntent)
            }
        } catch (_: Exception) {
        }
    }
}
