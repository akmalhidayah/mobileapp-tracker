package com.tonasa.tracker.aplikasi_supir.lokasi

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import com.tonasa.tracker.aplikasi_supir.MainActivity

class PenerimaBoot : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val aksi = intent.action ?: return
        if (aksi != Intent.ACTION_BOOT_COMPLETED && aksi != Intent.ACTION_MY_PACKAGE_REPLACED) {
            return
        }

        val penyimpanan = PenyimpananPelacakanSqlite.ambil(context)
        val sesi = penyimpanan.ambilSesiAktif() ?: return
        val sekarang = System.currentTimeMillis()

        if (sekarang - sesi.mulaiMs >= LayananPelacakan.BATAS_16_JAM_MS) {
            penyimpanan.tandaiSelesai(
                sessionId = sesi.sessionId,
                selesaiMs = sesi.mulaiMs + LayananPelacakan.BATAS_16_JAM_MS,
                otomatis = true,
            )
            return
        }

        penyimpanan.tambahKejadian(sesi.sessionId, sekarang, "boot")
        if (!PengelolaIzinPerangkat.izinLokasiDasar(context)) {
            tampilkanNotifikasiPulihkanManual(context, sesi.nomorTruk)
            return
        }

        val intentLayanan = Intent(context, LayananPelacakan::class.java).apply {
            action = LayananPelacakan.AKSI_MULAI
        }
        try {
            ContextCompat.startForegroundService(context, intentLayanan)
        } catch (_: Exception) {
            tampilkanNotifikasiPulihkanManual(context, sesi.nomorTruk)
        }
    }

    private fun tampilkanNotifikasiPulihkanManual(context: Context, nomorTruk: String) {
        if (!PengelolaIzinPerangkat.izinNotifikasiAktif(context)) return
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            nm.createNotificationChannel(
                NotificationChannel(
                    LayananPelacakan.KANAL_PERINGATAN,
                    "Peringatan Shift",
                    NotificationManager.IMPORTANCE_HIGH,
                )
            )
        }
        val intentBuka = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pending = PendingIntent.getActivity(
            context,
            2,
            intentBuka,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val notif = NotificationCompat.Builder(context, LayananPelacakan.KANAL_PERINGATAN)
            .setSmallIcon(context.applicationInfo.icon)
            .setContentTitle("Lanjutkan pelacakan shift $nomorTruk")
            .setContentText("HP baru saja menyala ulang. Ketuk untuk memastikan pelacakan shift aktif kembali.")
            .setContentIntent(pending)
            .setAutoCancel(true)
            .build()
        nm.notify(LayananPelacakan.ID_NOTIFIKASI_PERINGATAN, notif)
    }
}
