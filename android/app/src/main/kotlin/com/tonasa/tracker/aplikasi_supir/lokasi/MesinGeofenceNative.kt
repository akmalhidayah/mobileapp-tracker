package com.tonasa.tracker.aplikasi_supir.lokasi

import org.json.JSONArray
import kotlin.math.abs

enum class AreaGeofence { MUAT, BONGKAR, DI_LUAR }

data class HasilGeofenceLokal(
    val status: String,
    val ritase: Int,
    val perluDicek: Boolean,
    val transisiPenting: Boolean,
    val perubahanArea: AreaGeofence? = null,
)

class MesinGeofenceNative(
    poligonMuatJson: String,
    poligonBongkarJson: String,
    private val durasiMuatDetik: Int,
    private val durasiBongkarDetik: Int,
    statusAwal: String = "kosong",
    ritaseAwal: Int = 0,
    perluDicekAwal: Boolean = false,
    lokasiAwalArea: Pair<Double, Double>? = null,
) {
    private val poligonMuat = uraiPoligon(poligonMuatJson)
    private val poligonBongkar = uraiPoligon(poligonBongkarJson)

    var status: String = statusAwal
        private set
    var ritase: Int = ritaseAwal
        private set
    var perluDicek: Boolean = perluDicekAwal
        private set

    private var diamSejakMs: Long? = null
    private var terakhirMs: Long? = null
    private var valid: Boolean = false
    private var diLuar: Int = 0
    private var beradaDiDalamSebelumnya: Boolean = false
    private var areaNotifikasi = lokasiAwalArea?.let { (lat, lon) ->
        jenisArea(dalamPoligon(lat, lon, poligonMuat), dalamPoligon(lat, lon, poligonBongkar))
    } ?: AreaGeofence.DI_LUAR
    private var luarAreaSebelumnya = false

    fun proses(
        lat: Double,
        lon: Double,
        waktuMs: Long,
        akurasi: Double,
        kecepatan: Double,
    ): HasilGeofenceLokal {
        val statusSebelumnya = status
        val ritaseSebelumnya = ritase

        terakhirMs?.let { sebelumnya ->
            if (waktuMs <= sebelumnya) {
                return HasilGeofenceLokal(status, ritase, perluDicek, false)
            }
            if ((waktuMs - sebelumnya) > 600_000L) {
                perluDicek = true
                diamSejakMs = null
            }
        }
        terakhirMs = waktuMs

        if (!titikLayak(akurasi, kecepatan)) {
            return HasilGeofenceLokal(status, ritase, perluDicek, false)
        }

        val diMuat = dalamPoligon(lat, lon, poligonMuat)
        val diBongkar = dalamPoligon(lat, lon, poligonBongkar)
        val diDalamArea = diMuat || diBongkar
        val transisiArea = diDalamArea != beradaDiDalamSebelumnya
        beradaDiDalamSebelumnya = diDalamArea
        val areaKini = jenisArea(diMuat, diBongkar)
        // Dua titik di luar mengonfirmasi keluar agar lonjakan GPS tidak memicu notifikasi ulang.
        val perubahanArea = if (areaKini != areaNotifikasi && (diDalamArea || luarAreaSebelumnya)) {
            areaNotifikasi = areaKini
            areaKini
        } else {
            null
        }
        luarAreaSebelumnya = !diDalamArea

        if (diMuat && (status == "bermuatan" || status == "bongkar")) {
            perluDicek = true
            masukTahap("muat")
        }

        when (status) {
            "kosong" -> {
                if (diMuat) {
                    masukTahap("muat")
                } else if (diBongkar) {
                    perluDicek = true
                }
            }
            "bermuatan" -> {
                if (diBongkar) {
                    masukTahap("bongkar")
                }
            }
        }

        if (status != "muat" && status != "bongkar") {
            val penting = transisiArea || status != statusSebelumnya || ritase != ritaseSebelumnya
            return HasilGeofenceLokal(status, ritase, perluDicek, penting, perubahanArea)
        }

        val sedangMuat = status == "muat"
        val masihDiDalam = if (sedangMuat) diMuat else diBongkar
        val durasiMinMs = (if (sedangMuat) durasiMuatDetik else durasiBongkarDetik) * 1000L

        if (masihDiDalam) {
            diLuar = 0
            if (abs(kecepatan) <= 1.5) {
                val awalDiam = diamSejakMs ?: waktuMs.also { diamSejakMs = it }
                if (waktuMs - awalDiam >= durasiMinMs) {
                    valid = true
                }
            } else {
                diamSejakMs = null
            }
            val penting = transisiArea || status != statusSebelumnya
            return HasilGeofenceLokal(status, ritase, perluDicek, penting, perubahanArea)
        }

        diamSejakMs = null
        diLuar += 1
        if (diLuar < 2) {
            return HasilGeofenceLokal(status, ritase, perluDicek, transisiArea, perubahanArea)
        }

        if (sedangMuat) {
            status = if (valid) "bermuatan" else "kosong"
        } else {
            if (valid) ritase += 1
            status = if (valid) "kosong" else "bermuatan"
        }
        valid = false
        diLuar = 0

        val penting = transisiArea || status != statusSebelumnya || ritase != ritaseSebelumnya
        return HasilGeofenceLokal(status, ritase, perluDicek, penting, perubahanArea)
    }

    private fun masukTahap(tahapBaru: String) {
        status = tahapBaru
        diamSejakMs = null
        valid = false
        diLuar = 0
    }

    companion object {
        fun titikLayak(akurasi: Double, kecepatan: Double): Boolean =
            akurasi in 0.0..30.0 && kecepatan.isFinite()

        private fun jenisArea(diMuat: Boolean, diBongkar: Boolean): AreaGeofence = when {
            diMuat -> AreaGeofence.MUAT
            diBongkar -> AreaGeofence.BONGKAR
            else -> AreaGeofence.DI_LUAR
        }

        fun uraiPoligon(json: String): List<Pair<Double, Double>> {
            return try {
                val arr = JSONArray(json)
                buildList {
                    for (i in 0 until arr.length()) {
                        val pasangan = arr.optJSONArray(i) ?: continue
                        if (pasangan.length() >= 2) {
                            add(pasangan.getDouble(0) to pasangan.getDouble(1))
                        }
                    }
                }
            } catch (_: Exception) {
                emptyList()
            }
        }

        fun dalamPoligon(lat: Double, lon: Double, poligon: List<Pair<Double, Double>>): Boolean {
            if (poligon.size < 3) return false
            var diDalam = false
            var j = poligon.size - 1
            for (i in poligon.indices) {
                val (yi, xi) = poligon[i]
                val (yj, xj) = poligon[j]
                val memotong = (yi > lat) != (yj > lat) &&
                    lon < (xj - xi) * (lat - yi) / (yj - yi) + xi
                if (memotong) diDalam = !diDalam
                j = i
            }
            return diDalam
        }
    }
}
