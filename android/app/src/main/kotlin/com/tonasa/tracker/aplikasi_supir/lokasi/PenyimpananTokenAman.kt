package com.tonasa.tracker.aplikasi_supir.lokasi

import android.content.Context
import android.net.Uri
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

object PenyimpananTokenAman {
    private const val PENYEDIA_KEYSTORE = "AndroidKeyStore"
    private const val ALIAS_KUNCI = "tracker_tonasa_token_aes_v1"
    private const val NAMA_PREF = "tracker_tonasa_brankas_token"
    private const val TRANSFORMASI = "AES/GCM/NoPadding"
    private const val PANJANG_TAG_BIT = 128

    fun normalisasiOrigin(apiUrl: String): String {
        val bersih = apiUrl.trim().trimEnd('/')
        if (bersih.isEmpty()) return ""
        return try {
            val uri = Uri.parse(bersih)
            val skema = uri.scheme?.lowercase() ?: return ""
            val host = uri.host?.lowercase() ?: return ""
            val port = uri.port
            if (port != -1 && !((skema == "http" && port == 80) || (skema == "https" && port == 443))) {
                "$skema://$host:$port"
            } else {
                "$skema://$host"
            }
        } catch (_: Exception) {
            ""
        }
    }

    @Synchronized
    fun simpanToken(context: Context, apiOrigin: String, pengemudiId: Int, token: String) {
        val origin = normalisasiOrigin(apiOrigin)
        if (origin.isEmpty() || pengemudiId <= 0 || token.isBlank()) return
        val terenkripsi = enkripsi(token) ?: return
        pref(context).edit().putString(kunciPref(origin, pengemudiId), terenkripsi).apply()
    }

    @Synchronized
    fun ambilToken(context: Context, apiOrigin: String, pengemudiId: Int): String? {
        val origin = normalisasiOrigin(apiOrigin)
        if (origin.isEmpty() || pengemudiId <= 0) return null
        val tersimpan = pref(context).getString(kunciPref(origin, pengemudiId), null) ?: return null
        return dekripsi(tersimpan)
    }

    @Synchronized
    fun hapusToken(context: Context, apiOrigin: String, pengemudiId: Int) {
        val origin = normalisasiOrigin(apiOrigin)
        if (origin.isEmpty() || pengemudiId <= 0) return
        pref(context).edit().remove(kunciPref(origin, pengemudiId)).apply()
    }

    @Synchronized
    fun bersihkanSemua(context: Context) {
        pref(context).edit().clear().apply()
    }

    private fun pref(context: Context) =
        context.applicationContext.getSharedPreferences(NAMA_PREF, Context.MODE_PRIVATE)

    private fun kunciPref(origin: String, pengemudiId: Int): String =
        "token:$origin:$pengemudiId"

    private fun ambilAtauBuatKunci(): SecretKey {
        val ks = KeyStore.getInstance(PENYEDIA_KEYSTORE).apply { load(null) }
        val ada = (ks.getEntry(ALIAS_KUNCI, null) as? KeyStore.SecretKeyEntry)?.secretKey
        if (ada != null) return ada

        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, PENYEDIA_KEYSTORE)
        val spec = KeyGenParameterSpec.Builder(
            ALIAS_KUNCI,
            KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
        )
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setKeySize(256)
            .build()
        generator.init(spec)
        return generator.generateKey()
    }

    private fun enkripsi(teks: String): String? {
        return try {
            val cipher = Cipher.getInstance(TRANSFORMASI)
            cipher.init(Cipher.ENCRYPT_MODE, ambilAtauBuatKunci())
            val iv = Base64.encodeToString(cipher.iv, Base64.NO_WRAP)
            val data = Base64.encodeToString(
                cipher.doFinal(teks.toByteArray(Charsets.UTF_8)),
                Base64.NO_WRAP
            )
            "$iv:$data"
        } catch (_: Exception) {
            null
        }
    }

    private fun dekripsi(gabungan: String): String? {
        return try {
            val bagian = gabungan.split(':', limit = 2)
            if (bagian.size != 2) return null
            val iv = Base64.decode(bagian[0], Base64.NO_WRAP)
            val terenkripsi = Base64.decode(bagian[1], Base64.NO_WRAP)
            val cipher = Cipher.getInstance(TRANSFORMASI)
            cipher.init(
                Cipher.DECRYPT_MODE,
                ambilAtauBuatKunci(),
                GCMParameterSpec(PANJANG_TAG_BIT, iv)
            )
            String(cipher.doFinal(terenkripsi), Charsets.UTF_8)
        } catch (_: Exception) {
            null
        }
    }
}
