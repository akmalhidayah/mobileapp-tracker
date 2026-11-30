package com.tonasa.tracker.aplikasi_supir

import android.content.Intent
import androidx.core.content.ContextCompat
import com.tonasa.tracker.aplikasi_supir.lokasi.DataSesiLokal
import com.tonasa.tracker.aplikasi_supir.lokasi.LayananPelacakan
import com.tonasa.tracker.aplikasi_supir.lokasi.PengelolaIzinPerangkat
import com.tonasa.tracker.aplikasi_supir.lokasi.PenyimpananPelacakanSqlite
import com.tonasa.tracker.aplikasi_supir.lokasi.PenyimpananTokenAman
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray

class MainActivity : FlutterActivity() {
    private lateinit var penyimpanan: PenyimpananPelacakanSqlite
    private lateinit var pengelolaIzin: PengelolaIzinPerangkat

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        penyimpanan = PenyimpananPelacakanSqlite.ambil(this)
        pengelolaIzin = PengelolaIzinPerangkat(this)

        // Hidupkan kembali service bila ada shift aktif atau antrean tertunda yang perlu disinkronkan.
        pastikanLayananBerjalanBilaPerlu()

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            KANAL_METODE_PELACAKAN
        ).setMethodCallHandler(::tanganiPanggilanPelacakan)

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            KANAL_ALIRAN_PELACAKAN
        ).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                LayananPelacakan.pendengarAliran = { payload ->
                    events?.success(payload)
                }
                events?.success(LayananPelacakan.bangunSnapshotTerbaru(this@MainActivity, penyimpanan))
            }

            override fun onCancel(arguments: Any?) {
                LayananPelacakan.pendengarAliran = null
            }
        })

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            KANAL_METODE_PERANGKAT
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "statusKesiapan" -> result.success(pengelolaIzin.statusSemua())
                "aturKesiapan" -> {
                    val jenis = call.argument<String>("jenis") ?: ""
                    pengelolaIzin.aturPengaturan(jenis, this, result)
                }
                "resetKesiapan" -> {
                    pengelolaIzin.resetSimulasiAutostart()
                    result.success(pengelolaIzin.statusSemua())
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun pastikanLayananBerjalanBilaPerlu() {
        val aktif = penyimpanan.ambilSesiAktif()
        if (aktif != null && LayananPelacakan.instansAktif == null) {
            runCatching {
                ContextCompat.startForegroundService(
                    this,
                    Intent(this, LayananPelacakan::class.java).apply {
                        action = LayananPelacakan.AKSI_MULAI
                    }
                )
            }
        } else if (penyimpanan.adaSesiPerluSinkronDenganToken(this)) {
            val instans = LayananPelacakan.instansAktif
            if (instans != null) {
                instans.picuSinkronisasiSekarang()
            } else {
                runCatching {
                    startService(
                        Intent(this, LayananPelacakan::class.java).apply {
                            action = LayananPelacakan.AKSI_KIRIM_SEKARANG
                        }
                    )
                }
            }
        }
    }

    private fun tanganiPanggilanPelacakan(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "ambilStatus" -> {
                val pengemudiId = call.argument<Int>("pengemudiId") ?: LayananPelacakan.pengemudiIdKonteksAktif
                val apiUrl = call.argument<String>("apiUrl") ?: LayananPelacakan.apiOriginKonteksAktif
                val origin = PenyimpananTokenAman.normalisasiOrigin(apiUrl)
                LayananPelacakan.pengemudiIdKonteksAktif = pengemudiId
                LayananPelacakan.apiOriginKonteksAktif = origin
                pastikanLayananBerjalanBilaPerlu()
                result.success(
                    LayananPelacakan.bangunSnapshotTerbaru(
                        context = this,
                        penyimpanan = penyimpanan,
                        pengemudiId = pengemudiId,
                        apiOrigin = origin,
                    )
                )
            }
            "perbaruiKredensial" -> {
                val pengemudiId = call.argument<Int>("pengemudiId")
                val apiUrl = call.argument<String>("apiUrl") ?: ""
                val authToken = call.argument<String>("authToken") ?: ""
                val origin = PenyimpananTokenAman.normalisasiOrigin(apiUrl)
                if (pengemudiId != null && pengemudiId > 0 && origin.isNotEmpty() && authToken.isNotBlank()) {
                    LayananPelacakan.pengemudiIdKonteksAktif = pengemudiId
                    LayananPelacakan.apiOriginKonteksAktif = origin
                    PenyimpananTokenAman.simpanToken(this, origin, pengemudiId, authToken)
                    penyimpanan.perbaruiUrlServerAkun(pengemudiId, apiUrl)
                    pastikanLayananBerjalanBilaPerlu()
                }
                result.success(null)
            }
            "bersihkanKonteksAkun" -> {
                val pengemudiId = call.argument<Int>("pengemudiId")
                val apiUrl = call.argument<String>("apiUrl") ?: ""
                val hapusToken = call.argument<Boolean>("hapusToken") == true
                val origin = PenyimpananTokenAman.normalisasiOrigin(apiUrl)
                if (hapusToken &&
                    pengemudiId != null &&
                    pengemudiId > 0 &&
                    origin.isNotEmpty() &&
                    !penyimpanan.adaAntreanBelumTuntasUntukAkun(pengemudiId, origin)
                ) {
                    PenyimpananTokenAman.hapusToken(this, origin, pengemudiId)
                }
                LayananPelacakan.pengemudiIdKonteksAktif = null
                LayananPelacakan.apiOriginKonteksAktif = ""
                result.success(null)
            }
            "mulaiShift" -> {
                val sessionId = call.argument<String>("sessionId")
                val pengemudiId = call.argument<Int>("pengemudiId")
                val trukId = call.argument<Int>("trukId")
                val nomorTruk = call.argument<String>("nomorTruk")
                val mulaiMs = call.argument<Number>("mulaiMs")?.toLong() ?: System.currentTimeMillis()
                val apiUrl = call.argument<String>("apiUrl") ?: ""
                val authToken = call.argument<String>("authToken") ?: ""
                val origin = PenyimpananTokenAman.normalisasiOrigin(apiUrl)
                if (sessionId.isNullOrBlank() ||
                    pengemudiId == null ||
                    pengemudiId <= 0 ||
                    trukId == null ||
                    nomorTruk.isNullOrBlank() ||
                    origin.isEmpty() ||
                    authToken.isBlank()
                ) {
                    result.error("DATA_TIDAK_LENGKAP", "Identitas pengemudi, sesi, atau server belum lengkap.", null)
                    return
                }
                if (!PengelolaIzinPerangkat.izinLokasiDasar(this) || !PengelolaIzinPerangkat.gpsMenyala(this)) {
                    result.error("LOKASI_BELUM_SIAP", "Izin lokasi atau GPS belum aktif.", null)
                    return
                }

                LayananPelacakan.pengemudiIdKonteksAktif = pengemudiId
                LayananPelacakan.apiOriginKonteksAktif = origin
                PenyimpananTokenAman.simpanToken(this, origin, pengemudiId, authToken)

                val sesiBaru = DataSesiLokal(
                    sessionId = sessionId,
                    pengemudiId = pengemudiId,
                    apiOrigin = origin,
                    trukId = trukId,
                    nomorTruk = nomorTruk,
                    mulaiMs = mulaiMs,
                    selesaiMs = null,
                    otomatis = false,
                    selesaiTerkirim = false,
                    seqBerikutnya = 0,
                    ackTerakhirMs = null,
                    statusPerjalanan = "kosong",
                    ritase = 0,
                    perluDicek = false,
                    pengingat12Jam = false,
                    aktif = true,
                    apiUrl = apiUrl,
                    rekamBergerakDetik = call.argument<Int>("rekamBergerakDetik") ?: 30,
                    rekamDiamDetik = call.argument<Int>("rekamDiamDetik") ?: 120,
                    uploadDetik = call.argument<Int>("uploadDetik") ?: 30,
                    poligonMuatJson = serialisasiPoligon(call.argument<List<List<Double>>>("poligonMuat")),
                    poligonBongkarJson = serialisasiPoligon(call.argument<List<List<Double>>>("poligonBongkar")),
                    durasiMuatDetik = call.argument<Int>("durasiMuatDetik") ?: 4,
                    durasiBongkarDetik = call.argument<Int>("durasiBongkarDetik") ?: 4,
                )
                penyimpanan.mulaiSesiBaru(sesiBaru)
                val intentLayanan = Intent(this, LayananPelacakan::class.java).apply {
                    action = LayananPelacakan.AKSI_MULAI
                }
                ContextCompat.startForegroundService(this, intentLayanan)
                result.success(
                    LayananPelacakan.bangunSnapshotTerbaru(
                        context = this,
                        penyimpanan = penyimpanan,
                        pengemudiId = pengemudiId,
                        apiOrigin = origin,
                    )
                )
            }
            "selesaiShift" -> {
                val pid = call.argument<Int>("pengemudiId") ?: LayananPelacakan.pengemudiIdKonteksAktif
                val origin = PenyimpananTokenAman.normalisasiOrigin(
                    call.argument<String>("apiUrl") ?: LayananPelacakan.apiOriginKonteksAktif
                )
                val aktif = if (pid != null && origin.isNotEmpty()) {
                    penyimpanan.ambilSesiAktifAkun(pid, origin)
                } else {
                    penyimpanan.ambilSesiAktif()
                }
                if (aktif != null) {
                    penyimpanan.tandaiSelesai(aktif.sessionId, System.currentTimeMillis(), otomatis = false)
                }
                val instans = LayananPelacakan.instansAktif
                if (instans != null) {
                    startService(
                        Intent(this, LayananPelacakan::class.java).apply {
                            action = LayananPelacakan.AKSI_SELESAI
                        }
                    )
                } else {
                    pastikanLayananBerjalanBilaPerlu()
                }
                result.success(
                    LayananPelacakan.bangunSnapshotTerbaru(
                        context = this,
                        penyimpanan = penyimpanan,
                        pengemudiId = pid,
                        apiOrigin = origin,
                    )
                )
            }
            "kirimSekarang" -> {
                val pid = call.argument<Int>("pengemudiId") ?: LayananPelacakan.pengemudiIdKonteksAktif
                val origin = PenyimpananTokenAman.normalisasiOrigin(
                    call.argument<String>("apiUrl") ?: LayananPelacakan.apiOriginKonteksAktif
                )
                val instans = LayananPelacakan.instansAktif
                if (instans != null) {
                    instans.picuSinkronisasiSekarang()
                } else {
                    pastikanLayananBerjalanBilaPerlu()
                }
                result.success(
                    LayananPelacakan.bangunSnapshotTerbaru(
                        context = this,
                        penyimpanan = penyimpanan,
                        pengemudiId = pid,
                        apiOrigin = origin,
                    )
                )
            }
            "reset" -> {
                val pid = call.argument<Int>("pengemudiId") ?: LayananPelacakan.pengemudiIdKonteksAktif
                val origin = PenyimpananTokenAman.normalisasiOrigin(
                    call.argument<String>("apiUrl") ?: LayananPelacakan.apiOriginKonteksAktif
                )
                val aktifGlobal = penyimpanan.ambilSesiAktif()
                if (aktifGlobal != null && aktifGlobal.pengemudiId == pid && aktifGlobal.apiOrigin == origin) {
                    stopService(Intent(this, LayananPelacakan::class.java))
                }
                penyimpanan.resetAkun(pid, origin)
                result.success(
                    LayananPelacakan.bangunSnapshotTerbaru(
                        context = this,
                        penyimpanan = penyimpanan,
                        pengemudiId = pid,
                        apiOrigin = origin,
                    )
                )
            }
            else -> result.notImplemented()
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (!pengelolaIzin.tanganiHasilIzin(this, requestCode, grantResults)) {
            super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        }
    }

    private fun serialisasiPoligon(daftar: List<List<Double>>?): String {
        val luar = JSONArray()
        daftar?.forEach { titik ->
            if (titik.size >= 2) {
                luar.put(JSONArray().put(titik[0]).put(titik[1]))
            }
        }
        return luar.toString()
    }

    companion object {
        const val KANAL_METODE_PELACAKAN = "com.tonasa.tracker/pelacakan"
        const val KANAL_ALIRAN_PELACAKAN = "com.tonasa.tracker/pelacakan_aliran"
        const val KANAL_METODE_PERANGKAT = "com.tonasa.tracker/perangkat"
    }
}
