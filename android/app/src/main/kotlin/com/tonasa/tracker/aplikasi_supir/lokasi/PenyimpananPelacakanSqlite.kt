package com.tonasa.tracker.aplikasi_supir.lokasi

import android.content.ContentValues
import android.content.Context
import android.database.Cursor
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper

data class DataSesiLokal(
    val sessionId: String,
    val pengemudiId: Int?,
    val apiOrigin: String,
    val trukId: Int,
    val nomorTruk: String,
    val mulaiMs: Long,
    val selesaiMs: Long?,
    val otomatis: Boolean,
    val selesaiTerkirim: Boolean,
    val seqBerikutnya: Int,
    val ackTerakhirMs: Long?,
    val statusPerjalanan: String,
    val ritase: Int,
    val perluDicek: Boolean,
    val pengingat12Jam: Boolean,
    val aktif: Boolean,
    val apiUrl: String,
    val rekamBergerakDetik: Int,
    val rekamDiamDetik: Int,
    val uploadDetik: Int,
    val poligonMuatJson: String,
    val poligonBongkarJson: String,
    val durasiMuatDetik: Int,
    val durasiBongkarDetik: Int,
    val areaOperasiJson: String? = null,
    val kendalaAktif: String? = null,
)

data class HasilAckPaket(
    val titikTerakui: Int,
    val pemuatanBaru: Boolean,
    val ritaseBaru: Boolean,
)

data class DataTitikLokal(
    val sessionId: String,
    val seq: Int,
    val waktuMs: Long,
    val lat: Double,
    val lon: Double,
    val akurasi: Double,
    val kecepatan: Double,
    val arah: Double,
    val baterai: Int,
    val dicas: Boolean,
    val terkirim: Boolean,
)

data class DataKejadianLokal(
    val id: Long,
    val sessionId: String,
    val waktuMs: Long,
    val jenis: String,
)

