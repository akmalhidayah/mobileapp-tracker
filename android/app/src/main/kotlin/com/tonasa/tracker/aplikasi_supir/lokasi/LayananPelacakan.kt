package com.tonasa.tracker.aplikasi_supir.lokasi

import android.annotation.SuppressLint
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.os.BatteryManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import com.tonasa.tracker.aplikasi_supir.MainActivity
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

class LayananPelacakan : Service() {
    private val handlerUtama = Handler(Looper.getMainLooper())
    private val eksekutorIo = Executors.newSingleThreadExecutor()
    private val sedangSinkron = AtomicBoolean(false)
    private val perluSinkronUlang = AtomicBoolean(false)

    private lateinit var penyimpanan: PenyimpananPelacakanSqlite
    private lateinit var locationManager: LocationManager
    private var connectivityManager: ConnectivityManager? = null
    private var mesinGeofence: MesinGeofenceNative? = null
    private var pemanduSuara: PemanduSuaraNative? = null

    private var listenerAktif = false
    private var sesiSudahDisapaId: String? = null
    private var callbackJaringanAktif = false
    private var intervalListenerMs = 0L
    private var waktuTitikTerakhirMs = 0L
    private var waktuFixGpsMurniMs = 0L
    private var diamSejakMs: Long? = null
    private var latTerakhirRekam: Double? = null
    private var lonTerakhirRekam: Double? = null
    private var arahTerakhirRekam: Double = 0.0
    private var jadwalUploadBerikutnyaMs = 0L
    private var jedaBackoffDetik = 0
    private var gpsAktifTerakhir = true
    private var izinLokasiTerakhir = true
    private var opsiPengembangTerakhir = false
    private var lokasiPalsuAktif = false
    private var bateraiPersen = 100
    private var sedangDicas = true
    private var bateraiRendahTercatat = false
    private var gagalKirimTerakhir = false

    private val pendengarLokasi = LocationListener { lokasi ->
        tanganiLokasiBaru(lokasi)
    }

