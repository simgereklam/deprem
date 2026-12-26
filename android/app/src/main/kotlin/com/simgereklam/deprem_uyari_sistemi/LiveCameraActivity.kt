package com.simgereklam.deprem_uyari_sistemi

import android.annotation.SuppressLint
import android.app.Activity
import android.app.AlertDialog
import android.content.Context
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import android.webkit.CookieManager
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.EditText
import android.widget.FrameLayout
import android.widget.HorizontalScrollView
import android.widget.LinearLayout
import android.widget.ProgressBar
import android.widget.TextView
import org.json.JSONArray
import org.json.JSONObject

/**
 * 100% Bağımsız, Reklamsız ve Girişsiz Türkiye Canlı Şehir Kamerası Oynatıcısı (v11.0).
 * - Doğrudan resmi belediye HLS oynatıcılarına (yayin.tr/oynatici, Trabzon EmbedPlayer vb.)
 *   doğru Referer + 3. parti çerez desteğiyle bağlanır; giriş/reklam/doğrulama istemez.
 * - Kullanıcının kendi özel .m3u8 HLS veya IP kamera URL'ini ekleyip doğrudan yerleşik
 *   HTML5+HLS oynatıcıda izlemesine izin verir (cihazda kalıcı saklanır).
 */
class LiveCameraActivity : Activity() {

    companion object {
        const val EXTRA_CAMERA_PAYLOAD = "camera_payload_json"
        private const val PREFS_CAMERAS = "anadolu_custom_cameras"
        private const val KEY_CUSTOM_LIST = "custom_cam_list_json"
    }

    private data class CamItem(
        val id: String,
        val city: String,
        val label: String,
        val url: String,
        val referer: String,
        val official: Boolean
    )

    private var webView: WebView? = null
    private var progressBar: ProgressBar? = null
    private var statusView: TextView? = null
    private var chipsRow: LinearLayout? = null
    private var fullscreenContainer: FrameLayout? = null
    private var customView: View? = null
    private var customViewCallback: WebChromeClient.CustomViewCallback? = null
    private val cameras = mutableListOf<CamItem>()
    private val tabButtons = mutableListOf<TextView>()
    private var activeIndex = 0

