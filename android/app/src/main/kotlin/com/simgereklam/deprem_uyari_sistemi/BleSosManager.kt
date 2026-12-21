package com.simgereklam.deprem_uyari_sistemi

import android.Manifest
import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothManager
import android.bluetooth.le.AdvertiseCallback
import android.bluetooth.le.AdvertiseData
import android.bluetooth.le.AdvertiseSettings
import android.bluetooth.le.BluetoothLeAdvertiser
import android.bluetooth.le.BluetoothLeScanner
import android.bluetooth.le.ScanCallback
import android.bluetooth.le.ScanResult
import android.bluetooth.le.ScanSettings
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.ParcelUuid
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import kotlin.math.pow

/**
 * İnternetsiz Bluetooth Low Energy (BLE) Enkaz SOS Yayıncı ve Sinyal Radarı.
 * - GSM/İnternet kesik olsa bile çevredeki Anadolu Deprem Radarı cihazlarına SOS yayını yapar.
 * - Çevredeki SOS sinyallerini RSSI (dBm) gücü ve tahmini metre mesafesiyle tespit eder.
 */
class BleSosManager(private val context: Context) {

    companion object {
        private const val MANUFACTURER_ID = 0xDE9E
        private val SOS_SERVICE_UUID: ParcelUuid =
            ParcelUuid(UUID.fromString("0000DE9E-0000-1000-8000-00805F9B34FB"))
    }

    data class SosBeacon(
        val id: String,
        val label: String,
        val battery: Int,
        val bloodType: String,
        val rssi: Int,
        val distanceMeters: Double,
        val lastSeenMs: Long
    )

    @Volatile
    var isAdvertising: Boolean = false
        private set

    @Volatile
    var isScanning: Boolean = false
        private set

    private var advertiser: BluetoothLeAdvertiser? = null
    private var scanner: BluetoothLeScanner? = null
    private val discovered = ConcurrentHashMap<String, SosBeacon>()

    private val advertiseCallback = object : AdvertiseCallback() {
        override fun onStartSuccess(settingsInEffect: AdvertiseSettings?) {
            isAdvertising = true
        }

        override fun onStartFailure(errorCode: Int) {
            isAdvertising = false
        }
    }

    private val scanCallback = object : ScanCallback() {
        @SuppressLint("MissingPermission")
        override fun onScanResult(callbackType: Int, result: ScanResult?) {
            val res = result ?: return
            val record = res.scanRecord ?: return
            val manBytes = record.getManufacturerSpecificData(MANUFACTURER_ID)
            val hasService = record.serviceUuids?.contains(SOS_SERVICE_UUID) == true
            if (manBytes == null && !hasService) return

            val payload = manBytes?.toString(Charsets.UTF_8) ?: "SOS|?|?"
            val parts = payload.split("|")
            val battery = parts.getOrNull(1)?.toIntOrNull() ?: -1
            val blood = parts.getOrNull(2)?.ifBlank { "-" } ?: "-"
            val name = parts.getOrNull(3)?.ifBlank { "Enkaz SOS Sinyali" } ?: "Enkaz SOS Sinyali"

            val rssi = res.rssi
            val dist = estimateDistanceMeters(rssi)
            val addr = res.device?.address ?: "sos_${payload.hashCode()}"
            discovered[addr] = SosBeacon(
                id = addr,
                label = name,
                battery = battery,
                bloodType = blood,
                rssi = rssi,
                distanceMeters = dist,
                lastSeenMs = System.currentTimeMillis()
            )
        }

        override fun onScanFailed(errorCode: Int) {
            isScanning = false
        }
    }

    fun hasBluetoothPermissions(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            context.checkSelfPermission(Manifest.permission.BLUETOOTH_SCAN) == PackageManager.PERMISSION_GRANTED &&
                context.checkSelfPermission(Manifest.permission.BLUETOOTH_ADVERTISE) == PackageManager.PERMISSION_GRANTED
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            context.checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
    }

    fun isBluetoothEnabled(): Boolean {
        val bm = context.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
        val adapter: BluetoothAdapter? = bm?.adapter
        return adapter?.isEnabled == true
    }

    @SuppressLint("MissingPermission")
    fun startBroadcast(batteryPercent: Int, bloodType: String, shortLabel: String): Boolean {
        if (!hasBluetoothPermissions() || !isBluetoothEnabled()) return false
        val bm = context.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager ?: return false
        val adv = bm.adapter?.bluetoothLeAdvertiser ?: return false
        stopBroadcast()

        // 31 baytlık klasik BLE reklam paketine güvenle sığması için kısa UTF-8 yük
        val cleanBlood = bloodType.trim().take(5)
        val cleanName = shortLabel.trim().take(8)
        val payloadStr = "S|$batteryPercent|$cleanBlood|$cleanName"
        val payloadBytes = payloadStr.toByteArray(Charsets.UTF_8).take(18).toByteArray()

        val settings = AdvertiseSettings.Builder()
            .setAdvertiseMode(AdvertiseSettings.ADVERTISE_MODE_LOW_LATENCY)
            .setTxPowerLevel(AdvertiseSettings.ADVERTISE_TX_POWER_HIGH)
            .setConnectable(false)
            .build()

        val data = AdvertiseData.Builder()
            .setIncludeDeviceName(false)
            .addServiceUuid(SOS_SERVICE_UUID)
            .addManufacturerData(MANUFACTURER_ID, payloadBytes)
            .build()

        return try {
            advertiser = adv
            adv.startAdvertising(settings, data, advertiseCallback)
            isAdvertising = true
            true
        } catch (_: Exception) {
            isAdvertising = false
            false
        }
    }

    @SuppressLint("MissingPermission")
    fun stopBroadcast() {
        try {
            advertiser?.stopAdvertising(advertiseCallback)
        } catch (_: Exception) {
        }
        isAdvertising = false
    }

    @SuppressLint("MissingPermission")
    fun startScan(): Boolean {
        if (!hasBluetoothPermissions() || !isBluetoothEnabled()) return false
        val bm = context.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager ?: return false
        val sc = bm.adapter?.bluetoothLeScanner ?: return false
        stopScan()
        discovered.clear()

        val settings = ScanSettings.Builder()
            .setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY)
            .build()

        return try {
            scanner = sc
            sc.startScan(null, settings, scanCallback)
            isScanning = true
            true
        } catch (_: Exception) {
            isScanning = false
            false
        }
    }

    @SuppressLint("MissingPermission")
    fun stopScan() {
        try {
            scanner?.stopScan(scanCallback)
        } catch (_: Exception) {
        }
        isScanning = false
    }

    fun getBeaconsList(): List<Map<String, Any>> {
        val now = System.currentTimeMillis()
        // 25 saniyeden eski kaybolmuş sinyalleri temizle
        discovered.entries.removeIf { now - it.value.lastSeenMs > 25_000L }
        return discovered.values
            .sortedByDescending { it.rssi }
            .map { b ->
                mapOf(
                    "id" to b.id,
                    "label" to b.label,
                    "battery" to b.battery,
                    "bloodType" to b.bloodType,
                    "rssi" to b.rssi,
                    "distanceMeters" to b.distanceMeters
                )
            }
    }

    fun release() {
        stopBroadcast()
        stopScan()
        discovered.clear()
    }

    private fun estimateDistanceMeters(rssi: Int): Double {
        val txPower = -59.0
        val exponent = (txPower - rssi) / 22.0
        return 10.0.pow(exponent).coerceIn(0.5, 95.0)
    }
}
