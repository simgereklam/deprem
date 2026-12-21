package com.simgereklam.deprem_uyari_sistemi

import android.Manifest
import android.annotation.SuppressLint
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import kotlin.math.sqrt

/**
 * Flutter arayüzü ile 7/24 yerel Android Deprem İzleme Servisi ve Donanım Sismografı köprüsü.
 */
class MainActivity : FlutterActivity() {

    companion object {
        private const val MONITOR_CHANNEL = "com.simgereklam.deprem/monitor"
        private const val SEISMOGRAPH_CHANNEL = "com.simgereklam.deprem/seismograph"
        private const val REQ_POST_NOTIFICATIONS = 5001
    }

    private var sensorStreamListener: SensorEventListener? = null
    private var sensorManager: SensorManager? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, MONITOR_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "syncConfig" -> {
                        val prefs = getSharedPreferences(
                            EarthquakeMonitorService.PREFS_NAME,
                            Context.MODE_PRIVATE
                        )
                        val backgroundEnabled = call.argument<Boolean>("backgroundEnabled") ?: true
                        val editor = prefs.edit()
                            .putBoolean("backgroundEnabled", backgroundEnabled)
                            .putString("provider", call.argument<String>("provider") ?: "kandilli")
                            .putFloat("alarmThreshold", (call.argument<Double>("alarmThreshold") ?: 4.5).toFloat())
                            .putInt("refreshSeconds", call.argument<Int>("refreshSeconds") ?: 15)
                            .putString("cityName", call.argument<String>("cityName") ?: "İstanbul")
                            .putFloat("cityLat", (call.argument<Double>("cityLat") ?: 41.0082).toFloat())
                            .putFloat("cityLon", (call.argument<Double>("cityLon") ?: 28.9784).toFloat())
                            .putBoolean("soundEnabled", call.argument<Boolean>("soundEnabled") ?: true)
                            .putBoolean("vibrationEnabled", call.argument<Boolean>("vibrationEnabled") ?: true)
                            .putBoolean("onlyNearCity", call.argument<Boolean>("onlyNearCity") ?: false)
                            .putFloat("alarmRadiusKm", (call.argument<Double>("alarmRadiusKm") ?: 300.0).toFloat())
                            .putBoolean("nightGuardEnabled", call.argument<Boolean>("nightGuardEnabled") ?: false)
                            .putFloat("nightGuardThresholdG", (call.argument<Double>("nightGuardThresholdG") ?: 0.30).toFloat())
                        editor.apply()

                        val serviceIntent = Intent(this, EarthquakeMonitorService::class.java).apply {
                            action = if (backgroundEnabled) {
                                EarthquakeMonitorService.ACTION_START_OR_UPDATE
                            } else {
                                EarthquakeMonitorService.ACTION_STOP_SERVICE
                            }
                        }
                        try {
                            if (backgroundEnabled) {
                                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                    startForegroundService(serviceIntent)
                                } else {
                                    startService(serviceIntent)
                                }
                            } else {
                                startService(serviceIntent)
                            }
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }

                    "getStatus" -> {
                        val hasNotif = hasNotificationPermission()
                        val batteryIgnored = isIgnoringBatteryOptimizations()
                        result.success(
                            mapOf(
                                "serviceRunning" to EarthquakeMonitorService.isRunning,
                                "hasNotificationPermission" to hasNotif,
                                "batteryOptimizationIgnored" to batteryIgnored
                            )
                        )
                    }

                    "requestNotificationPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU && !hasNotificationPermission()) {
                            requestPermissions(
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                REQ_POST_NOTIFICATIONS
                            )
                        }
                        result.success(hasNotificationPermission())
                    }

                    "requestIgnoreBatteryOptimizations" -> {
                        openBatteryOptimizationSettings()
                        result.success(true)
                    }

                    "triggerNativeTestAlarm" -> {
                        val intent = Intent(this, EarthquakeMonitorService::class.java).apply {
                            action = EarthquakeMonitorService.ACTION_TEST_ALARM
                        }
                        try {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                startForegroundService(intent)
                            } else {
                                startService(intent)
                            }
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }

                    "stopNativeAlarm" -> {
                        val intent = Intent(this, EarthquakeMonitorService::class.java).apply {
                            action = EarthquakeMonitorService.ACTION_STOP_ALARM
                        }
                        try {
                            startService(intent)
                        } catch (_: Exception) {
                        }
                        result.success(true)
                    }

                    "open3DMap" -> {
                        val payloadJson = call.argument<String>("payloadJson") ?: "{}"
                        val intent = Intent(this, Map3DActivity::class.java).apply {
                            putExtra(Map3DActivity.EXTRA_PAYLOAD_JSON, payloadJson)
                        }
                        try {
                            startActivity(intent)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }

                    else -> result.notImplemented()
                }
            }

        // Canlı donanım sismograf akışı (EventChannel)
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, SEISMOGRAPH_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    startSeismographStream(events)
                }

                override fun onCancel(arguments: Any?) {
                    stopSeismographStream()
                }
            })
    }

    private fun startSeismographStream(events: EventChannel.EventSink?) {
        stopSeismographStream()
        if (events == null) return
        val sm = getSystemService(Context.SENSOR_SERVICE) as? SensorManager ?: return
        sensorManager = sm
        val sensor = sm.getDefaultSensor(Sensor.TYPE_LINEAR_ACCELERATION)
            ?: sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
            ?: return

        val grav = floatArrayOf(0f, 0f, 9.81f)
        var lastEmit = 0L

        val listener = object : SensorEventListener {
            override fun onSensorChanged(event: SensorEvent?) {
                val e = event ?: return
                val now = System.currentTimeMillis()
                if (now - lastEmit < 55L) return
                lastEmit = now

                val ax: Float
                val ay: Float
                val az: Float
                if (e.sensor.type == Sensor.TYPE_LINEAR_ACCELERATION) {
                    ax = e.values[0]
                    ay = e.values[1]
                    az = e.values[2]
                } else {
                    val alpha = 0.85f
                    grav[0] = alpha * grav[0] + (1 - alpha) * e.values[0]
                    grav[1] = alpha * grav[1] + (1 - alpha) * e.values[1]
                    grav[2] = alpha * grav[2] + (1 - alpha) * e.values[2]
                    ax = e.values[0] - grav[0]
                    ay = e.values[1] - grav[1]
                    az = e.values[2] - grav[2]
                }
                val g = sqrt((ax * ax + ay * ay + az * az).toDouble()) / 9.81
                events.success(g)
            }

            override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit
        }
        sensorStreamListener = listener
        sm.registerListener(listener, sensor, SensorManager.SENSOR_DELAY_UI)
    }

    private fun stopSeismographStream() {
        sensorStreamListener?.let { sensorManager?.unregisterListener(it) }
        sensorStreamListener = null
    }

    private fun hasNotificationPermission(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
    }

    private fun isIgnoringBatteryOptimizations(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
            pm?.isIgnoringBatteryOptimizations(packageName) ?: true
        } else {
            true
        }
    }

    @SuppressLint("BatteryLife")
    private fun openBatteryOptimizationSettings() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return
        try {
            val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                data = Uri.parse("package:$packageName")
            }
            startActivity(intent)
        } catch (_: Exception) {
            try {
                startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
            } catch (_: Exception) {
            }
        }
    }

    override fun onDestroy() {
        stopSeismographStream()
        super.onDestroy()
    }
}
