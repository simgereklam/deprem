package com.simgereklam.deprem_uyari_sistemi

import android.Manifest
import android.annotation.SuppressLint
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.net.Uri
import android.os.BatteryManager
import android.os.Build
import android.os.Bundle
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.speech.tts.TextToSpeech
import android.view.KeyEvent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.net.URLEncoder
import java.util.Locale
import kotlin.concurrent.thread
import kotlin.math.log10
import kotlin.math.sqrt

/**
 * Flutter arayüzü ile 7/24 Android Deprem İzleme Servisi, Gerçek GPS Konumu,
 * Türkçe Sesli Uyarı (TTS), SOS Mors & Kaçış Kamera Flaşı, Kilit Ekranı Tıbbi Kimlik,
 * 5× Ses Tuşu Panik SOS, Akustik Enkaz Dinleyici ("Sesimi Duyan Var mı?"),
 * Acil SMS/WhatsApp, Otonom 3D Harita ve Donanım Sismografı köprüsü.
 */
class MainActivity : FlutterActivity() {

    companion object {
        private const val MONITOR_CHANNEL = "com.simgereklam.deprem/monitor"
        private const val SEISMOGRAPH_CHANNEL = "com.simgereklam.deprem/seismograph"
        private const val COMPASS_CHANNEL = "com.simgereklam.deprem/compass"
        private const val PANIC_CHANNEL = "com.simgereklam.deprem/panic"
        private const val ACOUSTIC_CHANNEL = "com.simgereklam.deprem/acoustic"
        private const val CHANNEL_MEDICAL_ID = "deprem_medical_id_channel"
        private const val NOTIF_ID_MEDICAL = 3003
        private const val REQ_PERMISSIONS = 5001
        private const val REQ_AUDIO_PERMISSION = 5003
        private const val REQ_SMS_PERMISSION = 5004
        private const val REQ_MAP_3D = 6001
    }

    private var sensorStreamListener: SensorEventListener? = null
    private var compassStreamListener: SensorEventListener? = null
    private var pressureListener: SensorEventListener? = null
    @Volatile
    private var latestBarometerHpa: Double? = null
    private var sensorManager: SensorManager? = null
    private var pendingLocationResult: MethodChannel.Result? = null
    private var geigerTone: android.media.ToneGenerator? = null

    // 5× Fiziksel Ses Tuşu Panik SOS & 3D Harita SOS Tetikleyici
    private var panicEventSink: EventChannel.EventSink? = null
    private val volumePressTimestamps = ArrayDeque<Long>()

    // "Sesimi Duyan Var mı?" Akustik Enkaz Dinleyicisi
    private var acousticEventSink: EventChannel.EventSink? = null
    @Volatile
    private var acousticListenerRunning = false
    private var acousticThread: Thread? = null

    // Türkçe Sesli Uyarı (TTS)
    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private var pendingSpeechText: String? = null

    // Kamera Flaşı SOS Mors Kodu & Sabit Kaçış Feneri
    @Volatile
    private var sosTorchRunning = false
    @Volatile
    private var steadyTorchRunning = false
    private var sosTorchThread: Thread? = null

