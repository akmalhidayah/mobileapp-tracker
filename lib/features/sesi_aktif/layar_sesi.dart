import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/nama_rute.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_space.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/ikon_cuaca_ilustrasi.dart';
import '../../core/widgets/komponen.dart';
import '../../core/widgets/visual_identitas.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_ukuran.dart';
import '../../core/utils/format.dart';
import '../../data/models/snapshot_sesi.dart';
import '../../data/models/status_perjalanan.dart';
import '../../data/services/akun_sopir_api.dart';
import '../peta/peta_sesi.dart';

class LayarSesi extends StatefulWidget {
  const LayarSesi({super.key});

  @override
  State<LayarSesi> createState() => _LayarSesiState();
}

class _LayarSesiState extends State<LayarSesi> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = AppScope.baca(context);
      if (state.cuacaRute == null) {
        unawaited(state.segarkanCuacaRute());
      }
    });
  }
  Future<void> _selesai(BuildContext context) async {
    final state = AppScope.baca(context);
    final ya = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Selesaikan sesi?'),
        content: Text(
          state.loginDemo
              ? 'Perekaman lokasi akan berhenti. Data simulasi yang belum terkirim tetap menunggu di antrean demo.'
              : 'Perekaman lokasi akan dihentikan. Data yang belum terkirim tetap tersimpan aman di perangkat dan akan disinkronkan ke server.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Ya, selesai'),
          ),
        ],
      ),
    );
    if (ya != true || !context.mounted) return;
    await state.selesaiSesi();
    if (context.mounted) buka(context, NamaRute.ringkasan, ganti: true);
  }

  Future<void> _kirimKendala(BuildContext context, String jenis) async {
    final berhasil = await AppScope.baca(context).laporKendala(jenis);
    if (!context.mounted) return;
    if (!berhasil) {
      pesan(context, 'Laporan status lapangan gagal disimpan. Coba lagi.');
      return;
    }
    pesan(
      context,
      jenis == 'issue_resolved'
          ? 'Status lapangan dikembalikan ke normal.'
          : 'Laporan lapangan diteruskan ke pusat pantau.',
    );
  }

  Future<void> _bukaSheetKendala(BuildContext context) async {
    final kendalaKini = AppScope.baca(context).sesi?.kendalaAktif;
    final pilihan = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.permukaan,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (c) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.layar,
            AppSpace.s16,
            AppSpace.layar,
            AppSpace.s24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.garisKuat,
                    borderRadius: AppRadius.brChip,
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.s16),
              Text('Lapor kondisi lapangan', style: AppText.subjudul),
              const SizedBox(height: AppSpace.s4),
              Text(
                'Pilih kondisi saat ini agar Admin dan Ekspeditur langsung mengetahui status armada Anda di peta.',
                style: AppText.kecil,
              ),
              const SizedBox(height: AppSpace.s16),
              _OpsiKendalaTile(
                ikon: Icons.build_circle_outlined,
                judul: 'Kendala ban / mesin',
                keterangan: 'Pecah ban, gangguan rem, atau perbaikan teknis',
                aktif: kendalaKini == 'issue_mechanical',
                warnaIkon: AppColors.bahaya,
                latarIkon: AppColors.bahayaLembut,
                onTap: () => Navigator.pop(c, 'issue_mechanical'),
              ),
              _OpsiKendalaTile(
                ikon: Icons.hourglass_bottom_rounded,
                judul: 'Antrean muat / bongkar padat',
                keterangan: 'Menunggu giliran cukup lama di Crusher / Dermaga',
                aktif: kendalaKini == 'issue_queue',
                warnaIkon: AppColors.aksenTeks,
                latarIkon: AppColors.aksenLembut,
                onTap: () => Navigator.pop(c, 'issue_queue'),
              ),
              _OpsiKendalaTile(
                ikon: Icons.warning_amber_rounded,
                judul: 'Hambatan jalur / cuaca',
                keterangan: 'Jalan terhambat, hujan lebat, atau jarak pandang terbatas',
                aktif: kendalaKini == 'issue_road',
                warnaIkon: AppColors.bahaya,
                latarIkon: AppColors.bahayaLembut,
                onTap: () => Navigator.pop(c, 'issue_road'),
              ),
              _OpsiKendalaTile(
                ikon: Icons.coffee_outlined,
                judul: 'Istirahat sejenak',
                keterangan: 'Berhenti aman untuk istirahat / ibadah',
                aktif: kendalaKini == 'driver_rest',
                warnaIkon: AppColors.info,
                latarIkon: AppColors.infoLembut,
                onTap: () => Navigator.pop(c, 'driver_rest'),
              ),
              if (kendalaKini != null) ...[
                const SizedBox(height: AppSpace.s4),
                Tombol(
                  'Kendala selesai · lanjut jalan',
                  ikon: Icons.check_circle_outline,
                  onTap: () => Navigator.pop(c, 'issue_resolved'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    if (pilihan == null || !context.mounted) return;
    await _kirimKendala(context, pilihan);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context), s = state.sesi!;
    final asli = state.kesiapanAsli;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          pesan(context, 'Gunakan Selesai sesi untuk menghentikan perekaman.');
        }
      },
      child: Layar(
        judul: 'Sesi aktif',
        logo: true,
        aksi: kDebugMode ? tombolDebug(context) : null,
        children: [
          HeaderSesi(snapshot: s, cuaca: state.cuacaRute),
          const SizedBox(height: AppSpace.s16),
          if (s.lokasiPalsu)
            BannerPeringatan(
              'Lokasi palsu (Fake GPS) terdeteksi! Titik lokasi ditolak dan dilaporkan ke Admin. Matikan aplikasi lokasi palsu dan Opsi Pengembang sekarang.',
              bahaya: true,
              aksiLabel: asli ? 'Buka Opsi Pengembang' : null,
              onAksi: asli ? () => state.bukaPengaturanOpsiPengembang() : null,
            )
          else if (state.opsiPengembangAktif)
            BannerPeringatan(
              'Fitur Opsi Pengembang sedang aktif selama sesi kerja. Matikan Opsi Pengembang agar keaslian lokasi terjaga.',
              bahaya: true,
              aksiLabel: asli ? 'Buka Opsi Pengembang' : null,
              onAksi: asli ? () => state.bukaPengaturanOpsiPengembang() : null,
            ),
          if (!s.gpsAktif)
            const BannerPeringatan(
              'GPS mati. Perekaman lokasi dijeda; durasi sesi tetap berjalan.',
              bahaya: true,
            ),
          if (!s.izinLokasi)
            const BannerPeringatan(
              'Izin lokasi dicabut. Tidak ada titik baru; Anda tetap dapat menyelesaikan sesi.',
              bahaya: true,
            ),
          if (s.baterai < 15 && !s.sedangDicas)
            const BannerPeringatan(
              'Baterai hampir habis. Sambungkan pengisi daya.',
              bahaya: true,
            ),
          if (s.pengingat12Jam)
            const BannerPeringatan(
              'Sesi sudah mencapai 12 jam. Ingat untuk menyelesaikan sesi; sesi berhenti otomatis pada 16 jam.',
            ),
          if (s.gagalKirim)
            BannerPeringatan(
              asli
                  ? 'Pengiriman tertunda. Titik tetap aman di antrean perangkat.'
                  : 'Pengiriman simulasi gagal. Titik tetap tersimpan dalam antrean.',
              bahaya: true,
            ),
          if (SnapshotSesi.labelKendala(s.kendalaAktif) case final labelKendala?)
            BannerPeringatan(
              'Status lapangan aktif: $labelKendala. Pusat pantau sedang menampilkan laporan ini.',
              bahaya:
                  s.kendalaAktif == 'issue_mechanical' ||
                  s.kendalaAktif == 'issue_road',
              aksiLabel: 'Selesai kendala',
              onAksi: () => _kirimKendala(context, 'issue_resolved'),
            ),
          if (!s.lokasiTersedia && s.posisi != null)
            Text(
              'Posisi terakhir usang · ${formatLalu(s.waktu.difference(s.posisi!.waktu))}',
              style: AppText.kecil,
            ),
          PetaMini(
            snapshot: s,
            tileGagal: state.tileGagal,
            onPerbesar: () => buka(context, NamaRute.peta),
          ),
          PanelStatusPerjalanan(
            status: s.status,
            sedangKirim: s.sedangKirim,
            onSinkronkan: () => state.kirimSekarang(),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: KartuStatistik(
                  label: asli ? 'Ritase sesi' : 'Ritase simulasi',
                  nilai: '${s.ritase}',
                  ikon: Icons.local_shipping_outlined,
                ),
              ),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: KartuStatistik(
                  label: 'Belum terkirim',
                  nilai: '${s.belumTerkirim}',
                  ikon: Icons.cloud_upload_outlined,
                  warna: AppColors.info,
                  latarIkon: AppColors.infoLembut,
                ),
              ),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: KartuStatistik(
                  label: 'GPS / izin',
                  nilai: s.lokasiTersedia ? 'Aktif' : 'Terhenti',
                  ikon: Icons.gps_fixed,
                  warna: s.lokasiTersedia ? AppColors.sukses : AppColors.bahaya,
                  latarIkon: s.lokasiTersedia
                      ? AppColors.suksesLembut
                      : AppColors.bahayaLembut,
                ),
              ),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: KartuStatistik(
                  label: s.sedangDicas ? 'Sedang dicas' : 'Baterai',
                  nilai: '${s.baterai}%',
                  ikon: Icons.battery_charging_full,
                  warna: s.baterai < 15 && !s.sedangDicas
                      ? AppColors.bahaya
                      : AppColors.sukses,
                  latarIkon: s.baterai < 15 && !s.sedangDicas
                      ? AppColors.bahayaLembut
                      : AppColors.suksesLembut,
                ),
              ),
            ],
          ),
          Text(
            s.sedangKirim
                ? (asli ? 'Mengirim data lokasi…' : 'Mengirim data simulasi…')
                : s.kirimTerakhir == null
                ? 'Belum ada pengiriman berhasil.'
                : 'Sinkronisasi terakhir ${formatLalu(s.waktu.difference(s.kirimTerakhir!))}.',
            style: AppText.kecil,
          ),
          if (state.pendingLama > 0)
            Text(
              '${state.pendingLama} titik sesi lama juga menunggu pengiriman.',
              style: AppText.kecil,
            ),
          Tombol(
            s.kendalaAktif == null
                ? 'Lapor kendala lapangan'
                : 'Ubah status kendala',
            sekunder: true,
            ikon: Icons.report_problem_outlined,
            sibuk: state.sibuk,
            onTap: () => _bukaSheetKendala(context),
          ),
          Tombol(
            'Selesai sesi',
            bahaya: true,
            sibuk: state.sibuk,
            onTap: () => _selesai(context),
          ),
        ],
      ),
    );
  }
}

