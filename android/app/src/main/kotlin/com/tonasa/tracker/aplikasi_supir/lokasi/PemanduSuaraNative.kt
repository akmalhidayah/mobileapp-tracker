package com.tonasa.tracker.aplikasi_supir.lokasi

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import java.util.ArrayDeque
import java.util.Locale
import kotlin.math.ceil

/** Panduan suara berbahasa Indonesia untuk foreground service pelacakan. */
class PemanduSuaraNative(context: Context) {
    private data class PerubahanVolume(val awal: Int, val diterapkan: Int)

    private val handler = Handler(Looper.getMainLooper())
    private val audioManager = context.getSystemService(AudioManager::class.java)
    private val atributAudio = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_ASSISTANCE_NAVIGATION_GUIDANCE)
        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
        .build()
    private val pendengarFokus = AudioManager.OnAudioFocusChangeListener { perubahan ->
        if (perubahan == AudioManager.AUDIOFOCUS_LOSS || perubahan == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT) {
            handler.post { hentikanUcapan() }
        }
    }
    private val permintaanFokus = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
        AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
            .setAudioAttributes(atributAudio)
            .setOnAudioFocusChangeListener(pendengarFokus, handler)
            .build()
    } else {
        null
    }

    private val antrean = ArrayDeque<String>()
    private val waktuTopikTerakhirMs = HashMap<String, Long>()
    private var tts: TextToSpeech? = null
    private var siap = false
    private var ditutup = false
    private var fokusAktif = false
    private var perubahanVolume: PerubahanVolume? = null
    private var ucapanAktif: String? = null
    private var nomorUcapan = 0L

    private val batasInisialisasi = Runnable {
        if (!siap) tutup()
    }
    private val batasUcapan = Runnable {
        if (ucapanAktif != null) hentikanUcapan()
    }

    init {
        handler.postDelayed(batasInisialisasi, 8_000L)
        runCatching {
            tts = TextToSpeech(context.applicationContext) { status ->
                handler.post { siapkanMesin(status) }
            }
        }.onFailure { tutup() }
    }

    private fun siapkanMesin(status: Int) {
        if (ditutup) return
        val mesin = tts ?: return
        if (status != TextToSpeech.SUCCESS) {
            tutup()
            return
        }
        val dapatBerbicara = runCatching {
            mesin.setAudioAttributes(atributAudio)
            val bahasa = mesin.setLanguage(Locale.forLanguageTag("id-ID"))
            if (bahasa < TextToSpeech.LANG_AVAILABLE) return@runCatching false
            val suaraLokal = mesin.voices.orEmpty().firstOrNull {
                (it.locale.language == "id" || it.locale.language == "in") &&
                    !it.isNetworkConnectionRequired &&
                    TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED !in it.features.orEmpty()
            }
            if (suaraLokal != null) mesin.voice = suaraLokal
            mesin.setSpeechRate(0.98f)
            mesin.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                override fun onStart(utteranceId: String?) {}

                override fun onDone(utteranceId: String?) = selesaikanUcapan(utteranceId)

                @Deprecated("Deprecated in Java")
                override fun onError(utteranceId: String?) = selesaikanUcapan(utteranceId)

                override fun onError(utteranceId: String?, errorCode: Int) = selesaikanUcapan(utteranceId)

                override fun onStop(utteranceId: String?, interrupted: Boolean) = selesaikanUcapan(utteranceId)
            }) == TextToSpeech.SUCCESS
        }.getOrDefault(false)
        if (!dapatBerbicara) {
            tutup()
            return
        }
        handler.removeCallbacks(batasInisialisasi)
        siap = true
        mulaiUcapanBerikutnya()
    }

    fun ucapkan(
        teks: String,
        topik: String? = null,
        jedaMinimumMs: Long = 0L,
        darurat: Boolean = false,
    ) {
        val bersih = teks.trim()
        if (bersih.isEmpty()) return
        jalankanDiUtama {
            if (ditutup) return@jalankanDiUtama
            val sekarang = SystemClock.elapsedRealtime()
            val terakhir = waktuTopikTerakhirMs[topik]
            if (!darurat && terakhir != null && sekarang - terakhir < jedaMinimumMs) return@jalankanDiUtama
            if (topik != null) waktuTopikTerakhirMs[topik] = sekarang
            if (darurat) hentikanUcapan()
            if (antrean.size >= 6) antrean.removeFirst()
            antrean.addLast(bersih)
            mulaiUcapanBerikutnya()
        }
    }

    fun masihBerbicara(): Boolean = !ditutup && (ucapanAktif != null || antrean.isNotEmpty())

    fun tutup() {
        jalankanDiUtama {
            if (ditutup) return@jalankanDiUtama
            ditutup = true
            handler.removeCallbacks(batasInisialisasi)
            hentikanUcapan()
            runCatching { tts?.shutdown() }
            tts = null
        }
    }

    private fun jalankanDiUtama(aksi: () -> Unit) {
        if (Looper.myLooper() == handler.looper) aksi() else handler.post { aksi() }
    }

    private fun mulaiUcapanBerikutnya() {
        if (!siap || ditutup || ucapanAktif != null) return
        val mesin = tts ?: return
        val teks = antrean.pollFirst() ?: return
        if (!ambilFokusAudio()) {
            antrean.clear()
            return
        }
        naikanVolumeBilaPerlu()
        val id = "panduan_${++nomorUcapan}"
        val parameter = Bundle().apply {
            putInt(TextToSpeech.Engine.KEY_PARAM_STREAM, AudioManager.STREAM_MUSIC)
        }
        ucapanAktif = id
        handler.postDelayed(batasUcapan, 10_000L)
        val hasil = runCatching {
            mesin.speak(teks, TextToSpeech.QUEUE_FLUSH, parameter, id)
        }.getOrDefault(TextToSpeech.ERROR)
        if (hasil == TextToSpeech.ERROR) selesaikanUcapan(id)
    }

    private fun selesaikanUcapan(id: String?) {
        handler.post {
            if (id == null || id != ucapanAktif) return@post
            handler.removeCallbacks(batasUcapan)
            ucapanAktif = null
            pulihkanAudio()
            mulaiUcapanBerikutnya()
        }
    }

    private fun hentikanUcapan() {
        antrean.clear()
        handler.removeCallbacks(batasUcapan)
        if (ucapanAktif != null) runCatching { tts?.stop() }
        ucapanAktif = null
        pulihkanAudio()
    }

    private fun ambilFokusAudio(): Boolean {
        val audio = audioManager ?: return false
        fokusAktif = runCatching {
            val hasil = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && permintaanFokus != null) {
                audio.requestAudioFocus(permintaanFokus)
            } else {
                @Suppress("DEPRECATION")
                audio.requestAudioFocus(
                    pendengarFokus,
                    AudioManager.STREAM_MUSIC,
                    AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK,
                )
            }
            hasil == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        }.getOrDefault(false)
        return fokusAktif
    }

    private fun naikanVolumeBilaPerlu() {
        val audio = audioManager ?: return
        runCatching {
            if (audio.isVolumeFixed) return
            val maks = audio.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
            val awal = audio.getStreamVolume(AudioManager.STREAM_MUSIC)
            val minimum = ceil(maks * 0.60).toInt()
            if (awal < minimum) {
                audio.setStreamVolume(AudioManager.STREAM_MUSIC, minimum, 0)
                val diterapkan = audio.getStreamVolume(AudioManager.STREAM_MUSIC)
                if (diterapkan != awal) perubahanVolume = PerubahanVolume(awal, diterapkan)
            }
        }
    }

    private fun pulihkanAudio() {
        val audio = audioManager ?: return
        val perubahan = perubahanVolume
        perubahanVolume = null
        if (perubahan != null) {
            runCatching {
                val kini = audio.getStreamVolume(AudioManager.STREAM_MUSIC)
                if (kini == perubahan.diterapkan) audio.setStreamVolume(AudioManager.STREAM_MUSIC, perubahan.awal, 0)
            }
        }
        if (fokusAktif) {
            fokusAktif = false
            runCatching {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && permintaanFokus != null) {
                    audio.abandonAudioFocusRequest(permintaanFokus)
                } else {
                    @Suppress("DEPRECATION")
                    audio.abandonAudioFocus(pendengarFokus)
                }
            }
        }
    }

    companion object {
        fun sebutanUrutan(urutan: Int): String = when (urutan) {
            1 -> "pertama"
            2 -> "kedua"
            3 -> "ketiga"
            4 -> "keempat"
            5 -> "kelima"
            6 -> "keenam"
            7 -> "ketujuh"
            8 -> "kedelapan"
            9 -> "kesembilan"
            10 -> "kesepuluh"
            else -> "ke $urutan"
        }
    }
}
