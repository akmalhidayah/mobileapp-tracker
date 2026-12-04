package com.tonasa.tracker.aplikasi_supir

import android.app.Dialog
import android.content.Intent
import android.content.res.ColorStateList
import android.content.res.Configuration
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.ColorDrawable
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.RippleDrawable
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.view.Window
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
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
    private var layarKunciKeamanan: View? = null
    private var dialogKeamanan: Dialog? = null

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
                "bukaUrlUnduhan" -> {
                    val url = call.argument<String>("url") ?: ""
                    val berhasil = PengelolaIzinPerangkat.bukaUrlUnduhanAman(this, this, url)
                    result.success(berhasil)
                }
                "lokasiCuaca" -> {
                    result.success(PengelolaIzinPerangkat.lokasiTerakhirAman(this))
                }
                else -> result.notImplemented()
            }
        }

        periksaGerbangOpsiPengembang()
    }

    override fun onResume() {
        super.onResume()
        periksaGerbangOpsiPengembang()
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) {
            periksaGerbangOpsiPengembang()
        }
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        dialogKeamanan?.takeIf { it.isShowing }?.let(::sesuaikanUkuranDialog)
    }

    override fun onDestroy() {
        runCatching { dialogKeamanan?.dismiss() }
        dialogKeamanan = null
        layarKunciKeamanan = null
        super.onDestroy()
    }

    private fun periksaGerbangOpsiPengembang() {
        if (!::penyimpanan.isInitialized) {
            penyimpanan = PenyimpananPelacakanSqlite.ambil(this)
        }
        val wajibKunci = PengelolaIzinPerangkat.wajibBlokirOpsiPengembang(this)
        if (!wajibKunci) {
            window?.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
            runCatching { dialogKeamanan?.dismiss() }
            dialogKeamanan = null
            (layarKunciKeamanan?.parent as? ViewGroup)?.removeView(layarKunciKeamanan)
            layarKunciKeamanan = null
            return
        }

        window?.addFlags(WindowManager.LayoutParams.FLAG_SECURE)

        // Jika ada sesi shift yang sedang aktif, langsung tutup paksa dan laporkan ke server/Admin.
        val sesiAktif = penyimpanan.ambilSesiAktif()
        if (sesiAktif != null) {
            val sekarang = System.currentTimeMillis()
            penyimpanan.tambahKejadian(sesiAktif.sessionId, sekarang, "dev_options_on")
            penyimpanan.perbaruiStatusLokal(
                sessionId = sesiAktif.sessionId,
                status = sesiAktif.statusPerjalanan,
                ritase = sesiAktif.ritase,
                perluDicek = true,
                pengingat12Jam = sesiAktif.pengingat12Jam,
            )
            penyimpanan.tandaiSelesai(sesiAktif.sessionId, sekarang, otomatis = true)
            runCatching {
                startService(
                    Intent(this, LayananPelacakan::class.java).apply {
                        action = LayananPelacakan.AKSI_PELANGGARAN_KEAMANAN
                        putExtra("jenis", "dev_options_on")
                        putExtra("nomorTruk", sesiAktif.nomorTruk)
                    }
                )
            }
        }

        pasangLayarKunciGelap()
        tampilkanDialogKeamananNative()
    }

    private fun pasangLayarKunciGelap() {
        val akar = findViewById<ViewGroup>(android.R.id.content) ?: return
        if (layarKunciKeamanan?.parent != null) return

        val kepadatan = resources.displayMetrics.density
        val perisai = FrameLayout(this).apply {
            setBackgroundColor(Color.parseColor("#15191E"))
            isClickable = true
            isFocusable = true
            elevation = 24f * kepadatan
        }

        akar.addView(
            perisai,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT,
            )
        )
        layarKunciKeamanan = perisai
    }

    private fun tampilkanDialogKeamananNative() {
        if (isFinishing || isDestroyed) return
        if (dialogKeamanan?.isShowing == true) {
            sesuaikanUkuranDialog(dialogKeamanan!!)
            return
        }

        val kepadatan = resources.displayMetrics.density
        fun dp(nilai: Number): Int = (nilai.toFloat() * kepadatan).toInt()
        fun dpF(nilai: Number): Float = nilai.toFloat() * kepadatan

        val dialog = Dialog(this)
        dialog.requestWindowFeature(Window.FEATURE_NO_TITLE)
        dialog.setCancelable(false)
        dialog.setCanceledOnTouchOutside(false)

        val kartuLatar = GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            cornerRadius = dpF(24)
            setColor(Color.WHITE)
            setStroke(maxOf(1, dp(1)), Color.parseColor("#E4E7EB"))
        }

        val kartu = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            background = kartuLatar
            setPadding(dp(24), dp(26), dp(24), dp(22))
            elevation = dpF(16)
        }

        // Lencana bulat ikon perisai kunci
        val lingkaranIkon = FrameLayout(this).apply {
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(Color.parseColor("#FDECEA"))
                setStroke(maxOf(1, dp(1)), Color.parseColor("#F8C9C4"))
            }
            layoutParams = LinearLayout.LayoutParams(dp(58), dp(58)).apply {
                bottomMargin = dp(14)
            }
        }
        val ikonPerisai = ImageView(this).apply {
            setImageResource(R.drawable.ic_perisai_kunci)
            layoutParams = FrameLayout.LayoutParams(dp(28), dp(28), Gravity.CENTER)
        }
        lingkaranIkon.addView(ikonPerisai)

        // Chip label atas
        val chipLabel = TextView(this).apply {
            text = "KEAMANAN PERANGKAT"
            setTextColor(Color.parseColor("#B42318"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 10.5f)
            typeface = Typeface.create("sans-serif-medium", Typeface.BOLD)
            letterSpacing = 0.08f
            gravity = Gravity.CENTER
            setPadding(dp(10), dp(4), dp(10), dp(4))
            background = GradientDrawable().apply {
                shape = GradientDrawable.RECTANGLE
                cornerRadius = dpF(999)
                setColor(Color.parseColor("#FDECEA"))
            }
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply {
                bottomMargin = dp(10)
            }
        }

        // Judul utama
        val teksJudul = TextView(this).apply {
            text = "Opsi Pengembang Aktif"
            setTextColor(Color.parseColor("#15191E"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 19.5f)
            typeface = Typeface.create("sans-serif-medium", Typeface.BOLD)
            gravity = Gravity.CENTER
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply {
                bottomMargin = dp(8)
            }
        }

        // Penjelasan utama
        val teksIsi = TextView(this).apply {
            text = "Demi menjaga keaslian lokasi operasional Tracker Clinker Tonasa, akses aplikasi dikunci selama fitur Opsi Pengembang menyala."
            setTextColor(Color.parseColor("#5B636D"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
            setLineSpacing(0f, 1.35f)
            gravity = Gravity.CENTER
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply {
                bottomMargin = dp(14)
            }
        }

        // Kotak petunjuk langkah singkat (selaras token aksenLembut aplikasi)
        val kotakPetunjuk = TextView(this).apply {
            text = "Ketuk tombol di bawah untuk membuka Pengaturan HP, lalu matikan sakelar Opsi Pengembang."
            setTextColor(Color.parseColor("#854500"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.8f)
            setLineSpacing(0f, 1.3f)
            gravity = Gravity.CENTER
            setPadding(dp(14), dp(11), dp(14), dp(11))
            background = GradientDrawable().apply {
                shape = GradientDrawable.RECTANGLE
                cornerRadius = dpF(12)
                setColor(Color.parseColor("#FFF3DF"))
                setStroke(maxOf(1, dp(1)), Color.parseColor("#F5D69B"))
            }
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply {
                bottomMargin = dp(20)
            }
        }

        // Tombol utama: Matikan Opsi Pengembang (Aksen Tonasa #F29A00)
        val latarUtama = GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            cornerRadius = dpF(14)
            setColor(Color.parseColor("#F29A00"))
        }
        val tombolUtama = TextView(this).apply {
            text = "Matikan Opsi Pengembang"
            setTextColor(Color.parseColor("#15191E"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14.8f)
            typeface = Typeface.create("sans-serif-medium", Typeface.BOLD)
            gravity = Gravity.CENTER
            minHeight = dp(48)
            setPadding(dp(16), dp(13), dp(16), dp(13))
            isClickable = true
            isFocusable = true
            background = RippleDrawable(
                ColorStateList.valueOf(Color.parseColor("#2615191E")),
                latarUtama,
                null,
            )
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply {
                bottomMargin = dp(10)
            }
            setOnClickListener {
                PengelolaIzinPerangkat.bukaHalamanOpsiPengembang(this@MainActivity, this@MainActivity)
            }
        }

        // Tombol sekunder: Keluar Aplikasi
        val latarKeluar = GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            cornerRadius = dpF(14)
            setColor(Color.WHITE)
            setStroke(maxOf(1, dp(1.2f)), Color.parseColor("#E4E7EB"))
        }
        val tombolKeluar = TextView(this).apply {
            text = "Keluar Aplikasi"
            setTextColor(Color.parseColor("#5B636D"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14.2f)
            typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
            gravity = Gravity.CENTER
            minHeight = dp(46)
            setPadding(dp(16), dp(12), dp(16), dp(12))
            isClickable = true
            isFocusable = true
            background = RippleDrawable(
                ColorStateList.valueOf(Color.parseColor("#1415191E")),
                latarKeluar,
                null,
            )
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            )
            setOnClickListener {
                finishAffinity()
            }
        }

        kartu.addView(lingkaranIkon)
        kartu.addView(chipLabel)
        kartu.addView(teksJudul)
        kartu.addView(teksIsi)
        kartu.addView(kotakPetunjuk)
        kartu.addView(tombolUtama)
        kartu.addView(tombolKeluar)

        val pembungkus = ScrollView(this).apply {
            isFillViewport = false
            overScrollMode = View.OVER_SCROLL_IF_CONTENT_SCROLLS
            addView(
                kartu,
                FrameLayout.LayoutParams(
                    FrameLayout.LayoutParams.MATCH_PARENT,
                    FrameLayout.LayoutParams.WRAP_CONTENT,
                )
            )
        }

        dialog.setContentView(pembungkus)
        dialog.window?.apply {
            setBackgroundDrawable(ColorDrawable(Color.TRANSPARENT))
            addFlags(WindowManager.LayoutParams.FLAG_DIM_BEHIND)
            setDimAmount(0.45f)
            setGravity(Gravity.CENTER)
        }
        dialog.show()
        sesuaikanUkuranDialog(dialog)
        dialogKeamanan = dialog
    }

    private fun sesuaikanUkuranDialog(dialog: Dialog) {
        val dm = resources.displayMetrics
        val marginSampingPx = (48f * dm.density).toInt()
        val maksLebarPx = (384f * dm.density).toInt()
        val lebarTarget = minOf(dm.widthPixels - marginSampingPx, maksLebarPx)
            .coerceAtLeast((280f * dm.density).toInt())
        dialog.window?.setLayout(lebarTarget, WindowManager.LayoutParams.WRAP_CONTENT)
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
                if (PengelolaIzinPerangkat.wajibBlokirOpsiPengembang(this)) {
                    periksaGerbangOpsiPengembang()
                    result.error("OPSI_PENGEMBANG_AKTIF", "Matikan fitur Opsi Pengembang terlebih dahulu.", null)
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
                    areaOperasiJson = call.argument<String>("areaOperasiJson"),
                )
                penyimpanan.mulaiSesiBaru(sesiBaru)
                if (call.argument<Boolean>("p2hLayak") == true) {
                    penyimpanan.tambahKejadian(sessionId, mulaiMs, "pre_trip_ok")
                }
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
                if (instans != null || aktif != null) {
                    runCatching {
                        startService(
                            Intent(this, LayananPelacakan::class.java).apply {
                                action = LayananPelacakan.AKSI_SELESAI
                            }
                        )
                    }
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
            "laporKendala" -> {
                val jenis = call.argument<String>("jenis") ?: ""
                if (jenis !in PenyimpananPelacakanSqlite.JENIS_KENDALA_DIIZINKAN) {
                    result.error("JENIS_TIDAK_VALID", "Jenis kendala lapangan tidak dikenali.", null)
                    return
                }
                val pid = call.argument<Int>("pengemudiId") ?: LayananPelacakan.pengemudiIdKonteksAktif
                val origin = PenyimpananTokenAman.normalisasiOrigin(
                    call.argument<String>("apiUrl") ?: LayananPelacakan.apiOriginKonteksAktif
                )
                val aktif = if (pid != null && origin.isNotEmpty()) {
                    penyimpanan.ambilSesiAktifAkun(pid, origin)
                } else {
                    penyimpanan.ambilSesiAktif()
                }
                if (aktif != null && penyimpanan.catatKendalaLapangan(aktif.sessionId, System.currentTimeMillis(), jenis)) {
                    runCatching {
                        startService(
                            Intent(this, LayananPelacakan::class.java).apply {
                                action = LayananPelacakan.AKSI_LAPOR_KENDALA
                                putExtra("jenis", jenis)
                            }
                        )
                    }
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