class HeaderSesi extends StatelessWidget {
  const HeaderSesi({super.key, required this.snapshot, this.cuaca});
  final SnapshotSesi snapshot;
  final InfoCuacaRute? cuaca;

  static String _namaDaerahSingkat(String mentah) {
    var bersih = mentah.trim();
    if (bersih.toLowerCase().startsWith('di ')) {
      bersih = bersih.substring(3).trim();
    }
    final bagianPertama = bersih.split(',').first.trim();
    return bagianPertama.isNotEmpty ? bagianPertama : bersih;
  }

  @override
  Widget build(BuildContext context) {
    final titikCuaca = cuaca?.lokasiAnda;
    final infoRingkas = titikCuaca == null
        ? null
        : '${titikCuaca.nama} · ${titikCuaca.suhuC}°C ${titikCuaca.kondisi}';

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.s20,
        vertical: AppSpace.s12,
      ),
      decoration: const BoxDecoration(
        borderRadius: AppRadius.brKartuBesar,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.gelap, AppColors.headerLembut],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  snapshot.nomorTruk,
                  style: AppText.nomorTruk.copyWith(
                    color: AppColors.teksTerbalik,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.s8,
                  vertical: AppSpace.s4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.permukaan.withValues(alpha: 0.1),
                  borderRadius: AppRadius.brChip,
                ),
                child: Text(
                  'SESI AKTIF',
                  style: AppText.mikro.copyWith(color: AppColors.teksTerbalik),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.s8),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'DURASI SESI',
                      style: AppText.penanda.copyWith(
                        color: AppColors.teksTerbalikSekunder,
                      ),
                    ),
                    const SizedBox(height: AppSpace.s4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        formatDurasi(snapshot.durasi),
                        style: AppText.angkaBesar.copyWith(
                          color: AppColors.teksTerbalik,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpace.s8),
              const IlustrasiTruk(
                tinggi: AppUkuran.kotakPenanda,
                lebar: AppUkuran.thumbnailSesi,
              ),
            ],
          ),
          const SizedBox(height: AppSpace.s8),
          Row(
            children: [
              Icon(
                snapshot.lokasiTersedia
                    ? Icons.my_location_rounded
                    : Icons.location_off_outlined,
                size: AppUkuran.ikonKecil,
                color: snapshot.lokasiTersedia
                    ? AppColors.suksesTerang
                    : AppColors.teksTerbalikSekunder,
              ),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Text(
                  snapshot.lokasiTersedia
                      ? (AppScope.baca(context).kesiapanAsli
                            ? 'Merekam lokasi GPS aktif'
                            : 'Merekam lokasi simulasi')
                      : 'Lokasi dijeda',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.kecil.copyWith(
                    color: snapshot.lokasiTersedia
                        ? AppColors.suksesTerang
                        : AppColors.teksTerbalikSekunder,
                  ),
                ),
              ),
              if (titikCuaca != null && infoRingkas != null) ...[
                const SizedBox(width: AppSpace.s8),
                Tooltip(
                  message: infoRingkas,
                  child: Material(
                    color: AppColors.transparan,
                    child: InkWell(
                      onTap: () => pesan(context, infoRingkas),
                      borderRadius: AppRadius.brChip,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.permukaan.withValues(alpha: 0.11),
                          borderRadius: AppRadius.brChip,
                          border: Border.all(
                            color: AppColors.permukaan.withValues(alpha: 0.18),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IkonCuacaIlustrasi(
                              kategori: titikCuaca.kategori,
                              siang: titikCuaca.siang,
                              anginKmh: titikCuaca.anginKmh,
                              ukuran: 24,
                            ),
                            const SizedBox(width: 6),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 92),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${titikCuaca.suhuC}°C',
                                    style: AppText.kecilTebal.copyWith(
                                      color: AppColors.teksTerbalik,
                                      height: 1.05,
                                    ),
                                  ),
                                  Text(
                                    _namaDaerahSingkat(titikCuaca.nama),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppText.mikro.copyWith(
                                      color: AppColors.teksTerbalikSekunder,
                                      fontSize: 9.5,
                                      height: 1.15,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class PanelStatusPerjalanan extends StatelessWidget {
  const PanelStatusPerjalanan({
    super.key,
    required this.status,
    required this.sedangKirim,
    required this.onSinkronkan,
  });
  final StatusPerjalanan status;
  final bool sedangKirim;
  final VoidCallback onSinkronkan;
  static IconData _ikon(StatusPerjalanan tahap) => switch (tahap) {
    StatusPerjalanan.kosong => Icons.local_shipping_outlined,
    StatusPerjalanan.diLoading => Icons.construction_rounded,
    StatusPerjalanan.bermuatan => Icons.inventory_2_outlined,
    StatusPerjalanan.diDumping => Icons.file_download_outlined,
  };
  @override
  Widget build(BuildContext context) => KartuInfo(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpace.s16,
      vertical: AppSpace.s12,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text('STATUS PERJALANAN', style: AppText.penanda)),
            IconButton(
              tooltip: sedangKirim
                  ? 'Sedang menyinkronkan data'
                  : 'Sinkronkan data sekarang',
              onPressed: sedangKirim ? null : onSinkronkan,
              style: IconButton.styleFrom(
                backgroundColor: AppColors.aksenLembut,
                foregroundColor: AppColors.aksenTeks,
              ),
              icon: sedangKirim
                  ? const SizedBox(
                      width: AppUkuran.ikonKecil,
                      height: AppUkuran.ikonKecil,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync_rounded),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.s4),
        Text(status.nama, style: AppText.subjudul),
        const SizedBox(height: AppSpace.s4),
        Text(status.keterangan, style: AppText.kecil),
        const SizedBox(height: AppSpace.s12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final tahap in StatusPerjalanan.values)
              Expanded(
                child: Semantics(
                  selected: tahap == status,
                  child: Column(
                    children: [
                      IkonBidang(
                        _ikon(tahap),
                        ringkas: true,
                        warna: tahap == status
                            ? AppColors.aksenTeks
                            : AppColors.teksSekunder,
                        latar: tahap == status
                            ? AppColors.aksenLembut
                            : AppColors.latar,
                      ),
                      const SizedBox(height: AppSpace.s4),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.s4,
                        ),
                        child: Text(
                          tahap.tahap,
                          textAlign: TextAlign.center,
                          style: AppText.mikro.copyWith(
                            fontWeight: tahap == status
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: tahap == status
                                ? AppColors.aksenTeks
                                : AppColors.teksSekunder,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}

class _OpsiKendalaTile extends StatelessWidget {
  const _OpsiKendalaTile({
    required this.ikon,
    required this.judul,
    required this.keterangan,
    required this.aktif,
    required this.warnaIkon,
    required this.latarIkon,
    required this.onTap,
  });

  final IconData ikon;
  final String judul;
  final String keterangan;
  final bool aktif;
  final Color warnaIkon;
  final Color latarIkon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpace.s8),
    child: Material(
      color: aktif ? AppColors.aksenLembut : AppColors.permukaan,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.brKartu,
        side: BorderSide(
          color: aktif ? AppColors.aksen : AppColors.garis,
          width: aktif ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.s12),
          child: Row(
            children: [
              IkonBidang(ikon, warna: warnaIkon, latar: latarIkon),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(judul, style: AppText.label),
                    const SizedBox(height: AppSpace.s4),
                    Text(keterangan, style: AppText.kecil),
                  ],
                ),
              ),
              if (aktif)
                const Icon(
                  Icons.check_circle,
                  color: AppColors.aksenTeks,
                  size: AppUkuran.ikon,
                )
              else
                const Icon(
                  Icons.chevron_right,
                  color: AppColors.teksSekunder,
                  size: AppUkuran.ikon,
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