    // İnternetsiz Bluetooth BLE Enkaz SOS Yayıncı & Tarayıcı
    private lateinit var bleSosManager: BleSosManager

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (event.action == KeyEvent.ACTION_DOWN &&
            (event.keyCode == KeyEvent.KEYCODE_VOLUME_UP || event.keyCode == KeyEvent.KEYCODE_VOLUME_DOWN)
        ) {
            val now = System.currentTimeMillis()
            volumePressTimestamps.addLast(now)
            while (volumePressTimestamps.isNotEmpty() && now - volumePressTimestamps.first() > 2600L) {
                volumePressTimestamps.removeFirst()
            }
            if (volumePressTimestamps.size >= 5) {
                volumePressTimestamps.clear()
                panicEventSink?.success("volume_5x_panic")
            }
        }
        return super.dispatchKeyEvent(event)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        bleSosManager = BleSosManager(applicationContext)
        initTts()
        startBarometerListener()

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
                            .putString("provider", call.argument<String>("provider") ?: "all")
                            .putFloat("alarmThreshold", (call.argument<Double>("alarmThreshold") ?: 4.5).toFloat())
                            .putInt("refreshSeconds", call.argument<Int>("refreshSeconds") ?: 15)
                            .putString("cityName", call.argument<String>("cityName") ?: "İstanbul")
                            .putFloat("cityLat", (call.argument<Double>("cityLat") ?: 41.0082).toFloat())
                            .putFloat("cityLon", (call.argument<Double>("cityLon") ?: 28.9784).toFloat())
                            .putBoolean("soundEnabled", call.argument<Boolean>("soundEnabled") ?: true)
                            .putBoolean("vibrationEnabled", call.argument<Boolean>("vibrationEnabled") ?: true)
                            .putBoolean("voiceAlertEnabled", call.argument<Boolean>("voiceAlertEnabled") ?: true)
                            .putBoolean("onlyNearCity", call.argument<Boolean>("onlyNearCity") ?: false)
                            .putFloat("alarmRadiusKm", (call.argument<Double>("alarmRadiusKm") ?: 300.0).toFloat())
                            .putBoolean("nightGuardEnabled", call.argument<Boolean>("nightGuardEnabled") ?: true)
                            .putFloat("nightGuardThresholdG", (call.argument<Double>("nightGuardThresholdG") ?: 0.35).toFloat())
                            .putBoolean("nightGuardChargingOnly", call.argument<Boolean>("nightGuardChargingOnly") ?: true)
                            .putBoolean("nightProfileEnabled", call.argument<Boolean>("nightProfileEnabled") ?: true)
                            .putInt("nightStartHour", call.argument<Int>("nightStartHour") ?: 23)
                            .putInt("nightEndHour", call.argument<Int>("nightEndHour") ?: 7)
                            .putFloat("nightAlarmThreshold", (call.argument<Double>("nightAlarmThreshold") ?: 3.8).toFloat())
                            .putBoolean("autoEscapeFlashlight", call.argument<Boolean>("autoEscapeFlashlight") ?: true)
                            .putString("familyCitiesJson", call.argument<String>("familyCitiesJson") ?: "[]")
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
                                "hasLocationPermission" to hasLocationPermission(),
                                "hasBluetoothPermission" to bleSosManager.hasBluetoothPermissions(),
                                "bluetoothEnabled" to bleSosManager.isBluetoothEnabled(),
                                "bleBroadcasting" to bleSosManager.isAdvertising,
                                "bleScanning" to bleSosManager.isScanning,
                                "sosFlashlightActive" to sosTorchRunning,
                                "steadyFlashlightActive" to steadyTorchRunning,
                                "hasAudioPermission" to hasAudioPermission(),
                                "hasSmsPermission" to hasSmsPermission(),
                                "acousticListenerActive" to acousticListenerRunning,
                                "batteryLevel" to readBatteryLevel()
                            )
                        )
                    }

                    "setSteadyFlashlight" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        result.success(setSteadyFlashlight(enabled))
                    }

                    "updateLockscreenMedicalCard" -> {
                        val title = call.argument<String>("title") ?: "Acil Tıbbi Kimlik"
                        val body = call.argument<String>("body") ?: ""
                        result.success(updateLockscreenMedicalNotification(title, body))
                    }

                    "clearLockscreenMedicalCard" -> {
                        clearLockscreenMedicalNotification()
                        result.success(true)
                    }

                    "playGeigerBeep" -> {
                        try {
                            if (geigerTone == null) {
                                geigerTone = android.media.ToneGenerator(
                                    android.media.AudioManager.STREAM_MUSIC,
                                    90
                                )
                            }
                            geigerTone?.startTone(android.media.ToneGenerator.TONE_PROP_BEEP, 60)
                        } catch (_: Exception) {
                        }
                        result.success(true)
                    }

                    "getBlackboxEvents" -> {
                        val prefs = getSharedPreferences(
                            EarthquakeMonitorService.PREFS_NAME,
                            Context.MODE_PRIVATE
                        )
                        result.success(prefs.getString("blackbox_events_json", "[]") ?: "[]")
                    }

                    "clearBlackboxEvents" -> {
                        val prefs = getSharedPreferences(
                            EarthquakeMonitorService.PREFS_NAME,
                            Context.MODE_PRIVATE
                        )
                        prefs.edit().putString("blackbox_events_json", "[]").apply()
                        result.success(true)
                    }

                    "requestNotificationPermission" -> {
                        requestRuntimePermissions()
                        result.success(hasNotificationPermission())
                    }

                    "requestLocationPermission" -> {
                        requestRuntimePermissions()
                        result.success(hasLocationPermission())
                    }

                    "requestBluetoothPermissions" -> {
                        requestBluetoothPermissions()
                        result.success(bleSosManager.hasBluetoothPermissions())
                    }

                    "startBleSosBroadcast" -> {
                        if (!bleSosManager.hasBluetoothPermissions()) {
                            requestBluetoothPermissions()
                            result.success(false)
                        } else {
                            val blood = call.argument<String>("bloodType") ?: "-"
                            val label = call.argument<String>("label") ?: "SOS"
                            val statusCode = call.argument<String>("statusCode") ?: "SOS"
                            result.success(
                                bleSosManager.startBroadcast(readBatteryLevel(), blood, label, statusCode)
                            )
                        }
                    }

                    "broadcastBleLocalShake" -> {
                        bleSosManager.broadcastLocalShakePulse(readBatteryLevel())
                        result.success(true)
                    }

                    "stopBleSosBroadcast" -> {
                        bleSosManager.stopBroadcast()
                        result.success(true)
                    }

                    "startBleSosScan" -> {
                        if (!bleSosManager.hasBluetoothPermissions()) {
                            requestBluetoothPermissions()
                            result.success(false)
                        } else {
                            result.success(bleSosManager.startScan())
                        }
                    }

                    "stopBleSosScan" -> {
                        bleSosManager.stopScan()
                        result.success(true)
                    }

                    "getBleSosBeacons" -> {
                        result.success(bleSosManager.getBeaconsList())
                    }

                    "updateHomeWidget" -> {
                        val title = call.argument<String>("title") ?: "Anadolu Deprem Radarı"
                        val mag = call.argument<Double>("mag") ?: 0.0
                        val meta = call.argument<String>("meta") ?: ""
                        DepremWidgetProvider.updateLatest(applicationContext, title, mag, meta)
                        result.success(true)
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
                        stopSpeaking()
                        val intent = Intent(this, EarthquakeMonitorService::class.java).apply {
                            action = EarthquakeMonitorService.ACTION_STOP_ALARM
                        }
                        try {
                            startService(intent)
                        } catch (_: Exception) {
                        }
                        result.success(true)
                    }

                    "speakTurkish" -> {
                        val text = call.argument<String>("text") ?: ""
                        speakTurkish(text)
                        result.success(true)
                    }

                    "stopSpeaking" -> {
                        stopSpeaking()
                        result.success(true)
                    }

                    "setSosFlashlight" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        val ok = setSosFlashlight(enabled)
                        result.success(ok)
                    }

                    "getBatteryLevel" -> {
                        result.success(readBatteryLevel())
                    }

                    "openSmsComposer" -> {
                        val phones = call.argument<List<String>>("phones") ?: emptyList()
                        val message = call.argument<String>("message") ?: ""
                        result.success(openSmsComposer(phones, message))
                    }

                    "openWhatsApp" -> {
                        val phone = call.argument<String>("phone") ?: ""
                        val message = call.argument<String>("message") ?: ""
                        result.success(openWhatsApp(phone, message))
                    }

                    "openDialer" -> {
                        val phone = call.argument<String>("phone") ?: ""
                        result.success(openDialer(phone))
                    }

                    "shareText" -> {
                        val message = call.argument<String>("message") ?: ""
                        result.success(shareText(message))
                    }

                    "requestAudioPermission" -> {
                        requestAudioPermission()
                        result.success(hasAudioPermission())
                    }

                    "startAcousticRescueListener" -> {
                        if (!hasAudioPermission()) {
                            requestAudioPermission()
                            result.success(false)
                        } else {
                            result.success(startAcousticRescueListener())
                        }
                    }

                    "stopAcousticRescueListener" -> {
                        stopAcousticRescueListener()
                        result.success(true)
                    }

                    "open3DMap" -> {
                        val payloadJson = call.argument<String>("payloadJson") ?: "{}"
                        val intent = Intent(this, Map3DActivity::class.java).apply {
                            putExtra(Map3DActivity.EXTRA_PAYLOAD_JSON, payloadJson)
                        }
                        try {
                            @Suppress("DEPRECATION")
                            startActivityForResult(intent, REQ_MAP_3D)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }

                    "openLiveCamera" -> {
                        val payloadJson = call.argument<String>("payloadJson") ?: "{}"
                        val intent = Intent(this, LiveCameraActivity::class.java).apply {
                            putExtra(LiveCameraActivity.EXTRA_CAMERA_PAYLOAD, payloadJson)
                        }
                        try {
                            startActivity(intent)
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    }

                    "requestSmsPermission" -> {
                        requestSmsPermission()
                        result.success(hasSmsPermission())
                    }

                    "sendDirectEmergencySms" -> {
                        val phones = call.argument<List<String>>("phones") ?: emptyList()
                        val message = call.argument<String>("message") ?: ""
                        result.success(sendDirectEmergencySms(phones, message))
                    }

                    "getBarometerHpa" -> {
                        result.success(latestBarometerHpa)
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

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, COMPASS_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    startCompassStream(events)
                }

                override fun onCancel(arguments: Any?) {
                    stopCompassStream()
                }
            })

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, PANIC_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    panicEventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    panicEventSink = null
                }
            })

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, ACOUSTIC_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    acousticEventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    acousticEventSink = null
                }
            })
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_MAP_3D && resultCode == Map3DActivity.RESULT_OPEN_SOS) {
            window.decorView.post {
                panicEventSink?.success("map_sos_trigger")
            }
        }
    }

    // ==================== SABİT KAÇIŞ FENERİ & KİLİT EKRANI TIBBİ KİMLİK ====================
    private fun setSteadyFlashlight(enabled: Boolean): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return false
        val cm = getSystemService(Context.CAMERA_SERVICE) as? CameraManager ?: return false
        val camId = findTorchCameraId() ?: return false
        if (enabled && sosTorchRunning) {
            setSosFlashlight(false)
        }
        return try {
            cm.setTorchMode(camId, enabled)
            steadyTorchRunning = enabled
            true
        } catch (_: Exception) {
            steadyTorchRunning = false
            false
        }
    }

    private fun updateLockscreenMedicalNotification(title: String, body: String): Boolean {
        if (body.isBlank()) {
            clearLockscreenMedicalNotification()
            return true
        }
        return try {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val ch = NotificationChannel(
                    CHANNEL_MEDICAL_ID,
                    "Kilit Ekranı Acil Tıbbi Kimlik",
                    NotificationManager.IMPORTANCE_LOW
                ).apply {
                    description = "Kurtarma ekiplerinin kilit ekranında kan grubu ve tıbbi bilgilerinizi görebilmesi için sabit kart."
                    lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                    setShowBadge(false)
                }
                nm.createNotificationChannel(ch)
            }
            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(this, CHANNEL_MEDICAL_ID)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(this)
            }
            val notif = builder
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(Notification.BigTextStyle().bigText(body))
                .setSmallIcon(R.mipmap.ic_launcher)
                .setVisibility(Notification.VISIBILITY_PUBLIC)
                .setOngoing(true)
                .build()
            nm.notify(NOTIF_ID_MEDICAL, notif)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun clearLockscreenMedicalNotification() {
        try {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.cancel(NOTIF_ID_MEDICAL)
        } catch (_: Exception) {
        }
    }

    // ==================== TÜRKÇE SESLİ UYARI (ANDROID TTS) ====================
    private fun initTts() {
        try {
            tts = TextToSpeech(applicationContext) { status ->
                if (status == TextToSpeech.SUCCESS) {
                    ttsReady = true
                    tts?.language = Locale.forLanguageTag("tr-TR")
                    tts?.setSpeechRate(1.02f)
                    tts?.setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_ALARM)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                            .build()
                    )
                    pendingSpeechText?.let { text ->
                        pendingSpeechText = null
                        speakTurkish(text)
                    }
                }
            }
        } catch (_: Exception) {
        }
    }

    private fun speakTurkish(text: String) {
        if (text.isBlank()) return
        if (!ttsReady) {
            pendingSpeechText = text
            return
        }
        try {
            tts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, "deprem_voice_alert")
        } catch (_: Exception) {
        }
    }

    private fun stopSpeaking() {
        pendingSpeechText = null
        try {
            tts?.stop()
        } catch (_: Exception) {
        }
    }

    // ==================== KAMERA FLAŞI SOS MORS KODU ====================
    private fun findTorchCameraId(): String? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return null
        val cm = getSystemService(Context.CAMERA_SERVICE) as? CameraManager ?: return null
        return try {
            for (id in cm.cameraIdList) {
                val chars = cm.getCameraCharacteristics(id)
                val hasFlash = chars.get(CameraCharacteristics.FLASH_INFO_AVAILABLE) == true
                val lensFacing = chars.get(CameraCharacteristics.LENS_FACING)
                if (hasFlash && lensFacing == CameraCharacteristics.LENS_FACING_BACK) {
                    return id
                }
            }
            cm.cameraIdList.firstOrNull { id ->
                cm.getCameraCharacteristics(id).get(CameraCharacteristics.FLASH_INFO_AVAILABLE) == true
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun setSosFlashlight(enabled: Boolean): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return false
        val cm = getSystemService(Context.CAMERA_SERVICE) as? CameraManager ?: return false
        val camId = findTorchCameraId() ?: return false

        if (!enabled) {
            sosTorchRunning = false
            sosTorchThread?.interrupt()
            sosTorchThread = null
            try {
                cm.setTorchMode(camId, false)
            } catch (_: Exception) {
            }
            return true
        }

        if (sosTorchRunning) return true
        sosTorchRunning = true

        // Uluslararası SOS Mors düzeni: S (· · ·), O (— — —), S (· · ·)
        val sosPattern = longArrayOf(
            180, 160, 180, 160, 180, 420,
            520, 160, 520, 160, 520, 420,
            180, 160, 180, 160, 180, 1100
        )

        sosTorchThread = thread(start = true, isDaemon = true, name = "SosMorseTorch") {
            try {
                while (sosTorchRunning && !Thread.currentThread().isInterrupted) {
                    var on = true
                    for (duration in sosPattern) {
                        if (!sosTorchRunning) break
                        try {
                            cm.setTorchMode(camId, on)
                        } catch (_: Exception) {
                            sosTorchRunning = false
                            break
                        }
                        Thread.sleep(duration)
                        on = !on
                    }
                }
            } catch (_: InterruptedException) {
            } finally {
                try {
                    cm.setTorchMode(camId, false)
                } catch (_: Exception) {
                }
            }
        }
        return true
    }

    // ==================== PİL SEVİYESİ & ACİL MESAJLAŞMA ====================
    private fun readBatteryLevel(): Int {
        return try {
            val bm = getSystemService(Context.BATTERY_SERVICE) as? BatteryManager
            bm?.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)?.coerceIn(0, 100) ?: -1
        } catch (_: Exception) {
            -1
        }
    }

    private fun openSmsComposer(phones: List<String>, message: String): Boolean {
        val cleaned = phones.map { it.replace(Regex("[^+0-9]"), "") }.filter { it.isNotEmpty() }
        val recipients = cleaned.joinToString(";")
        return try {
            val intent = Intent(Intent.ACTION_SENDTO).apply {
                data = Uri.parse("smsto:$recipients")
                putExtra("sms_body", message)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
            shareText(message)
        }
    }

    private fun openDialer(phone: String): Boolean {
        val clean = phone.replace(Regex("[^+0-9*#]"), "")
        if (clean.isEmpty()) return false
        return try {
            val intent = Intent(Intent.ACTION_DIAL, Uri.parse("tel:$clean")).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun openWhatsApp(phone: String, message: String): Boolean {
        val digits = phone.replace(Regex("[^0-9]"), "")
        val normalized = when {
            digits.startsWith("0") && digits.length == 11 -> "90${digits.substring(1)}"
            digits.length == 10 -> "90$digits"
            else -> digits
        }
        val encoded = try {
            URLEncoder.encode(message, "UTF-8")
        } catch (_: Exception) {
            message
        }
        val url = if (normalized.isNotEmpty()) {
            "https://wa.me/$normalized?text=$encoded"
        } else {
            "https://wa.me/?text=$encoded"
        }
        return try {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
            shareText(message)
        }
    }

    private fun shareText(message: String): Boolean {
        return try {
            val intent = Intent(Intent.ACTION_SEND).apply {
                type = "text/plain"
                putExtra(Intent.EXTRA_TEXT, message)
            }
            startActivity(Intent.createChooser(intent, "Acil Durum Mesajı Gönder"))
            true
        } catch (_: Exception) {
            false
        }
    }

    // ==================== GERÇEK GPS KONUMU ====================
    @SuppressLint("MissingPermission")
    private fun fetchBestLocation(result: MethodChannel.Result) {
        val lm = getSystemService(Context.LOCATION_SERVICE) as? LocationManager
        if (lm == null) {
            result.success(null)
            return
        }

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

    private fun requestBluetoothPermissions() {
        val needed = mutableListOf<String>()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            if (checkSelfPermission(Manifest.permission.BLUETOOTH_SCAN) != PackageManager.PERMISSION_GRANTED) {
                needed.add(Manifest.permission.BLUETOOTH_SCAN)
            }
            if (checkSelfPermission(Manifest.permission.BLUETOOTH_ADVERTISE) != PackageManager.PERMISSION_GRANTED) {
                needed.add(Manifest.permission.BLUETOOTH_ADVERTISE)
            }
            if (checkSelfPermission(Manifest.permission.BLUETOOTH_CONNECT) != PackageManager.PERMISSION_GRANTED) {
                needed.add(Manifest.permission.BLUETOOTH_CONNECT)
            }
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !hasLocationPermission()) {
            needed.add(Manifest.permission.ACCESS_FINE_LOCATION)
        }
        if (needed.isNotEmpty() && Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            requestPermissions(needed.toTypedArray(), REQ_PERMISSIONS + 1)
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
        var sta = 0.005
        var lta = 0.005
        var stillSince = System.currentTimeMillis()
        var lastRotationMs = 0L
        var prevAx = 0f
        var prevAy = 0f
        var prevAz = 0f
        var oscillations = 0
        var lastOscMs = 0L

        val listener = object : SensorEventListener {
            override fun onSensorChanged(event: SensorEvent?) {
                val e = event ?: return
                val now = System.currentTimeMillis()

                if (e.sensor.type == Sensor.TYPE_GYROSCOPE) {
                    val gx = e.values[0].toDouble()
                    val gy = e.values[1].toDouble()
                    val gz = e.values[2].toDouble()
                    val omega = sqrt(gx * gx + gy * gy + gz * gz)
                    if (omega > 0.45) {
                        lastRotationMs = now
                        stillSince = now
                        oscillations = 0
                    }
                    return
                }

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
                    val alpha = 0.88f
                    grav[0] = alpha * grav[0] + (1 - alpha) * e.values[0]
                    grav[1] = alpha * grav[1] + (1 - alpha) * e.values[1]
                    grav[2] = alpha * grav[2] + (1 - alpha) * e.values[2]
                    ax = e.values[0] - grav[0]
                    ay = e.values[1] - grav[1]
                    az = e.values[2] - grav[2]
                }
                val g = sqrt((ax * ax + ay * ay + az * az).toDouble()) / 9.81
                val verticalG = kotlin.math.abs(az.toDouble()) / 9.81
                val sampleEnergy = g.coerceAtLeast(0.002)
                sta = 0.28 * sampleEnergy + 0.72 * sta
                lta = 0.03 * sampleEnergy + 0.97 * lta
                val staLta = (sta / lta.coerceAtLeast(0.003)).coerceIn(0.0, 20.0)

                val isRotating = (now - lastRotationMs) < 3500L
                if (g > 0.09 || isRotating) {
                    stillSince = now
                }
                val isStationary = !isRotating && (now - stillSince) >= 6000L

                if (g >= 0.25 && !isRotating) {
                    if (kotlin.math.abs(ax) > 0.35f && prevAx * ax < 0f) {
                        oscillations++
                        prevAx = ax
                    } else if (kotlin.math.abs(ax) > 0.35f && prevAx == 0f) {
                        prevAx = ax
                    }
                    if (kotlin.math.abs(ay) > 0.35f && prevAy * ay < 0f) {
                        oscillations++
                        prevAy = ay
                    } else if (kotlin.math.abs(ay) > 0.35f && prevAy == 0f) {
                        prevAy = ay
                    }
                    if (kotlin.math.abs(az) > 0.35f && prevAz * az < 0f) {
                        oscillations++
                        prevAz = az
                    } else if (kotlin.math.abs(az) > 0.35f && prevAz == 0f) {
                        prevAz = az
                    }
                    lastOscMs = now
                } else if (now - lastOscMs > 500L || isRotating) {
                    oscillations = 0
                    prevAx = 0f
                    prevAy = 0f
                    prevAz = 0f
                }

                events.success(
                    mapOf(
                        "g" to g,
                        "verticalG" to verticalG,
                        "staLta" to staLta,
                        "stationary" to isStationary,
                        "rotating" to isRotating,
                        "oscillations" to oscillations
                    )
                )
            }

            override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit
        }
        sensorStreamListener = listener
        sm.registerListener(listener, sensor, SensorManager.SENSOR_DELAY_UI)
        sm.getDefaultSensor(Sensor.TYPE_GYROSCOPE)?.let { gyro ->
            sm.registerListener(listener, gyro, SensorManager.SENSOR_DELAY_UI)
        }
    }

    private fun stopSeismographStream() {
        sensorStreamListener?.let { sensorManager?.unregisterListener(it) }
        sensorStreamListener = null
    }

    private fun startCompassStream(events: EventChannel.EventSink?) {
        stopCompassStream()
        if (events == null) return
        val sm = getSystemService(Context.SENSOR_SERVICE) as? SensorManager ?: return
        sensorManager = sm
        val rotSensor = sm.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR) ?: return
        var lastEmit = 0L
        val rotMatrix = FloatArray(9)
        val orientation = FloatArray(3)

        val listener = object : SensorEventListener {
            override fun onSensorChanged(event: SensorEvent?) {
                val e = event ?: return
                val now = System.currentTimeMillis()
                if (now - lastEmit < 80L) return
                lastEmit = now
                try {
                    SensorManager.getRotationMatrixFromVector(rotMatrix, e.values)
                    SensorManager.getOrientation(rotMatrix, orientation)
                    var azimuthDeg = Math.toDegrees(orientation[0].toDouble())
                    if (azimuthDeg < 0) azimuthDeg += 360.0
                    events.success(azimuthDeg)
                } catch (_: Exception) {
                }
            }

            override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit
        }
        compassStreamListener = listener
        sm.registerListener(listener, rotSensor, SensorManager.SENSOR_DELAY_UI)
    }

    private fun stopCompassStream() {
        compassStreamListener?.let { sensorManager?.unregisterListener(it) }
        compassStreamListener = null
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

    // ==================== "SESİMİ DUYAN VAR MI?" AKUSTİK ENKAZ DİNLEYİCİSİ ====================
    private fun hasAudioPermission(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        return checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED
    }

    private fun requestAudioPermission() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !hasAudioPermission()) {
            requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), REQ_AUDIO_PERMISSION)
        }
    }

    @SuppressLint("MissingPermission")
    private fun startAcousticRescueListener(): Boolean {
        if (!hasAudioPermission()) return false
        if (acousticListenerRunning) return true

        val sampleRate = 8000
        val minBuf = AudioRecord.getMinBufferSize(
            sampleRate,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT
        )
        if (minBuf <= 0) return false

        val bufferSize = minBuf.coerceAtLeast(2048)
        val recorder = try {
            AudioRecord(
                MediaRecorder.AudioSource.MIC,
                sampleRate,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
                bufferSize
            )
        } catch (_: Exception) {
            return false
        }

        if (recorder.state != AudioRecord.STATE_INITIALIZED) {
            try {
                recorder.release()
            } catch (_: Exception) {
            }
            return false
        }

        acousticListenerRunning = true
        acousticThread = thread(start = true, isDaemon = true, name = "AcousticRescueListener") {
            val samples = ShortArray(1024)
            var ambientRms = 900.0
            var consecutiveLoud = 0
            var lastTriggerMs = 0L
            try {
                recorder.startRecording()
                while (acousticListenerRunning && !Thread.currentThread().isInterrupted) {
                    val read = recorder.read(samples, 0, samples.size)
                    if (read <= 0) {
                        Thread.sleep(60)
                        continue
                    }
                    var sumSq = 0.0
                    for (i in 0 until read) {
                        val s = samples[i].toDouble()
                        sumSq += s * s
                    }
                    val rms = sqrt(sumSq / read.coerceAtLeast(1))
                    val db = (20.0 * log10(rms.coerceAtLeast(1.0))).coerceIn(0.0, 96.0)
                    val threshold = (ambientRms * 2.55).coerceAtLeast(3600.0)
                    val now = System.currentTimeMillis()

                    if (rms > threshold) {
                        consecutiveLoud++
                        if (consecutiveLoud >= 2 && (now - lastTriggerMs) > 9000L) {
                            lastTriggerMs = now
                            consecutiveLoud = 0
                            window.decorView.post {
                                acousticEventSink?.success(db)
                            }
                        }
                    } else {
                        consecutiveLoud = 0
                        ambientRms = 0.94 * ambientRms + 0.06 * rms.coerceIn(300.0, 2600.0)
                    }
                    Thread.sleep(55)
                }
            } catch (_: InterruptedException) {
            } catch (_: Exception) {
            } finally {
                acousticListenerRunning = false
                try {
                    recorder.stop()
                } catch (_: Exception) {
                }
                try {
                    recorder.release()
                } catch (_: Exception) {
                }
            }
        }
        return true
    }

    private fun stopAcousticRescueListener() {
        acousticListenerRunning = false
        acousticThread?.interrupt()
        acousticThread = null
    }

    // ==================== İSTEĞE BAĞLI OTOMATİK ARKA PLAN ACİL SMS (SmsManager) ====================
    private fun hasSmsPermission(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        return checkSelfPermission(Manifest.permission.SEND_SMS) == PackageManager.PERMISSION_GRANTED
    }

    private fun requestSmsPermission() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !hasSmsPermission()) {
            requestPermissions(arrayOf(Manifest.permission.SEND_SMS), REQ_SMS_PERMISSION)
        }
    }

    private fun sendDirectEmergencySms(phones: List<String>, message: String): Boolean {
        if (phones.isEmpty() || message.isBlank()) return false
        if (!hasSmsPermission()) return false
        return try {
            val smsManager = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                getSystemService(android.telephony.SmsManager::class.java)
            } else {
                @Suppress("DEPRECATION")
                android.telephony.SmsManager.getDefault()
            } ?: return false
            val parts = smsManager.divideMessage(message)
            var sentCount = 0
            for (rawPhone in phones) {
                val cleaned = rawPhone.replace(Regex("[^0-9+]"), "")
                if (cleaned.length < 7) continue
                try {
                    if (parts.size > 1) {
                        smsManager.sendMultipartTextMessage(cleaned, null, parts, null, null)
                    } else {
                        smsManager.sendTextMessage(cleaned, null, message, null, null)
                    }
                    sentCount++
                } catch (_: Exception) {
                }
            }
            sentCount > 0
        } catch (_: Exception) {
            false
        }
    }

    // ==================== DONANIM BAROMETRE SENSÖRÜ (hPa) ====================
    private fun startBarometerListener() {
        val sm = getSystemService(Context.SENSOR_SERVICE) as? SensorManager ?: return
        sensorManager = sm
        val sensor = sm.getDefaultSensor(Sensor.TYPE_PRESSURE) ?: return
        val listener = object : SensorEventListener {
            override fun onSensorChanged(event: SensorEvent?) {
                val v = event?.values?.firstOrNull()?.toDouble() ?: return
                if (v in 800.0..1100.0) {
                    latestBarometerHpa = v
                }
            }
            override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit
        }
        pressureListener = listener
        try {
            sm.registerListener(listener, sensor, SensorManager.SENSOR_DELAY_NORMAL)
        } catch (_: Exception) {
        }
    }

    private fun stopBarometerListener() {
        pressureListener?.let { sensorManager?.unregisterListener(it) }
        pressureListener = null
    }

    override fun onDestroy() {
        stopAcousticRescueListener()
        stopBarometerListener()
        setSosFlashlight(false)
        setSteadyFlashlight(false)
        if (::bleSosManager.isInitialized) {
            bleSosManager.release()
        }
        try {
            geigerTone?.release()
        } catch (_: Exception) {
        }
        geigerTone = null
        stopSpeaking()
        try {
            tts?.shutdown()
        } catch (_: Exception) {
        }
        tts = null
        stopSeismographStream()
        stopCompassStream()
        super.onDestroy()
    }
}
