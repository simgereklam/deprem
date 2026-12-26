package com.simgereklam.deprem_uyari_sistemi

import android.util.Base64
import org.json.JSONObject
import java.io.BufferedInputStream
import java.io.ByteArrayOutputStream
import java.io.OutputStream
import java.security.SecureRandom
import java.text.SimpleDateFormat
import java.util.Locale
import java.util.TimeZone
import javax.net.ssl.SSLSocket
import javax.net.ssl.SSLSocketFactory
import kotlin.concurrent.thread

/**
 * 7/24 Arka Plan Servisi için dış kütüphanesiz, saf Kotlin RFC-6455 TLS WebSocket istemcisi.
 * Ekran kilitliyken bile EMSC SeismicPortal canlı akışına sürekli bağlı kalır (0 sn gecikme).
 */
class EmscBackgroundWebSocket(
    private val onEarthquake: (
        id: String,
        title: String,
        mag: Double,
        depthKm: Double,
        lat: Double,
        lon: Double,
        eventMs: Long
    ) -> Unit
) {
    companion object {
        private const val HOST = "www.seismicportal.eu"
        private const val PORT = 443
        private const val PATH = "/standing_order/websocket"
    }

    @Volatile
    private var running = false

    @Volatile
    var isConnected: Boolean = false
        private set

    private var workerThread: Thread? = null
    private var activeSocket: SSLSocket? = null

    fun start() {
        if (running) return
        running = true
        workerThread = thread(start = true, isDaemon = true, name = "EmscBgWebSocket") {
            var retrySec = 5L
            while (running && !Thread.currentThread().isInterrupted) {
                try {
                    connectAndReadLoop()
                    retrySec = 5L
                } catch (_: Exception) {
                } finally {
                    isConnected = false
                    closeSocketQuietly()
                }
                if (!running) break
                try {
                    Thread.sleep(retrySec * 1000L)
                } catch (_: InterruptedException) {
                    break
                }
                retrySec = (retrySec * 2L).coerceAtMost(45L)
            }
        }
    }

    fun stop() {
        running = false
        isConnected = false
        closeSocketQuietly()
        workerThread?.interrupt()
        workerThread = null
    }

    private fun closeSocketQuietly() {
        try {
            activeSocket?.close()
        } catch (_: Exception) {
        }
        activeSocket = null
    }

    private fun connectAndReadLoop() {
        val factory = SSLSocketFactory.getDefault() as SSLSocketFactory
        val socket = (factory.createSocket(HOST, PORT) as SSLSocket).apply {
            soTimeout = 75_000
            startHandshake()
        }
        activeSocket = socket

        val keyBytes = ByteArray(16)
        SecureRandom().nextBytes(keyBytes)
        val wsKey = Base64.encodeToString(keyBytes, Base64.NO_WRAP)

        val out = socket.outputStream
        val handshake = "GET $PATH HTTP/1.1\r\n" +
            "Host: $HOST\r\n" +
            "Upgrade: websocket\r\n" +
            "Connection: Upgrade\r\n" +
            "Sec-WebSocket-Key: $wsKey\r\n" +
            "Sec-WebSocket-Version: 13\r\n" +
            "User-Agent: AnadoluDepremRadari/6.0\r\n\r\n"
        out.write(handshake.toByteArray(Charsets.US_ASCII))
        out.flush()

        val input = BufferedInputStream(socket.inputStream)
        val statusLine = readAsciiLine(input) ?: return
        if (!statusLine.contains("101")) return

        // HTTP başlık sonunu (\r\n\r\n) oku
        while (true) {
            val line = readAsciiLine(input) ?: return
            if (line.isEmpty()) break
        }

        isConnected = true
        val messageBuffer = ByteArrayOutputStream()

        while (running && !socket.isClosed) {
            val b0 = input.read()
            if (b0 == -1) break
            val b1 = input.read()
            if (b1 == -1) break

            val fin = (b0 and 0x80) != 0
            val opcode = b0 and 0x0F
            val masked = (b1 and 0x80) != 0
            var payloadLen = (b1 and 0x7F).toLong()

            if (payloadLen == 126L) {
                val h = input.read()
                val l = input.read()
                if (h == -1 || l == -1) break
                payloadLen = ((h shl 8) or l).toLong()
            } else if (payloadLen == 127L) {
                var len = 0L
                for (i in 0 until 8) {
                    val v = input.read()
                    if (v == -1) return
                    len = (len shl 8) or (v.toLong() and 0xFFL)
                }
                payloadLen = len
            }

            // Aşırı büyük çerçevelere karşı koruma (256 KB üstü atlanır)
            if (payloadLen < 0L || payloadLen > 262_144L) break

            val maskKey = if (masked) {
                ByteArray(4).also { if (!readFully(input, it)) return }
            } else null

            val payload = ByteArray(payloadLen.toInt())
            if (payload.isNotEmpty() && !readFully(input, payload)) break

            if (maskKey != null) {
                for (i in payload.indices) {
                    payload[i] = (payload[i].toInt() xor maskKey[i % 4].toInt()).toByte()
                }
            }

            when (opcode) {
                0x8 -> break // Close
                0x9 -> sendPong(out, payload) // Ping -> Pong
                0xA -> Unit // Pong
                0x1, 0x0 -> { // Text / Continuation
                    messageBuffer.write(payload)
                    if (fin) {
                        val text = messageBuffer.toString("UTF-8")
                        messageBuffer.reset()
                        handleIncomingJson(text)
                    }
                }
            }
        }
    }

    private fun sendPong(out: OutputStream, payload: ByteArray) {
        try {
            val len = payload.size.coerceAtMost(125)
            val mask = ByteArray(4)
            SecureRandom().nextBytes(mask)
            out.write(0x8A) // FIN + Pong
            out.write(0x80 or len) // Masked + len
            out.write(mask)
            for (i in 0 until len) {
                out.write(payload[i].toInt() xor mask[i % 4].toInt())
            }
            out.flush()
        } catch (_: Exception) {
        }
    }

    private fun handleIncomingJson(raw: String) {
        try {
            val root = JSONObject(raw)
            val data = root.optJSONObject("data") ?: return
            val props = data.optJSONObject("properties") ?: return
            val lat = props.optDouble("lat", Double.NaN)
            val lon = props.optDouble("lon", Double.NaN)
            val mag = props.optDouble("mag", Double.NaN)
            if (lat.isNaN() || lon.isNaN() || mag.isNaN()) return

            // Yalnızca Türkiye sınırları içindeki depremler
            if (lat < 35.80 || lat > 42.15 || lon < 25.65 || lon > 44.85) return
            if (lat < 36.45 && lon > 31.80 && lon < 35.50) return
            if (lat < 37.00 && lon > 42.30) return
            if (lat > 41.35 && lon > 41.60) return
            if (lat > 41.95 && lon < 28.00) return

            val depth = props.optDouble("depth", 7.0)
            val rawId = data.optString("id", props.optString("unid", "")).trim()
            if (rawId.isEmpty()) return
            val region = props.optString("flynn_region", "Türkiye (EMSC Canlı)").trim()
            val upper = region.uppercase(Locale.US)
            if (!upper.contains("TURKEY") && !upper.contains("TÜRKİYE")) {
                val foreign = listOf("GREECE", "CRETE", "DODECANESE", "CYPRUS", "SYRIA", "IRAQ", "IRAN", "ARMENIA", "GEORGIA", "BULGARIA")
                if (foreign.any { upper.contains(it) }) return
            }
            val rawTime = props.optString("time", "").take(19)
            val sdf = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss", Locale.US).apply {
                timeZone = TimeZone.getTimeZone("UTC")
            }
            val eventMs = try {
                sdf.parse(rawTime)?.time ?: System.currentTimeMillis()
            } catch (_: Exception) {
                System.currentTimeMillis()
            }
            onEarthquake("emsc_$rawId", region, mag, depth, lat, lon, eventMs)
        } catch (_: Exception) {
        }
    }

    private fun readAsciiLine(input: BufferedInputStream): String? {
        val sb = StringBuilder()
        while (true) {
            val c = input.read()
            if (c == -1) return null
            if (c == '\n'.code) {
                if (sb.isNotEmpty() && sb[sb.length - 1] == '\r') {
                    sb.deleteCharAt(sb.length - 1)
                }
                return sb.toString()
            }
            sb.append(c.toChar())
            if (sb.length > 4096) return null
        }
    }

    private fun readFully(input: BufferedInputStream, buffer: ByteArray): Boolean {
        var offset = 0
        while (offset < buffer.size) {
            val read = input.read(buffer, offset, buffer.size - offset)
            if (read == -1) return false
            offset += read
        }
        return true
    }
}