    @SuppressLint("SetJavaScriptEnabled")
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)

        val rawPayload = intent?.getStringExtra(EXTRA_CAMERA_PAYLOAD) ?: "{}"
        var province = "Türkiye"
        var headline = "Canlı Bölge Kamerası"
        var mag = 0.0
        var autoTriggered = false

        try {
            val obj = JSONObject(rawPayload)
            province = obj.optString("province", province)
            headline = obj.optString("headline", headline)
            mag = obj.optDouble("magnitude", 0.0)
            autoTriggered = obj.optBoolean("autoTriggered", false)
            val arr = obj.optJSONArray("cameras") ?: JSONArray()
            for (i in 0 until arr.length()) {
                val c = arr.optJSONObject(i) ?: continue
                val url = c.optString("url", "")
                if (url.isNotBlank()) {
                    cameras.add(
                        CamItem(
                            id = c.optString("id", "cam_$i"),
                            city = c.optString("city", province),
                            label = c.optString("label", province),
                            url = url,
                            referer = c.optString("referer", ""),
                            official = c.optBoolean("official", true)
                        )
                    )
                }
            }
        } catch (_: Exception) {
        }

        // Kullanıcının eklediği bağımsız özel HLS / kamera yayınlarını da başa/sona ekle
        loadCustomCameras()

        if (cameras.isEmpty()) {
            cameras.add(
                CamItem(
                    id = "erzurum_cifte",
                    city = "Erzurum",
                    label = "Erzurum Çifte Minareler (Canlı)",
                    url = "https://yayin.tr/oynatici/erzurumbuyuksehirbelcifteminareler",
                    referer = "https://www.erzurum.bel.tr/",
                    official = true
                )
            )
            cameras.add(
                CamItem(
                    id = "alanya_damlatas",
                    city = "Antalya",
                    label = "Alanya Damlataş (Canlı)",
                    url = "https://yayin.tr/oynatici/alanyabelediyesidamlatas",
                    referer = "https://www.alanya.bel.tr/",
                    official = true
                )
            )
        }

        val root = FrameLayout(this).apply {
            setBackgroundColor(Color.parseColor("#060B14"))
        }

        val mainCol = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            layoutParams = FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT
            )
        }

        // Üst kompakt başlık şeridi
        val header = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setBackgroundColor(Color.parseColor("#0E1729"))
            setPadding(dp(12), dp(10), dp(10), dp(8))
        }

        val titleCol = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f)
        }

        val livePrefix = if (autoTriggered) "🔴 OTOMATİK BAĞLANDI • " else "📹 BAĞIMSIZ CANLI KAMERA • "
        val magSuffix = if (mag > 0.1) " (M ${String.format(java.util.Locale.US, "%.1f", mag)})" else ""

        val titleView = TextView(this).apply {
            text = "$livePrefix${province.uppercase(java.util.Locale.forLanguageTag("tr-TR"))}$magSuffix"
            setTextColor(Color.parseColor("#00F5A0"))
            textSize = 12.5f
            setTypeface(null, Typeface.BOLD)
            maxLines = 1
        }
        val subtitleView = TextView(this).apply {
            text = headline
            setTextColor(Color.parseColor("#CBD5E1"))
            textSize = 11f
            maxLines = 1
        }
        statusView = subtitleView
        titleCol.addView(titleView)
        titleCol.addView(subtitleView)
        header.addView(titleCol)

        val addCustomBtn = buildPillButton("+ Yayın Ekle", "#13293D", "#00F5A0") {
            showAddCustomStreamDialog()
        }
        val refreshBtn = buildPillButton("↻", "#1E293B", "#38BDF8") {
            selectCamera(activeIndex)
        }
        val closeBtn = buildPillButton("✕ Harita", "#3B0A16", "#FF6B85") {
            finish()
        }
        header.addView(addCustomBtn)
        header.addView(View(this).apply { layoutParams = LinearLayout.LayoutParams(dp(5), 1) })
        header.addView(refreshBtn)
        header.addView(View(this).apply { layoutParams = LinearLayout.LayoutParams(dp(5), 1) })
        header.addView(closeBtn)
        mainCol.addView(header)

        // En yakın doğrudan resmi belediye kamera seçici şeridi
        val scroller = HorizontalScrollView(this).apply {
            isHorizontalScrollBarEnabled = false
            setBackgroundColor(Color.parseColor("#09101E"))
            setPadding(dp(10), dp(6), dp(10), dp(7))
        }
        val row = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }
        chipsRow = row
        scroller.addView(row)
        mainCol.addView(scroller)

        // Yüklenme çubuğu
        val pb = ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal).apply {
            layoutParams = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(3))
            isIndeterminate = false
            max = 100
        }
        progressBar = pb
        mainCol.addView(pb)

        // Donanım hızlandırmalı, 3. parti çerez + otomatik video oynatma destekli WebView
        val wv = WebView(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                0,
                1f
            )
            setBackgroundColor(Color.parseColor("#060B14"))
            setLayerType(View.LAYER_TYPE_HARDWARE, null)

            settings.javaScriptEnabled = true
            settings.domStorageEnabled = true
            settings.mediaPlaybackRequiresUserGesture = false
            settings.mixedContentMode = WebSettings.MIXED_CONTENT_ALWAYS_ALLOW
            settings.useWideViewPort = true
            settings.loadWithOverviewMode = true
            settings.builtInZoomControls = true
            settings.displayZoomControls = false
            settings.userAgentString =
                "Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Mobile Safari/537.36"

            webViewClient = object : WebViewClient() {
                override fun shouldOverrideUrlLoading(
                    view: WebView?,
                    request: WebResourceRequest?
                ): Boolean {
                    val u = request?.url?.toString() ?: return false
                    return !(u.startsWith("http://") || u.startsWith("https://"))
                }

                override fun onPageFinished(view: WebView?, url: String?) {
                    super.onPageFinished(view, url)
                    // Videoyu otomatik oynat (sessiz izinli autoplay)
                    view?.evaluateJavascript(
                        "(function(){try{var v=document.querySelector('video');if(v){v.muted=true;v.playsInline=true;v.play().catch(function(){});}}catch(e){}})();",
                        null
                    )
                }
            }

            webChromeClient = object : WebChromeClient() {
                override fun onProgressChanged(view: WebView?, newProgress: Int) {
                    progressBar?.progress = newProgress
                    progressBar?.visibility = if (newProgress >= 100) View.GONE else View.VISIBLE
                }

                override fun onShowCustomView(view: View?, callback: CustomViewCallback?) {
                    if (view == null) return
                    customView = view
                    customViewCallback = callback
                    fullscreenContainer?.removeAllViews()
                    fullscreenContainer?.addView(
                        view,
                        FrameLayout.LayoutParams(
                            ViewGroup.LayoutParams.MATCH_PARENT,
                            ViewGroup.LayoutParams.MATCH_PARENT
                        )
                    )
                    fullscreenContainer?.visibility = View.VISIBLE
                }

                override fun onHideCustomView() {
                    fullscreenContainer?.removeAllViews()
                    fullscreenContainer?.visibility = View.GONE
                    customView = null
                    customViewCallback?.onCustomViewHidden()
                    customViewCallback = null
                }
            }
        }
        // KRİTİK: Resmi belediye HLS CDN'lerinin (cdn-yayin.tr vb.) 403 vermemesi için çerezleri etkinleştir
        try {
            val cm = CookieManager.getInstance()
            cm.setAcceptCookie(true)
            cm.setAcceptThirdPartyCookies(wv, true)
        } catch (_: Exception) {
        }

        webView = wv
        mainCol.addView(wv)
        root.addView(mainCol)

        val fs = FrameLayout(this).apply {
            setBackgroundColor(Color.BLACK)
            visibility = View.GONE
            layoutParams = FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT
            )
        }
        fullscreenContainer = fs
        root.addView(fs)

        setContentView(root)
        rebuildCameraTabs()
        selectCamera(0)
    }

    private fun rebuildCameraTabs() {
        val row = chipsRow ?: return
        row.removeAllViews()
        tabButtons.clear()
        cameras.forEachIndexed { idx, cam ->
            val badge = if (cam.official) "🏛️ ${cam.label}" else "📡 ${cam.label}"
            val btn = buildPillButton(badge, "#132038", "#E2E8F0") {
                selectCamera(idx)
            }
            tabButtons.add(btn)
            row.addView(btn)
            row.addView(View(this).apply { layoutParams = LinearLayout.LayoutParams(dp(6), 1) })
        }
    }

    private fun selectCamera(index: Int) {
        if (index < 0 || index >= cameras.size) return
        activeIndex = index
        val cam = cameras[index]
        tabButtons.forEachIndexed { idx, tv ->
            val selected = idx == index
            val bg = GradientDrawable().apply {
                cornerRadius = dp(16).toFloat()
                setColor(Color.parseColor(if (selected) "#00F5A0" else "#132038"))
                setStroke(dp(1), Color.parseColor(if (selected) "#00F5A0" else "#2A3B5C"))
            }
            tv.background = bg
            tv.setTextColor(Color.parseColor(if (selected) "#041016" else "#E2E8F0"))
        }
        statusView?.text = "${cam.label} • Girişsiz canlı yayın açılıyor..."
        progressBar?.visibility = View.VISIBLE

        if (cam.url.contains(".m3u8", ignoreCase = true)) {
            loadDirectHlsPlayer(cam.url, cam.label)
        } else if (cam.referer.isNotBlank()) {
            webView?.loadUrl(cam.url, mapOf("Referer" to cam.referer))
        } else {
            webView?.loadUrl(cam.url)
        }
    }

    /**
     * Doğrudan .m3u8 HLS yayınlarını yerleşik bağımsız HTML5 + hls.js oynatıcıda reklamsız oynatır.
     */
    private fun loadDirectHlsPlayer(streamUrl: String, title: String) {
        val safeUrl = streamUrl.replace("'", "\\'")
        val safeTitle = title.replace("<", "&lt;").replace(">", "&gt;")
        val html = """
            <!doctype html>
            <html lang="tr">
            <head>
              <meta charset="utf-8" />
              <meta name="viewport" content="width=device-width,initial-scale=1" />
              <style>
                html,body{margin:0;padding:0;width:100%;height:100%;background:#060b14;display:flex;flex-direction:column;align-items:center;justify-content:center;color:#fff;font-family:sans-serif;}
                video{width:100%;height:100%;object-fit:contain;background:#000;}
                #st{position:fixed;bottom:14px;left:14px;background:rgba(6,11,20,.8);padding:6px 12px;border-radius:999px;font-size:12px;border:1px solid #00f5a0;color:#00f5a0;}
              </style>
              <script src="https://cdnjs.cloudflare.com/ajax/libs/hls.js/1.5.17/hls.min.js"></script>
            </head>
            <body>
              <video id="v" controls autoplay muted playsinline></video>
              <div id="st">🔴 $safeTitle • Canlı HLS</div>
              <script>
                (function(){
                  var video = document.getElementById('v');
                  var src = '$safeUrl';
                  if (window.Hls && Hls.isSupported()) {
                    var hls = new Hls({ enableWorker: true, lowLatencyMode: true });
                    hls.loadSource(src);
                    hls.attachMedia(video);
                    hls.on(Hls.Events.MANIFEST_PARSED, function(){ video.play().catch(function(){}); });
                  } else {
                    video.src = src;
                    video.play().catch(function(){});
                  }
                })();
              </script>
            </body>
            </html>
        """.trimIndent()
        webView?.loadDataWithBaseURL("https://yayin.tr/", html, "text/html", "UTF-8", null)
    }

    private fun showAddCustomStreamDialog() {
        val box = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(18), dp(12), dp(18), dp(4))
        }
        val nameInput = EditText(this).apply {
            hint = "Kamera Adı (örn. Van Gölü / Evim)"
        }
        val urlInput = EditText(this).apply {
            hint = "Canlı Yayın URL (https://...m3u8 veya kamera linki)"
        }
        box.addView(nameInput)
        box.addView(urlInput)

        AlertDialog.Builder(this)
            .setTitle("Bağımsız Canlı Kamera Ekle")
            .setMessage("Herhangi bir belediye, HLS (.m3u8) veya IP kamera yayın adresini ekleyip doğrudan izleyin.")
            .setView(box)
            .setNegativeButton("İptal", null)
            .setPositiveButton("Ekle & İzle") { _, _ ->
                val label = nameInput.text.toString().trim().ifEmpty { "Özel Kamera" }
                val url = urlInput.text.toString().trim()
                if (url.startsWith("http://") || url.startsWith("https://")) {
                    val item = CamItem(
                        id = "custom_${System.currentTimeMillis()}",
                        city = label,
                        label = label,
                        url = url,
                        referer = "",
                        official = false
                    )
                    cameras.add(0, item)
                    saveCustomCamera(item)
                    rebuildCameraTabs()
                    selectCamera(0)
                }
            }
            .show()
    }

    private fun loadCustomCameras() {
        try {
            val raw = getSharedPreferences(PREFS_CAMERAS, Context.MODE_PRIVATE)
                .getString(KEY_CUSTOM_LIST, "[]") ?: "[]"
            val arr = JSONArray(raw)
            for (i in 0 until arr.length()) {
                val o = arr.optJSONObject(i) ?: continue
                val url = o.optString("url", "")
                if (url.isNotBlank()) {
                    cameras.add(
                        CamItem(
                            id = o.optString("id", "custom_$i"),
                            city = o.optString("city", "Özel"),
                            label = o.optString("label", "Özel Kamera"),
                            url = url,
                            referer = "",
                            official = false
                        )
                    )
                }
            }
        } catch (_: Exception) {
        }
    }

    private fun saveCustomCamera(item: CamItem) {
        try {
            val prefs = getSharedPreferences(PREFS_CAMERAS, Context.MODE_PRIVATE)
            val arr = JSONArray(prefs.getString(KEY_CUSTOM_LIST, "[]") ?: "[]")
            arr.put(
                JSONObject()
                    .put("id", item.id)
                    .put("city", item.city)
                    .put("label", item.label)
                    .put("url", item.url)
            )
            prefs.edit().putString(KEY_CUSTOM_LIST, arr.toString()).apply()
        } catch (_: Exception) {
        }
    }

    private fun buildPillButton(
        label: String,
        bgHex: String,
        textHex: String,
        onClick: () -> Unit
    ): TextView {
        val bg = GradientDrawable().apply {
            cornerRadius = dp(16).toFloat()
            setColor(Color.parseColor(bgHex))
            setStroke(dp(1), Color.parseColor("#2A3B5C"))
        }
        return TextView(this).apply {
            text = label
            textSize = 11f
            setTypeface(null, Typeface.BOLD)
            setTextColor(Color.parseColor(textHex))
            background = bg
            setPadding(dp(10), dp(6), dp(10), dp(6))
            setOnClickListener { onClick() }
        }
    }

    private fun dp(value: Int): Int {
        return (value * resources.displayMetrics.density).toInt()
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        if (customView != null) {
            fullscreenContainer?.removeAllViews()
            fullscreenContainer?.visibility = View.GONE
            customViewCallback?.onCustomViewHidden()
            customView = null
            return
        }
        if (webView?.canGoBack() == true) {
            webView?.goBack()
            return
        }
        super.onBackPressed()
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
