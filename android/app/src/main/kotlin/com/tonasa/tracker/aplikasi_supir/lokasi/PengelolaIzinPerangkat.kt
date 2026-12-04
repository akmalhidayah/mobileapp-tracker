package com.tonasa.tracker.aplikasi_supir.lokasi

import android.Manifest
import android.app.Activity
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import androidx.core.location.LocationManagerCompat
import io.flutter.plugin.common.MethodChannel

class PengelolaIzinPerangkat(private val context: Context) {
    private val preferensi =
        context.applicationContext.getSharedPreferences(NAMA_PREF, Context.MODE_PRIVATE)

    private var permintaanAktif: MethodChannel.Result? = null
    private var langkahLatarMenunggu: Boolean = false

    fun statusSemua(): Map<String, Boolean> {
        return mapOf(
            "izinLokasi" to izinLokasiSepanjangWaktu(context),
            "notifikasi" to izinNotifikasiAktif(context),
            "optimasiBaterai" to optimasiBateraiDikecualikan(context),
            "mulaiOtomatis" to mulaiOtomatisSiap(),
            "gps" to gpsMenyala(context),
            "opsiPengembang" to opsiPengembangAktif(context),
        )
    }

    fun aturPengaturan(jenis: String, activity: Activity?, result: MethodChannel.Result) {
        when (jenis) {
            "izinLokasi" -> mintaIzinLokasi(activity, result)
            "notifikasi" -> mintaIzinNotifikasi(activity, result)
            "optimasiBaterai" -> bukaPengecualianBaterai(activity, result)
            "mulaiOtomatis" -> bukaAtauKonfirmasiAutostart(activity, result)
            "gps" -> {
                bukaIntentAman(activity, Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS))
                result.success(statusSemua())
            }
            "opsiPengembang" -> {
                bukaHalamanOpsiPengembang(activity, context)
                result.success(statusSemua())
            }
            "konfirmasiMulaiOtomatis" -> {
                preferensi.edit().putBoolean(KUNCI_AUTOSTART, true).apply()
                result.success(statusSemua())
            }
            else -> result.success(statusSemua())
        }
    }

    private fun mintaIzinLokasi(activity: Activity?, result: MethodChannel.Result) {
        if (izinLokasiSepanjangWaktu(context) || activity == null) {
            result.success(statusSemua())
            return
        }
        val punyaDasar = ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.ACCESS_FINE_LOCATION
        ) == PackageManager.PERMISSION_GRANTED

        if (!punyaDasar) {
            simpanCallback(result, lanjutLatar = Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q)
            ActivityCompat.requestPermissions(
                activity,
                arrayOf(
                    Manifest.permission.ACCESS_FINE_LOCATION,
                    Manifest.permission.ACCESS_COARSE_LOCATION,
                ),
                KODE_IZIN_LOKASI_DASAR
            )
            return
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val pernahDitolak = !ActivityCompat.shouldShowRequestPermissionRationale(
                activity,
                Manifest.permission.ACCESS_BACKGROUND_LOCATION
            ) && preferensi.getBoolean(KUNCI_PERNAH_MINTA_LATAR, false)

            if (pernahDitolak) {
                bukaDetailAplikasi(activity)
                result.success(statusSemua())
                return
            }
            preferensi.edit().putBoolean(KUNCI_PERNAH_MINTA_LATAR, true).apply()
            simpanCallback(result, lanjutLatar = false)
            ActivityCompat.requestPermissions(
                activity,
                arrayOf(Manifest.permission.ACCESS_BACKGROUND_LOCATION),
                KODE_IZIN_LOKASI_LATAR
            )
            return
        }

        result.success(statusSemua())
    }

    private fun mintaIzinNotifikasi(activity: Activity?, result: MethodChannel.Result) {
        if (izinNotifikasiAktif(context) || activity == null) {
            result.success(statusSemua())
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val belumDiberi = ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.POST_NOTIFICATIONS
            ) != PackageManager.PERMISSION_GRANTED
            if (belumDiberi && !preferensi.getBoolean(KUNCI_PERNAH_MINTA_NOTIF, false)) {
                preferensi.edit().putBoolean(KUNCI_PERNAH_MINTA_NOTIF, true).apply()
                simpanCallback(result, lanjutLatar = false)
                ActivityCompat.requestPermissions(
                    activity,
                    arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                    KODE_IZIN_NOTIFIKASI
                )
                return
            }
        }
        val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
            putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
        }
        if (!bukaIntentAman(activity, intent)) {
            bukaDetailAplikasi(activity)
        }
        result.success(statusSemua())
    }

    private fun bukaPengecualianBaterai(activity: Activity?, result: MethodChannel.Result) {
        if (!optimasiBateraiDikecualikan(context)) {
            val langsung = Intent(
                Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                Uri.parse("package:${context.packageName}")
            )
            if (!bukaIntentAman(activity, langsung)) {
                bukaIntentAman(activity, Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
            }
        }
        result.success(statusSemua())
    }

    private fun bukaAtauKonfirmasiAutostart(activity: Activity?, result: MethodChannel.Result) {
        val kandidat = daftarIntentAutostart()
        var terbuka = false
        for (intent in kandidat) {
            if (bukaIntentAman(activity, intent)) {
                terbuka = true
                break
            }
        }
        if (!terbuka) {
            bukaDetailAplikasi(activity)
        }
        preferensi.edit().putBoolean(KUNCI_AUTOSTART, true).apply()
        result.success(statusSemua())
    }

    fun tanganiHasilIzin(
        activity: Activity,
        requestCode: Int,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode != KODE_IZIN_LOKASI_DASAR &&
            requestCode != KODE_IZIN_LOKASI_LATAR &&
            requestCode != KODE_IZIN_NOTIFIKASI
        ) {
            return false
        }
        val diberikan = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
        if (requestCode == KODE_IZIN_LOKASI_DASAR &&
            diberikan &&
            langkahLatarMenunggu &&
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
            !izinLokasiSepanjangWaktu(context)
        ) {
            langkahLatarMenunggu = false
            preferensi.edit().putBoolean(KUNCI_PERNAH_MINTA_LATAR, true).apply()
            ActivityCompat.requestPermissions(
                activity,
                arrayOf(Manifest.permission.ACCESS_BACKGROUND_LOCATION),
                KODE_IZIN_LOKASI_LATAR
            )
            return true
        }
        langkahLatarMenunggu = false
        permintaanAktif?.success(statusSemua())
        permintaanAktif = null
        return true
    }

    fun resetSimulasiAutostart() {
        preferensi.edit().remove(KUNCI_AUTOSTART).apply()
    }

    private fun mulaiOtomatisSiap(): Boolean {
        if (preferensi.getBoolean(KUNCI_AUTOSTART, false)) return true
        val merek = Build.MANUFACTURER.lowercase()
        val merekKetat = listOf(
            "xiaomi", "redmi", "poco", "oppo", "realme", "vivo", "iqoo", "huawei", "honor", "asus"
        )
        return merekKetat.none { merek.contains(it) }
    }

    private fun simpanCallback(result: MethodChannel.Result, lanjutLatar: Boolean) {
        permintaanAktif?.success(statusSemua())
        permintaanAktif = result
        langkahLatarMenunggu = lanjutLatar
    }

    private fun bukaDetailAplikasi(activity: Activity?) {
        bukaIntentAman(
            activity,
            Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.parse("package:${context.packageName}")
            )
        )
    }

    private fun bukaIntentAman(activity: Activity?, intent: Intent): Boolean {
        return try {
            if (activity != null) {
                activity.startActivity(intent)
            } else {
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                context.startActivity(intent)
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun daftarIntentAutostart(): List<Intent> = listOf(
        Intent().setComponent(
            ComponentName(
                "com.miui.securitycenter",
                "com.miui.permcenter.autostart.AutoStartManagementActivity"
            )
        ),
        Intent().setComponent(
            ComponentName(
                "com.coloros.safecenter",
                "com.coloros.safecenter.permission.startup.StartupAppListActivity"
            )
        ),
        Intent().setComponent(
            ComponentName(
                "com.oppo.safe",
                "com.oppo.safe.permission.startup.StartupAppListActivity"
            )
        ),
        Intent().setComponent(
            ComponentName(
                "com.vivo.permissionmanager",
                "com.vivo.permissionmanager.activity.BgStartUpManagerActivity"
            )
        ),
        Intent().setComponent(
            ComponentName(
                "com.huawei.systemmanager",
                "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity"
            )
        ),
    )

    companion object {
        private const val NAMA_PREF = "tracker_tonasa_perangkat"
        private const val KUNCI_AUTOSTART = "mulai_otomatis_dikonfirmasi"
        private const val KUNCI_PERNAH_MINTA_LATAR = "pernah_minta_lokasi_latar"
        private const val KUNCI_PERNAH_MINTA_NOTIF = "pernah_minta_notifikasi"

        private const val KODE_IZIN_LOKASI_DASAR = 4101
        private const val KODE_IZIN_LOKASI_LATAR = 4102
        private const val KODE_IZIN_NOTIFIKASI = 4103

        fun izinLokasiDasar(context: Context): Boolean {
            return ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.ACCESS_FINE_LOCATION
            ) == PackageManager.PERMISSION_GRANTED
        }

        fun izinLokasiSepanjangWaktu(context: Context): Boolean {
            if (!izinLokasiDasar(context)) return false
            return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                ContextCompat.checkSelfPermission(
                    context,
                    Manifest.permission.ACCESS_BACKGROUND_LOCATION
                ) == PackageManager.PERMISSION_GRANTED
            } else {
                true
            }
        }

        fun izinNotifikasiAktif(context: Context): Boolean {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                val diizinkan = ContextCompat.checkSelfPermission(
                    context,
                    Manifest.permission.POST_NOTIFICATIONS
                ) == PackageManager.PERMISSION_GRANTED
                if (!diizinkan) return false
            }
            return NotificationManagerCompat.from(context).areNotificationsEnabled()
        }

        fun optimasiBateraiDikecualikan(context: Context): Boolean {
            val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return false
            return pm.isIgnoringBatteryOptimizations(context.packageName)
        }

        fun gpsMenyala(context: Context): Boolean {
            val lm = context.getSystemService(Context.LOCATION_SERVICE) as? LocationManager ?: return false
            return LocationManagerCompat.isLocationEnabled(lm) &&
                (lm.isProviderEnabled(LocationManager.GPS_PROVIDER) ||
                    lm.isProviderEnabled(LocationManager.NETWORK_PROVIDER))
        }

        fun opsiPengembangAktif(context: Context): Boolean {
            return runCatching {
                Settings.Global.getInt(
                    context.contentResolver,
                    Settings.Global.DEVELOPMENT_SETTINGS_ENABLED,
                    0
                ) != 0
            }.getOrDefault(false)
        }

        fun aplikasiDebuggable(context: Context): Boolean {
            return (context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0
        }

        fun wajibBlokirOpsiPengembang(context: Context): Boolean {
            if (aplikasiDebuggable(context)) return false
            return opsiPengembangAktif(context)
        }

        fun bukaHalamanOpsiPengembang(activity: Activity?, context: Context) {
            val kandidat = listOf(
                Intent(Settings.ACTION_APPLICATION_DEVELOPMENT_SETTINGS),
                Intent(Settings.ACTION_SETTINGS),
            )
            for (intent in kandidat) {
                val berhasil = try {
                    if (activity != null) {
                        activity.startActivity(intent)
                    } else {
                        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        context.startActivity(intent)
                    }
                    true
                } catch (_: Exception) {
                    false
                }
                if (berhasil) break
            }
        }

        fun bukaUrlUnduhanAman(activity: Activity?, context: Context, urlMentah: String): Boolean {
            val uri = runCatching { Uri.parse(urlMentah.trim()) }.getOrNull() ?: return false
            val skema = uri.scheme?.lowercase() ?: return false
            val skemaAman = skema == "https" || (skema == "http" && aplikasiDebuggable(context))
            if (!skemaAman || uri.host.isNullOrBlank()) return false

            val intent = Intent(Intent.ACTION_VIEW, uri).apply {
                addCategory(Intent.CATEGORY_BROWSABLE)
            }
            return try {
                if (activity != null) {
                    activity.startActivity(intent)
                } else {
                    intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    context.startActivity(intent)
                }
                true
            } catch (_: Exception) {
                false
            }
        }

        fun perangkatEmulator(): Boolean {
            val fp = Build.FINGERPRINT.lowercase()
            val model = Build.MODEL.lowercase()
            val produk = Build.PRODUCT.lowercase()
            return fp.startsWith("generic") ||
                fp.contains("emulator") ||
                model.contains("sdk_gphone") ||
                model.contains("emulator") ||
                model.contains("android sdk built for") ||
                produk.contains("sdk")
        }

        fun lokasiDariMockProvider(context: Context, lokasi: Location): Boolean {
            val mock = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                lokasi.isMock
            } else {
                @Suppress("DEPRECATION")
                lokasi.isFromMockProvider
            }
            if (!mock) return false
            if (aplikasiDebuggable(context) && perangkatEmulator()) return false
            return true
        }

        @Suppress("MissingPermission")
        fun lokasiTerakhirAman(context: Context): Map<String, Double>? {
            val izinFine = ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.ACCESS_FINE_LOCATION
            ) == PackageManager.PERMISSION_GRANTED
            val izinCoarse = ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.ACCESS_COARSE_LOCATION
            ) == PackageManager.PERMISSION_GRANTED
            if (!izinFine && !izinCoarse) return null

            val lm = context.getSystemService(Context.LOCATION_SERVICE) as? LocationManager ?: return null
            val penyedia = listOf(
                LocationManager.GPS_PROVIDER,
                LocationManager.NETWORK_PROVIDER,
                LocationManager.PASSIVE_PROVIDER,
            )
            var terbaik: Location? = null
            for (nama in penyedia) {
                val lok = runCatching { lm.getLastKnownLocation(nama) }.getOrNull() ?: continue
                if (lokasiDariMockProvider(context, lok)) continue
                if (terbaik == null || lok.time > terbaik.time) {
                    terbaik = lok
                }
            }
            val hasil = terbaik ?: return null
            if (!hasil.latitude.isFinite() || !hasil.longitude.isFinite()) return null
            // Bulatkan ke ~1,1 km (2 desimal) khusus untuk prakiraan cuaca lokal tanpa merekam jejak presisi.
            val latBulat = kotlin.math.round(hasil.latitude * 100.0) / 100.0
            val lonBulat = kotlin.math.round(hasil.longitude * 100.0) / 100.0
            return mapOf("lat" to latBulat, "lon" to lonBulat)
        }
    }
}
