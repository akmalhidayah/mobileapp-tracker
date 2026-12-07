import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/nama_rute.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_space.dart';
import '../../core/theme/app_text.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/komponen.dart';

class LayarRingkasan extends StatelessWidget {
  const LayarRingkasan({super.key, this.idSesi});
  final String? idSesi;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final dariRiwayat = idSesi != null;
    final r = dariRiwayat
        ? state.riwayat.where((sesi) => sesi.sessionId == idSesi).firstOrNull
        : state.ringkasanTerakhir;
    if (r == null) {
      return Layar(
        judul: 'Ringkasan sesi',
        kembali: true,
        logo: true,
        children: [Text('Ringkasan sesi tidak tersedia.', style: AppText.isi)],
      );
    }
    final kapasitas = r.truk.kapasitasTon;
    String tampil(num nilai) =>
        formatAngka(nilai, desimal: nilai == nilai.round() ? 0 : 2);
    final teksMuatan = kapasitas == null
        ? '—'
        : '${tampil(r.ritase * kapasitas)} ton';

    return Layar(
      judul: dariRiwayat ? 'Detail sesi' : 'Ringkasan sesi',
      kembali: dariRiwayat,
      logo: true,
      tampilkanVendor: false,
      tampilkanIndikatorDemo: state.loginDemo,
      aksi: kDebugMode ? tombolDebug(context) : null,
      children: [
        if (!dariRiwayat) ...[
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.s16,
              vertical: AppSpace.s20,
            ),
            decoration: BoxDecoration(
              color: AppColors.permukaan,
              borderRadius: AppRadius.brKartuBesar,
              border: Border.all(color: AppColors.garis),
            ),
            child: Column(
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: const BoxDecoration(
                    color: AppColors.suksesLembut,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    color: AppColors.sukses,
                    size: 32,
                  ),
                ),
                const SizedBox(height: AppSpace.s12),
                Text(
                  'Sesi selesai',
                  style: AppText.subjudulBesar,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                Text(
                  'Perekaman lokasi sudah berhenti.',
                  style: AppText.kecil,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpace.s12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: const BoxDecoration(
                    color: AppColors.gelap,
                    borderRadius: AppRadius.brChip,
                  ),
                  child: Text(
                    '${r.truk.nomor} · ${state.supir!.vendor.namaSingkat}',
                    style: AppText.kecilTebal.copyWith(
                      color: AppColors.teksTerbalik,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.s12),
        ],
        if (r.otomatis)
          BannerPeringatan(
            r.durasi >= const Duration(hours: 16)
                ? 'Sesi dihentikan otomatis karena mencapai batas 16 jam.'
                : 'Sesi dihentikan paksa karena terdeteksi Opsi Pengembang atau lokasi palsu pada perangkat, dan telah dilaporkan ke Admin.',
            bahaya: r.durasi < const Duration(hours: 16),
          ),
        if (r.menungguSinkron)
          BannerPeringatan(
            !r.selesaiTerkonfirmasi
                ? 'Penutupan shift dan ${r.pending} titik lokasi masih menunggu jaringan. Aplikasi akan mengirim ulang otomatis saat terhubung.'
                : '${r.pending} titik lokasi masih menunggu dikirim ke server.',
          ),
        Row(
          children: [
            Expanded(
              child: _KartuMetrikRingkasan(
                ikon: Icons.sync_alt_rounded,
                nilai: '${r.ritase} ret',
                label: 'Ritase',
              ),
            ),
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: _KartuMetrikRingkasan(
                ikon: Icons.scale_outlined,
                nilai: teksMuatan,
                label: 'Est. muatan',
              ),
            ),
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: _KartuMetrikRingkasan(
                ikon: Icons.schedule_rounded,
                nilai: formatDurasi(r.durasi),
                label: 'Durasi',
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.s12),
        Container(
          padding: const EdgeInsets.all(AppSpace.s16),
          decoration: BoxDecoration(
            color: AppColors.permukaan,
            borderRadius: AppRadius.brKartuBesar,
            border: Border.all(color: AppColors.garis),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: const BoxDecoration(
                      color: AppColors.aksenLembut,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.assignment_outlined,
                      color: AppColors.oranyeTombolMasuk,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: AppSpace.s12),
                  Expanded(
                    child: Text('Laporan Perjalanan', style: AppText.nomorTruk),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: r.menungguSinkron
                          ? AppColors.aksenLembut
                          : AppColors.suksesLembut,
                      borderRadius: AppRadius.brChip,
                    ),
                    child: Text(
                      r.menungguSinkron ? 'Antre kirim' : 'Tersinkron',
                      style: AppText.mikro.copyWith(
                        fontWeight: FontWeight.w700,
                        color: r.menungguSinkron
                            ? AppColors.aksenTeks
                            : AppColors.sukses,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.s12),
              const Divider(height: 1, color: AppColors.garis),
              BarisRingkasan('Ekspeditur', state.supir!.vendor.nama),
              const Divider(height: 1, color: AppColors.garis),
              BarisRingkasan('Nomor lambung', r.truk.nomor),
              const Divider(height: 1, color: AppColors.garis),
              BarisRingkasan('Mulai', formatTanggalJam(r.mulai)),
              const Divider(height: 1, color: AppColors.garis),
              BarisRingkasan('Selesai', formatTanggalJam(r.selesai)),
              const Divider(height: 1, color: AppColors.garis),
              BarisRingkasan(
                'Kapasitas truk',
                kapasitas == null ? '—' : '${tampil(kapasitas)} ton/ret',
              ),
              const Divider(height: 1, color: AppColors.garis),
              BarisRingkasan(
                'Status sinkronisasi',
                r.menungguSinkron
                    ? (state.sedangSinkronisasi
                          ? 'Menyinkronkan…'
                          : 'Menunggu jaringan')
                    : 'Tersinkron ke server',
              ),
            ],
          ),
        ),
        if (r.menungguSinkron && !state.loginDemo)
          Tombol(
            'Sinkronkan sekarang',
            sekunder: true,
            sibuk: state.sedangSinkronisasi,
            onTap: () => state.kirimSekarang(),
          ),
        const SizedBox(height: AppSpace.s12),
        Text(
          'Estimasi muatan dihitung dari ritase × kapasitas truk. '
          'Berat muatan aktual dan rekap harian per ekspeditur disiapkan '
          'untuk laporan admin.',
          style: AppText.kecil,
        ),
        if (!dariRiwayat) ...[
          const SizedBox(height: AppSpace.s16),
          Tombol(
            'Kembali ke Beranda',
            onTap: () => buka(context, NamaRute.beranda, ganti: true),
          ),
        ],
      ],
    );
  }
}

class _KartuMetrikRingkasan extends StatelessWidget {
  const _KartuMetrikRingkasan({
    required this.ikon,
    required this.nilai,
    required this.label,
  });

  final IconData ikon;
  final String nilai;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpace.s8,
      vertical: AppSpace.s12,
    ),
    decoration: BoxDecoration(
      color: AppColors.permukaan,
      borderRadius: AppRadius.brKartu,
      border: Border.all(color: AppColors.garis),
    ),
    child: Column(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: const BoxDecoration(
            color: AppColors.aksenLembut,
            shape: BoxShape.circle,
          ),
          child: Icon(ikon, size: 18, color: AppColors.oranyeTombolMasuk),
        ),
        const SizedBox(height: AppSpace.s8),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(nilai, style: AppText.nomorTruk),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: AppText.mikro,
        ),
      ],
    ),
  );
}
