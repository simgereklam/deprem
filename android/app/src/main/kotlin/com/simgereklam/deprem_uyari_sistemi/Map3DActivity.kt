package com.simgereklam.deprem_uyari_sistemi

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.content.Context
import android.content.pm.ActivityInfo
import android.content.pm.PackageManager
import android.graphics.Color
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.location.Location
import android.location.LocationManager
import android.media.AudioAttributes
import android.os.Build
import android.os.Bundle
import android.speech.tts.TextToSpeech
import android.view.View
import android.view.WindowInsets
import android.view.WindowInsetsController
import android.view.WindowManager
import android.webkit.JavascriptInterface
import android.webkit.WebChromeClient
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import org.json.JSONObject
import java.util.Locale
import kotlin.math.sqrt

/**
 * Yatay tam ekran 60 FPS GPU donanım hızlandırmalı Otonom 3D Living Earth Haritası (MapLibre GL).
 * - Butonsuz tam ekran otonom mod: yeni depremde otomatik merkez üssüne uçar, dokununca bilgi kartı açar.
 * - Tek tık SOS köprüsüyle Göçük Altı Süper Kurtarma Kokpitini doğrudan başlatır.
 */
class Map3DActivity : Activity(), SensorEventListener {

    companion object {
        const val EXTRA_PAYLOAD_JSON = "payload_json"
        const val RESULT_OPEN_SOS = 9091
        private const val MAP_ASSET_URL = "file:///android_asset/map3d/index.html"
    }

    private var webView: WebView? = null
    private var initialPayloadJson: String = "{}"
    private var sensorManager: SensorManager? = null
    private var tts: TextToSpeech? = null
    private var ttsReady: Boolean = false
    private val rotMatrix = FloatArray(9)
    private val orientation = FloatArray(3)
    private val grav = floatArrayOf(0f, 0f, 9.81f)

    @Volatile
    private var latestHeadingDeg: Double = 0.0

    @Volatile
    private var latestGForce: Double = 0.0

    private var lastTelemetryPushMs: Long = 0L

