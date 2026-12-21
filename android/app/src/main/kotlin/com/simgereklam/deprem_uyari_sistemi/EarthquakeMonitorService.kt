package com.simgereklam.deprem_uyari_sistemi

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import org.json.JSONObject
import java.io.BufferedReader
import java.io.InputStreamReader
import java.net.HttpURLConnection
import java.net.URL
import java.text.SimpleDateFormat
import java.util.Locale
import java.util.TimeZone
import java.util.concurrent.Executors
import java.util.concurrent.ScheduledExecutorService
import java.util.concurrent.ScheduledFuture
import java.util.concurrent.TimeUnit
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.sin
import kotlin.math.sqrt

/**
 * 7/24 arka planda çalışan gerçek deprem takip ve acil uyarı ön plan servisi.
 * - Kandilli + AFAD canlı API'lerini yedekli olarak dinler.
 * - İsteğe bağlı olarak donanım ivmeölçeri ile Gece Sarsıntı Nöbeti tutar.
 * - Eşik üstü yeni depremde ALARM ses kanalından siren, güçlü titreşim ve tam ekran bildirim tetikler.
 */
class EarthquakeMonitorService : Service(), SensorEventListener {

    companion object {
        const val PREFS_NAME = "deprem_native_monitor"
        const val CHANNEL_MONITOR = "deprem_monitor_channel"
        const val CHANNEL_ALARM = "deprem_alarm_channel_v2"
        const val NOTIF_ID_MONITOR = 1001
        const val NOTIF_ID_ALARM = 2002

        const val ACTION_START_OR_UPDATE = "com.simgereklam.deprem.START_OR_UPDATE"
        const val ACTION_STOP_SERVICE = "com.simgereklam.deprem.STOP_SERVICE"
        const val ACTION_TEST_ALARM = "com.simgereklam.deprem.TEST_ALARM"
        const val ACTION_STOP_ALARM = "com.simgereklam.deprem.STOP_ALARM"

        @Volatile
        var isRunning: Boolean = false
            private set
    }

    private var scheduler: ScheduledExecutorService? = null
    private var pollTask: ScheduledFuture<*>? = null
    private var mediaPlayer: MediaPlayer? = null
    private var vibrator: Vibrator? = null
    private var sensorManager: SensorManager? = null
    private var wakeLock: PowerManager.WakeLock? = null

    private var hasSeededHistory = false
    private val seenIds = LinkedHashSet<String>()

    // İvmeölçer yerçekimi filtresi ve sarsıntı algılama durumu
    private val gravity = floatArrayOf(0f, 0f, 9.81f)
    private var shakeStartMs: Long = 0L
    private var lastSensorAlarmMs: Long = 0L
    private var sensorActive = false

