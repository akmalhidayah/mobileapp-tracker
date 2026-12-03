package com.tonasa.tracker.aplikasi_supir.lokasi

import org.json.JSONArray
import org.json.JSONObject
import java.io.BufferedReader
import java.io.InputStreamReader
import java.net.HttpURLConnection
import java.net.URL
import java.time.Instant
import java.util.Locale

data class BalasanTracksServer(
    val ackSeq: Int,
    val status: String,
    val ritase: Int,
    val perluDicek: Boolean,
    val rekamBergerakDetik: Int,
    val rekamDiamDetik: Int,
    val uploadDetik: Int,
    val areaOperasiJson: String?,
    val pemuatanTerakhirMs: Long?
)

object PengirimTelemetriHttp {
    private const val BATAS_KONEKSI_MS = 12_000
    private const val BATAS_BACA_MS = 15_000

    fun kirimPaketTitik(
        apiUrl: String,
        authToken: String,
        sessionId: String,
        trukId: Int,
        versiAplikasi: String,
        titik: List<DataTitikLokal>,
        kejadian: List<DataKejadianLokal>,
        rekamBergerakBawaan: Int,
        rekamDiamBawaan: Int,
        uploadBawaan: Int,
    ): BalasanTracksServer {
        val pointsJson = JSONArray()
        for (item in titik) {
            pointsJson.put(
                JSONObject().apply {
                    put("seq", item.seq)
                    put("t", Instant.ofEpochMilli(item.waktuMs).toString())
                    put("lat", item.lat)
                    put("lon", item.lon)
                    put("acc", bulatkan(item.akurasi, 2))
                    put("spd", bulatkan(item.kecepatan, 2))
                    put("brg", bulatkan(item.arah, 1))
                    put("bat", item.baterai)
                    put("chg", item.dicas)
                }
            )
        }

        val eventsJson = JSONArray()
        for (ev in kejadian) {
            eventsJson.put(
                JSONObject().apply {
                    put("t", Instant.ofEpochMilli(ev.waktuMs).toString())
                    put("type", ev.jenis)
                }
            )
        }

        val body = JSONObject().apply {
            put("session_id", sessionId)
            put("truck_id", trukId)
            put("app_version", versiAplikasi)
            put("points", pointsJson)
            if (eventsJson.length() > 0) {
                put("events", eventsJson)
            }
        }

        val (kodeStatus, teksRespons) = postJson(
            urlLengkap = gabungUrl(apiUrl, "/api/v1/tracks/"),
            authToken = authToken,
            bodyJson = body.toString(),
        )
        if (kodeStatus != 200) {
            throw IllegalStateException("Gagal kirim telemetri: HTTP $kodeStatus")
        }

        val json = JSONObject(teksRespons)
        val cfg = json.optJSONObject("config")
        return BalasanTracksServer(
            ackSeq = json.getInt("ack_seq"),
            status = json.optString("status", "kosong"),
            ritase = json.optInt("ritase", 0),
            perluDicek = json.optBoolean("perlu_dicek", false),
            rekamBergerakDetik = maxOf(5, cfg?.optInt("record_moving_s", rekamBergerakBawaan) ?: rekamBergerakBawaan),
            rekamDiamDetik = maxOf(15, cfg?.optInt("record_idle_s", rekamDiamBawaan) ?: rekamDiamBawaan),
            uploadDetik = maxOf(5, cfg?.optInt("upload_s", uploadBawaan) ?: uploadBawaan),
            areaOperasiJson = json.optJSONArray("areas")?.toString(),
            pemuatanTerakhirMs = json.optLong("pemuatan_terakhir_ms", 0L).takeIf { it > 0 },
        )
    }

    fun kirimSelesaiShift(
        apiUrl: String,
        authToken: String,
        sessionId: String,
        selesaiMs: Long,
        otomatis: Boolean,
    ) {
        val body = JSONObject().apply {
            put("session_id", sessionId)
            put("selesai", Instant.ofEpochMilli(selesaiMs).toString())
            put("otomatis", otomatis)
        }
        val (kodeStatus, _) = postJson(
            urlLengkap = gabungUrl(apiUrl, "/api/v1/driver/shifts/stop/"),
            authToken = authToken,
            bodyJson = body.toString(),
        )
        if (kodeStatus != 200 && kodeStatus != 204 && kodeStatus != 404) {
            throw IllegalStateException("Gagal menutup shift di server: HTTP $kodeStatus")
        }
    }

    private fun postJson(
        urlLengkap: String,
        authToken: String,
        bodyJson: String,
    ): Pair<Int, String> {
        val koneksi = (URL(urlLengkap).openConnection() as HttpURLConnection).apply {
            requestMethod = "POST"
            instanceFollowRedirects = false
            connectTimeout = BATAS_KONEKSI_MS
            readTimeout = BATAS_BACA_MS
            doOutput = true
            setRequestProperty("Accept", "application/json")
            setRequestProperty("Content-Type", "application/json; charset=utf-8")
            setRequestProperty("Authorization", "Bearer $authToken")
        }
        return try {
            koneksi.outputStream.use { out ->
                out.write(bodyJson.toByteArray(Charsets.UTF_8))
            }
            val kode = koneksi.responseCode
            val aliran = if (kode in 200..299) koneksi.inputStream else koneksi.errorStream
            val teks = aliran?.use { stream ->
                BufferedReader(InputStreamReader(stream, Charsets.UTF_8)).readText()
            } ?: ""
            kode to teks
        } finally {
            koneksi.disconnect()
        }
    }

    private fun gabungUrl(dasar: String, path: String): String {
        return dasar.trimEnd('/') + path
    }

    private fun bulatkan(nilai: Double, desimal: Int): Double {
        if (!nilai.isFinite()) return 0.0
        return String.format(Locale.US, "%.${desimal}f", nilai).toDouble()
    }
}
