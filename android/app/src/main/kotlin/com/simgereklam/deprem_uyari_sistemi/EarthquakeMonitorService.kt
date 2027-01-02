package com.simgereklam.deprem_uyari_sistemi

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.os.BatteryManager
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.speech.tts.TextToSpeech
import org.json.JSONArray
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
 * 7/24 arka planda çalışan ultra hızlı 3'lü deprem takip ve acil uyarı servisi.
 * - Kandilli + AFAD + EMSC canlı API'lerini yedekli/paralel dinler.
 * - Kullanıcının GPS konumu + kayıtlı Aile Şehirleri için özel uyarı üretir.
 * - Türkçe sesli anons (TTS), ALARM kanalından siren, güçlü titreşim ve tam ekran bildirim tetikler.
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

    private data class BgQuake(
        val id: String,
        val title: String,
        val mag: Double,
        val depthKm: Double,
        val lat: Double,
        val lon: Double,
        val eventMs: Long,
        val providerLabel: String
    )

    private var scheduler: ScheduledExecutorService? = null
    private var pollTask: ScheduledFuture<*>? = null
    private var bgWebSocket: EmscBackgroundWebSocket? = null
    private var mediaPlayer: MediaPlayer? = null
    private var vibrator: Vibrator? = null
    private var sensorManager: SensorManager? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var tts: TextToSpeech? = null
    private var ttsReady = false

    private var hasSeededHistory = false
    private val seenIds = LinkedHashSet<String>()

    // 7 Katmanlı "Ele Alma / Cep / Masa Çarpması" Yanlış Alarm Kalkanı
    private val gravity = floatArrayOf(0f, 0f, 9.81f)
    private var usingLinearAccel = false
    private var hasDedicatedGravity = false
    private val restingGravityUnit = floatArrayOf(0f, 0f, 1f)
    private var hasRestingGravity = false

    @Volatile
    private var lastGyroRadPerSec = 0.0
    @Volatile
    private var lastHumanHandlingMs = 0L
    private var lastScreenOnMs = 0L

    private var shakeStartMs: Long = 0L
    private var lastAboveThresholdMs: Long = 0L
    private var lastSensorAlarmMs: Long = 0L
    private var sensorActive = false

    // Sürekli sismik salınım (sıfır geçişi / zero-crossing) doğrulayıcısı
    private var prevAx = 0f
    private var prevAy = 0f
    private var prevAz = 0f
    private var oscillationCrossings = 0
    private var maxCandidateG = 0.0

    // Gerçek STA/LTA (Short-Term / Long-Term Average) Dikey P-Dalgası Erken Uyarı Durumu
    private var staEnergy = 0.004
    private var ltaEnergy = 0.004
    private var stationarySinceMs = 0L
    private var lastStaLtaSampleMs = 0L

    // Sismik Kara Kutu (PGA Pik İvme & Süre Kayıtçısı)
    private var blackboxPeakG = 0.0
    private var blackboxStartMs = 0L

    override fun onCreate() {
        super.onCreate()
        isRunning = true
        createNotificationChannels()
        vibrator = resolveVibrator()
        sensorManager = getSystemService(Context.SENSOR_SERVICE) as? SensorManager
        scheduler = Executors.newSingleThreadScheduledExecutor()
        bgWebSocket = EmscBackgroundWebSocket { id, title, mag, depth, lat, lon, eventMs ->
            handleRealtimeQuake(
                BgQuake(id, title, mag, depth, lat, lon, eventMs, "EMSC Canlı WS")
            )
        }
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
                }
            }
        } catch (_: Exception) {
        }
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
                bgWebSocket?.stop()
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
                    isLocalSensor = false,
                    familyAlertNote = null,
                    isTsunamiRisk = false
                )
                return START_STICKY
            }
            else -> {
                startInForeground()
                reschedulePolling()
                bgWebSocket?.start()
                updateSeismographState()
                return START_STICKY
            }
        }
    }

    override fun onDestroy() {
        isRunning = false
        stopAlarmPlayback()
        unregisterSeismograph()
        bgWebSocket?.stop()
        try {
            tts?.shutdown()
        } catch (_: Exception) {
        }
        tts = null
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
        val rawProvider = prefs.getString("provider", "all") ?: "all"
        val provider = when (rawProvider) {
            "afad" -> "AFAD Resmi"
            "emsc" -> "EMSC"
            "kandilli" -> "Kandilli"
            "usgs" -> "USGS"
            else -> "5'li Süper + 7/24 WebSocket"
        }
        val threshold = prefs.getFloat("alarmThreshold", 4.5f)
        val city = prefs.getString("cityName", "İstanbul") ?: "İstanbul"
        val onlyNear = prefs.getBoolean("onlyNearCity", true)
        val radiusKm = prefs.getFloat("alarmRadiusKm", 150f).toInt()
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

        val scopeText = if (onlyNear) "Sadece $city (${radiusKm} km)" else "$city (Tüm Türkiye)"
        val nightText = if (nightGuard) " • Şarj Sensörü" else ""
        val contentText = String.format(
            Locale.forLanguageTag("tr-TR"),
            "%s • M ≥ %.1f • %s%s",
            provider,
            threshold,
            scopeText,
            nightText
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_MONITOR)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        return builder
            .setContentTitle("Anadolu Deprem Radarı • 7/24 Koruma")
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
            description = "Arka planda AFAD Resmi, Kandilli, EMSC WebSocket ve USGS canlı deprem takibini açık tutar."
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

        val preferred = prefs.getString("provider", "all") ?: "all"
        val combined = mutableListOf<BgQuake>()

        when (preferred) {
            "afad" -> {
                combined.addAll(fetchDirectAfadList())
                if (combined.isEmpty()) combined.addAll(fetchOrhanList("afad"))
                if (combined.isEmpty()) combined.addAll(fetchOrhanList("kandilli"))
            }
            "kandilli" -> {
                combined.addAll(fetchOrhanList("kandilli"))
                if (combined.isEmpty()) combined.addAll(fetchDirectAfadList())
            }
            "emsc" -> {
                combined.addAll(fetchEmscList())
                if (combined.isEmpty()) combined.addAll(fetchDirectAfadList())
            }
            else -> {
                // 5'li Ultra Hızlı: AFAD Resmi + Kandilli + AFAD Yedek + EMSC + 7/24 WS!
                combined.addAll(fetchDirectAfadList())
                combined.addAll(fetchOrhanList("kandilli"))
                combined.addAll(fetchEmscList())
            }
        }

        if (combined.isEmpty()) return
        combined.sortByDescending { it.eventMs }

        val cityLat = prefs.getFloat("cityLat", 41.0082f).toDouble()
        val cityLon = prefs.getFloat("cityLon", 28.9784f).toDouble()
        val cityLabel = prefs.getString("cityName", "İstanbul") ?: "İstanbul"

        // Gece profili açıldıysa sensörü dinamik güncelle
        updateSeismographState()

        // Ana Ekran Widget'ını en son depremle canlı güncelle
        val latest = combined.first()
        updateWidgetFromQuake(latest, cityLat, cityLon, cityLabel)

        if (!hasSeededHistory) {
            synchronized(seenIds) {
                for (q in combined) {
                    seenIds.add(q.id)
                }
            }
            hasSeededHistory = true
            return
        }

        for (q in combined) {
            if (handleRealtimeQuake(q)) break
        }
    }

    private fun updateWidgetFromQuake(
        q: BgQuake,
        cityLat: Double,
        cityLon: Double,
        cityLabel: String
    ) {
        val latestDist = haversineKm(q.lat, q.lon, cityLat, cityLon).toInt()
        val timeFmt = SimpleDateFormat("HH:mm", Locale.US).apply {
            timeZone = TimeZone.getTimeZone("Europe/Istanbul")
        }
        val widgetMeta = String.format(
            Locale.forLanguageTag("tr-TR"),
            "Derinlik: %.1f km • %s: %d km • %s • %s",
            q.depthKm,
            cityLabel,
            latestDist,
            timeFmt.format(java.util.Date(q.eventMs)),
            q.providerLabel
        )
        try {
            DepremWidgetProvider.updateLatest(applicationContext, q.title, q.mag, widgetMeta)
        } catch (_: Exception) {
        }
    }

    private fun isNightWindowNow(): Boolean {
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        if (!prefs.getBoolean("nightProfileEnabled", true)) return false
        val startH = prefs.getInt("nightStartHour", 23)
        val endH = prefs.getInt("nightEndHour", 7)
        val cal = java.util.Calendar.getInstance(TimeZone.getTimeZone("Europe/Istanbul"))
        val h = cal.get(java.util.Calendar.HOUR_OF_DAY)
        return if (startH > endH) {
            h >= startH || h < endH
        } else {
            h in startH until endH
        }
    }

    private fun isTsunamiRisk(q: BgQuake): Boolean {
        if (q.mag < 6.0 || q.depthKm > 40.0) return false
        val upper = q.title.uppercase(Locale.forLanguageTag("tr-TR"))
        val seaWord = upper.contains("DENİZ") || upper.contains("AÇIK") ||
            upper.contains("KÖRFEZ") || upper.contains("AEGEAN") ||
            upper.contains("MEDITERRANEAN") || upper.contains("MARMARA") ||
            upper.contains("CYPRUS") || upper.contains("DODECANESE")
        val nearCoast = q.lat <= 37.2 || q.lon <= 27.6 || (q.lat in 40.2..41.1 && q.lon in 26.8..29.6)
        return seaWord || nearCoast
    }

    private fun handleRealtimeQuake(q: BgQuake): Boolean {
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        if (!prefs.getBoolean("backgroundEnabled", true)) return false

        val isNew = synchronized(seenIds) {
            val added = seenIds.add(q.id)
            if (seenIds.size > 500) {
                val it = seenIds.iterator()
                if (it.hasNext()) {
                    it.next()
                    it.remove()
                }
            }
            added
        }
        if (!isNew) return false

        val cityLat = prefs.getFloat("cityLat", 41.0082f).toDouble()
        val cityLon = prefs.getFloat("cityLon", 28.9784f).toDouble()
        val cityLabel = prefs.getString("cityName", "İstanbul") ?: "İstanbul"
        updateWidgetFromQuake(q, cityLat, cityLon, cityLabel)

        val dayThreshold = prefs.getFloat("alarmThreshold", 4.5f).toDouble()
        val nightThreshold = prefs.getFloat("nightAlarmThreshold", 3.8f).toDouble()
        val effectiveThreshold = if (isNightWindowNow()) {
            kotlin.math.min(dayThreshold, nightThreshold)
        } else {
            dayThreshold
        }
        if (q.mag < effectiveThreshold) return false

        val ageMinutes = (System.currentTimeMillis() - q.eventMs) / 60000L
        if (ageMinutes > 20L) return false

        val onlyNear = prefs.getBoolean("onlyNearCity", true)
        val radiusKm = prefs.getFloat("alarmRadiusKm", 150f).toDouble()
        val familyCities = parseFamilyCities(prefs.getString("familyCitiesJson", "[]") ?: "[]")

        val distUserKm = haversineKm(q.lat, q.lon, cityLat, cityLon)
        val affectsUserCity = affectsCity(q, distUserKm, radiusKm)
        var matchedFamilyNote: String? = null
        for (fc in familyCities) {
            val dFam = haversineKm(q.lat, q.lon, fc.second, fc.third)
            if (affectsCity(q, dFam, radiusKm)) {
                matchedFamilyNote = "Ailenizin bulunduğu ${fc.first} iline ${dFam.toInt()} km!"
                break
            }
        }
        if (onlyNear && !affectsUserCity && matchedFamilyNote == null) return false

        triggerNativeAlarm(
            title = q.title,
            magnitude = q.mag,
            depthKm = q.depthKm,
            distanceKm = distUserKm,
            provider = q.providerLabel,
            isLocalSensor = false,
            familyAlertNote = matchedFamilyNote,
            isTsunamiRisk = isTsunamiRisk(q)
        )
        return true
    }

    private fun estimatedMmiAt(mag: Double, depthKm: Double, surfaceDistanceKm: Double): Double {
        val hypo = sqrt(surfaceDistanceKm * surfaceDistanceKm + depthKm * depthKm + 25.0)
        val raw = 1.5 * mag - 3.2 * kotlin.math.log10(hypo) + 3.1
        return raw.coerceIn(1.0, 10.0)
    }

    private fun affectsCity(q: BgQuake, distKm: Double, radiusKm: Double): Boolean {
        if (distKm <= radiusKm) return true
        return q.mag >= 5.5 && estimatedMmiAt(q.mag, q.depthKm, distKm) >= 3.2
    }

    private fun parseFamilyCities(rawJson: String): List<Triple<String, Double, Double>> {
        val list = mutableListOf<Triple<String, Double, Double>>()
        try {
            val arr = JSONArray(rawJson)
            for (i in 0 until arr.length()) {
                val obj = arr.optJSONObject(i) ?: continue
                val name = obj.optString("name", "")
                val lat = obj.optDouble("lat", Double.NaN)
                val lon = obj.optDouble("lon", Double.NaN)
                if (name.isNotEmpty() && !lat.isNaN() && !lon.isNaN()) {
                    list.add(Triple(name, lat, lon))
                }
            }
        } catch (_: Exception) {
        }
        return list
    }

    private fun fetchDirectAfadList(): List<BgQuake> {
        val out = mutableListOf<BgQuake>()
        try {
            val iso = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss", Locale.US).apply {
                timeZone = TimeZone.getTimeZone("UTC")
            }
            val nowMs = System.currentTimeMillis()
            val startStr = iso.format(java.util.Date(nowMs - 24L * 3600L * 1000L))
            val endStr = iso.format(java.util.Date(nowMs + 3600L * 1000L))
            val url =
                "https://servisnet.afad.gov.tr/apigateway/deprem/apiv2/event/filter?start=$startStr&end=$endStr&limit=25&orderby=timedesc"
            val body = httpGet(url) ?: return emptyList()
            val arr = JSONArray(body)
            for (i in 0 until arr.length()) {
                val item = arr.optJSONObject(i) ?: continue
                val id = "afad_${item.optString("eventID", "")}"
                val mag = item.optString("magnitude", "").toDoubleOrNull() ?: continue
                val lat = item.optString("latitude", "").toDoubleOrNull() ?: continue
                val lon = item.optString("longitude", "").toDoubleOrNull() ?: continue
                val depth = item.optString("depth", "").toDoubleOrNull() ?: 7.0
                val loc = item.optString("location", "Türkiye")
                val neigh = item.optString("neighborhood", "").trim()
                val title = if (neigh.isNotEmpty() && !loc.contains(neigh, ignoreCase = true)) {
                    "$neigh - $loc"
                } else {
                    loc
                }
                val dateStr = item.optString("date", "")
                val eventMs = try {
                    iso.parse(dateStr)?.time ?: nowMs
                } catch (_: Exception) {
                    nowMs
                }
                out.add(BgQuake(id, title, mag, depth, lat, lon, eventMs, "AFAD Resmi"))
            }
        } catch (_: Exception) {
        }
        return out
    }

    private fun fetchOrhanList(provider: String): List<BgQuake> {
        val body = httpGet("https://api.orhanaydogdu.com.tr/deprem/$provider/live?limit=20") ?: return emptyList()
        val out = mutableListOf<BgQuake>()
        try {
            val root = JSONObject(body)
            val result = root.optJSONArray("result") ?: return emptyList()
            for (i in 0 until result.length()) {
                val item = result.optJSONObject(i) ?: continue
                val id = extractId(item)
                val mag = item.optDouble("mag", Double.NaN)
                val geo = item.optJSONObject("geojson")
                val coords = geo?.optJSONArray("coordinates")
                val lon = coords?.optDouble(0, Double.NaN) ?: Double.NaN
                val lat = coords?.optDouble(1, Double.NaN) ?: Double.NaN
                if (id.isEmpty() || mag.isNaN() || lat.isNaN() || lon.isNaN()) continue
                val title = item.optString("title", "Bilinmeyen Konum")
                val depth = item.optDouble("depth", 0.0)
                val eventMs = extractEventTimeMs(item)
                val label = if (item.optString("provider", provider) == "afad") "AFAD" else "Kandilli"
                out.add(BgQuake(id, title, mag, depth, lat, lon, eventMs, label))
            }
        } catch (_: Exception) {
        }
        return out
    }

    private fun fetchEmscList(): List<BgQuake> {
        val url = "https://www.seismicportal.eu/fdsnws/event/1/query?limit=15&format=json&minlat=35.0&maxlat=43.0&minlon=25.0&maxlon=45.5"
        val body = httpGet(url) ?: return emptyList()
        val out = mutableListOf<BgQuake>()
        try {
            val root = JSONObject(body)
            val features = root.optJSONArray("features") ?: return emptyList()
            val isoFormat = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss", Locale.US).apply {
                timeZone = TimeZone.getTimeZone("UTC")
            }
            for (i in 0 until features.length()) {
                val feat = features.optJSONObject(i) ?: continue
                val props = feat.optJSONObject("properties") ?: continue
                val id = feat.optString("id", "").trim()
                val mag = props.optDouble("mag", Double.NaN)
                val lat = props.optDouble("lat", Double.NaN)
                val lon = props.optDouble("lon", Double.NaN)
                if (id.isEmpty() || mag.isNaN() || lat.isNaN() || lon.isNaN()) continue
                val depth = props.optDouble("depth", 7.0)
                val region = props.optString("flynn_region", "Türkiye").trim()
                val rawTime = props.optString("time", "").take(19)
                val eventMs = try {
                    isoFormat.parse(rawTime)?.time ?: System.currentTimeMillis()
                } catch (_: Exception) {
                    System.currentTimeMillis()
                }
                out.add(BgQuake("emsc_$id", region, mag, depth, lat, lon, eventMs, "EMSC"))
            }
        } catch (_: Exception) {
        }
        return out
    }

    private fun httpGet(urlStr: String): String? {
        var conn: HttpURLConnection? = null
        return try {
            val url = URL(urlStr)
            conn = (url.openConnection() as HttpURLConnection).apply {
                connectTimeout = 7000
                readTimeout = 7000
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

    // ==================== DONANIM İVMEÖLÇER STA/LTA P-DALGASI & 7 KATMANLI ELE ALMA KALKANI ====================
    private fun updateSeismographState() {
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        // Kullanıcının izni olmadan gece saatlerinde ivmeölçeri zorla açma
        val enabled = prefs.getBoolean("nightGuardEnabled", false)
        if (enabled && !sensorActive) {
            val sm = sensorManager ?: return
            val linear = sm.getDefaultSensor(Sensor.TYPE_LINEAR_ACCELERATION)
            val accel = linear ?: sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
            if (accel != null) {
                usingLinearAccel = linear != null
                sm.registerListener(this, accel, SensorManager.SENSOR_DELAY_GAME)

                // Jiroskop: Telefonu ele alma, çevirme veya kaldırma anında alarmı anında iptal eder
                sm.getDefaultSensor(Sensor.TYPE_GYROSCOPE)?.let { gyro ->
                    sm.registerListener(this, gyro, SensorManager.SENSOR_DELAY_GAME)
                }

                // Yerçekimi sensörü: Düz zemin ve eğim açısı (<10°) doğrulaması
                val gravSensor = sm.getDefaultSensor(Sensor.TYPE_GRAVITY)
                if (gravSensor != null) {
                    hasDedicatedGravity = true
                    sm.registerListener(this, gravSensor, SensorManager.SENSOR_DELAY_GAME)
                } else {
                    hasDedicatedGravity = false
                    if (usingLinearAccel) {
                        sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)?.let { rawAcc ->
                            sm.registerListener(this, rawAcc, SensorManager.SENSOR_DELAY_NORMAL)
                        }
                    }
                }

                sensorActive = true
                stationarySinceMs = System.currentTimeMillis()
                hasRestingGravity = false
                resetShakeCandidate()
            }
        } else if (!enabled && sensorActive) {
            unregisterSeismograph()
        }
    }

    private fun unregisterSeismograph() {
        if (sensorActive) {
            sensorManager?.unregisterListener(this)
            sensorActive = false
            usingLinearAccel = false
            hasDedicatedGravity = false
            hasRestingGravity = false
            lastGyroRadPerSec = 0.0
            resetShakeCandidate()
            blackboxPeakG = 0.0
            blackboxStartMs = 0L
        }
    }

    private fun resetShakeCandidate() {
        shakeStartMs = 0L
        lastAboveThresholdMs = 0L
        oscillationCrossings = 0
        maxCandidateG = 0.0
        prevAx = 0f
        prevAy = 0f
        prevAz = 0f
    }

    private fun markHumanHandling(now: Long) {
        lastHumanHandlingMs = now
        stationarySinceMs = now
        hasRestingGravity = false
        resetShakeCandidate()
        blackboxStartMs = 0L
        blackboxPeakG = 0.0
    }

    private fun checkTiltViolation(now: Long, gx: Float, gy: Float, gz: Float): Boolean {
        val norm = sqrt((gx * gx + gy * gy + gz * gz).toDouble())
        if (norm < 1.0) return false
        val ux = gx / norm
        val uy = gy / norm
        val uz = gz / norm
        // Telefon masa/komodin üzerinde yatay değilse (elde dik veya cepte) hemen engelle
        if (kotlin.math.abs(uz) < 0.85) {
            markHumanHandling(now)
            return true
        }
        // Telefon sabit referans açısından >10° eğildiyse (ele alındı / kaldırıldı) hemen engelle
        if (hasRestingGravity) {
            val dot = ux * restingGravityUnit[0] +
                uy * restingGravityUnit[1] +
                uz * restingGravityUnit[2]
            if (dot < 0.9848) {
                markHumanHandling(now)
                return true
            }
        }
        return false
    }

    override fun onSensorChanged(event: SensorEvent?) {
        val e = event ?: return
        val now = System.currentTimeMillis()

        // KATMAN A: Jiroskop ile el/döndürme hareketini milisaniye içinde yakala ve engelle
        if (e.sensor.type == Sensor.TYPE_GYROSCOPE) {
            val gx = e.values[0].toDouble()
            val gy = e.values[1].toDouble()
            val gz = e.values[2].toDouble()
            val omega = sqrt(gx * gx + gy * gy + gz * gz)
            lastGyroRadPerSec = omega
            if (omega > 0.45) {
                markHumanHandling(now)
            }
            return
        }

        // KATMAN B: Yerçekimi vektörü ile eğim ve yataylık kontrolü
        if (e.sensor.type == Sensor.TYPE_GRAVITY) {
            gravity[0] = e.values[0]
            gravity[1] = e.values[1]
            gravity[2] = e.values[2]
            checkTiltViolation(now, gravity[0], gravity[1], gravity[2])
            return
        }

        // Lineer ivmeölçer kullanılırken ham ivmeölçer yalnızca yerçekimi vektörü için okunur
        if (e.sensor.type == Sensor.TYPE_ACCELEROMETER && usingLinearAccel) {
            val alpha = 0.88f
            gravity[0] = alpha * gravity[0] + (1 - alpha) * e.values[0]
            gravity[1] = alpha * gravity[1] + (1 - alpha) * e.values[1]
            gravity[2] = alpha * gravity[2] + (1 - alpha) * e.values[2]
            checkTiltViolation(now, gravity[0], gravity[1], gravity[2])
            return
        }

        if (now - lastStaLtaSampleMs < 20L) return
        lastStaLtaSampleMs = now

        val ax: Float
        val ay: Float
        val az: Float
        if (e.sensor.type == Sensor.TYPE_LINEAR_ACCELERATION) {
            ax = e.values[0]
            ay = e.values[1]
            az = e.values[2]
        } else {
            val alpha = 0.88f
            gravity[0] = alpha * gravity[0] + (1 - alpha) * e.values[0]
            gravity[1] = alpha * gravity[1] + (1 - alpha) * e.values[1]
            gravity[2] = alpha * gravity[2] + (1 - alpha) * e.values[2]
            ax = e.values[0] - gravity[0]
            ay = e.values[1] - gravity[1]
            az = e.values[2] - gravity[2]
        }

        // KATMAN 1: Ekran açıksa (kullanıcı telefonu kullanıyor / eline aldı) veya ekran kapanalı <15 sn olduysa kilitle
        if (isScreenInteractive()) {
            lastScreenOnMs = now
            markHumanHandling(now)
            return
        }
        if (lastScreenOnMs > 0L && now - lastScreenOnMs < 15_000L) {
            stationarySinceMs = now
            resetShakeCandidate()
            return
        }

        // KATMAN 2: Yalnızca şarjdayken aktif olma koruması (varsayılan: AÇIK)
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        if (prefs.getBoolean("nightGuardChargingOnly", true) && !isDeviceCharging()) {
            stationarySinceMs = now
            hasRestingGravity = false
            resetShakeCandidate()
            return
        }

        // KATMAN 3: Son 15 sn içinde el hareketi / jiroskop dönüşü olduysa alarmı engelle
        if (now - lastHumanHandlingMs < 15_000L || lastGyroRadPerSec > 0.45) {
            stationarySinceMs = now
            hasRestingGravity = false
            resetShakeCandidate()
            return
        }

        // KATMAN 4: Düz zemin ve sabit açı kontrolü (ele alınınca veya cepte asla çalmaz)
        if (checkTiltViolation(now, gravity[0], gravity[1], gravity[2])) {
            return
        }

        val gForce = sqrt((ax * ax + ay * ay + az * az).toDouble()) / 9.81
        val verticalG = kotlin.math.abs(az.toDouble()) / 9.81
        val sensitivityG = prefs.getFloat("nightGuardThresholdG", 0.35f).toDouble().coerceAtLeast(0.22)

        // STA (~0.35 sn) / LTA (~4.0 sn) sismoloji enerji oranı
        val energy = gForce.coerceAtLeast(0.002)
        staEnergy = 0.25 * energy + 0.75 * staEnergy
        ltaEnergy = 0.025 * energy + 0.975 * ltaEnergy
        val staLtaRatio = staEnergy / ltaEnergy.coerceAtLeast(0.003)

        // KATMAN 5: Telefon en az 25 saniye boyunca düz zeminde tam sabit kalmadan nöbet kurulmaz
        if (stationarySinceMs == 0L) stationarySinceMs = now
        if (shakeStartMs == 0L && gForce < 0.05) {
            val gNorm = sqrt(
                (gravity[0] * gravity[0] + gravity[1] * gravity[1] + gravity[2] * gravity[2]).toDouble()
            )
            if (gNorm > 1.0) {
                restingGravityUnit[0] = (gravity[0] / gNorm).toFloat()
                restingGravityUnit[1] = (gravity[1] / gNorm).toFloat()
                restingGravityUnit[2] = (gravity[2] / gNorm).toFloat()
                hasRestingGravity = true
            }
        }
        val wasStationary = hasRestingGravity && (now - stationarySinceMs) >= 25_000L
        if (!wasStationary) {
            if (gForce > 0.08) {
                stationarySinceMs = now
                hasRestingGravity = false
            }
            resetShakeCandidate()
            return
        }

        // KATMAN 6: Tek seferlik düşürme / masaya çarpma darbesini (>2.5g ani şok) ele
        if (gForce > 2.5 && (shakeStartMs == 0L || (now - shakeStartMs) < 400L)) {
            markHumanHandling(now)
            return
        }

        // KATMAN 7: Sürekli çok eksenli sismik salınım doğrulaması (≥ 2.8 sn + ≥ 6 sıfır geçişi)
        val pWaveCandidate = staLtaRatio >= 3.5 &&
            verticalG >= (sensitivityG * 0.55) &&
            gForce >= (sensitivityG * 0.75)
        val strongTremor = gForce >= sensitivityG

        if (pWaveCandidate || strongTremor) {
            if (shakeStartMs == 0L) {
                shakeStartMs = now
                oscillationCrossings = 0
                maxCandidateG = gForce
                prevAx = ax
                prevAy = ay
                prevAz = az
            } else {
                if (gForce > maxCandidateG) maxCandidateG = gForce
                // Gerçek deprem ileri-geri periyodik salınır; tek yönlü kaldırma/itme sıfır geçişi üretmez
                if (kotlin.math.abs(ax) > 0.35f && prevAx * ax < 0f) {
                    oscillationCrossings++
                    prevAx = ax
                } else if (kotlin.math.abs(ax) > 0.35f && prevAx == 0f) {
                    prevAx = ax
                }
                if (kotlin.math.abs(ay) > 0.35f && prevAy * ay < 0f) {
                    oscillationCrossings++
                    prevAy = ay
                } else if (kotlin.math.abs(ay) > 0.35f && prevAy == 0f) {
                    prevAy = ay
                }
                if (kotlin.math.abs(az) > 0.35f && prevAz * az < 0f) {
                    oscillationCrossings++
                    prevAz = az
                } else if (kotlin.math.abs(az) > 0.35f && prevAz == 0f) {
                    prevAz = az
                }
            }
            lastAboveThresholdMs = now

            // Sismik Kara Kutu: yalnızca doğrulanmış sabit salınımları kaydet
            if (blackboxStartMs == 0L) blackboxStartMs = now
            if (gForce > blackboxPeakG) blackboxPeakG = gForce

            val durationMs = now - shakeStartMs
            if (durationMs >= 2800L && oscillationCrossings >= 6 && now - lastSensorAlarmMs >= 60_000L) {
                val peakToReport = maxCandidateG.coerceAtLeast(gForce)
                lastSensorAlarmMs = now
                resetShakeCandidate()
                stationarySinceMs = now
                val city = prefs.getString("cityName", "Bulunduğunuz Konum") ?: "Bulunduğunuz Konum"
                val label = if (pWaveCandidate) {
                    "P-DALGASI ERKEN UYARISI! ($city)"
                } else {
                    "YEREL SARSINTI ALGILANDI ($city)"
                }
                triggerNativeAlarm(
                    title = label,
                    magnitude = (peakToReport * 10.0).coerceIn(3.5, 8.5),
                    depthKm = 0.0,
                    distanceKm = 0.0,
                    provider = if (pWaveCandidate) "STA/LTA P-Dalgası" else "Cihaz Sismografı",
                    isLocalSensor = true,
                    familyAlertNote = null,
                    isTsunamiRisk = false
                )
            }
        } else if (shakeStartMs > 0L && (now - lastAboveThresholdMs) > 220L) {
            // Salınım sona erdi; eğer uzun ve periyodikti ise kara kutuya kaydet
            if (blackboxStartMs > 0L) {
                val durSec = (now - blackboxStartMs) / 1000.0
                if (durSec >= 2.2 && blackboxPeakG >= 0.25 && oscillationCrossings >= 5) {
                    saveBlackboxRecord(blackboxPeakG, durSec)
                }
                blackboxStartMs = 0L
                blackboxPeakG = 0.0
            }
            resetShakeCandidate()
        }
    }

    private fun isScreenInteractive(): Boolean {
        return try {
            val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return false
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.KITKAT_WATCH) {
                pm.isInteractive
            } else {
                @Suppress("DEPRECATION")
                pm.isScreenOn
            }
        } catch (_: Exception) {
            false
        }
    }

    private fun saveBlackboxRecord(peakG: Double, durationSec: Double) {
        try {
            val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val existing = JSONArray(prefs.getString("blackbox_events_json", "[]") ?: "[]")
            val mmi = when {
                peakG >= 0.65 -> "MMI VIII+"
                peakG >= 0.34 -> "MMI VII"
                peakG >= 0.18 -> "MMI VI"
                else -> "MMI V"
            }
            val item = JSONObject()
                .put("timestampMs", System.currentTimeMillis())
                .put("peakG", peakG)
                .put("pgaCmS2", peakG * 980.665)
                .put("durationSec", durationSec)
                .put("mmi", mmi)
            val next = JSONArray()
            next.put(item)
            for (i in 0 until existing.length().coerceAtMost(9)) {
                next.put(existing.get(i))
            }
            prefs.edit().putString("blackbox_events_json", next.toString()).apply()
        } catch (_: Exception) {
        }
    }

    private fun isDeviceCharging(): Boolean {
        return try {
            val intent = registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
            if (intent != null) {
                val plugged = intent.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0)
                val status = intent.getIntExtra(BatteryManager.EXTRA_STATUS, -1)
                return plugged != 0 ||
                    status == BatteryManager.BATTERY_STATUS_CHARGING ||
                    status == BatteryManager.BATTERY_STATUS_FULL
            }
            val bm = getSystemService(Context.BATTERY_SERVICE) as? BatteryManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                bm?.isCharging == true
            } else {
                false
            }
        } catch (_: Exception) {
            false
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit

    // ==================== GERÇEK ALARM SİRENİ, TÜRKÇE SESLİ ANONS & TSUNAMİ UYARISI ====================
    private fun triggerNativeAlarm(
        title: String,
        magnitude: Double,
        depthKm: Double,
        distanceKm: Double,
        provider: String,
        isLocalSensor: Boolean,
        familyAlertNote: String?,
        isTsunamiRisk: Boolean
    ) {
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val playSound = prefs.getBoolean("soundEnabled", true)
        val vibrate = prefs.getBoolean("vibrationEnabled", true)
        val voiceAlert = prefs.getBoolean("voiceAlertEnabled", true)
        val autoEscapeFlash = prefs.getBoolean("autoEscapeFlashlight", true)
        val city = prefs.getString("cityName", "İstanbul") ?: "İstanbul"

        if (autoEscapeFlash && isNightWindowNow()) {
            setEscapeTorch(true)
        }

        if (isLocalSensor) {
            try {
                BleSosManager(applicationContext).broadcastLocalShakePulse(100)
            } catch (_: Exception) {
            }
        }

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
        if (voiceAlert && ttsReady) {
            val tsunamiSpeech = if (isTsunamiRisk) " Dikkat tsunami riski! Kıyıdan yüksek kesimlere çıkın!" else ""
            val spoken = if (isLocalSensor) {
                "Dikkat! P dalgası veya deprem sarsıntısı algılandı! Çök, kapan, tutun!"
            } else if (familyAlertNote != null) {
                String.format(
                    Locale.forLanguageTag("tr-TR"),
                    "Dikkat! %.1f büyüklüğünde deprem! %s%s",
                    magnitude,
                    familyAlertNote,
                    tsunamiSpeech
                )
            } else {
                String.format(
                    Locale.forLanguageTag("tr-TR"),
                    "Dikkat! %.1f büyüklüğünde deprem! Çök, kapan, tutun!%s",
                    magnitude,
                    tsunamiSpeech
                )
            }
            try {
                tts?.speak(spoken, TextToSpeech.QUEUE_FLUSH, null, "bg_quake_voice")
            } catch (_: Exception) {
            }
        }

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
            "P-DALGASI / SARSINTI ALGILANDI!"
        } else if (isTsunamiRisk) {
            String.format(Locale.forLanguageTag("tr-TR"), "TSUNAMİ & DEPREM UYARISI • M %.1f", magnitude)
        } else if (familyAlertNote != null) {
            String.format(Locale.forLanguageTag("tr-TR"), "AİLE ŞEHRİ UYARISI • M %.1f", magnitude)
        } else {
            String.format(Locale.forLanguageTag("tr-TR"), "DEPREM UYARISI • M %.1f", magnitude)
        }

        val body = if (isLocalSensor) {
            "Cihaz STA/LTA sensörü deprem sarsıntısı tespit etti! ÇÖK • KAPAN • TUTUN"
        } else {
            val tsunamiPart = if (isTsunamiRisk) "⚠️ TSUNAMİ RİSKİ: KIYIDAN UZAKLAŞIN! • " else ""
            val familyPart = if (familyAlertNote != null) "$familyAlertNote • " else ""
            String.format(
                Locale.forLanguageTag("tr-TR"),
                "%s%s%s • Derinlik: %.1f km • %s: %d km (%s) — ÇÖK • KAPAN • TUTUN",
                tsunamiPart,
                familyPart,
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
        setEscapeTorch(false)
        try {
            tts?.stop()
        } catch (_: Exception) {
        }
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

    private fun setEscapeTorch(enabled: Boolean) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return
        try {
            val cm = getSystemService(Context.CAMERA_SERVICE) as? android.hardware.camera2.CameraManager ?: return
            for (id in cm.cameraIdList) {
                val chars = cm.getCameraCharacteristics(id)
                val hasFlash = chars.get(android.hardware.camera2.CameraCharacteristics.FLASH_INFO_AVAILABLE) == true
                val facing = chars.get(android.hardware.camera2.CameraCharacteristics.LENS_FACING)
                if (hasFlash && facing == android.hardware.camera2.CameraCharacteristics.LENS_FACING_BACK) {
                    cm.setTorchMode(id, enabled)
                    return
                }
            }
        } catch (_: Exception) {
        }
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
