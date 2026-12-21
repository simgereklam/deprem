package com.simgereklam.deprem_uyari_sistemi

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.content.Context
import android.content.pm.ActivityInfo
import android.content.pm.PackageManager
import android.graphics.Color
import android.location.Location
import android.location.LocationManager
import android.os.Build
import android.os.Bundle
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

/**
 * Yatay tam ekran 60 FPS GPU donanım hızlandırmalı 3D Ultra-HD Harita (MapLibre GL).
 * - Google HD Uydu/Hibrit (zoom 20, binalar & sokaklar kristal netlikte), 3D binalar ve 3D dağlar.
 * - Yerel Android GPS konumu ve canlı yer/sokak arama desteği.
 * - Üst ekranda hiçbir buton yoktur; tüm kontroller alttadır ve dokununca açılır.
 */
class Map3DActivity : Activity() {

    companion object {
        const val EXTRA_PAYLOAD_JSON = "payload_json"
        private const val MAP_ASSET_URL = "file:///android_asset/map3d/index.html"
    }

    private var webView: WebView? = null
    private var initialPayloadJson: String = "{}"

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

            webViewClient = WebViewClient()
            webChromeClient = WebChromeClient()
            addJavascriptInterface(MapBridge(), "AndroidMapBridge")
        }

        webView = wv
        setContentView(wv)
        enableImmersiveFullscreen()
        wv.loadUrl(MAP_ASSET_URL)
    }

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

    inner class MapBridge {
        @JavascriptInterface
        fun getInitialPayload(): String = initialPayloadJson

        @JavascriptInterface
        fun getLiveGpsLocation(): String = getFreshGpsJson()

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
        webView?.apply {
            loadUrl("about:blank")
            destroy()
        }
        webView = null
        super.onDestroy()
    }
}