    @SuppressLint("SetJavaScriptEnabled")
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        requestedOrientation = ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val lp = window.attributes
            lp.layoutInDisplayCutoutMode =
                WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
            window.attributes = lp
        }

        initialPayloadJson = intent?.getStringExtra(EXTRA_PAYLOAD_JSON) ?: "{}"
        sensorManager = getSystemService(Context.SENSOR_SERVICE) as? SensorManager

        val wv = WebView(this).apply {
            setBackgroundColor(Color.parseColor("#060B14"))
            overScrollMode = View.OVER_SCROLL_NEVER
            isVerticalScrollBarEnabled = false
            isHorizontalScrollBarEnabled = false
            setLayerType(View.LAYER_TYPE_HARDWARE, null)

            settings.javaScriptEnabled = true
            settings.domStorageEnabled = true
            settings.allowFileAccess = true
            @Suppress("DEPRECATION")
            settings.allowFileAccessFromFileURLs = true
            @Suppress("DEPRECATION")
            settings.allowUniversalAccessFromFileURLs = true
            settings.mixedContentMode = WebSettings.MIXED_CONTENT_ALWAYS_ALLOW
            settings.useWideViewPort = true
            settings.loadWithOverviewMode = true
            settings.cacheMode = WebSettings.LOAD_DEFAULT
            settings.userAgentString = settings.userAgentString.replace("; wv", "")

            webViewClient = WebViewClient()
            webChromeClient = WebChromeClient()
            addJavascriptInterface(MapBridge(), "AndroidMapBridge")
        }

        webView = wv
        setContentView(wv)
        enableImmersiveFullscreen()
        wv.loadUrl(MAP_ASSET_URL)
    }

    override fun onResume() {
        super.onResume()
        registerLiveSensors()
    }

    override fun onPause() {
        super.onPause()
        unregisterLiveSensors()
    }

    private fun registerLiveSensors() {
        val sm = sensorManager ?: return
        try {
            sm.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)?.let {
                sm.registerListener(this, it, SensorManager.SENSOR_DELAY_UI)
            }
            val accel = sm.getDefaultSensor(Sensor.TYPE_LINEAR_ACCELERATION)
                ?: sm.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
            accel?.let {
                sm.registerListener(this, it, SensorManager.SENSOR_DELAY_UI)
            }
        } catch (_: Exception) {
        }
    }

    private fun unregisterLiveSensors() {
        try {
            sensorManager?.unregisterListener(this)
        } catch (_: Exception) {
        }
    }

    override fun onSensorChanged(event: SensorEvent?) {
        val e = event ?: return
        when (e.sensor.type) {
            Sensor.TYPE_ROTATION_VECTOR -> {
                try {
                    SensorManager.getRotationMatrixFromVector(rotMatrix, e.values)
                    SensorManager.getOrientation(rotMatrix, orientation)
                    var az = Math.toDegrees(orientation[0].toDouble())
                    if (az < 0) az += 360.0
                    latestHeadingDeg = az
                } catch (_: Exception) {
                }
            }
            Sensor.TYPE_LINEAR_ACCELERATION -> {
                val ax = e.values[0].toDouble()
                val ay = e.values[1].toDouble()
                val az = e.values[2].toDouble()
                latestGForce = sqrt(ax * ax + ay * ay + az * az) / 9.81
            }
            Sensor.TYPE_ACCELEROMETER -> {
                val alpha = 0.8f
                grav[0] = alpha * grav[0] + (1 - alpha) * e.values[0]
                grav[1] = alpha * grav[1] + (1 - alpha) * e.values[1]
                grav[2] = alpha * grav[2] + (1 - alpha) * e.values[2]
                val ax = (e.values[0] - grav[0]).toDouble()
                val ay = (e.values[1] - grav[1]).toDouble()
                val az = (e.values[2] - grav[2]).toDouble()
                latestGForce = sqrt(ax * ax + ay * ay + az * az) / 9.81
            }
        }

        val now = System.currentTimeMillis()
        if (now - lastTelemetryPushMs >= 130L) {
            lastTelemetryPushMs = now
            val js = String.format(
                Locale.US,
                "window.onNativeTelemetry && window.onNativeTelemetry(%.1f, %.4f);",
                latestHeadingDeg,
                latestGForce
            )
            webView?.post {
                webView?.evaluateJavascript(js, null)
            }
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit

    @SuppressLint("MissingPermission")
    private fun getFreshGpsJson(): String {
        val granted = Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
            checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED ||
            checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED
        if (!granted) return ""

        val lm = getSystemService(Context.LOCATION_SERVICE) as? LocationManager ?: return ""
        var best: Location? = null
        for (provider in listOf(
            LocationManager.GPS_PROVIDER,
            LocationManager.NETWORK_PROVIDER,
            LocationManager.PASSIVE_PROVIDER
        )) {
            try {
                val loc = lm.getLastKnownLocation(provider) ?: continue
                if (best == null || loc.time > best.time) best = loc
            } catch (_: Exception) {
            }
        }
        val found = best ?: return ""
        return JSONObject()
            .put("lat", found.latitude)
            .put("lon", found.longitude)
            .put("accuracy", found.accuracy.toDouble())
            .toString()
    }

    private fun speakTurkish(text: String) {
        if (text.isBlank()) return
        try {
            if (tts == null) {
                tts = TextToSpeech(applicationContext) { status ->
                    if (status == TextToSpeech.SUCCESS) {
                        ttsReady = true
                        tts?.language = Locale.forLanguageTag("tr-TR")
                        tts?.setSpeechRate(1.0f)
                        tts?.setAudioAttributes(
                            AudioAttributes.Builder()
                                .setUsage(AudioAttributes.USAGE_ASSISTANCE_ACCESSIBILITY)
                                .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                                .build()
                        )
                        tts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, "map3d_info")
                    }
                }
            } else if (ttsReady) {
                tts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, "map3d_info")
            }
        } catch (_: Exception) {
        }
    }

    inner class MapBridge {
        @JavascriptInterface
        fun getInitialPayload(): String = initialPayloadJson

        @JavascriptInterface
        fun getLiveGpsLocation(): String = getFreshGpsJson()

        @JavascriptInterface
        fun getCompassHeading(): Double = latestHeadingDeg

        @JavascriptInterface
        fun speakText(text: String) {
            runOnUiThread { speakTurkish(text) }
        }

        @JavascriptInterface
        fun openSosCockpit() {
            runOnUiThread {
                setResult(RESULT_OPEN_SOS)
                finish()
            }
        }

        @JavascriptInterface
        fun closeMap() {
            runOnUiThread { finish() }
        }
    }

    private fun enableImmersiveFullscreen() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.setDecorFitsSystemWindows(false)
            window.insetsController?.let { controller ->
                controller.hide(WindowInsets.Type.statusBars() or WindowInsets.Type.navigationBars())
                controller.systemBarsBehavior =
                    WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
            }
        } else {
            @Suppress("DEPRECATION")
            window.decorView.systemUiVisibility = (
                View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
                    or View.SYSTEM_UI_FLAG_LAYOUT_STABLE
                    or View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION
                    or View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
                    or View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                    or View.SYSTEM_UI_FLAG_FULLSCREEN
                )
        }
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) enableImmersiveFullscreen()
    }

    override fun onDestroy() {
        unregisterLiveSensors()
        try {
            tts?.stop()
            tts?.shutdown()
        } catch (_: Exception) {
        }
        tts = null
        webView?.apply {
            loadUrl("about:blank")
            destroy()
        }
        webView = null
        super.onDestroy()
    }
}