class PenyimpananPelacakanSqlite private constructor(context: Context) :
    SQLiteOpenHelper(context.applicationContext, NAMA_DB, null, VERSI_DB) {

    init {
        setWriteAheadLoggingEnabled(true)
    }

    override fun onCreate(db: SQLiteDatabase) {
        db.execSQL(
            """
            CREATE TABLE sesi_pelacakan (
                session_id TEXT PRIMARY KEY,
                pengemudi_id INTEGER,
                api_origin TEXT NOT NULL DEFAULT '',
                truk_id INTEGER NOT NULL,
                nomor_truk TEXT NOT NULL,
                mulai_ms INTEGER NOT NULL,
                selesai_ms INTEGER,
                otomatis INTEGER NOT NULL DEFAULT 0,
                selesai_terkirim INTEGER NOT NULL DEFAULT 0,
                seq_berikutnya INTEGER NOT NULL DEFAULT 0,
                ack_terakhir_ms INTEGER,
                status_perjalanan TEXT NOT NULL DEFAULT 'kosong',
                ritase INTEGER NOT NULL DEFAULT 0,
                perlu_dicek INTEGER NOT NULL DEFAULT 0,
                pengingat_12_jam INTEGER NOT NULL DEFAULT 0,
                aktif INTEGER NOT NULL DEFAULT 1,
                api_url TEXT NOT NULL,
                auth_token TEXT NOT NULL DEFAULT '',
                rekam_bergerak_s INTEGER NOT NULL DEFAULT 30,
                rekam_diam_s INTEGER NOT NULL DEFAULT 120,
                upload_s INTEGER NOT NULL DEFAULT 30,
                poligon_muat_json TEXT NOT NULL DEFAULT '[]',
                poligon_bongkar_json TEXT NOT NULL DEFAULT '[]',
                durasi_muat_s INTEGER NOT NULL DEFAULT 4,
                durasi_bongkar_s INTEGER NOT NULL DEFAULT 4,
                area_operasi_json TEXT,
                pemuatan_server_ms INTEGER NOT NULL DEFAULT 0,
                ritase_server INTEGER NOT NULL DEFAULT 0,
                kendala_aktif TEXT
            )
            """.trimIndent()
        )
        db.execSQL(
            "CREATE INDEX idx_sesi_akun_origin ON sesi_pelacakan(pengemudi_id, api_origin, mulai_ms)"
        )
        db.execSQL(
            """
            CREATE TABLE antrean_titik (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                session_id TEXT NOT NULL,
                seq INTEGER NOT NULL,
                waktu_ms INTEGER NOT NULL,
                lat REAL NOT NULL,
                lon REAL NOT NULL,
                akurasi REAL NOT NULL,
                kecepatan REAL NOT NULL,
                arah REAL NOT NULL,
                baterai INTEGER NOT NULL,
                dicas INTEGER NOT NULL,
                terkirim INTEGER NOT NULL DEFAULT 0,
                UNIQUE(session_id, seq)
            )
            """.trimIndent()
        )
        db.execSQL(
            "CREATE INDEX idx_titik_sesi_terkirim ON antrean_titik(session_id, terkirim, seq)"
        )
        db.execSQL(
            """
            CREATE TABLE antrean_kejadian (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                session_id TEXT NOT NULL,
                waktu_ms INTEGER NOT NULL,
                jenis TEXT NOT NULL,
                terkirim INTEGER NOT NULL DEFAULT 0,
                UNIQUE(session_id, jenis, waktu_ms)
            )
            """.trimIndent()
        )
    }

    override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) {
        if (oldVersion < 2) {
            // Pertahankan seluruh baris lama yang pemiliknya tidak pasti (pengemudi_id = NULL)
            // tanpa menampilkannya atau mengirimnya atas nama akun baru, serta bersihkan token plaintext.
            db.execSQL("ALTER TABLE sesi_pelacakan ADD COLUMN pengemudi_id INTEGER")
            db.execSQL("ALTER TABLE sesi_pelacakan ADD COLUMN api_origin TEXT NOT NULL DEFAULT ''")
            db.execSQL("UPDATE sesi_pelacakan SET auth_token = '', aktif = 0 WHERE pengemudi_id IS NULL")
            db.execSQL(
                "CREATE INDEX IF NOT EXISTS idx_sesi_akun_origin ON sesi_pelacakan(pengemudi_id, api_origin, mulai_ms)"
            )
        }
        if (oldVersion < 3) {
            db.execSQL("ALTER TABLE sesi_pelacakan ADD COLUMN area_operasi_json TEXT")
            db.execSQL("ALTER TABLE sesi_pelacakan ADD COLUMN pemuatan_server_ms INTEGER NOT NULL DEFAULT 0")
            db.execSQL("ALTER TABLE sesi_pelacakan ADD COLUMN ritase_server INTEGER NOT NULL DEFAULT 0")
        }
        if (oldVersion < 4) {
            db.execSQL("ALTER TABLE sesi_pelacakan ADD COLUMN kendala_aktif TEXT")
        }
    }

    @Synchronized
    fun mulaiSesiBaru(sesi: DataSesiLokal) {
        require(sesi.pengemudiId != null && sesi.pengemudiId > 0) {
            "ID pengemudi wajib ada untuk memulai sesi operasional."
        }
        require(sesi.apiOrigin.isNotBlank()) {
            "Origin server wajib ada untuk memulai sesi operasional."
        }
        val db = writableDatabase
        db.beginTransaction()
        try {
            hapusDataKedaluwarsaInternal(db, System.currentTimeMillis())
            val tutupLama = ContentValues().apply {
                put("aktif", 0)
                put("selesai_ms", sesi.mulaiMs)
            }
            db.update("sesi_pelacakan", tutupLama, "aktif = 1 AND session_id != ?", arrayOf(sesi.sessionId))

            val nilai = ContentValues().apply {
                put("session_id", sesi.sessionId)
                put("pengemudi_id", sesi.pengemudiId)
                put("api_origin", sesi.apiOrigin)
                put("truk_id", sesi.trukId)
                put("nomor_truk", sesi.nomorTruk)
                put("mulai_ms", sesi.mulaiMs)
                putNull("selesai_ms")
                put("otomatis", 0)
                put("selesai_terkirim", 0)
                put("seq_berikutnya", 0)
                putNull("ack_terakhir_ms")
                put("status_perjalanan", sesi.statusPerjalanan)
                put("ritase", sesi.ritase)
                put("perlu_dicek", if (sesi.perluDicek) 1 else 0)
                put("pengingat_12_jam", 0)
                put("aktif", 1)
                put("api_url", sesi.apiUrl)
                put("auth_token", "")
                put("rekam_bergerak_s", sesi.rekamBergerakDetik)
                put("rekam_diam_s", sesi.rekamDiamDetik)
                put("upload_s", sesi.uploadDetik)
                put("poligon_muat_json", sesi.poligonMuatJson)
                put("poligon_bongkar_json", sesi.poligonBongkarJson)
                put("durasi_muat_s", sesi.durasiMuatDetik)
                put("durasi_bongkar_s", sesi.durasiBongkarDetik)
                put("area_operasi_json", sesi.areaOperasiJson)
                putNull("kendala_aktif")
            }
            db.insertWithOnConflict("sesi_pelacakan", null, nilai, SQLiteDatabase.CONFLICT_IGNORE)
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
    }

    @Synchronized
    fun ambilSesiAktif(): DataSesiLokal? {
        readableDatabase.rawQuery(
            "SELECT * FROM sesi_pelacakan WHERE aktif = 1 AND pengemudi_id IS NOT NULL AND api_origin != '' ORDER BY mulai_ms DESC LIMIT 1",
            emptyArray()
        ).use { cursor ->
            return if (cursor.moveToFirst()) bacaSesi(cursor) else null
        }
    }

    @Synchronized
    fun ambilSesiAktifAkun(pengemudiId: Int, apiOrigin: String): DataSesiLokal? {
        val origin = PenyimpananTokenAman.normalisasiOrigin(apiOrigin)
        if (pengemudiId <= 0 || origin.isEmpty()) return null
        readableDatabase.rawQuery(
            "SELECT * FROM sesi_pelacakan WHERE aktif = 1 AND pengemudi_id = ? AND api_origin = ? ORDER BY mulai_ms DESC LIMIT 1",
            arrayOf(pengemudiId.toString(), origin)
        ).use { cursor ->
            return if (cursor.moveToFirst()) bacaSesi(cursor) else null
        }
    }

    @Synchronized
    fun ambilSesiAkun(pengemudiId: Int, apiOrigin: String): List<DataSesiLokal> {
        val origin = PenyimpananTokenAman.normalisasiOrigin(apiOrigin)
        if (pengemudiId <= 0 || origin.isEmpty()) return emptyList()
        val hasil = mutableListOf<DataSesiLokal>()
        readableDatabase.rawQuery(
            "SELECT * FROM sesi_pelacakan WHERE pengemudi_id = ? AND api_origin = ? ORDER BY mulai_ms ASC",
            arrayOf(pengemudiId.toString(), origin)
        ).use { cursor ->
            while (cursor.moveToNext()) {
                hasil.add(bacaSesi(cursor))
            }
        }
        return hasil
    }

    @Synchronized
    fun tambahTitik(
        sessionId: String,
        waktuMs: Long,
        lat: Double,
        lon: Double,
        akurasi: Double,
        kecepatan: Double,
        arah: Double,
        baterai: Int,
        dicas: Boolean,
    ): DataTitikLokal? {
        val db = writableDatabase
        db.beginTransaction()
        try {
            hapusDataKedaluwarsaInternal(db, waktuMs)
            val seq = db.rawQuery(
                "SELECT seq_berikutnya FROM sesi_pelacakan WHERE session_id = ? AND pengemudi_id IS NOT NULL",
                arrayOf(sessionId)
            ).use { c -> if (c.moveToFirst()) c.getInt(0) else return null }

            val nilai = ContentValues().apply {
                put("session_id", sessionId)
                put("seq", seq)
                put("waktu_ms", waktuMs)
                put("lat", lat)
                put("lon", lon)
                put("akurasi", akurasi)
                put("kecepatan", kecepatan)
                put("arah", arah)
                put("baterai", baterai)
                put("dicas", if (dicas) 1 else 0)
                put("terkirim", 0)
            }
            db.insertWithOnConflict("antrean_titik", null, nilai, SQLiteDatabase.CONFLICT_IGNORE)

            val updateSesi = ContentValues().apply {
                put("seq_berikutnya", seq + 1)
            }
            db.update("sesi_pelacakan", updateSesi, "session_id = ?", arrayOf(sessionId))
            db.setTransactionSuccessful()
            return DataTitikLokal(
                sessionId = sessionId,
                seq = seq,
                waktuMs = waktuMs,
                lat = lat,
                lon = lon,
                akurasi = akurasi,
                kecepatan = kecepatan,
                arah = arah,
                baterai = baterai,
                dicas = dicas,
                terkirim = false,
            )
        } finally {
            db.endTransaction()
        }
    }

    @Synchronized
    fun tambahKejadian(sessionId: String, waktuMs: Long, jenis: String) {
        val nilai = ContentValues().apply {
            put("session_id", sessionId)
            put("waktu_ms", waktuMs)
            put("jenis", jenis)
            put("terkirim", 0)
        }
        writableDatabase.insertWithOnConflict(
            "antrean_kejadian",
            null,
            nilai,
            SQLiteDatabase.CONFLICT_IGNORE
        )
    }

    @Synchronized
    fun catatKendalaLapangan(sessionId: String, waktuMs: Long, jenis: String): Boolean {
        if (jenis !in JENIS_KENDALA_DIIZINKAN) return false
        val db = writableDatabase
        db.beginTransaction()
        try {
            val aktif = db.rawQuery(
                "SELECT 1 FROM sesi_pelacakan WHERE session_id = ? AND aktif = 1",
                arrayOf(sessionId),
            ).use { it.moveToFirst() }
            if (!aktif) return false

            val nilaiKejadian = ContentValues().apply {
                put("session_id", sessionId)
                put("waktu_ms", waktuMs)
                put("jenis", jenis)
                put("terkirim", 0)
            }
            db.insertWithOnConflict(
                "antrean_kejadian",
                null,
                nilaiKejadian,
                SQLiteDatabase.CONFLICT_IGNORE,
            )

            val updateSesi = ContentValues().apply {
                if (jenis == "issue_resolved") {
                    putNull("kendala_aktif")
                } else {
                    put("kendala_aktif", jenis)
                }
            }
            db.update("sesi_pelacakan", updateSesi, "session_id = ?", arrayOf(sessionId))
            db.setTransactionSuccessful()
            return true
        } finally {
            db.endTransaction()
        }
    }

    @Synchronized
    fun perbaruiStatusLokal(
        sessionId: String,
        status: String,
        ritase: Int,
        perluDicek: Boolean,
        pengingat12Jam: Boolean,
    ) {
        val nilai = ContentValues().apply {
            put("status_perjalanan", status)
            put("ritase", ritase)
            put("perlu_dicek", if (perluDicek) 1 else 0)
            put("pengingat_12_jam", if (pengingat12Jam) 1 else 0)
        }
        writableDatabase.update("sesi_pelacakan", nilai, "session_id = ?", arrayOf(sessionId))
    }

    @Synchronized
    fun tandaiSelesai(sessionId: String, selesaiMs: Long, otomatis: Boolean) {
        val nilai = ContentValues().apply {
            put("aktif", 0)
            put("selesai_ms", selesaiMs)
            put("otomatis", if (otomatis) 1 else 0)
            putNull("kendala_aktif")
        }
        writableDatabase.update(
            "sesi_pelacakan",
            nilai,
            "session_id = ? AND aktif = 1",
            arrayOf(sessionId)
        )
    }

    @Synchronized
    fun perbaruiUrlServerAkun(pengemudiId: Int, apiUrl: String) {
        val origin = PenyimpananTokenAman.normalisasiOrigin(apiUrl)
        if (pengemudiId <= 0 || origin.isEmpty()) return
        val nilai = ContentValues().apply {
            put("api_url", apiUrl)
        }
        writableDatabase.update(
            "sesi_pelacakan",
            nilai,
            "pengemudi_id = ? AND api_origin = ?",
            arrayOf(pengemudiId.toString(), origin)
        )
    }

    @Synchronized
    fun ambilSesiPerluSinkron(): List<DataSesiLokal> {
        val daftar = mutableListOf<DataSesiLokal>()
        // Hanya kirim sesi yang pemilik & servernya pasti (pengemudi_id IS NOT NULL dan api_origin != '').
        // Data versi lama tanpa pemilik disimpan utuh tanpa pernah dikirim atas nama akun lain.
        val sql = """
            SELECT s.* FROM sesi_pelacakan s
            WHERE s.pengemudi_id IS NOT NULL
              AND s.api_origin != ''
              AND (
                  EXISTS (SELECT 1 FROM antrean_titik t WHERE t.session_id = s.session_id AND t.terkirim = 0)
                  OR EXISTS (SELECT 1 FROM antrean_kejadian k WHERE k.session_id = s.session_id AND k.terkirim = 0)
                  OR (s.selesai_ms IS NOT NULL AND s.selesai_terkirim = 0)
              )
            ORDER BY s.mulai_ms ASC
        """.trimIndent()
        readableDatabase.rawQuery(sql, emptyArray()).use { cursor ->
            while (cursor.moveToNext()) {
                daftar.add(bacaSesi(cursor))
            }
        }
        return daftar
    }

    @Synchronized
    fun adaSesiPerluSinkronDenganToken(context: Context): Boolean {
        return ambilSesiPerluSinkron().any { sesi ->
            val pid = sesi.pengemudiId ?: return@any false
            !PenyimpananTokenAman.ambilToken(context, sesi.apiOrigin, pid).isNullOrBlank()
        }
    }

    @Synchronized
    fun adaAntreanBelumTuntasUntukAkun(pengemudiId: Int, apiOrigin: String): Boolean {
        val origin = PenyimpananTokenAman.normalisasiOrigin(apiOrigin)
        if (pengemudiId <= 0 || origin.isEmpty()) return false
        val sql = """
            SELECT 1 FROM sesi_pelacakan s
            WHERE s.pengemudi_id = ? AND s.api_origin = ?
              AND (
                  s.aktif = 1
                  OR EXISTS (SELECT 1 FROM antrean_titik t WHERE t.session_id = s.session_id AND t.terkirim = 0)
                  OR EXISTS (SELECT 1 FROM antrean_kejadian k WHERE k.session_id = s.session_id AND k.terkirim = 0)
                  OR (s.selesai_ms IS NOT NULL AND s.selesai_terkirim = 0)
              )
            LIMIT 1
        """.trimIndent()
        readableDatabase.rawQuery(sql, arrayOf(pengemudiId.toString(), origin)).use { c ->
            return c.moveToFirst()
        }
    }

    @Synchronized
    fun ambilPaketTitikPending(sessionId: String, batas: Int = MAKS_TITIK_PER_PAKET): List<DataTitikLokal> {
        val hasil = mutableListOf<DataTitikLokal>()
        readableDatabase.rawQuery(
            "SELECT * FROM antrean_titik WHERE session_id = ? AND terkirim = 0 ORDER BY seq ASC LIMIT ?",
            arrayOf(sessionId, batas.toString())
        ).use { cursor ->
            while (cursor.moveToNext()) {
                hasil.add(bacaTitik(cursor))
            }
        }
        return hasil
    }

    @Synchronized
    fun ambilPaketKejadianPending(sessionId: String, batas: Int = 100): List<DataKejadianLokal> {
        val hasil = mutableListOf<DataKejadianLokal>()
        readableDatabase.rawQuery(
            "SELECT id, session_id, waktu_ms, jenis FROM antrean_kejadian WHERE session_id = ? AND terkirim = 0 ORDER BY waktu_ms ASC LIMIT ?",
            arrayOf(sessionId, batas.toString())
        ).use { cursor ->
            while (cursor.moveToNext()) {
                hasil.add(
                    DataKejadianLokal(
                        id = cursor.getLong(0),
                        sessionId = cursor.getString(1),
                        waktuMs = cursor.getLong(2),
                        jenis = cursor.getString(3),
                    )
                )
            }
        }
        return hasil
    }

    @Synchronized
    fun konfirmasiAckPaket(
        sessionId: String,
        ackSeq: Int,
        idKejadian: List<Long>,
        waktuAckMs: Long,
        statusServer: String,
        ritaseServer: Int,
        perluDicekServer: Boolean,
        rekamBergerakDetik: Int,
        rekamDiamDetik: Int,
        uploadDetik: Int,
        areaOperasiJson: String?,
        pemuatanTerakhirMs: Long?,
    ): HasilAckPaket {
        val db = writableDatabase
        db.beginTransaction()
        try {
            val nilaiTitik = ContentValues().apply { put("terkirim", 1) }
            val terakui = db.update(
                "antrean_titik",
                nilaiTitik,
                "session_id = ? AND terkirim = 0 AND seq <= ?",
                arrayOf(sessionId, ackSeq.toString())
            )
            if (idKejadian.isNotEmpty()) {
                val tandaTanya = idKejadian.joinToString(",") { "?" }
                val argumen = idKejadian.map { it.toString() }.toTypedArray()
                val nilaiKejadian = ContentValues().apply { put("terkirim", 1) }
                db.update("antrean_kejadian", nilaiKejadian, "id IN ($tandaTanya)", argumen)
                db.delete("antrean_kejadian", "terkirim = 1", emptyArray())
            }

            db.execSQL(
                """
                DELETE FROM antrean_titik
                WHERE session_id = ? AND terkirim = 1 AND id NOT IN (
                    SELECT id FROM antrean_titik WHERE session_id = ? ORDER BY seq DESC LIMIT 200
                )
                """.trimIndent(),
                arrayOf(sessionId, sessionId)
            )

            val sesiLama = ambilSesiByIdInternal(db, sessionId)
            val ritaseGabungan = maxOf(sesiLama?.ritase ?: 0, ritaseServer)
            val perluDicekGabungan = (sesiLama?.perluDicek == true) || perluDicekServer
            val updateSesi = ContentValues().apply {
                put("ack_terakhir_ms", waktuAckMs)
                put("status_perjalanan", statusServer)
                put("ritase", ritaseGabungan)
                put("perlu_dicek", if (perluDicekGabungan) 1 else 0)
                put("rekam_bergerak_s", rekamBergerakDetik)
                put("rekam_diam_s", rekamDiamDetik)
                put("upload_s", uploadDetik)
                if (areaOperasiJson != null) put("area_operasi_json", areaOperasiJson)
            }
            db.update("sesi_pelacakan", updateSesi, "session_id = ?", arrayOf(sessionId))
            val pemuatanBaru = pemuatanTerakhirMs != null && db.update(
                "sesi_pelacakan",
                ContentValues().apply { put("pemuatan_server_ms", pemuatanTerakhirMs) },
                "session_id = ? AND pemuatan_server_ms < ?",
                arrayOf(sessionId, pemuatanTerakhirMs.toString()),
            ) > 0
            val ritaseBaru = db.update(
                "sesi_pelacakan",
                ContentValues().apply { put("ritase_server", ritaseServer) },
                "session_id = ? AND ritase_server < ?",
                arrayOf(sessionId, ritaseServer.toString()),
            ) > 0
            db.setTransactionSuccessful()
            return HasilAckPaket(terakui, pemuatanBaru, ritaseBaru)
        } finally {
            db.endTransaction()
        }
    }

    @Synchronized
    fun konfirmasiSelesaiTerkirim(sessionId: String) {
        val nilai = ContentValues().apply { put("selesai_terkirim", 1) }
        writableDatabase.update("sesi_pelacakan", nilai, "session_id = ?", arrayOf(sessionId))
    }

    @Synchronized
    fun ambilTitikJejak(sessionId: String, batas: Int = 200): List<DataTitikLokal> {
        val terbalik = mutableListOf<DataTitikLokal>()
        readableDatabase.rawQuery(
            "SELECT * FROM antrean_titik WHERE session_id = ? ORDER BY seq DESC LIMIT ?",
            arrayOf(sessionId, batas.toString())
        ).use { cursor ->
            while (cursor.moveToNext()) {
                terbalik.add(bacaTitik(cursor))
            }
        }
        return terbalik.asReversed()
    }

    @Synchronized
    fun hitungPending(sessionId: String): Int {
        readableDatabase.rawQuery(
            "SELECT COUNT(*) FROM antrean_titik WHERE session_id = ? AND terkirim = 0",
            arrayOf(sessionId)
        ).use { c ->
            return if (c.moveToFirst()) c.getInt(0) else 0
        }
    }

    @Synchronized
    fun bangunPayloadStatus(
        pengemudiId: Int?,
        apiOrigin: String,
        sekarangMs: Long,
        gpsAktif: Boolean,
        izinLokasi: Boolean,
        baterai: Int,
        sedangDicas: Boolean,
        sedangKirim: Boolean,
        gagalKirim: Boolean,
        opsiPengembangAktif: Boolean = false,
        lokasiPalsu: Boolean = false,
    ): Map<String, Any?> {
        val origin = PenyimpananTokenAman.normalisasiOrigin(apiOrigin)
        if (pengemudiId == null || pengemudiId <= 0 || origin.isEmpty()) {
            return mapOf(
                "terkini" to null,
                "riwayat" to emptyList<Map<String, Any?>>(),
            )
        }
        val semuaSesi = ambilSesiAkun(pengemudiId, origin)
        val sesiTerkini = semuaSesi.lastOrNull()
        val daftarRiwayat = semuaSesi.filter { !it.aktif }.map { sesi ->
            petaSnapshotSesi(
                sesi = sesi,
                sekarangMs = sekarangMs,
                sertakanJejak = false,
                gpsAktif = gpsAktif,
                izinLokasi = izinLokasi,
                baterai = baterai,
                sedangDicas = sedangDicas,
                sedangKirim = sedangKirim,
                gagalKirim = gagalKirim,
                opsiPengembangAktif = opsiPengembangAktif,
                lokasiPalsu = false,
            )
        }
        val terkiniMap = sesiTerkini?.let { sesi ->
            petaSnapshotSesi(
                sesi = sesi,
                sekarangMs = sekarangMs,
                sertakanJejak = true,
                gpsAktif = gpsAktif,
                izinLokasi = izinLokasi,
                baterai = baterai,
                sedangDicas = sedangDicas,
                sedangKirim = sedangKirim,
                gagalKirim = gagalKirim,
                opsiPengembangAktif = opsiPengembangAktif,
                lokasiPalsu = sesi.aktif && lokasiPalsu,
            )
        }
        return mapOf(
            "pengemudiId" to pengemudiId,
            "apiOrigin" to origin,
            "terkini" to terkiniMap,
            "areaOperasiJson" to sesiTerkini?.areaOperasiJson,
            "riwayat" to daftarRiwayat,
        )
    }

    private fun petaSnapshotSesi(
        sesi: DataSesiLokal,
        sekarangMs: Long,
        sertakanJejak: Boolean,
        gpsAktif: Boolean,
        izinLokasi: Boolean,
        baterai: Int,
        sedangDicas: Boolean,
        sedangKirim: Boolean,
        gagalKirim: Boolean,
        opsiPengembangAktif: Boolean,
        lokasiPalsu: Boolean,
    ): Map<String, Any?> {
        val waktuAkhir = if (sesi.aktif) maxOf(sekarangMs, sesi.mulaiMs) else (sesi.selesaiMs ?: sekarangMs)
        val durasiDetik = maxOf(0L, (waktuAkhir - sesi.mulaiMs) / 1000L)
        val belumTerkirim = hitungPending(sesi.sessionId)
        val titikTerkirim = maxOf(0, sesi.seqBerikutnya - belumTerkirim)
        val jejak = if (sertakanJejak) ambilTitikJejak(sesi.sessionId, 200) else ambilTitikJejak(sesi.sessionId, 1)
        val posisiTerakhir = jejak.lastOrNull()
        val selesaiTerkonfirmasi = sesi.selesaiMs == null || sesi.selesaiTerkirim

        return mapOf(
            "sessionId" to sesi.sessionId,
            "pengemudiId" to sesi.pengemudiId,
            "nomorTruk" to sesi.nomorTruk,
            "aktif" to sesi.aktif,
            "waktuMs" to waktuAkhir,
            "durasiDetik" to durasiDetik,
            "posisi" to posisiTerakhir?.let(::petaTitik),
            "jejak" to if (sertakanJejak) jejak.map(::petaTitik) else emptyList<Map<String, Any?>>(),
            "status" to sesi.statusPerjalanan,
            "ritase" to sesi.ritase,
            "belumTerkirim" to belumTerkirim,
            "titikTerkirim" to titikTerkirim,
            "kirimTerakhirMs" to sesi.ackTerakhirMs,
            "gpsAktif" to gpsAktif,
            "izinLokasi" to izinLokasi,
            "baterai" to baterai,
            "sedangDicas" to sedangDicas,
            "sedangKirim" to sedangKirim,
            "gagalKirim" to gagalKirim,
            "pengingat12Jam" to sesi.pengingat12Jam,
            "otomatis" to sesi.otomatis,
            "perluDicek" to sesi.perluDicek,
            "selesaiTerkonfirmasi" to selesaiTerkonfirmasi,
            "opsiPengembangAktif" to opsiPengembangAktif,
            "lokasiPalsu" to lokasiPalsu,
            "kendalaAktif" to (if (sesi.aktif) sesi.kendalaAktif else null),
        )
    }

    private fun petaTitik(t: DataTitikLokal): Map<String, Any?> = mapOf(
        "sessionId" to t.sessionId,
        "seq" to t.seq,
        "waktuMs" to t.waktuMs,
        "lat" to t.lat,
        "lon" to t.lon,
        "akurasi" to t.akurasi,
        "kecepatan" to t.kecepatan,
        "arah" to t.arah,
    )

    @Synchronized
    fun resetAkun(pengemudiId: Int?, apiOrigin: String) {
        val db = writableDatabase
        db.beginTransaction()
        try {
            val origin = PenyimpananTokenAman.normalisasiOrigin(apiOrigin)
            if (pengemudiId != null && pengemudiId > 0 && origin.isNotEmpty()) {
                val daftarId = mutableListOf<String>()
                db.rawQuery(
                    "SELECT session_id FROM sesi_pelacakan WHERE pengemudi_id = ? AND api_origin = ?",
                    arrayOf(pengemudiId.toString(), origin)
                ).use { c ->
                    while (c.moveToNext()) daftarId.add(c.getString(0))
                }
                for (id in daftarId) {
                    db.delete("antrean_titik", "session_id = ?", arrayOf(id))
                    db.delete("antrean_kejadian", "session_id = ?", arrayOf(id))
                }
                db.delete(
                    "sesi_pelacakan",
                    "pengemudi_id = ? AND api_origin = ?",
                    arrayOf(pengemudiId.toString(), origin)
                )
            }
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
    }

    private fun hapusDataKedaluwarsaInternal(db: SQLiteDatabase, sekarangMs: Long) {
        val batasMs = sekarangMs - BATAS_RETENSI_7_HARI_MS
        db.delete("antrean_titik", "waktu_ms < ?", arrayOf(batasMs.toString()))
        db.delete("antrean_kejadian", "waktu_ms < ?", arrayOf(batasMs.toString()))
    }

    private fun ambilSesiByIdInternal(db: SQLiteDatabase, sessionId: String): DataSesiLokal? {
        db.rawQuery("SELECT * FROM sesi_pelacakan WHERE session_id = ?", arrayOf(sessionId)).use { c ->
            return if (c.moveToFirst()) bacaSesi(c) else null
        }
    }

    private fun bacaSesi(c: Cursor): DataSesiLokal {
        val idxPengemudi = c.getColumnIndexOrThrow("pengemudi_id")
        val idxSelesai = c.getColumnIndexOrThrow("selesai_ms")
        val idxAck = c.getColumnIndexOrThrow("ack_terakhir_ms")
        val idxKendala = c.getColumnIndex("kendala_aktif")
        return DataSesiLokal(
            sessionId = c.getString(c.getColumnIndexOrThrow("session_id")),
            pengemudiId = if (c.isNull(idxPengemudi)) null else c.getInt(idxPengemudi),
            apiOrigin = c.getString(c.getColumnIndexOrThrow("api_origin")),
            trukId = c.getInt(c.getColumnIndexOrThrow("truk_id")),
            nomorTruk = c.getString(c.getColumnIndexOrThrow("nomor_truk")),
            mulaiMs = c.getLong(c.getColumnIndexOrThrow("mulai_ms")),
            selesaiMs = if (c.isNull(idxSelesai)) null else c.getLong(idxSelesai),
            otomatis = c.getInt(c.getColumnIndexOrThrow("otomatis")) != 0,
            selesaiTerkirim = c.getInt(c.getColumnIndexOrThrow("selesai_terkirim")) != 0,
            seqBerikutnya = c.getInt(c.getColumnIndexOrThrow("seq_berikutnya")),
            ackTerakhirMs = if (c.isNull(idxAck)) null else c.getLong(idxAck),
            statusPerjalanan = c.getString(c.getColumnIndexOrThrow("status_perjalanan")),
            ritase = c.getInt(c.getColumnIndexOrThrow("ritase")),
            perluDicek = c.getInt(c.getColumnIndexOrThrow("perlu_dicek")) != 0,
            pengingat12Jam = c.getInt(c.getColumnIndexOrThrow("pengingat_12_jam")) != 0,
            aktif = c.getInt(c.getColumnIndexOrThrow("aktif")) != 0,
            apiUrl = c.getString(c.getColumnIndexOrThrow("api_url")),
            rekamBergerakDetik = c.getInt(c.getColumnIndexOrThrow("rekam_bergerak_s")),
            rekamDiamDetik = c.getInt(c.getColumnIndexOrThrow("rekam_diam_s")),
            uploadDetik = c.getInt(c.getColumnIndexOrThrow("upload_s")),
            poligonMuatJson = c.getString(c.getColumnIndexOrThrow("poligon_muat_json")),
            poligonBongkarJson = c.getString(c.getColumnIndexOrThrow("poligon_bongkar_json")),
            durasiMuatDetik = c.getInt(c.getColumnIndexOrThrow("durasi_muat_s")),
            durasiBongkarDetik = c.getInt(c.getColumnIndexOrThrow("durasi_bongkar_s")),
            areaOperasiJson = c.getString(c.getColumnIndexOrThrow("area_operasi_json")),
            kendalaAktif = if (idxKendala >= 0 && !c.isNull(idxKendala)) c.getString(idxKendala) else null,
        )
    }

    private fun bacaTitik(c: Cursor): DataTitikLokal = DataTitikLokal(
        sessionId = c.getString(c.getColumnIndexOrThrow("session_id")),
        seq = c.getInt(c.getColumnIndexOrThrow("seq")),
        waktuMs = c.getLong(c.getColumnIndexOrThrow("waktu_ms")),
        lat = c.getDouble(c.getColumnIndexOrThrow("lat")),
        lon = c.getDouble(c.getColumnIndexOrThrow("lon")),
        akurasi = c.getDouble(c.getColumnIndexOrThrow("akurasi")),
        kecepatan = c.getDouble(c.getColumnIndexOrThrow("kecepatan")),
        arah = c.getDouble(c.getColumnIndexOrThrow("arah")),
        baterai = c.getInt(c.getColumnIndexOrThrow("baterai")),
        dicas = c.getInt(c.getColumnIndexOrThrow("dicas")) != 0,
        terkirim = c.getInt(c.getColumnIndexOrThrow("terkirim")) != 0,
    )

    companion object {
        private const val NAMA_DB = "tracker_pelacakan.db"
        private const val VERSI_DB = 4
        const val MAKS_TITIK_PER_PAKET = 500
        private const val BATAS_RETENSI_7_HARI_MS = 7L * 24L * 60L * 60L * 1000L
        val JENIS_KENDALA_DIIZINKAN = setOf(
            "issue_mechanical",
            "issue_queue",
            "issue_road",
            "driver_rest",
            "issue_resolved",
        )

        @Volatile
        private var instans: PenyimpananPelacakanSqlite? = null

        fun ambil(context: Context): PenyimpananPelacakanSqlite {
            return instans ?: synchronized(this) {
                instans ?: PenyimpananPelacakanSqlite(context).also { instans = it }
            }
        }
    }
}
