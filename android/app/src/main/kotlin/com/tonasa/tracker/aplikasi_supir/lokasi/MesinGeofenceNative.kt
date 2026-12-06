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
    durasiMuatDetik: Int,
    durasiBongkarDetik: Int,
    statusAwal: String = "kosong",
    ritaseAwal: Int = 0,
    perluDicekAwal: Boolean = false,
    lokasiAwalArea: Pair<Double, Double>? = null,
    areaOperasiJson: String? = null,
) {
    private data class Zona(
        val jenis: AreaGeofence,
        val poligon: List<Pair<Double, Double>>,
        val durasiDetik: Long,
    )

    private var areaTerpasang = areaOperasiJson
    private var zona = uraiAreaServer(areaOperasiJson) ?: listOf(
        Zona(AreaGeofence.MUAT, uraiPoligon(poligonMuatJson), durasiMuatDetik.toLong()),
        Zona(AreaGeofence.BONGKAR, uraiPoligon(poligonBongkarJson), durasiBongkarDetik.toLong()),
    )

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
    private var baruSelesaiBongkar: Boolean = false
    private var beradaDiDalamSebelumnya: Boolean = false
    private var areaNotifikasi = lokasiAwalArea?.let { (lat, lon) ->
        zona.firstOrNull { dalamPoligon(lat, lon, it.poligon) }?.jenis
    } ?: AreaGeofence.DI_LUAR
    private var luarAreaSebelumnya = false

    fun perbaruiAreaServer(json: String) {
        if (json == areaTerpasang) return
        val areaBaru = uraiAreaServer(json) ?: return
        val berubah = zona != areaBaru
        areaTerpasang = json
        zona = areaBaru
        if (berubah) {
            diamSejakMs = null
            valid = false
        }
    }

    private fun uraiAreaServer(json: String?): List<Zona>? {
        if (json == null) return null
        return runCatching {
            val daftar = JSONArray(json)
            buildList {
                for (i in 0 until daftar.length()) {
                    val item = daftar.optJSONObject(i) ?: continue
                    val jenis = when (item.optString("jenis")) {
                        "muat" -> AreaGeofence.MUAT
                        "bongkar" -> AreaGeofence.BONGKAR
                        else -> continue
                    }
                    val bentuk = item.optJSONArray("poligon") ?: continue
                    val titik = uraiPoligon(bentuk.toString())
                    if (titik.size < 3 || titik.size != bentuk.length()) continue
                    val defaultDurasi = if (jenis == AreaGeofence.BONGKAR) 10L else 4L
                    add(Zona(jenis, titik, item.optLong("durasi_minimum_detik", defaultDurasi).coerceAtLeast(0L)))
                }
            }.sortedBy { it.jenis }
        }.getOrNull()
    }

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
            }
            if ((waktuMs - sebelumnya) > 180_000L) {
                diamSejakMs = null
            }
        }
        terakhirMs = waktuMs

        if (!titikLayak(akurasi, kecepatan)) {
            return HasilGeofenceLokal(status, ritase, perluDicek, false)
        }

        val areaMuat = zona.firstOrNull { it.jenis == AreaGeofence.MUAT && dalamPoligon(lat, lon, it.poligon) }
        val areaBongkar = zona.firstOrNull { it.jenis == AreaGeofence.BONGKAR && dalamPoligon(lat, lon, it.poligon) }
        val diMuat = areaMuat != null
        val diBongkar = areaBongkar != null
        if (!diBongkar) {
            baruSelesaiBongkar = false
        }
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
            baruSelesaiBongkar = false
            masukTahap("muat", waktuMs)
        }

        when (status) {
            "kosong" -> {
                if (diMuat) {
                    baruSelesaiBongkar = false
                    masukTahap("muat", waktuMs)
                } else if (diBongkar && !baruSelesaiBongkar) {
                    perluDicek = true
                }
            }
            "bermuatan" -> {
                if (diBongkar) {
                    masukTahap("bongkar", waktuMs)
                }
            }
        }

        if (status != "muat" && status != "bongkar") {
            val penting = transisiArea || status != statusSebelumnya || ritase != ritaseSebelumnya
            return HasilGeofenceLokal(status, ritase, perluDicek, penting, perubahanArea)
        }

        val sedangMuat = status == "muat"
        val areaAktif = if (sedangMuat) areaMuat else areaBongkar

        if (areaAktif != null) {
            val durasiMinMs = areaAktif.durasiDetik * 1000L
            diLuar = 0
            val awalBerada = diamSejakMs ?: waktuMs.also { diamSejakMs = it }
            if (waktuMs - awalBerada >= durasiMinMs) {
                if (sedangMuat) {
                    valid = true
                } else {
                    ritase += 1
                    status = "kosong"
                    valid = false
                    diamSejakMs = null
                    diLuar = 0
                    baruSelesaiBongkar = true
                }
            }
            val penting = transisiArea || status != statusSebelumnya || ritase != ritaseSebelumnya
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

    private fun masukTahap(tahapBaru: String, waktuMasukMs: Long) {
        status = tahapBaru
        diamSejakMs = waktuMasukMs
        valid = false
        diLuar = 0
    }

    companion object {
        fun titikLayak(akurasi: Double, kecepatan: Double): Boolean =
            akurasi in 0.0..30.0 && abs(kecepatan) <= 45.0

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
                            val lat = pasangan.getDouble(0)
                            val lon = pasangan.getDouble(1)
                            if (lat in -90.0..90.0 && lon in -180.0..180.0) add(lat to lon)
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