    private val callbackJaringan = object : ConnectivityManager.NetworkCallback() {
        override fun onAvailable(network: Network) {
            handlerUtama.post {
                if (penyimpanan.adaSesiPerluSinkronDenganToken(this@LayananPelacakan)) {
                    jedaBackoffDetik = 0
                    picuSinkronisasiSekarang()
                }
            }
        }

        override fun onCapabilitiesChanged(network: Network, capabilities: NetworkCapabilities) {
            if (capabilities.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)) {
                handlerUtama.post {
                    if (penyimpanan.adaSesiPerluSinkronDenganToken(this@LayananPelacakan)) {
                        picuSinkronisasiSekarang()
                    }
                }
            }
        }
    }

    private val penerimaKondisiPerangkat = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            when (intent.action) {
                LocationManager.PROVIDERS_CHANGED_ACTION -> periksaKondisiGpsDanIzin(picuKirim = true)
                Intent.ACTION_BATTERY_CHANGED -> perbaruiStatusBaterai(intent, picuKirim = true)
            }
        }
    }

    private val detakPerDetik = object : Runnable {
        override fun run() {
            val sekarang = System.currentTimeMillis()
            val sesi = penyimpanan.ambilSesiAktif()
            if (sesi == null) {
                // Tidak ada perekaman aktif: cek apakah masih ada antrean / akhir shift offline yang perlu disinkronkan.
                if (penyimpanan.adaSesiPerluSinkronDenganToken(this@LayananPelacakan)) {
                    if (sekarang >= jadwalUploadBerikutnyaMs) {
                        picuSinkronisasiSekarang()
                    }
                    handlerUtama.postDelayed(this, 5000L)
                } else if (!sedangSinkron.get()) {
                    hentikanDiriAman()
                }
                return
            }

            if (!periksaKondisiGpsDanIzin(picuKirim = true)) return

            val durasiMs = sekarang - sesi.mulaiMs
            if (durasiMs >= BATAS_16_JAM_MS) {
                penyimpanan.tandaiSelesai(
                    sessionId = sesi.sessionId,
                    selesaiMs = sesi.mulaiMs + BATAS_16_JAM_MS,
                    otomatis = true,
                )
                lepasListenerLokasi()
                hapusNotifikasiArea()
                hapusNotifikasiKeamanan()
                perbaruiNotifikasiSinkronisasiAkhir(sesi.nomorTruk)
                kirimNotifikasi(
                    judul = "Sesi berakhir otomatis (16 jam)",
                    isi = "Pelacakan ${sesi.nomorTruk} dihentikan otomatis untuk menjaga privasi di luar jam kerja.",
                )
                pemanduSuara?.ucapkan(
                    teks = "Sesi kerja dihentikan otomatis karena mencapai batas enam belas jam.",
                    topik = "batas_16_jam",
                    darurat = true,
                )
                pancarkanStatusKeFlutter()
                picuSinkronisasiSekarang()
                handlerUtama.postDelayed(this, 5000L)
                return
            }

            if (durasiMs >= PENGINGAT_12_JAM_MS && !sesi.pengingat12Jam) {
                penyimpanan.perbaruiStatusLokal(
                    sessionId = sesi.sessionId,
                    status = sesi.statusPerjalanan,
                    ritase = sesi.ritase,
                    perluDicek = sesi.perluDicek,
                    pengingat12Jam = true,
                )
                kirimNotifikasi(
                    judul = "Pengingat sesi 12 jam",
                    isi = "Sesi ${sesi.nomorTruk} sudah berjalan 12 jam. Jangan lupa tekan Selesai sesi setelah parkir.",
                )
                pemanduSuara?.ucapkan(
                    teks = "Sesi kerja sudah berjalan dua belas jam. Jangan lupa selesaikan sesi setelah parkir.",
                    topik = "ingat_12_jam",
                )
            }

            if (sekarang >= jadwalUploadBerikutnyaMs) {
                picuSinkronisasiSekarang()
            } else {
                pancarkanStatusKeFlutter()
            }

            handlerUtama.postDelayed(this, 1000L)
        }
    }

    override fun onCreate() {
        super.onCreate()
        instansAktif = this
        penyimpanan = PenyimpananPelacakanSqlite.ambil(this)
        locationManager = getSystemService(Context.LOCATION_SERVICE) as LocationManager
        connectivityManager = getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
        pemanduSuara = PemanduSuaraNative(this)
        buatKanalNotifikasi()
        pasangCallbackJaringan()

        val filter = IntentFilter().apply {
            addAction(LocationManager.PROVIDERS_CHANGED_ACTION)
            addAction(Intent.ACTION_BATTERY_CHANGED)
        }
        ContextCompat.registerReceiver(
            this,
            penerimaKondisiPerangkat,
            filter,
            ContextCompat.RECEIVER_NOT_EXPORTED,
        )
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            AKSI_SELESAI -> {
                val sesi = penyimpanan.ambilSesiAktif()
                if (sesi != null) {
                    penyimpanan.tandaiSelesai(sesi.sessionId, System.currentTimeMillis(), otomatis = false)
                    perbaruiNotifikasiSinkronisasiAkhir(sesi.nomorTruk)
                }
                // Hentikan perekaman lokasi langsung saat itu juga.
                lokasiPalsuAktif = false
                sesiSudahDisapaId = null
                lepasListenerLokasi()
                hapusNotifikasiArea()
                hapusNotifikasiKeamanan()
                pemanduSuara?.ucapkan(
                    teks = "Sesi kerja selesai. Perekaman lokasi dihentikan.",
                    topik = "selesai_sesi",
                    darurat = true,
                )
                pancarkanStatusKeFlutter()
                jedaBackoffDetik = 0
                picuSinkronisasiSekarang()
                handlerUtama.removeCallbacks(detakPerDetik)
                handlerUtama.postDelayed(detakPerDetik, 5000L)
                return START_STICKY
            }
            AKSI_KIRIM_SEKARANG -> {
                jedaBackoffDetik = 0
                picuSinkronisasiSekarang()
                handlerUtama.removeCallbacks(detakPerDetik)
                handlerUtama.post(detakPerDetik)
                return START_STICKY
            }
            AKSI_LAPOR_KENDALA -> {
                val jenis = intent.getStringExtra("jenis") ?: ""
                val ucapan = when (jenis) {
                    "issue_resolved" -> "Status kembali normal. Hati-hati melanjutkan perjalanan."
                    "driver_rest" -> "Status istirahat dikirim ke pusat pantau."
                    else -> "Laporan kendala dikirim ke pusat pantau. Utamakan keselamatan."
                }
                pemanduSuara?.ucapkan(teks = ucapan, topik = "kendala_lapangan")
                jedaBackoffDetik = 0
                pancarkanStatusKeFlutter()
                picuSinkronisasiSekarang()
                if (penyimpanan.ambilSesiAktif() != null) {
                    handlerUtama.removeCallbacks(detakPerDetik)
                    handlerUtama.post(detakPerDetik)
                }
                return START_STICKY
            }
            AKSI_PELANGGARAN_KEAMANAN -> {
                val jenis = intent.getStringExtra("jenis") ?: "dev_options_on"
                val nomorTrukExtra = intent.getStringExtra("nomorTruk") ?: "armada"
                val sesiAktif = penyimpanan.ambilSesiAktif()
                if (sesiAktif != null) {
                    hentikanPaksaKarenaPelanggaran(
                        sesi = sesiAktif,
                        jenisKejadian = jenis,
                        judulNotif = "Sesi Dihentikan Paksa!",
                        isiNotif = "Opsi Pengembang diaktifkan. Sesi kerja ${sesiAktif.nomorTruk} ditutup otomatis dan dilaporkan ke Admin.",
                    )
                } else {
                    lepasListenerLokasi()
                    hapusNotifikasiArea()
                    kirimNotifikasi(
                        judul = "Sesi Dihentikan Paksa!",
                        isi = "Opsi Pengembang diaktifkan. Sesi kerja $nomorTrukExtra ditutup otomatis dan dilaporkan ke Admin.",
                        id = ID_NOTIFIKASI_KEAMANAN,
                    )
                    pemanduSuara?.ucapkan(
                        teks = "Pelanggaran keamanan terdeteksi. Sesi kerja dihentikan.",
                        topik = "keamanan",
                        darurat = true,
                    )
                    jedaBackoffDetik = 0
                    pancarkanStatusKeFlutter()
                    picuSinkronisasiSekarang()
                    handlerUtama.removeCallbacks(detakPerDetik)
                    handlerUtama.postDelayed(detakPerDetik, 5000L)
                }
                return START_STICKY
            }
        }

        val sesi = penyimpanan.ambilSesiAktif()
        if (sesi == null) {
            if (penyimpanan.adaSesiPerluSinkronDenganToken(this)) {
                picuSinkronisasiSekarang()
                handlerUtama.removeCallbacks(detakPerDetik)
                handlerUtama.postDelayed(detakPerDetik, 5000L)
                return START_STICKY
            }
            hentikanDiriAman()
            return START_NOT_STICKY
        }

        mulaiModeForeground(sesi.nomorTruk)
        val lokasiTerakhir = penyimpanan.ambilTitikJejak(sesi.sessionId)
            .lastOrNull { MesinGeofenceNative.titikLayak(it.akurasi, it.kecepatan) }
        if (latTerakhirRekam == null && lokasiTerakhir != null) {
            latTerakhirRekam = lokasiTerakhir.lat
            lonTerakhirRekam = lokasiTerakhir.lon
            arahTerakhirRekam = lokasiTerakhir.arah
        }
        mesinGeofence = MesinGeofenceNative(
            poligonMuatJson = sesi.poligonMuatJson,
            poligonBongkarJson = sesi.poligonBongkarJson,
            durasiMuatDetik = sesi.durasiMuatDetik,
            durasiBongkarDetik = sesi.durasiBongkarDetik,
            statusAwal = sesi.statusPerjalanan,
            ritaseAwal = sesi.ritase,
            perluDicekAwal = sesi.perluDicek,
            lokasiAwalArea = lokasiTerakhir?.let { it.lat to it.lon },
            areaOperasiJson = sesi.areaOperasiJson,
        )
        izinLokasiTerakhir = PengelolaIzinPerangkat.izinLokasiDasar(this)
        opsiPengembangTerakhir = PengelolaIzinPerangkat.opsiPengembangAktif(this)
        lokasiPalsuAktif = false
        if (PengelolaIzinPerangkat.wajibBlokirOpsiPengembang(this)) {
            hentikanPaksaKarenaPelanggaran(
                sesi = sesi,
                jenisKejadian = "dev_options_on",
                judulNotif = "Sesi Dihentikan Paksa!",
                isiNotif = "Opsi Pengembang terdeteksi aktif. Sesi kerja ${sesi.nomorTruk} ditutup otomatis dan dilaporkan ke Admin.",
            )
            return START_STICKY
        }
        jadwalUploadBerikutnyaMs = System.currentTimeMillis() + sesi.uploadDetik * 1000L
        if (sesiSudahDisapaId != sesi.sessionId) {
            // Pemeriksaan pertama juga harus mendeteksi GPS yang sudah mati saat layanan pulih.
            gpsAktifTerakhir = true
            bateraiRendahTercatat = false
            if (intent?.action == AKSI_MULAI && sesi.seqBerikutnya == 0) {
                pemanduSuara?.ucapkan(
                    teks = "Sesi kerja dimulai. Utamakan keselamatan berkendara.",
                    topik = "mulai_sesi",
                )
            }
            sesiSudahDisapaId = sesi.sessionId
        }

        bacaBateraiAwal()
        pasangListenerLokasi(sesi.rekamBergerakDetik * 1000L, rekamLokasiTerakhirSegera = sesi.seqBerikutnya == 0)
        handlerUtama.removeCallbacks(detakPerDetik)
        handlerUtama.post(detakPerDetik)
        pancarkanStatusKeFlutter()
        return START_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        instansAktif = null
        handlerUtama.removeCallbacksAndMessages(null)
        lepasListenerLokasi()
        lepasCallbackJaringan()
        try {
            unregisterReceiver(penerimaKondisiPerangkat)
        } catch (_: Exception) {
        }
        pemanduSuara?.tutup()
        pemanduSuara = null
        eksekutorIo.shutdown()
        super.onDestroy()
    }

    private fun pasangCallbackJaringan() {
        if (callbackJaringanAktif) return
        val cm = connectivityManager ?: return
        runCatching {
            val req = NetworkRequest.Builder()
                .addCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
                .build()
            cm.registerNetworkCallback(req, callbackJaringan)
            callbackJaringanAktif = true
        }
    }

    private fun lepasCallbackJaringan() {
        if (!callbackJaringanAktif) return
        runCatching { connectivityManager?.unregisterNetworkCallback(callbackJaringan) }
        callbackJaringanAktif = false
    }

    private fun mulaiModeForeground(nomorTruk: String) {
        val notifikasi = bangunNotifikasi(
            judul = "Pelacakan shift aktif",
            isi = "$nomorTruk · Lokasi direkam selama sesi kerja",
        )
        val tipe = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION
        } else {
            0
        }
        ServiceCompat.startForeground(this, ID_NOTIFIKASI_UTAMA, notifikasi, tipe)
    }

    private fun perbaruiNotifikasiSinkronisasiAkhir(nomorTruk: String) {
        runCatching {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.notify(
                ID_NOTIFIKASI_UTAMA,
                bangunNotifikasi(
                    judul = "Menyinkronkan akhir shift",
                    isi = "$nomorTruk · Perekaman lokasi berhenti, menunggu konfirmasi server",
                )
            )
        }
    }

    @SuppressLint("MissingPermission")
    private fun pasangListenerLokasi(intervalMs: Long, rekamLokasiTerakhirSegera: Boolean) {
        if (!PengelolaIzinPerangkat.izinLokasiDasar(this)) {
            lepasListenerLokasi()
            return
        }
        if (listenerAktif && intervalListenerMs == intervalMs) return

        lepasListenerLokasi()
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                locationManager.allProviders.contains(LocationManager.FUSED_PROVIDER)
            ) {
                locationManager.requestLocationUpdates(
                    LocationManager.FUSED_PROVIDER,
                    intervalMs,
                    0f,
                    pendengarLokasi,
                    Looper.getMainLooper(),
                )
            }
            if (locationManager.allProviders.contains(LocationManager.GPS_PROVIDER)) {
                locationManager.requestLocationUpdates(
                    LocationManager.GPS_PROVIDER,
                    intervalMs,
                    0f,
                    pendengarLokasi,
                    Looper.getMainLooper(),
                )
            }
            if (locationManager.allProviders.contains(LocationManager.NETWORK_PROVIDER)) {
                locationManager.requestLocationUpdates(
                    LocationManager.NETWORK_PROVIDER,
                    intervalMs,
                    0f,
                    pendengarLokasi,
                    Looper.getMainLooper(),
                )
            }
            listenerAktif = true
            intervalListenerMs = intervalMs

            if (rekamLokasiTerakhirSegera) {
                val terakhir = ambilLokasiTerakhirSegar()
                if (terakhir != null) {
                    tanganiLokasiBaru(terakhir, paksaRekamAwal = true)
                }
            }
        } catch (_: SecurityException) {
            listenerAktif = false
        }
    }

    @SuppressLint("MissingPermission")
    private fun ambilLokasiTerakhirSegar(): Location? {
        val sekarang = System.currentTimeMillis()
        val kandidat = buildList {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                runCatching { locationManager.getLastKnownLocation(LocationManager.FUSED_PROVIDER) }
                    .getOrNull()?.let(::add)
            }
            runCatching { locationManager.getLastKnownLocation(LocationManager.GPS_PROVIDER) }
                .getOrNull()?.let(::add)
            runCatching { locationManager.getLastKnownLocation(LocationManager.NETWORK_PROVIDER) }
                .getOrNull()?.let(::add)
        }.filter {
            sekarang - it.time <= 120_000L &&
                !PengelolaIzinPerangkat.lokasiDariMockProvider(this, it)
        }
        return kandidat.minByOrNull { it.accuracy }
    }

    private fun lepasListenerLokasi() {
        if (!listenerAktif) return
        runCatching { locationManager.removeUpdates(pendengarLokasi) }
        listenerAktif = false
        intervalListenerMs = 0L
    }

    private fun tanganiLokasiBaru(lokasi: Location, paksaRekamAwal: Boolean = false) {
        val sesi = penyimpanan.ambilSesiAktif() ?: return
        val sekarang = System.currentTimeMillis()
        if (PengelolaIzinPerangkat.lokasiDariMockProvider(this, lokasi)) {
            hentikanPaksaKarenaPelanggaran(
                sesi = sesi,
                jenisKejadian = "mock_location",
                judulNotif = "Sesi Dihentikan — Lokasi Palsu!",
                isiNotif = "Aplikasi Fake GPS terdeteksi. Sesi kerja ${sesi.nomorTruk} ditutup otomatis dan dilaporkan ke Admin.",
            )
            return
        }
        if (lokasi.provider == LocationManager.GPS_PROVIDER) {
            waktuFixGpsMurniMs = sekarang
        } else if (lokasi.provider == LocationManager.NETWORK_PROVIDER &&
            waktuFixGpsMurniMs > 0L &&
            (sekarang - waktuFixGpsMurniMs) < 45_000L &&
            lokasi.accuracy > 40f
        ) {
            return
        }
        val waktuGpsMs = if (lokasi.time > 0L) lokasi.time else sekarang

        val kecepatan = if (lokasi.hasSpeed()) lokasi.speed.toDouble() else 0.0
        val berpindah = if (latTerakhirRekam != null && lonTerakhirRekam != null) {
            val jarak = FloatArray(1)
            Location.distanceBetween(
                latTerakhirRekam!!,
                lonTerakhirRekam!!,
                lokasi.latitude,
                lokasi.longitude,
                jarak,
            )
            jarak[0] >= 8f
        } else {
            true
        }
        if (kecepatan <= 0.8 && !berpindah) {
            if (diamSejakMs == null) diamSejakMs = sekarang
        } else {
            diamSejakMs = null
        }

        val sedangDiZona = mesinGeofence?.status == "muat" || mesinGeofence?.status == "bongkar"
        val modeIdle = !sedangDiZona && diamSejakMs?.let { sekarang - it >= 120_000L } == true
        val targetIntervalDetik = if (modeIdle) sesi.rekamDiamDetik else sesi.rekamBergerakDetik
        val targetIntervalMs = targetIntervalDetik * 1000L
        val intervalListenerAktifMs = sesi.rekamBergerakDetik * 1000L

        if (!paksaRekamAwal &&
            waktuTitikTerakhirMs > 0L &&
            (sekarang - waktuTitikTerakhirMs) < maxOf(3_000L, targetIntervalMs - 2_000L)
        ) {
            return
        }
        val latSebelumnya = latTerakhirRekam
        val lonSebelumnya = lonTerakhirRekam
        waktuTitikTerakhirMs = sekarang
        latTerakhirRekam = lokasi.latitude
        lonTerakhirRekam = lokasi.longitude
        if (intervalListenerMs != intervalListenerAktifMs) {
            pasangListenerLokasi(intervalListenerAktifMs, rekamLokasiTerakhirSegera = false)
        }

        val akurasi = if (lokasi.hasAccuracy()) lokasi.accuracy.toDouble() else 25.0
        val arah = if (lokasi.hasBearing() && lokasi.bearing > 0f) {
            lokasi.bearing.toDouble().also { arahTerakhirRekam = it }
        } else if (latSebelumnya != null && lonSebelumnya != null) {
            val jarakDanArah = FloatArray(2)
            Location.distanceBetween(
                latSebelumnya,
                lonSebelumnya,
                lokasi.latitude,
                lokasi.longitude,
                jarakDanArah,
            )
            if (jarakDanArah[0] >= 2.0f) {
                ((jarakDanArah[1].toDouble() + 360.0) % 360.0).also { arahTerakhirRekam = it }
            } else {
                arahTerakhirRekam
            }
        } else {
            arahTerakhirRekam
        }
        val tersimpan = penyimpanan.tambahTitik(
            sessionId = sesi.sessionId,
            waktuMs = waktuGpsMs,
            lat = lokasi.latitude,
            lon = lokasi.longitude,
            akurasi = akurasi,
            kecepatan = kecepatan,
            arah = arah,
            baterai = bateraiPersen,
            dicas = sedangDicas,
        ) ?: return

        val geofence = mesinGeofence?.proses(
            lat = tersimpan.lat,
            lon = tersimpan.lon,
            waktuMs = tersimpan.waktuMs,
            akurasi = tersimpan.akurasi,
            kecepatan = tersimpan.kecepatan,
        )
        if (geofence != null) {
            penyimpanan.perbaruiStatusLokal(
                sessionId = sesi.sessionId,
                status = geofence.status,
                ritase = geofence.ritase,
                perluDicek = geofence.perluDicek,
                pengingat12Jam = sesi.pengingat12Jam,
            )
            geofence.perubahanArea?.let { area ->
                perbaruiNotifikasiArea(area, sesi.nomorTruk)
                if (sesi.areaOperasiJson != null) when (area) {
                    AreaGeofence.MUAT -> pemanduSuara?.ucapkan(
                        teks = "Memasuki area pemuatan.",
                        topik = "masuk_muat",
                        jedaMinimumMs = 45_000L,
                    )
                    AreaGeofence.BONGKAR -> pemanduSuara?.ucapkan(
                        teks = "Memasuki area pembongkaran.",
                        topik = "masuk_bongkar",
                        jedaMinimumMs = 45_000L,
                    )
                    AreaGeofence.DI_LUAR -> {}
                }
            }
            if (geofence.transisiPenting || tersimpan.seq == 0) {
                picuSinkronisasiSekarang()
                return
            }
        } else if (tersimpan.seq == 0) {
            picuSinkronisasiSekarang()
            return
        }

        pancarkanStatusKeFlutter()
    }

    private fun hentikanPaksaKarenaPelanggaran(
        sesi: DataSesiLokal,
        jenisKejadian: String,
        judulNotif: String,
        isiNotif: String,
    ) {
        val sekarang = System.currentTimeMillis()
        penyimpanan.tambahKejadian(sesi.sessionId, sekarang, jenisKejadian)
        penyimpanan.perbaruiStatusLokal(
            sessionId = sesi.sessionId,
            status = sesi.statusPerjalanan,
            ritase = sesi.ritase,
            perluDicek = true,
            pengingat12Jam = sesi.pengingat12Jam,
        )
        penyimpanan.tandaiSelesai(sesi.sessionId, sekarang, otomatis = true)
        lokasiPalsuAktif = jenisKejadian == "mock_location"
        sesiSudahDisapaId = null
        lepasListenerLokasi()
        hapusNotifikasiArea()
        perbaruiNotifikasiSinkronisasiAkhir(sesi.nomorTruk)
        kirimNotifikasi(
            judul = judulNotif,
            isi = isiNotif,
            kanal = KANAL_PERINGATAN,
            id = ID_NOTIFIKASI_KEAMANAN,
        )
        pemanduSuara?.ucapkan(
            teks = "Pelanggaran keamanan terdeteksi. Sesi kerja dihentikan.",
            topik = "keamanan",
            darurat = true,
        )
        jedaBackoffDetik = 0
        pancarkanStatusKeFlutter()
        picuSinkronisasiSekarang()
        handlerUtama.removeCallbacks(detakPerDetik)
        handlerUtama.postDelayed(detakPerDetik, 5000L)
    }

    private fun periksaKondisiGpsDanIzin(picuKirim: Boolean): Boolean {
        val sesi = penyimpanan.ambilSesiAktif() ?: return false
        val sekarang = System.currentTimeMillis()
        val gpsKini = PengelolaIzinPerangkat.gpsMenyala(this)
        val izinKini = PengelolaIzinPerangkat.izinLokasiDasar(this)
        val opsiDevKini = PengelolaIzinPerangkat.opsiPengembangAktif(this)
        var adaKejadianPenting = false

        if (PengelolaIzinPerangkat.wajibBlokirOpsiPengembang(this)) {
            opsiPengembangTerakhir = true
            hentikanPaksaKarenaPelanggaran(
                sesi = sesi,
                jenisKejadian = "dev_options_on",
                judulNotif = "Sesi Dihentikan Paksa!",
                isiNotif = "Opsi Pengembang diaktifkan. Sesi kerja ${sesi.nomorTruk} ditutup otomatis dan dilaporkan ke Admin.",
            )
            return false
        }

        if (opsiDevKini != opsiPengembangTerakhir) {
            opsiPengembangTerakhir = opsiDevKini
            if (!opsiDevKini && !lokasiPalsuAktif) {
                hapusNotifikasiKeamanan()
            }
        }

        if (gpsKini != gpsAktifTerakhir) {
            gpsAktifTerakhir = gpsKini
            penyimpanan.tambahKejadian(sesi.sessionId, sekarang, if (gpsKini) "gps_on" else "gps_off")
            adaKejadianPenting = true
            if (!gpsKini) {
                pemanduSuara?.ucapkan(
                    teks = "Peringatan, sinyal GPS terputus.",
                    topik = "gps_mati",
                    jedaMinimumMs = 60_000L,
                )
            } else if (izinKini && !listenerAktif) {
                pasangListenerLokasi(sesi.rekamBergerakDetik * 1000L, rekamLokasiTerakhirSegera = false)
            }
        }

        if (izinKini != izinLokasiTerakhir) {
            izinLokasiTerakhir = izinKini
            if (!izinKini) {
                lepasListenerLokasi()
                penyimpanan.tambahKejadian(sesi.sessionId, sekarang, "permission_revoked")
                pemanduSuara?.ucapkan(
                    teks = "Peringatan, izin lokasi dicabut.",
                    topik = "izin_lokasi",
                    jedaMinimumMs = 60_000L,
                )
                adaKejadianPenting = true
            } else {
                pasangListenerLokasi(sesi.rekamBergerakDetik * 1000L, rekamLokasiTerakhirSegera = false)
            }
        }

        if (adaKejadianPenting && picuKirim) {
            picuSinkronisasiSekarang()
        }
        return true
    }

    private fun bacaBateraiAwal() {
        val intent = registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        if (intent != null) {
            perbaruiStatusBaterai(intent, picuKirim = false)
        }
    }

    private fun perbaruiStatusBaterai(intent: Intent, picuKirim: Boolean) {
        val level = intent.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
        val skala = intent.getIntExtra(BatteryManager.EXTRA_SCALE, -1)
        if (level >= 0 && skala > 0) {
            bateraiPersen = ((level * 100f) / skala).toInt().coerceIn(0, 100)
        }
        val statusCas = intent.getIntExtra(BatteryManager.EXTRA_STATUS, -1)
        sedangDicas = statusCas == BatteryManager.BATTERY_STATUS_CHARGING ||
            statusCas == BatteryManager.BATTERY_STATUS_FULL

        val kritis = bateraiPersen < 15 && !sedangDicas
        if (kritis && !bateraiRendahTercatat) {
            penyimpanan.ambilSesiAktif()?.let { sesi ->
                bateraiRendahTercatat = true
                penyimpanan.tambahKejadian(sesi.sessionId, System.currentTimeMillis(), "low_battery")
                pemanduSuara?.ucapkan(
                    teks = "Baterai perangkat hampir habis, segera sambungkan pengisi daya.",
                    topik = "baterai_rendah",
                    jedaMinimumMs = 180_000L,
                )
                if (picuKirim) picuSinkronisasiSekarang()
            }
        } else if (!kritis) {
            bateraiRendahTercatat = false
        }
    }

    fun picuSinkronisasiSekarang() {
        if (!sedangSinkron.compareAndSet(false, true)) {
            perluSinkronUlang.set(true)
            return
        }
        perluSinkronUlang.set(false)
        pancarkanStatusKeFlutter()

        val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
        val wakeLock = pm?.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "TrackerTruk:Sinkronisasi")?.apply {
            acquire(30_000L)
        }

        eksekutorIo.execute {
            var adaGalatAkunAktif = false
            var adaGalatUmum = false
            try {
                val daftarSesi = penyimpanan.ambilSesiPerluSinkron()
                val idAktif = pengemudiIdKonteksAktif
                val originAktif = apiOriginKonteksAktif

                for (sesi in daftarSesi) {
                    val pid = sesi.pengemudiId ?: continue
                    if (sesi.apiOrigin.isBlank() || sesi.apiUrl.isBlank()) continue
                    val token = PenyimpananTokenAman.ambilToken(this, sesi.apiOrigin, pid)
                    if (token.isNullOrBlank()) continue

                    // Isolasi per sesi: kegagalan satu sesi tidak pernah memblokir sesi lain.
                    try {
                        var sesiGagal = false
                        while (true) {
                            val paketTitik = penyimpanan.ambilPaketTitikPending(sesi.sessionId)
                            val paketEvent = penyimpanan.ambilPaketKejadianPending(sesi.sessionId)
                            if (paketTitik.isEmpty() && paketEvent.isEmpty()) break

                            val balasan = PengirimTelemetriHttp.kirimPaketTitik(
                                apiUrl = sesi.apiUrl,
                                authToken = token,
                                sessionId = sesi.sessionId,
                                trukId = sesi.trukId,
                                versiAplikasi = versiAplikasi(),
                                titik = paketTitik,
                                kejadian = paketEvent,
                                rekamBergerakBawaan = sesi.rekamBergerakDetik,
                                rekamDiamBawaan = sesi.rekamDiamDetik,
                                uploadBawaan = sesi.uploadDetik,
                            )
                            val ack = penyimpanan.konfirmasiAckPaket(
                                sessionId = sesi.sessionId,
                                ackSeq = balasan.ackSeq,
                                idKejadian = paketEvent.map { it.id },
                                waktuAckMs = System.currentTimeMillis(),
                                statusServer = balasan.status,
                                ritaseServer = balasan.ritase,
                                perluDicekServer = balasan.perluDicek,
                                rekamBergerakDetik = balasan.rekamBergerakDetik,
                                rekamDiamDetik = balasan.rekamDiamDetik,
                                uploadDetik = balasan.uploadDetik,
                                areaOperasiJson = balasan.areaOperasiJson,
                                pemuatanTerakhirMs = balasan.pemuatanTerakhirMs,
                            )
                            handlerUtama.post {
                                if (penyimpanan.ambilSesiAktif()?.sessionId != sesi.sessionId) return@post
                                balasan.areaOperasiJson?.let { mesinGeofence?.perbaruiAreaServer(it) }
                                if (ack.pemuatanBaru) {
                                    pemanduSuara?.ucapkan(
                                        teks = if (balasan.status == "bermuatan") {
                                            "Pemuatan tercatat. Hati-hati menuju area pembongkaran."
                                        } else {
                                            "Pemuatan tercatat."
                                        },
                                    )
                                }
                                if (ack.ritaseBaru) {
                                    val sebutan = PemanduSuaraNative.sebutanUrutan(balasan.ritase)
                                    pemanduSuara?.ucapkan(teks = "Ritase $sebutan berhasil tercatat.")
                                }
                            }
                            if (paketTitik.isNotEmpty() && ack.titikTerakui == 0) {
                                sesiGagal = true
                                break
                            }
                        }

                        if (!sesiGagal) {
                            val sisaTitik = penyimpanan.hitungPending(sesi.sessionId)
                            val sisaEvent = penyimpanan.ambilPaketKejadianPending(sesi.sessionId, 1).size
                            if (sisaTitik == 0 && sisaEvent == 0 && sesi.selesaiMs != null && !sesi.selesaiTerkirim) {
                                PengirimTelemetriHttp.kirimSelesaiShift(
                                    apiUrl = sesi.apiUrl,
                                    authToken = token,
                                    sessionId = sesi.sessionId,
                                    selesaiMs = sesi.selesaiMs,
                                    otomatis = sesi.otomatis,
                                )
                                penyimpanan.konfirmasiSelesaiTerkirim(sesi.sessionId)
                            }
                        } else {
                            adaGalatUmum = true
                            if (pid == idAktif && sesi.apiOrigin == originAktif) {
                                adaGalatAkunAktif = true
                            }
                        }
                    } catch (_: Exception) {
                        adaGalatUmum = true
                        if (pid == idAktif && sesi.apiOrigin == originAktif) {
                            adaGalatAkunAktif = true
                        }
                    }
                }
            } finally {
                runCatching {
                    if (wakeLock?.isHeld == true) wakeLock.release()
                }
                sedangSinkron.set(false)
                handlerUtama.post {
                    gagalKirimTerakhir = adaGalatAkunAktif
                    val sesiAktif = penyimpanan.ambilSesiAktif()
                    val masihPerluSinkron = penyimpanan.adaSesiPerluSinkronDenganToken(this)

                    if (perluSinkronUlang.compareAndSet(true, false) && masihPerluSinkron && !adaGalatUmum) {
                        jedaBackoffDetik = 0
                        picuSinkronisasiSekarang()
                        return@post
                    }

                    if (adaGalatUmum && masihPerluSinkron) {
                        jedaBackoffDetik = if (jedaBackoffDetik == 0) 15 else minOf(300, jedaBackoffDetik * 2)
                        jadwalUploadBerikutnyaMs = System.currentTimeMillis() + jedaBackoffDetik * 1000L
                    } else {
                        jedaBackoffDetik = 0
                        val uploadDetik = sesiAktif?.uploadDetik ?: 30
                        jadwalUploadBerikutnyaMs = System.currentTimeMillis() + uploadDetik * 1000L
                    }

                    pancarkanStatusKeFlutter()
                    // Hentikan service hanya bila tidak ada shift aktif DAN seluruh penutupan/antrean sudah terkonfirmasi.
                    if (sesiAktif == null && !masihPerluSinkron) {
                        hentikanDiriAman()
                    }
                }
            }
        }
    }

    private fun pancarkanStatusKeFlutter() {
        val payload = bangunSnapshotTerbaru(
            context = this,
            penyimpanan = penyimpanan,
            pengemudiId = pengemudiIdKonteksAktif,
            apiOrigin = apiOriginKonteksAktif,
            sedangKirim = sedangSinkron.get(),
            gagalKirim = gagalKirimTerakhir,
        )
        pendengarAliran?.invoke(payload)
    }

    private fun hentikanDiriAman() {
        if (pemanduSuara?.masihBerbicara() == true) {
            handlerUtama.removeCallbacks(detakPerDetik)
            handlerUtama.postDelayed(detakPerDetik, 1000L)
            return
        }
        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    private fun versiAplikasi(): String {
        return runCatching {
            val info = packageManager.getPackageInfo(packageName, 0)
            info.versionName ?: "1.0.0"
        }.getOrDefault("1.0.0")
    }

    private fun buatKanalNotifikasi() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val kanalUtama = NotificationChannel(
            KANAL_PELACAKAN,
            "Pelacakan Shift Aktif",
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description = "Menampilkan status perekaman dan sinkronisasi lokasi selama shift kerja."
            setShowBadge(false)
        }
        val kanalPeringatan = NotificationChannel(
            KANAL_PERINGATAN,
            "Peringatan Shift",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "Pengingat batas durasi 12 jam dan penghentian otomatis 16 jam."
        }
        nm.createNotificationChannel(kanalUtama)
        nm.createNotificationChannel(kanalPeringatan)
        nm.createNotificationChannel(
            NotificationChannel(KANAL_AREA, "Area kerja", NotificationManager.IMPORTANCE_DEFAULT).apply {
                description = "Pemberitahuan ketika truk memasuki area muat atau bongkar clinker."
            },
        )
    }

    private fun bangunNotifikasi(judul: String, isi: String): Notification {
        val intentBuka = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pending = PendingIntent.getActivity(
            this,
            0,
            intentBuka,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        return NotificationCompat.Builder(this, KANAL_PELACAKAN)
            .setSmallIcon(applicationInfo.icon)
            .setContentTitle(judul)
            .setContentText(isi)
            .setContentIntent(pending)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .build()
    }

    private fun perbaruiNotifikasiArea(area: AreaGeofence, nomorTruk: String) {
        val namaArea = when (area) {
            AreaGeofence.MUAT -> "Area Pemuatan Clinker"
            AreaGeofence.BONGKAR -> "Area Pembongkaran Clinker"
            AreaGeofence.DI_LUAR -> {
                hapusNotifikasiArea()
                return
            }
        }
        kirimNotifikasi(
            judul = "$nomorTruk · Area kerja",
            isi = "Anda sedang di $namaArea.",
            kanal = KANAL_AREA,
            id = ID_NOTIFIKASI_AREA,
        )
    }

    private fun hapusNotifikasiArea() {
        getSystemService(NotificationManager::class.java)?.cancel(ID_NOTIFIKASI_AREA)
    }

    private fun hapusNotifikasiKeamanan() {
        getSystemService(NotificationManager::class.java)?.cancel(ID_NOTIFIKASI_KEAMANAN)
    }

    private fun kirimNotifikasi(
        judul: String,
        isi: String,
        kanal: String = KANAL_PERINGATAN,
        id: Int = ID_NOTIFIKASI_PERINGATAN,
    ) {
        if (!PengelolaIzinPerangkat.izinNotifikasiAktif(this)) return
        val intentBuka = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pending = PendingIntent.getActivity(
            this,
            1,
            intentBuka,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val notif = NotificationCompat.Builder(this, kanal)
            .setSmallIcon(applicationInfo.icon)
            .setContentTitle(judul)
            .setContentText(isi)
            .setStyle(NotificationCompat.BigTextStyle().bigText(isi))
            .setContentIntent(pending)
            .setAutoCancel(true)
            .build()
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.notify(id, notif)
    }

    companion object {
        const val AKSI_MULAI = "com.tonasa.tracker.AKSI_MULAI"
        const val AKSI_SELESAI = "com.tonasa.tracker.AKSI_SELESAI"
        const val AKSI_KIRIM_SEKARANG = "com.tonasa.tracker.AKSI_KIRIM_SEKARANG"
        const val AKSI_LAPOR_KENDALA = "com.tonasa.tracker.AKSI_LAPOR_KENDALA"
        const val AKSI_PELANGGARAN_KEAMANAN = "com.tonasa.tracker.AKSI_PELANGGARAN_KEAMANAN"

        const val KANAL_PELACAKAN = "pelacakan_shift"
        const val KANAL_PERINGATAN = "peringatan_shift"
        private const val KANAL_AREA = "area_kerja"
        private const val ID_NOTIFIKASI_UTAMA = 3101
        const val ID_NOTIFIKASI_PERINGATAN = 3102
        private const val ID_NOTIFIKASI_AREA = 3103
        private const val ID_NOTIFIKASI_KEAMANAN = 3104

        const val PENGINGAT_12_JAM_MS = 12L * 60L * 60L * 1000L
        const val BATAS_16_JAM_MS = 16L * 60L * 60L * 1000L

        @Volatile
        var instansAktif: LayananPelacakan? = null
            private set

        @Volatile
        var pengemudiIdKonteksAktif: Int? = null

        @Volatile
        var apiOriginKonteksAktif: String = ""

        @Volatile
        var pendengarAliran: ((Map<String, Any?>) -> Unit)? = null

        fun bangunSnapshotTerbaru(
            context: Context,
            penyimpanan: PenyimpananPelacakanSqlite = PenyimpananPelacakanSqlite.ambil(context),
            pengemudiId: Int? = pengemudiIdKonteksAktif,
            apiOrigin: String = apiOriginKonteksAktif,
            sedangKirim: Boolean = instansAktif?.sedangSinkron?.get() == true,
            gagalKirim: Boolean = instansAktif?.gagalKirimTerakhir == true,
        ): Map<String, Any?> {
            val intentBat = context.applicationContext.registerReceiver(
                null,
                IntentFilter(Intent.ACTION_BATTERY_CHANGED)
            )
            val level = intentBat?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) ?: -1
            val skala = intentBat?.getIntExtra(BatteryManager.EXTRA_SCALE, -1) ?: -1
            val persen = if (level >= 0 && skala > 0) {
                ((level * 100f) / skala).toInt().coerceIn(0, 100)
            } else {
                100
            }
            val statusCas = intentBat?.getIntExtra(BatteryManager.EXTRA_STATUS, -1) ?: -1
            val dicas = statusCas == BatteryManager.BATTERY_STATUS_CHARGING ||
                statusCas == BatteryManager.BATTERY_STATUS_FULL

            return penyimpanan.bangunPayloadStatus(
                pengemudiId = pengemudiId,
                apiOrigin = apiOrigin,
                sekarangMs = System.currentTimeMillis(),
                gpsAktif = PengelolaIzinPerangkat.gpsMenyala(context),
                izinLokasi = PengelolaIzinPerangkat.izinLokasiDasar(context),
                baterai = persen,
                sedangDicas = dicas,
                sedangKirim = sedangKirim,
                gagalKirim = gagalKirim,
                opsiPengembangAktif = PengelolaIzinPerangkat.opsiPengembangAktif(context),
                lokasiPalsu = instansAktif?.lokasiPalsuAktif == true,
            )
        }
    }
}