    override fun onCreate() {
        super.onCreate()
        isRunning = true
        createNotificationChannels()
        vibrator = resolveVibrator()
        sensorManager = getSystemService(Context.SENSOR_SERVICE) as? SensorManager
        scheduler = Executors.newSingleThreadScheduledExecutor()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP_ALARM -> {
                stopAlarmPlayback()
                val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                nm.cancel(NOTIF_ID_ALARM)
                return START_STICKY
            }
            ACTION_STOP_SERVICE -> {
                stopAlarmPlayback()
                unregisterSeismograph()
                isRunning = false
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                    stopForeground(STOP_FOREGROUND_REMOVE)
                } else {
                    @Suppress("DEPRECATION")
                    stopForeground(true)
                }
                stopSelf()
                return START_NOT_STICKY
            }
            ACTION_TEST_ALARM -> {
                startInForeground()
                val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                val city = prefs.getString("cityName", "İstanbul") ?: "İstanbul"
                val threshold = prefs.getFloat("alarmThreshold", 4.5f).toDouble()
                triggerNativeAlarm(
                    title = "$city AÇIKLARI (GERÇEK ALARM TESTİ)",
                    magnitude = threshold,
                    depthKm = 8.4,
                    distanceKm = 24.0,
                    provider = "Sistem Testi",
                    isLocalSensor = false
                )
                return START_STICKY
            }
            else -> {
                startInForeground()
                reschedulePolling()
                updateSeismographState()
                return START_STICKY
            }
        }
    }

    override fun onDestroy() {
        isRunning = false
        stopAlarmPlayback()
        unregisterSeismograph()
        pollTask?.cancel(true)
        scheduler?.shutdownNow()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun startInForeground() {
        val notification = buildMonitorNotification()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIF_ID_MONITOR,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC
            )
        } else {
            startForeground(NOTIF_ID_MONITOR, notification)
        }
    }

    private fun buildMonitorNotification(): Notification {
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val provider = if (prefs.getString("provider", "kandilli") == "afad") "AFAD" else "Kandilli"
        val threshold = prefs.getFloat("alarmThreshold", 4.5f)
        val city = prefs.getString("cityName", "İstanbul") ?: "İstanbul"
        val nightGuard = prefs.getBoolean("nightGuardEnabled", false)

        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val pendingOpen = PendingIntent.getActivity(
            this,
            0,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val nightText = if (nightGuard) " • Gece Sensörü Açık" else ""
        val contentText = String.format(
            Locale.forLanguageTag("tr-TR"),
            "%s aktif • Eşik M ≥ %.1f • %s%s",
            provider,
            threshold,
            city,
            nightText
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_MONITOR)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        return builder
            .setContentTitle("Anadolu Deprem Radarı • 7/24 İzleme")
            .setContentText(contentText)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentIntent(pendingOpen)
            .setOngoing(true)
            .build()
    }

    private fun createNotificationChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        val monitorChannel = NotificationChannel(
            CHANNEL_MONITOR,
            "7/24 Deprem İzleme Servisi",
            NotificationManager.IMPORTANCE_LOW
        ).apply {
            description = "Arka planda Kandilli ve AFAD canlı deprem takibini açık tutar."
            setShowBadge(false)
        }

        val alarmChannel = NotificationChannel(
            CHANNEL_ALARM,
            "Kritik Deprem Erken Uyarı Alarmı",
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = "Eşik üstü deprem veya sarsıntı algılandığında yüksek öncelikli acil uyarı verir."
            enableVibration(true)
            vibrationPattern = longArrayOf(0, 600, 250, 600, 250, 800)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            setBypassDnd(true)
        }

        nm.createNotificationChannel(monitorChannel)
        nm.createNotificationChannel(alarmChannel)
    }

    private fun reschedulePolling() {
        pollTask?.cancel(false)
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val intervalSec = prefs.getInt("refreshSeconds", 15).coerceIn(10, 120).toLong()
        pollTask = scheduler?.scheduleWithFixedDelay(
            { checkEarthquakesOnce() },
            2L,
            intervalSec,
            TimeUnit.SECONDS
        )
    }

    private fun checkEarthquakesOnce() {
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        if (!prefs.getBoolean("backgroundEnabled", true)) return

        val preferred = prefs.getString("provider", "kandilli") ?: "kandilli"
        val fallback = if (preferred == "afad") "kandilli" else "afad"

        val body = fetchProviderJson(preferred) ?: fetchProviderJson(fallback) ?: return
        try {
            val root = JSONObject(body)
            val result = root.optJSONArray("result") ?: return
            val threshold = prefs.getFloat("alarmThreshold", 4.5f).toDouble()
            val onlyNear = prefs.getBoolean("onlyNearCity", false)
            val radiusKm = prefs.getFloat("alarmRadiusKm", 300f).toDouble()
            val cityLat = prefs.getFloat("cityLat", 41.0082f).toDouble()
            val cityLon = prefs.getFloat("cityLon", 28.9784f).toDouble()

            if (!hasSeededHistory) {
                for (i in 0 until result.length()) {
                    val item = result.optJSONObject(i) ?: continue
                    val id = extractId(item)
                    if (id.isNotEmpty()) seenIds.add(id)
                }
                hasSeededHistory = true
                return
            }

            val nowMs = System.currentTimeMillis()
            for (i in 0 until result.length()) {
                val item = result.optJSONObject(i) ?: continue
                val id = extractId(item)
                if (id.isEmpty() || !seenIds.add(id)) continue

                // Bellek taşmasını önle
                if (seenIds.size > 400) {
                    val it = seenIds.iterator()
                    if (it.hasNext()) {
                        it.next()
                        it.remove()
                    }
                }

                val mag = item.optDouble("mag", 0.0)
                if (mag < threshold) continue

                val eventMs = extractEventTimeMs(item)
                val ageMinutes = (nowMs - eventMs) / 60000L
                if (ageMinutes > 20L) continue

                val geo = item.optJSONObject("geojson")
                val coords = geo?.optJSONArray("coordinates")
                val lon = coords?.optDouble(0, Double.NaN) ?: Double.NaN
                val lat = coords?.optDouble(1, Double.NaN) ?: Double.NaN
                val distKm = if (!lat.isNaN() && !lon.isNaN()) {
                    haversineKm(lat, lon, cityLat, cityLon)
                } else {
                    0.0
                }

                if (onlyNear && distKm > radiusKm) continue

                val title = item.optString("title", "Bilinmeyen Konum")
                val depth = item.optDouble("depth", 0.0)
                val prov = if (item.optString("provider", preferred) == "afad") "AFAD" else "Kandilli"
                triggerNativeAlarm(title, mag, depth, distKm, prov, isLocalSensor = false)
                break
            }
        } catch (_: Exception) {
            // Geçici JSON hatasında sessizce sonraki döngüyü bekle
        }
    }

    private fun fetchProviderJson(provider: String): String? {
        var conn: HttpURLConnection? = null
        return try {
            val url = URL("https://api.orhanaydogdu.com.tr/deprem/$provider/live?limit=25")
            conn = (url.openConnection() as HttpURLConnection).apply {
                connectTimeout = 8000
                readTimeout = 8000
                requestMethod = "GET"
                setRequestProperty("Accept", "application/json; charset=utf-8")
            }
            if (conn.responseCode != 200) return null
            BufferedReader(InputStreamReader(conn.inputStream, Charsets.UTF_8)).use { it.readText() }
        } catch (_: Exception) {
            null
        } finally {
            conn?.disconnect()
        }
    }

    private fun extractId(item: JSONObject): String {
        val primary = item.optString("earthquake_id", "").trim()
        if (primary.isNotEmpty()) return primary
        return item.optString("_id", "").trim()
    }

    private fun extractEventTimeMs(item: JSONObject): Long {
        val createdAt = item.optLong("created_at", 0L)
        if (createdAt > 0L) return createdAt * 1000L
        val dateStr = item.optString("date_time", item.optString("date", "")).trim()
        if (dateStr.isNotEmpty()) {
            val normalized = dateStr.replace('.', '-')
            try {
                val sdf = SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.US)
                sdf.timeZone = TimeZone.getTimeZone("Europe/Istanbul")
                val parsed = sdf.parse(normalized)
                if (parsed != null) return parsed.time
            } catch (_: Exception) {
            }
        }
        return System.currentTimeMillis()
    }

    private fun haversineKm(lat1: Double, lon1: Double, lat2: Double, lon2: Double): Double {
        val r = 6371.0
        val dLat = Math.toRadians(lat2 - lat1)
        val dLon = Math.toRadians(lon2 - lon1)
        val a = sin(dLat / 2) * sin(dLat / 2) +
            cos(Math.toRadians(lat1)) * cos(Math.toRadians(lat2)) *
            sin(dLon / 2) * sin(dLon / 2)
        return r * 2.0 * atan2(sqrt(a), sqrt(1.0 - a))
    }

    // ==================== DONANIM İVMEÖLÇER GECE SARSINTI NÖBETİ ====================
    private fun updateSeismographState() {
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val enabled = prefs.getBoolean("nightGuardEnabled", false)
        if (enabled && !sensorActive) {
            val sm = sensorManager ?: return
            val linear = sm.getDefaultSensor(Sensor.TYPE_LINEAR_ACCELERATION)
            val accel = linear ?: sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
            if (accel != null) {
                sm.registerListener(this, accel, SensorManager.SENSOR_DELAY_GAME)
                sensorActive = true
            }
        } else if (!enabled && sensorActive) {
            unregisterSeismograph()
        }
    }

    private fun unregisterSeismograph() {
        if (sensorActive) {
            sensorManager?.unregisterListener(this)
            sensorActive = false
            shakeStartMs = 0L
        }
    }

    override fun onSensorChanged(event: SensorEvent?) {
        val e = event ?: return
        val ax: Float
        val ay: Float
        val az: Float
        if (e.sensor.type == Sensor.TYPE_LINEAR_ACCELERATION) {
            ax = e.values[0]
            ay = e.values[1]
            az = e.values[2]
        } else {
            val alpha = 0.85f
            gravity[0] = alpha * gravity[0] + (1 - alpha) * e.values[0]
            gravity[1] = alpha * gravity[1] + (1 - alpha) * e.values[1]
            gravity[2] = alpha * gravity[2] + (1 - alpha) * e.values[2]
            ax = e.values[0] - gravity[0]
            ay = e.values[1] - gravity[1]
            az = e.values[2] - gravity[2]
        }

        val gForce = sqrt((ax * ax + ay * ay + az * az).toDouble()) / 9.81
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val sensitivityG = prefs.getFloat("nightGuardThresholdG", 0.30f).toDouble()
        val now = System.currentTimeMillis()

        if (gForce >= sensitivityG) {
            if (shakeStartMs == 0L) {
                shakeStartMs = now
            } else if (now - shakeStartMs >= 1200L && now - lastSensorAlarmMs >= 30000L) {
                lastSensorAlarmMs = now
                shakeStartMs = 0L
                val city = prefs.getString("cityName", "Bulunduğunuz Konum") ?: "Bulunduğunuz Konum"
                triggerNativeAlarm(
                    title = "YEREL SARSINTI ALGILANDI ($city)",
                    magnitude = gForce * 10.0,
                    depthKm = 0.0,
                    distanceKm = 0.0,
                    provider = "Cihaz Sensörü",
                    isLocalSensor = true
                )
            }
        } else {
            shakeStartMs = 0L
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit

    // ==================== GERÇEK ALARM SİRENİ, TİTREŞİM VE TAM EKRAN BİLDİRİM ====================
    private fun triggerNativeAlarm(
        title: String,
        magnitude: Double,
        depthKm: Double,
        distanceKm: Double,
        provider: String,
        isLocalSensor: Boolean
    ) {
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val playSound = prefs.getBoolean("soundEnabled", true)
        val vibrate = prefs.getBoolean("vibrationEnabled", true)
        val city = prefs.getString("cityName", "İstanbul") ?: "İstanbul"

        // Kısa wake-lock ile işlemciyi uyanık tut
        try {
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            wakeLock?.let { if (it.isHeld) it.release() }
            wakeLock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "DepremRadar:AlarmWake").apply {
                acquire(25_000L)
            }
        } catch (_: Exception) {
        }

        if (playSound) startAlarmSiren()
        if (vibrate) startAlarmVibration()

        val openAppIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra("alert_title", title)
            putExtra("alert_mag", magnitude)
            putExtra("alert_depth", depthKm)
        }
        val fullScreenPending = PendingIntent.getActivity(
            this,
            201,
            openAppIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val silenceIntent = Intent(this, EarthquakeMonitorService::class.java).apply {
            action = ACTION_STOP_ALARM
        }
        val silencePending = PendingIntent.getService(
            this,
            202,
            silenceIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val headline = if (isLocalSensor) {
            "SİSMİK SARSINTI ALGILANDI!"
        } else {
            String.format(Locale.forLanguageTag("tr-TR"), "DEPREM UYARISI • M %.1f", magnitude)
        }

        val body = if (isLocalSensor) {
            "Cihaz sensörü sürekli sarsıntı tespit etti! ÇÖK • KAPAN • TUTUN"
        } else {
            String.format(
                Locale.forLanguageTag("tr-TR"),
                "%s • Derinlik: %.1f km • %s: %d km (%s) — ÇÖK • KAPAN • TUTUN",
                title,
                depthKm,
                city,
                distanceKm.toInt(),
                provider
            )
        }

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ALARM)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        val notification = builder
            .setContentTitle(headline)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setSmallIcon(R.mipmap.ic_launcher)
            .setCategory(Notification.CATEGORY_ALARM)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setContentIntent(fullScreenPending)
            .setFullScreenIntent(fullScreenPending, true)
            .setAutoCancel(false)
            .setOngoing(true)
            .addAction(
                Notification.Action.Builder(
                    null,
                    "SİRENİ SUSTUR",
                    silencePending
                ).build()
            )
            .build()

        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.notify(NOTIF_ID_ALARM, notification)
    }

    private fun startAlarmSiren() {
        stopAlarmSirenOnly()
        try {
            val afd = resources.openRawResourceFd(R.raw.siren) ?: return
            val mp = MediaPlayer()
            mp.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            mp.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
            afd.close()
            mp.isLooping = true
            mp.setVolume(1.0f, 1.0f)
            mp.prepare()
            mp.start()
            mediaPlayer = mp
        } catch (_: Exception) {
        }
    }

    private fun startAlarmVibration() {
        try {
            val pattern = longArrayOf(0, 650, 250, 650, 250, 900)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                vibrator?.vibrate(VibrationEffect.createWaveform(pattern, 0))
            } else {
                @Suppress("DEPRECATION")
                vibrator?.vibrate(pattern, 0)
            }
        } catch (_: Exception) {
        }
    }

    private fun stopAlarmSirenOnly() {
        try {
            mediaPlayer?.stop()
            mediaPlayer?.release()
        } catch (_: Exception) {
        }
        mediaPlayer = null
    }

    private fun stopAlarmPlayback() {
        stopAlarmSirenOnly()
        try {
            vibrator?.cancel()
        } catch (_: Exception) {
        }
        try {
            wakeLock?.let { if (it.isHeld) it.release() }
        } catch (_: Exception) {
        }
        wakeLock = null
    }

    private fun resolveVibrator(): Vibrator? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val vm = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
            vm?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
    }
}
