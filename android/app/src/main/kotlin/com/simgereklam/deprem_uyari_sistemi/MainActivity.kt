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
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import kotlin.math.sqrt

/**
 * Flutter arayüzü ile 7/24 Android Deprem İzleme Servisi, Gerçek GPS Konumu,
 * 3D Canlı Harita ve Donanım Sismografı köprüsü.
 */
class MainActivity : FlutterActivity() {

    companion object {
        private const val MONITOR_CHANNEL = "com.simgereklam.deprem/monitor"
        private const val SEISMOGRAPH_CHANNEL = "com.simgereklam.deprem/seismograph"
        private const val REQ_PERMISSIONS = 5001
    }

    private var sensorStreamListener: SensorEventListener? = null
    private var sensorManager: SensorManager? = null
    private var pendingLocationResult: MethodChannel.Result? = null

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
                        prefs.edit()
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
                            .apply()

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
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }

                    "getStatus" -> {
                        result.success(
                            mapOf(
                                "serviceRunning" to EarthquakeMonitorService.isRunning,
                                "hasNotificationPermission" to hasNotificationPermission(),
                                "batteryOptimizationIgnored" to isIgnoringBatteryOptimizations(),
                                "hasLocationPermission" to hasLocationPermission()
                            )
                        )
                    }

                    "requestNotificationPermission" -> {
                        requestRuntimePermissions()
                        result.success(hasNotificationPermission())
                    }

                    "requestLocationPermission" -> {
                        requestRuntimePermissions()
                        result.success(hasLocationPermission())
                    }

                    "getCurrentLocation" -> {
                        if (!hasLocationPermission()) {
                            requestRuntimePermissions()
                            result.success(null)
                        } else {
                            fetchBestLocation(result)
                        }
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

    @SuppressLint("MissingPermission")
    private fun fetchBestLocation(result: MethodChannel.Result) {
        val lm = getSystemService(Context.LOCATION_SERVICE) as? LocationManager
        if (lm == null) {
            result.success(null)
            return
        }

        // Önce en güncel son bilinen konumu kontrol et (GPS, Network, Passive)
        var best: Location? = null
        val providers = listOf(
            LocationManager.GPS_PROVIDER,
            LocationManager.NETWORK_PROVIDER,
            LocationManager.PASSIVE_PROVIDER
        )
        for (provider in providers) {
            try {
                val loc = lm.getLastKnownLocation(provider) ?: continue
                if (best == null || loc.time > best.time) {
                    best = loc
                }
            } catch (_: Exception) {
            }
        }

        // Eğer taze konum varsa (< 5 dk) hemen döndür
        if (best != null && (System.currentTimeMillis() - best.time) < 300_000L) {
            result.success(
                mapOf(
                    "lat" to best.latitude,
                    "lon" to best.longitude,
                    "accuracy" to best.accuracy.toDouble()
                )
            )
            return
        }

        // Taze konum yoksa tek seferlik canlı GPS/Ağ güncellemesi iste (en fazla 6 sn)
        val activeProvider = when {
            lm.isProviderEnabled(LocationManager.NETWORK_PROVIDER) -> LocationManager.NETWORK_PROVIDER
            lm.isProviderEnabled(LocationManager.GPS_PROVIDER) -> LocationManager.GPS_PROVIDER
            else -> null
        }

        if (activeProvider == null) {
            if (best != null) {
                result.success(mapOf("lat" to best.latitude, "lon" to best.longitude, "accuracy" to best.accuracy.toDouble()))
            } else {
                result.success(null)
            }
            return
        }

        pendingLocationResult = result
        var delivered = false
        val listener = object : LocationListener {
            override fun onLocationChanged(location: Location) {
                if (delivered) return
                delivered = true
                try {
                    lm.removeUpdates(this)
                } catch (_: Exception) {
                }
                pendingLocationResult = null
                result.success(
                    mapOf(
                        "lat" to location.latitude,
                        "lon" to location.longitude,
                        "accuracy" to location.accuracy.toDouble()
                    )
                )
            }

            @Deprecated("Deprecated in Java")
            override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) = Unit
            override fun onProviderEnabled(provider: String) = Unit
            override fun onProviderDisabled(provider: String) = Unit
        }

        try {
            lm.requestLocationUpdates(activeProvider, 0L, 0f, listener, Looper.getMainLooper())
            window.decorView.postDelayed({
                if (!delivered) {
                    delivered = true
                    try {
                        lm.removeUpdates(listener)
                    } catch (_: Exception) {
                    }
                    pendingLocationResult = null
                    if (best != null) {
                        result.success(
                            mapOf(
                                "lat" to best.latitude,
                                "lon" to best.longitude,
                                "accuracy" to best.accuracy.toDouble()
                            )
                        )
                    } else {
                        result.success(null)
                    }
                }
            }, 5000L)
        } catch (_: Exception) {
            pendingLocationResult = null
            result.success(
                best?.let {
                    mapOf("lat" to it.latitude, "lon" to it.longitude, "accuracy" to it.accuracy.toDouble())
                }
            )
        }
    }

    private fun requestRuntimePermissions() {
        val needed = mutableListOf<String>()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU && !hasNotificationPermission()) {
            needed.add(Manifest.permission.POST_NOTIFICATIONS)
        }
        if (!hasLocationPermission()) {
            needed.add(Manifest.permission.ACCESS_FINE_LOCATION)
            needed.add(Manifest.permission.ACCESS_COARSE_LOCATION)
        }
        if (needed.isNotEmpty() && Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            requestPermissions(needed.toTypedArray(), REQ_PERMISSIONS)
        }
    }

    private fun hasLocationPermission(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        return checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED ||
            checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED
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
