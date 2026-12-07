import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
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
import 'sambutan_sesi_aktif.dart';

class LayarSesi extends StatefulWidget {
  const LayarSesi({super.key});

  @override
  State<LayarSesi> createState() => _LayarSesiState();
}

class _LayarSesiState extends State<LayarSesi> {
  bool _tampilkanRadarSambutan = false;
  bool _tampilkanBannerSambutan = false;

  @override
  void initState() {
    super.initState();
    final stateAwal = AppScope.baca(context);
    if (stateAwal.sambutanSesiBaru) {
      stateAwal.sambutanSesiBaru = false;
      _tampilkanRadarSambutan = true;
      _tampilkanBannerSambutan = true;
    }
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
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(24)),
          side: BorderSide(color: AppColors.garis),
        ),
        icon: Container(
          width: 48,
          height: 48,
          decoration: const BoxDecoration(
            color: AppColors.bahayaLembut,
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.stop_circle_outlined,
            color: AppColors.merahSelesaiSesi,
            size: 24,
          ),
        ),
        title: const Text('Selesaikan sesi?', textAlign: TextAlign.center),
        content: Text(
          state.loginDemo
              ? 'Perekaman lokasi akan berhenti. Data simulasi yang belum terkirim tetap menunggu di antrean demo.'
              : 'Perekaman lokasi akan dihentikan. Data yang belum terkirim tetap tersimpan aman di perangkat dan akan disinkronkan ke server.',
          textAlign: TextAlign.center,
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(c, false),
                  style: OutlinedButton.styleFrom(
                    elevation: 0,
                    minimumSize: const Size(0, 46),
                    foregroundColor: AppColors.teks,
                    side: const BorderSide(color: AppColors.garisKuat),
                    shape: const StadiumBorder(),
                    textStyle: AppText.label,
                  ),
                  child: const Text('Batal'),
                ),
              ),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.pop(c, true),
                  style: FilledButton.styleFrom(
                    elevation: 0,
                    minimumSize: const Size(0, 46),
                    backgroundColor: AppColors.merahSelesaiSesi,
                    foregroundColor: AppColors.teksTerbalik,
                    shape: const StadiumBorder(),
                    textStyle: AppText.label,
                  ),
                  child: const Text('Ya, selesai'),
                ),
              ),
            ],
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
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.permukaan,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.brLembarBawah),
      builder: (c) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.layar,
            AppSpace.s12,
            AppSpace.layar,
            AppSpace.s20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 48,
                  height: 5,
                  decoration: const BoxDecoration(
                    color: AppColors.garisKuat,
                    borderRadius: AppRadius.brChip,
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.s16),
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: const BoxDecoration(
                      color: AppColors.aksenLembut,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.warning_amber_rounded,
                      color: AppColors.oranyeTombolMasuk,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: AppSpace.s12),
                  Expanded(
                    child: Text('Lapor kondisi lapangan', style: AppText.subjudul),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.s8),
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
    final supir = state.supir;
    final asli = state.kesiapanAsli;
    final media = MediaQuery.of(context);
    final atasAman = media.padding.top;
    final bawahAman = media.padding.bottom;
    final skalaTeks = media.textScaler.scale(1.0).clamp(1.0, 1.4);
    final tinggiHero =
        atasAman +
        math.max(336.0, media.size.height * 0.45) +
        (skalaTeks - 1.0) * 64;
    final bateraiRendah = s.baterai < 15 && !s.sedangDicas;
    final nilaiKirim = s.belumTerkirim > 0 && s.titikTerkirim == 0
        ? '${s.belumTerkirim}'
        : '${s.titikTerkirim}';
    final labelKirim = s.belumTerkirim > 0
        ? (s.titikTerkirim > 0
              ? 'Terkirim · ${s.belumTerkirim} antre'
              : 'Menunggu kirim')
        : 'Terkirim';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          pesan(context, 'Gunakan Selesai sesi untuk menghentikan perekaman.');
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: AppColors.permukaan,
          body: ListView(
            padding: EdgeInsets.only(bottom: bawahAman + AppSpace.s16),
            children: [
              SizedBox(
                height: tinggiHero,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Positioned.fill(
                      child: PetaSesi(
                        snapshot: s,
                        tileGagal: state.tileGagal,
                        onPerbesar: () => buka(context, NamaRute.peta),
                        tampilkanKredit: false,
                        tampilkanRadarSambutan: _tampilkanRadarSambutan,
                        paddingKontrol: EdgeInsets.only(
                          top: atasAman + 114 * skalaTeks,
                          bottom: 32,
                        ),
                      ),
                    ),
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: atasAman + 18,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                AppColors.permukaan.withValues(alpha: 0.72),
                                AppColors.transparan,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: atasAman + 6,
                      left: AppSpace.s12,
                      right: AppSpace.s12,
                      child: IgnorePointer(
                        ignoring: _tampilkanBannerSambutan,
                        child: AnimatedSlide(
                          offset: _tampilkanBannerSambutan
                              ? const Offset(0, -0.14)
                              : Offset.zero,
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.easeOutCubic,
                          child: AnimatedOpacity(
                            opacity: _tampilkanBannerSambutan ? 0.0 : 1.0,
                            duration: const Duration(milliseconds: 260),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _BarAtasSesi(
                                  namaVendor: supir?.vendor.nama ?? '',
                                  fotoProfil: supir?.fotoProfil,
                                  lokasiAktif: s.lokasiTersedia,
                                  onBukaProfil: () =>
                                      buka(context, NamaRute.profil),
                                ),
                                const SizedBox(height: AppSpace.s12),
                                _KapsulTelemetriSesi(
                                  snapshot: s,
                                  cuaca: state.cuacaRute,
                                  kesiapanAsli: asli,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (_tampilkanRadarSambutan)
                      Positioned(
                        top: atasAman + 8,
                        left: AppSpace.s12,
                        right: AppSpace.s12,
                        child: KartuSambutanSesiAktif(
                          nomorTruk: s.nomorTruk,
                          onSelesai: () {
                            if (mounted) {
                              setState(() => _tampilkanBannerSambutan = false);
                            }
                          },
                        ),
                      ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: -1,
                    height: 26,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: const BoxDecoration(
                          color: AppColors.permukaan,
                          borderRadius: AppRadius.brLembarBawah,
                          border: Border(
                            top: BorderSide(color: AppColors.garis),
                          ),
                        ),
                        child: Center(
                          child: Container(
                            width: 44,
                            height: 4.5,
                            decoration: const BoxDecoration(
                              color: AppColors.garisKuat,
                              borderRadius: AppRadius.brChip,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            ColoredBox(
              color: AppColors.permukaan,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.s16,
                  AppSpace.s4,
                  AppSpace.s16,
                  0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (kIsWeb && state.modeWebPwa)
                      Container(
                        margin: const EdgeInsets.only(bottom: AppSpace.s8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.s12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.p2hKartuAktif,
                          borderRadius: AppRadius.brKartu,
                          border: Border.all(color: AppColors.p2hGarisAktif),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              state.penahanLayarWebAktif
                                  ? Icons.stay_current_portrait_rounded
                                  : Icons.light_mode_outlined,
                              size: 18,
                              color: AppColors.oranyeTombolMasuk,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                state.penahanLayarWebAktif
                                    ? 'Penahan layar aktif · Biarkan layar terbuka di holder kabin agar GPS terekam penuh.'
                                    : 'Jaga layar tetap menyala selama perjalanan agar GPS browser tidak terjeda.',
                                style: AppText.mikro.copyWith(
                                  color: AppColors.oranyeSubteks,
                                  fontWeight: FontWeight.w600,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (s.lokasiPalsu)
                      BannerPeringatan(
                        'Lokasi palsu (Fake GPS) terdeteksi! Titik lokasi ditolak dan dilaporkan ke Admin. Matikan aplikasi lokasi palsu dan Opsi Pengembang sekarang.',
                        bahaya: true,
                        aksiLabel: asli ? 'Buka Opsi Pengembang' : null,
                        onAksi: asli
                            ? () => state.bukaPengaturanOpsiPengembang()
                            : null,
                      )
                    else if (state.opsiPengembangAktif)
                      BannerPeringatan(
                        'Fitur Opsi Pengembang sedang aktif selama sesi kerja. Matikan Opsi Pengembang agar keaslian lokasi terjaga.',
                        bahaya: true,
                        aksiLabel: asli ? 'Buka Opsi Pengembang' : null,
                        onAksi: asli
                            ? () => state.bukaPengaturanOpsiPengembang()
                            : null,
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
                    if (bateraiRendah)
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
                    if (SnapshotSesi.labelKendala(s.kendalaAktif)
                        case final labelKendala?)
                      BannerPeringatan(
                        'Status lapangan aktif: $labelKendala. Pusat pantau sedang menampilkan laporan ini.',
                        bahaya:
                            s.kendalaAktif == 'issue_mechanical' ||
                            s.kendalaAktif == 'issue_road',
                        aksiLabel: 'Selesai kendala',
                        onAksi: () => _kirimKendala(context, 'issue_resolved'),
                      ),
                    if (!s.lokasiTersedia && s.posisi != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpace.s8),
                        child: Text(
                          'Posisi terakhir usang · ${formatLalu(s.waktu.difference(s.posisi!.waktu))}',
                          style: AppText.kecil,
                        ),
                      ),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(s.status.nama, style: AppText.subjudul),
                              const SizedBox(height: 2),
                              Text(
                                s.status.keterangan,
                                style: AppText.isi.copyWith(
                                  fontSize: 14,
                                  color: AppColors.teks,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpace.s8),
                        const IlustrasiTruk(tinggi: 68, lebar: 106),
                      ],
                    ),
                    const SizedBox(height: AppSpace.s8),
                    _TahapanPerjalananSesi(status: s.status),
                    const SizedBox(height: AppSpace.s12),
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: _KartuMetrikSesi(
                              ikon: Icons.local_shipping_outlined,
                              warnaIkon: AppColors.aksenTeks,
                              latarIkon: AppColors.aksenLembut,
                              nilai: '${s.ritase}',
                              label: asli ? 'Ritase Sesi' : 'Ritase Simulasi',
                            ),
                          ),
                          const SizedBox(width: AppSpace.s8),
                          Expanded(
                            child: _KartuMetrikSesi(
                              ikon: Icons.cloud_upload_outlined,
                              warnaIkon: AppColors.info,
                              latarIkon: AppColors.infoLembut,
                              nilai: nilaiKirim,
                              label: labelKirim,
                              sibuk: s.sedangKirim,
                              onTap: s.sedangKirim
                                  ? null
                                  : () => state.kirimSekarang(),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpace.s8),
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: _KartuMetrikSesi(
                              ikon: Icons.gps_fixed,
                              warnaIkon: s.lokasiTersedia
                                  ? AppColors.sukses
                                  : AppColors.bahaya,
                              latarIkon: s.lokasiTersedia
                                  ? AppColors.suksesLembut
                                  : AppColors.bahayaLembut,
                              nilai: 'GPS/izin',
                              label: s.lokasiTersedia ? 'Aktif' : 'Terhenti',
                            ),
                          ),
                          const SizedBox(width: AppSpace.s8),
                          Expanded(
                            child: _KartuMetrikSesi(
                              ikon: s.sedangDicas
                                  ? Icons.battery_charging_full_rounded
                                  : Icons.battery_std_rounded,
                              warnaIkon: bateraiRendah
                                  ? AppColors.bahaya
                                  : AppColors.sukses,
                              latarIkon: bateraiRendah
                                  ? AppColors.bahayaLembut
                                  : AppColors.suksesLembut,
                              nilai: '${s.baterai}%',
                              label: s.sedangDicas ? 'Sedang Dicas' : 'Baterai',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpace.s12),
                    Text(
                      s.sedangKirim
                          ? (asli
                                ? 'Mengirim data lokasi…'
                                : 'Mengirim data simulasi…')
                          : s.kirimTerakhir == null
                          ? 'Belum ada pengiriman berhasil.'
                          : 'Sinkronisasi terakhir ${formatLalu(s.waktu.difference(s.kirimTerakhir!))}.',
                      textAlign: TextAlign.center,
                      style: AppText.kecil.copyWith(color: AppColors.teks),
                    ),
                    if (state.pendingLama > 0) ...[
                      const SizedBox(height: 2),
                      Text(
                        '${state.pendingLama} titik sesi lama juga menunggu pengiriman.',
                        textAlign: TextAlign.center,
                        style: AppText.mikro,
                      ),
                    ],
                    const SizedBox(height: AppSpace.s12),
                    OutlinedButton.icon(
                      onPressed: state.sibuk
                          ? null
                          : () => _bukaSheetKendala(context),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 48),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.s16,
                          vertical: AppSpace.s12,
                        ),
                        backgroundColor: AppColors.permukaan,
                        foregroundColor: AppColors.teks,
                        side: const BorderSide(color: AppColors.garisKuat),
                        shape: const StadiumBorder(),
                        textStyle: AppText.tombol,
                      ),
                      icon: const Icon(Icons.warning_amber_rounded, size: 20),
                      label: Text(
                        s.kendalaAktif == null
                            ? 'Lapor kendala lapangan'
                            : 'Ubah status kendala',
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: AppSpace.s8),
                    FilledButton(
                      onPressed: state.sibuk ? null : () => _selesai(context),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(double.infinity, 50),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.s16,
                          vertical: AppSpace.s12,
                        ),
                        backgroundColor: AppColors.merahSelesaiSesi,
                        foregroundColor: AppColors.teksTerbalik,
                        disabledBackgroundColor: AppColors.nonaktif,
                        disabledForegroundColor: AppColors.teksNonaktif,
                        shape: const StadiumBorder(),
                        textStyle: AppText.tombol,
                      ),
                      child: const Text(
                        'Selesai sesi',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  }
}

class _BarAtasSesi extends StatelessWidget {
  const _BarAtasSesi({
    required this.namaVendor,
    required this.fotoProfil,
    required this.lokasiAktif,
    required this.onBukaProfil,
  });

  final String namaVendor;
  final Uint8List? fotoProfil;
  final bool lokasiAktif;
  final VoidCallback onBukaProfil;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: ClipRRect(
          borderRadius: AppRadius.brChip,
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.sesiKapsulAtas,
                borderRadius: AppRadius.brChip,
                border: Border.all(color: AppColors.sesiGarisKapsul),
              ),
              child: Row(
                children: [
                  Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: lokasiAktif
                          ? AppColors.suksesTerang
                          : AppColors.aksen,
                    ),
                  ),
                  const SizedBox(width: AppSpace.s8),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Sesi Aktif',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.kecilTebal.copyWith(
                            color: AppColors.teksTerbalik,
                            height: 1.15,
                          ),
                        ),
                        if (namaVendor.isNotEmpty)
                          Text(
                            namaVendor,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.mikro.copyWith(
                              color: AppColors.teksTerbalikSekunder,
                              fontSize: 11,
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
      const SizedBox(width: AppSpace.s8),
      ClipRRect(
        borderRadius: AppRadius.brChip,
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.sesiKacaTerang,
              borderRadius: AppRadius.brChip,
              border: Border.all(color: AppColors.sesiGarisKacaTerang),
            ),
            child: const LogoPerusahaan(ringkas: true),
          ),
        ),
      ),
      const SizedBox(width: 6),
      Tooltip(
        message: 'Profil',
        child: InkResponse(
          radius: 22,
          onTap: onBukaProfil,
          child: AvatarSopir(
            foto: fotoProfil,
            radius: 19,
            tebalBingkai: 2,
          ),
        ),
      ),
    ],
  );
}

class _KapsulTelemetriSesi extends StatelessWidget {
  const _KapsulTelemetriSesi({
    required this.snapshot,
    required this.cuaca,
    required this.kesiapanAsli,
  });

  final SnapshotSesi snapshot;
  final InfoCuacaRute? cuaca;
  final bool kesiapanAsli;

  @override
  Widget build(BuildContext context) {
    final titikCuaca = cuaca?.lokasiAnda;
    final statusGps = snapshot.lokasiTersedia
        ? (kesiapanAsli ? 'Merekam GPS' : 'Simulasi GPS')
        : 'Lokasi dijeda';
    final subteks = titikCuaca == null
        ? statusGps
        : '$statusGps • ${titikCuaca.suhuC}°C ${HeaderSesi._namaDaerahSingkat(titikCuaca.nama)}';
    final infoLengkap = titikCuaca == null
        ? null
        : '${titikCuaca.nama} · ${titikCuaca.suhuC}°C ${titikCuaca.kondisi}';

    return ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(24)),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Material(
          color: AppColors.sesiKapsulTelemetri,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(24)),
            side: BorderSide(color: AppColors.sesiGarisKapsul),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: infoLengkap == null
                ? null
                : () => pesan(context, infoLengkap),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.s20,
                vertical: 9,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${snapshot.nomorTruk} • ${formatDurasi(snapshot.durasi)}',
                      style: AppText.subjudul.copyWith(
                        color: AppColors.teksTerbalik,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        height: 1.15,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subteks,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: AppText.mikro.copyWith(
                      color: AppColors.teksTerbalikSekunder,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TahapanPerjalananSesi extends StatelessWidget {
  const _TahapanPerjalananSesi({required this.status});
  final StatusPerjalanan status;

  static IconData _ikon(StatusPerjalanan tahap) => switch (tahap) {
    StatusPerjalanan.kosong => Icons.local_shipping_outlined,
    StatusPerjalanan.diLoading => Icons.handyman_outlined,
    StatusPerjalanan.bermuatan => Icons.local_shipping_rounded,
    StatusPerjalanan.diDumping => Icons.download_rounded,
  };

  @override
  Widget build(BuildContext context) {
    const tahapan = StatusPerjalanan.values;
    final indeksAktif = status.index;

    return Stack(
      children: [
        Positioned(
          top: 18,
          left: 0,
          right: 0,
          child: FractionallySizedBox(
            widthFactor: 0.75,
            child: SizedBox(
              height: 2,
              child: Row(
                children: [
                  for (var i = 0; i < tahapan.length - 1; i++)
                    Expanded(
                      child: ColoredBox(
                        color: i < indeksAktif
                            ? AppColors.oranyeTombolMasuk
                            : AppColors.garisKuat,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final tahap in tahapan)
              Expanded(
                child: Semantics(
                  selected: tahap == status,
                  child: Column(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: tahap == status
                              ? AppColors.oranyeTombolMasuk
                              : tahap.index < indeksAktif
                              ? AppColors.aksenLembut
                              : AppColors.sesiTahapNonaktif,
                          border: Border.all(
                            color: AppColors.permukaan,
                            width: 2,
                          ),
                        ),
                        child: Icon(
                          _ikon(tahap),
                          size: 19,
                          color: tahap == status
                              ? AppColors.teksTerbalik
                              : tahap.index < indeksAktif
                              ? AppColors.oranyeTombolMasuk
                              : AppColors.teksSekunder,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Text(
                          tahap.tahap,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: AppText.mikro.copyWith(
                            fontSize: 12.5,
                            fontWeight: tahap == status
                                ? FontWeight.w600
                                : FontWeight.w500,
                            color: tahap == status
                                ? AppColors.aksenTeks
                                : AppColors.teks,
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
    );
  }
}

class _KartuMetrikSesi extends StatelessWidget {
  const _KartuMetrikSesi({
    required this.ikon,
    required this.warnaIkon,
    required this.latarIkon,
    required this.nilai,
    required this.label,
    this.sibuk = false,
    this.onTap,
  });

  final IconData ikon;
  final Color warnaIkon;
  final Color latarIkon;
  final String nilai;
  final String label;
  final bool sibuk;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.permukaan,
    shape: const RoundedRectangleBorder(
      borderRadius: AppRadius.brKartu,
      side: BorderSide(color: AppColors.garisKuat, width: 0.9),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: latarIkon,
                borderRadius: AppRadius.brTombolKecil,
              ),
              alignment: Alignment.center,
              child: sibuk
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: warnaIkon,
                      ),
                    )
                  : Icon(ikon, size: 19, color: warnaIkon),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      nilai,
                      style: AppText.nomorTruk.copyWith(height: 1.1),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.mikro.copyWith(
                      color: AppColors.teks,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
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
      color: aktif ? AppColors.p2hKartuAktif : AppColors.permukaan,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.brKartuBesar,
        side: BorderSide(
          color: aktif ? AppColors.oranyeTombolMasuk : AppColors.garis,
          width: aktif ? 1.4 : 1,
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
                  color: AppColors.oranyeTombolMasuk,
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
