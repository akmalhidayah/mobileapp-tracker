import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_space.dart';
import '../../core/theme/app_text.dart';
import '../../core/theme/app_ukuran.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/ikon_cuaca_ilustrasi.dart';
import '../../core/widgets/komponen.dart';
import '../../core/widgets/start_session_button.dart';
import '../../core/widgets/visual_identitas.dart';
import '../../data/services/akun_sopir_api.dart';
import '../../state/app_state.dart';

class LayarBeranda extends StatefulWidget {
  const LayarBeranda({super.key});

  @override
  State<LayarBeranda> createState() => _LayarBerandaState();
}

class _LayarBerandaState extends State<LayarBeranda> {
  bool _sudahPrecacheTruk = false;
  bool _tutupTipsHomeScreen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(AppScope.baca(context).segarkanCuacaRute());
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_sudahPrecacheTruk) {
      _sudahPrecacheTruk = true;
      unawaited(
        precacheImage(
          const AssetImage('assets/images/dump_truck_start.png'),
          context,
          onError: (_, _) {},
        ),
      );
    }
  }

  static String _sapaanWaktu() {
    final jamWita = DateTime.now().toUtc().add(const Duration(hours: 8)).hour;
    if (jamWita >= 4 && jamWita < 11) return 'Selamat Pagi,';
    if (jamWita >= 11 && jamWita < 15) return 'Selamat Siang,';
    if (jamWita >= 15 && jamWita < 19) return 'Selamat Sore,';
    return 'Selamat Malam,';
  }

  void _pindahHalusKeSesi(BuildContext context, {required bool kurangiGerak}) {
    const pengaturan = RouteSettings(name: NamaRute.sesi);
    Navigator.of(context).pushAndRemoveUntil(
      PageRouteBuilder<void>(
        settings: pengaturan,
        transitionDuration: kurangiGerak
            ? Duration.zero
            : const Duration(milliseconds: 320),
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (ctx, _, _) => bangunLayarRute(ctx, pengaturan),
        transitionsBuilder: (_, animasi, _, child) => FadeTransition(
          opacity: CurvedAnimation(
            parent: animasi,
            curve: Curves.easeOutCubic,
          ),
          child: child,
        ),
      ),
      (_) => false,
    );
  }

  Future<void> _tekanMulai(BuildContext context) async {
    final s = AppScope.baca(context);
    final kurangiGerak = MediaQuery.disableAnimationsOf(context);

    if (!s.loginDemo) {
      final hasil = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: AppColors.permukaan,
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadius.brLembarBawah,
        ),
        builder: (_) => _SheetCeklisP2h(nomorTruk: s.truk?.nomor ?? ''),
      );
      if (!context.mounted) {
        s.sedangAnimasiMulaiSesi = false;
        return;
      }
      if (hasil == 'berangkat') {
        s.sambutanSesiBaru = !kurangiGerak;
        s.sedangAnimasiMulaiSesi = false;
        _pindahHalusKeSesi(context, kurangiGerak: kurangiGerak);
      } else {
        s.sedangAnimasiMulaiSesi = false;
        if (hasil == 'rute_lain' &&
            (!s.sudahMasuk || !s.sudahSetuju || s.truk == null)) {
          buka(context, s.ruteSemestinya, ganti: true);
        }
      }
      return;
    }

    final ok = await s.mulaiSesi(p2hLayak: false);
    if (!context.mounted) return;
    if (ok) {
      s.sambutanSesiBaru = !kurangiGerak;
      _pindahHalusKeSesi(context, kurangiGerak: kurangiGerak);
    } else if (!s.sudahMasuk || !s.sudahSetuju || s.truk == null) {
      buka(context, s.ruteSemestinya, ganti: true);
    } else {
      pesan(
        context,
        s.pesanAkun ?? 'Sesi belum dapat dimulai. Periksa kesiapan HP.',
      );
    }
  }

  void _bukaInfoCuaca(BuildContext context, InfoCuacaRute cuaca) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.permukaan,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadius.brLembarBawah,
      ),
      builder: (_) => _SheetInfoCuacaK3(cuaca: cuaca),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final supir = s.supir!;
    final rekap = s.rekapHariIni();
    final adaRingkasan = s.ringkasanTerakhir != null || rekap.jumlahSesi > 0;
    final bolehTekanMulai = s.bolehMulai;

    return Scaffold(
      backgroundColor: AppColors.latarBeranda,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.78),
                  radius: 0.92,
                  colors: [
                    AppColors.pendarBerandaInti,
                    AppColors.pendarBerandaTepi,
                    AppColors.latarBeranda,
                  ],
                  stops: [0.0, 0.46, 1.0],
                ),
              ),
            ),
          ),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.s16,
                AppSpace.s12,
                AppSpace.s16,
                AppSpace.s24,
              ),
              children: [
                const BannerPembaruanAplikasi(),
                Row(
                  children: [
                    Tooltip(
                      message: 'Profil',
                      child: InkResponse(
                        radius: 26,
                        onTap: s.akunSibuk
                            ? null
                            : () => buka(context, NamaRute.profil),
                        child: AvatarSopir(
                          foto: supir.fotoProfil,
                          radius: 22,
                          tebalBingkai: 2,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpace.s12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _sapaanWaktu(),
                            style: AppText.kecil.copyWith(
                              color: AppColors.oranyeSubteks,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            '${supir.nama} · ${supir.vendor.namaSingkat}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.subjudul,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpace.s8),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.permukaan,
                        borderRadius: AppRadius.brChip,
                        border: Border.all(color: AppColors.garis),
                      ),
                      child: const LogoPerusahaan(ringkas: true),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.s16),
                if (s.modeWebPwa &&
                    !s.pwaSudahDiHomeScreen &&
                    !_tutupTipsHomeScreen) ...[
                  _KartuTipsPasangHomeScreen(
                    ios: s.webPerangkatIos,
                    onTutup: () => setState(() => _tutupTipsHomeScreen = true),
                  ),
                  const SizedBox(height: AppSpace.s12),
                ],
                _SeksiCuacaDanKesiapan(
                  cuaca: s.cuacaRute,
                  sedangMuat: s.sedangMuatCuaca,
                  bisaSegarkan: !s.loginDemo,
                  tampilkanKesiapan: s.pelacakanTersedia,
                  semuaSiap: s.semuaSiap,
                  jumlahSiap: s.jumlahSiap,
                  onKetukKesiapan: () => buka(context, NamaRute.kesiapan),
                  onSegarkan: () => s.segarkanCuacaRute(paksa: true),
                  onInfo: s.cuacaRute == null
                      ? null
                      : () => _bukaInfoCuaca(context, s.cuacaRute!),
                ),
                const SizedBox(height: AppSpace.s16),
                KartuTruk(
                  truk: s.truk!,
                  namaVendor: supir.vendor.namaSingkat,
                  onGanti: () => buka(context, NamaRute.pilihTruk),
                ),
                if (s.pelacakanTersedia) ...[
                  if (!s.semuaSiap) ...[
                    Tombol(
                      'Periksa kesiapan HP',
                      sekunder: true,
                      onTap: () => buka(context, NamaRute.kesiapan),
                    ),
                    const SizedBox(height: AppSpace.s12),
                  ],
                  if (s.opsiPengembangAktif) ...[
                    BannerPeringatan(
                      'Fitur Opsi Pengembang sedang aktif di HP ini. Matikan Opsi Pengembang sebelum memulai sesi kerja.',
                      bahaya: true,
                      aksiLabel: s.kesiapanAsli ? 'Buka Opsi Pengembang' : null,
                      onAksi: s.kesiapanAsli
                          ? () => s.bukaPengaturanOpsiPengembang()
                          : null,
                    ),
                    const SizedBox(height: AppSpace.s12),
                  ],
                  _SeksiCapaianHarian(
                    rekap: rekap,
                    onBukaRiwayat: adaRingkasan
                        ? () => buka(context, NamaRute.riwayat)
                        : null,
                  ),
                ] else
                  const BannerPeringatan(
                    'Pelacakan lokasi operasional belum tersedia pada perangkat ini. Akun dan penugasan nomor lambung Anda tetap aktif.',
                  ),
                const SizedBox(height: AppSpace.s20),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    elevation: 0,
                    minimumSize: const Size(double.infinity, AppUkuran.tombol),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.s24,
                      vertical: AppSpace.s16,
                    ),
                    backgroundColor: AppColors.oranyeTombolMasuk,
                    foregroundColor: AppColors.teksTerbalik,
                    disabledBackgroundColor: AppColors.nonaktif,
                    disabledForegroundColor: AppColors.teksNonaktif,
                    shape: const StadiumBorder(),
                    textStyle: AppText.tombol,
                  ),
                  onPressed: bolehTekanMulai
                      ? () => _tekanMulai(context)
                      : null,
                  icon: const Icon(Icons.play_arrow_rounded, size: 24),
                  label: Text(
                    s.sibuk ? 'Memulai…' : 'Mulai sesi kerja',
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: AppSpace.s12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.shield_outlined,
                      size: AppUkuran.ikonKecil,
                      color: AppColors.teksSekunder,
                    ),
                    const SizedBox(width: AppSpace.s8),
                    Flexible(
                      child: Text(
                        'Lokasi hanya direkam selama sesi aktif.',
                        textAlign: TextAlign.center,
                        style: AppText.kecil,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.s16),
                if (s.loginDemo && s.pendingLama > 0)
                  BannerPeringatan(
                    '${s.pendingLama} titik sesi sebelumnya belum terkirim. Antrean tetap tersimpan selama demo ini terbuka.',
                  ),
                if (!s.loginDemo &&
                    (s.adaPenutupanBelumTerkonfirmasi ||
                        s.pendingLama > 0)) ...[
                  BannerPeringatan(
                    s.adaPenutupanBelumTerkonfirmasi
                        ? 'Penutupan shift sebelumnya masih menunggu jaringan (${s.pendingLama} titik tersisa). Data akan disinkronkan otomatis saat online.'
                        : '${s.pendingLama} titik lokasi dari sesi sebelumnya sedang menunggu sinkronisasi ke server.',
                  ),
                  Tombol(
                    'Sinkronkan sekarang',
                    sekunder: true,
                    sibuk: s.sedangSinkronisasi,
                    onTap: () => s.kirimSekarang(),
                  ),
                ],
                if (s.pesanAkun case final teksPesan?)
                  BannerPeringatan(teksPesan),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SeksiCuacaDanKesiapan extends StatelessWidget {
  const _SeksiCuacaDanKesiapan({
    required this.cuaca,
    required this.sedangMuat,
    required this.bisaSegarkan,
    required this.tampilkanKesiapan,
    required this.semuaSiap,
    required this.jumlahSiap,
    required this.onKetukKesiapan,
    required this.onSegarkan,
    this.onInfo,
  });

  final InfoCuacaRute? cuaca;
  final bool sedangMuat;
  final bool bisaSegarkan;
  final bool tampilkanKesiapan;
  final bool semuaSiap;
  final int jumlahSiap;
  final VoidCallback onKetukKesiapan;
  final VoidCallback onSegarkan;
  final VoidCallback? onInfo;

  @override
  Widget build(BuildContext context) {
    final titik = cuaca?.lokasiAnda;
    final adaPeringatan =
        cuaca?.tingkat == 'waspada' || cuaca?.tingkat == 'bahaya';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.location_on_outlined,
              size: 16,
              color: AppColors.oranyeSubteks,
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                titik?.nama ??
                    (sedangMuat
                        ? 'Memuat cuaca daerah Anda…'
                        : 'Koridor Tambang – Biringkassi'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.kecil.copyWith(
                  color: AppColors.oranyeSubteks,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (tampilkanKesiapan) ...[
              const SizedBox(width: AppSpace.s8),
              Flexible(
                child: InkWell(
                  onTap: onKetukKesiapan,
                  borderRadius: AppRadius.brChip,
                  child: ChipKesiapan(siap: semuaSiap, jumlah: jumlahSiap),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: AppSpace.s8),
        Row(
          children: [
            IkonCuacaIlustrasi(
              kategori: titik?.kategori ?? 'cerah_berawan',
              siang: titik?.siang ?? true,
              anginKmh: titik?.anginKmh ?? 0,
              ukuran: 56,
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: titik != null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${titik.suhuC}°C',
                          style: AppText.judulBesar.copyWith(
                            fontSize: 30,
                            height: 1.05,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          titik.kondisi,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.isi.copyWith(
                            color: AppColors.oranyeSubteks,
                          ),
                        ),
                      ],
                    )
                  : Text(
                      sedangMuat
                          ? 'Memuat prakiraan cuaca…'
                          : 'Cuaca siap dimuat saat online.',
                      style: AppText.kecilTebal.copyWith(
                        color: AppColors.oranyeSubteks,
                      ),
                    ),
            ),
            const SizedBox(width: AppSpace.s8),
            if (onInfo != null)
              _TombolIkonMini(
                ikon: Icons.info_outline_rounded,
                tooltip: 'Info cuaca rute & K3',
                tandaPerhatian: adaPeringatan,
                bahaya: cuaca?.tingkat == 'bahaya',
                onTap: onInfo!,
              ),
            if (bisaSegarkan) ...[
              const SizedBox(width: 6),
              _TombolIkonMini(
                ikon: Icons.refresh_rounded,
                tooltip: 'Segarkan cuaca',
                redup: sedangMuat,
                onTap: sedangMuat ? null : onSegarkan,
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _TombolIkonMini extends StatelessWidget {
  const _TombolIkonMini({
    required this.ikon,
    required this.tooltip,
    this.onTap,
    this.tandaPerhatian = false,
    this.bahaya = false,
    this.redup = false,
  });

  final IconData ikon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool tandaPerhatian;
  final bool bahaya;
  final bool redup;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: tooltip,
    child: Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.brChip,
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: AppColors.permukaan,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.garis),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                ikon,
                size: 19,
                color: redup ? AppColors.teksNonaktif : AppColors.teks,
              ),
              if (tandaPerhatian)
                Positioned(
                  top: 6,
                  right: 6,
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: bahaya ? AppColors.bahaya : AppColors.aksen,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _SheetInfoCuacaK3 extends StatelessWidget {
  const _SheetInfoCuacaK3({required this.cuaca});
  final InfoCuacaRute cuaca;

  @override
  Widget build(BuildContext context) {
    final warnaK3Teks = switch (cuaca.tingkat) {
      'bahaya' => AppColors.bahaya,
      'waspada' => AppColors.aksenTeks,
      _ => AppColors.sukses,
    };
    final warnaK3Latar = switch (cuaca.tingkat) {
      'bahaya' => AppColors.bahayaLembut,
      'waspada' => AppColors.p2hKartuAktif,
      _ => AppColors.suksesLembut,
    };
    final warnaK3Garis = switch (cuaca.tingkat) {
      'bahaya' => AppColors.bahaya,
      'waspada' => AppColors.p2hGarisAktif,
      _ => AppColors.sukses,
    };

    return SafeArea(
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
                    Icons.wb_cloudy_outlined,
                    color: AppColors.oranyeTombolMasuk,
                    size: 22,
                  ),
                ),
                const SizedBox(width: AppSpace.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Cuaca Rute & K3', style: AppText.subjudul),
                      if (cuaca.diperbarui.isNotEmpty)
                        Text(
                          'Diperbarui ${cuaca.diperbarui}',
                          style: AppText.mikro,
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.s16),
            _KartuDetailTitikCuaca(
              peran: 'POSISI ANDA',
              titik: cuaca.lokasiAnda,
              utama: true,
            ),
            const SizedBox(height: AppSpace.s8),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _KartuDetailTitikCuaca(
                      peran: 'AREA MUAT',
                      titik: cuaca.muat,
                      ringkas: true,
                      warnaLencana: AppColors.sukses,
                      latarLencana: AppColors.suksesLembut,
                    ),
                  ),
                  const SizedBox(width: AppSpace.s8),
                  Expanded(
                    child: _KartuDetailTitikCuaca(
                      peran: 'AREA BONGKAR',
                      titik: cuaca.bongkar,
                      ringkas: true,
                      warnaLencana: AppColors.aksenTeks,
                      latarLencana: AppColors.aksenLembut,
                    ),
                  ),
                ],
              ),
            ),
            if (cuaca.pesanK3.isNotEmpty) ...[
              const SizedBox(height: AppSpace.s12),
              Container(
                padding: const EdgeInsets.all(AppSpace.s12),
                decoration: BoxDecoration(
                  color: warnaK3Latar,
                  borderRadius: AppRadius.brKartuBesar,
                  border: Border.all(
                    color: warnaK3Garis.withValues(alpha: 0.45),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      cuaca.tingkat == 'bahaya' || cuaca.tingkat == 'waspada'
                          ? Icons.warning_amber_rounded
                          : Icons.verified_user_outlined,
                      size: 20,
                      color: warnaK3Teks,
                    ),
                    const SizedBox(width: AppSpace.s8),
                    Expanded(
                      child: Text(
                        cuaca.pesanK3,
                        style: AppText.kecilTebal.copyWith(color: warnaK3Teks),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpace.s12),
            Tombol(
              'Tutup',
              sekunder: true,
              onTap: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }
}

class _KartuDetailTitikCuaca extends StatelessWidget {
  const _KartuDetailTitikCuaca({
    required this.peran,
    required this.titik,
    this.ringkas = false,
    this.utama = false,
    this.warnaLencana = AppColors.aksenTeks,
    this.latarLencana = AppColors.aksenLembut,
  });

  final String peran;
  final TitikCuaca titik;
  final bool ringkas;
  final bool utama;
  final Color warnaLencana;
  final Color latarLencana;

  @override
  Widget build(BuildContext context) {
    if (utama) {
      return Container(
        padding: const EdgeInsets.all(AppSpace.s16),
        decoration: BoxDecoration(
          color: AppColors.p2hKartuAktif,
          borderRadius: AppRadius.brKartuBesar,
          border: Border.all(color: AppColors.p2hGarisAktif),
        ),
        child: Row(
          children: [
            IkonCuacaIlustrasi(
              kategori: titik.kategori,
              siang: titik.siang,
              anginKmh: titik.anginKmh,
              ukuran: 52,
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    peran,
                    style: AppText.penanda.copyWith(color: AppColors.aksenTeks),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    titik.nama,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.kecilTebal,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${titik.suhuC}°C · ${titik.kondisi}',
                    style: AppText.nomorTruk,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Hujan ${titik.peluangHujan}% · Angin ${titik.anginKmh} km/j',
                    style: AppText.mikro,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(AppSpace.s12),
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
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: latarLencana,
                      borderRadius: AppRadius.brChip,
                    ),
                    child: Text(
                      peran,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.mikro.copyWith(
                        color: warnaLencana,
                        fontWeight: FontWeight.w700,
                        fontSize: 10.5,
                      ),
                    ),
                  ),
                ),
              ),
              IkonCuacaIlustrasi(
                kategori: titik.kategori,
                siang: titik.siang,
                anginKmh: titik.anginKmh,
                ukuran: 30,
              ),
            ],
          ),
          const SizedBox(height: AppSpace.s8),
          Text(
            titik.nama,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.kecilTebal,
          ),
          const SizedBox(height: 2),
          Text(
            '${titik.suhuC}°C · ${titik.kondisi}',
            style: ringkas ? AppText.label : AppText.nomorTruk,
          ),
          const SizedBox(height: 2),
          Text(
            'Hujan ${titik.peluangHujan}% · Angin ${titik.anginKmh} km/j',
            style: AppText.mikro,
          ),
        ],
      ),
    );
  }
}

class _SeksiCapaianHarian extends StatelessWidget {
  const _SeksiCapaianHarian({required this.rekap, this.onBukaRiwayat});
  final RekapHarianSopir rekap;
  final VoidCallback? onBukaRiwayat;

  static String _formatJamKerja(Duration durasi) {
    final totalMenit = durasi.inMinutes < 0 ? 0 : durasi.inMinutes;
    final jam = totalMenit ~/ 60;
    final menit = totalMenit % 60;
    if (jam == 0) return '$menit mnt';
    return '$jam j ${menit.toString().padLeft(2, '0')} m';
  }

  @override
  Widget build(BuildContext context) {
    final tonBulat = rekap.estimasiTon == rekap.estimasiTon.round();
    final teksTon = formatAngka(rekap.estimasiTon, desimal: tonBulat ? 0 : 1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: AppSpace.s8,
                runSpacing: 2,
                children: [
                  Text('Capaian Hari Ini', style: AppText.subjudul),
                  if (rekap.jumlahSesi > 0)
                    Text('${rekap.jumlahSesi} sesi', style: AppText.kecil),
                ],
              ),
            ),
            if (onBukaRiwayat != null)
              InkWell(
                onTap: onBukaRiwayat,
                borderRadius: AppRadius.brKecil,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.s4,
                    vertical: AppSpace.s8,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Riwayat sesi', style: AppText.kecilTebal),
                      const SizedBox(width: 2),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: AppColors.teks,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpace.s8),
        Row(
          children: [
            Expanded(
              child: _KartuMetrikCapaian(
                ikon: Icons.sync_alt_rounded,
                nilai: '${rekap.totalRitase} ret',
                label: 'Ritase',
              ),
            ),
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: _KartuMetrikCapaian(
                ikon: Icons.scale_outlined,
                nilai: '$teksTon ton',
                label: 'Muatan',
              ),
            ),
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: _KartuMetrikCapaian(
                ikon: Icons.schedule_rounded,
                nilai: _formatJamKerja(rekap.totalDurasi),
                label: 'Durasi kerja',
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _KartuMetrikCapaian extends StatelessWidget {
  const _KartuMetrikCapaian({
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
          width: 40,
          height: 40,
          decoration: const BoxDecoration(
            color: AppColors.aksenLembut,
            shape: BoxShape.circle,
          ),
          child: Icon(ikon, size: 20, color: AppColors.oranyeTombolMasuk),
        ),
        const SizedBox(height: AppSpace.s8),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(nilai, style: AppText.subjudul),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: AppText.kecil,
        ),
      ],
    ),
  );
}

class _SheetCeklisP2h extends StatefulWidget {
  const _SheetCeklisP2h({required this.nomorTruk});
  final String nomorTruk;

  @override
  State<_SheetCeklisP2h> createState() => _SheetCeklisP2hState();
}

class _SheetCeklisP2hState extends State<_SheetCeklisP2h> {
  static const _poinP2h = [
    'Rem utama, rem tangan & kemudi berfungsi baik',
    'Tekanan ban & baut roda aman',
    'Lampu utama, sein & klakson menyala',
    'Bak dump & terpal penutup clinker siap',
  ];

  final List<bool> _centang = [true, true, true, true];
  StartSessionState _statusTombol = StartSessionState.idle;
  String? _pesanGagal;
  bool _sudahPrecache = false;

  bool get _semuaAman => _centang.every((v) => v);
  bool get _terkunci => _statusTombol != StartSessionState.idle;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_sudahPrecache) {
      _sudahPrecache = true;
      unawaited(
        precacheImage(
          const AssetImage('assets/images/dump_truck_start.png'),
          context,
          onError: (_, _) {},
        ),
      );
    }
  }

  void _ubahCentang(int indeks) {
    if (_terkunci) return;
    HapticFeedback.selectionClick();
    setState(() {
      _centang[indeks] = !_centang[indeks];
      _pesanGagal = null;
    });
  }

  Future<void> _mulaiDariSheet() async {
    if (_terkunci || !_semuaAman) return;
    final s = AppScope.baca(context);
    final kurangiGerak = MediaQuery.disableAnimationsOf(context);

    setState(() {
      _pesanGagal = null;
      _statusTombol = StartSessionState.lockingGps;
    });
    s.sedangAnimasiMulaiSesi = true;

    final waktuMulai = DateTime.now();
    final ok = await s.mulaiSesi(p2hLayak: true);
    if (!mounted) {
      s.sedangAnimasiMulaiSesi = false;
      return;
    }

    if (!kurangiGerak) {
      final selisih = DateTime.now().difference(waktuMulai);
      const minLocking = Duration(milliseconds: 950);
      if (selisih < minLocking) {
        await Future<void>.delayed(minLocking - selisih);
        if (!mounted) {
          s.sedangAnimasiMulaiSesi = false;
          return;
        }
      }
    }

    if (!ok) {
      s.sedangAnimasiMulaiSesi = false;
      if (!s.sudahMasuk || !s.sudahSetuju || s.truk == null) {
        Navigator.pop(context, 'rute_lain');
        return;
      }
      setState(() {
        _statusTombol = StartSessionState.idle;
        _pesanGagal =
            s.pesanAkun ??
            'Sesi belum dapat dimulai. Pastikan izin lokasi & GPS aktif.';
      });
      return;
    }

    setState(() => _statusTombol = StartSessionState.departing);
    if (!kurangiGerak) {
      await Future<void>.delayed(const Duration(milliseconds: 620));
      if (!mounted) return;
    }
    Navigator.pop(context, 'berangkat');
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_terkunci,
    child: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.layar,
          AppSpace.s12,
          AppSpace.layar,
          AppSpace.s16,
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
                  width: 46,
                  height: 46,
                  decoration: const BoxDecoration(
                    color: AppColors.aksenLembut,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.verified_user_rounded,
                    color: AppColors.oranyeTombolMasuk,
                    size: 24,
                  ),
                ),
                const SizedBox(width: AppSpace.s12),
                Expanded(
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: AppSpace.s8,
                    runSpacing: 4,
                    children: [
                      Text('Cek Kesiapan Unit', style: AppText.subjudul),
                      if (widget.nomorTruk.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpace.s12,
                            vertical: 5,
                          ),
                          decoration: const BoxDecoration(
                            color: AppColors.gelap,
                            borderRadius: AppRadius.brChip,
                          ),
                          child: Text(
                            widget.nomorTruk,
                            style: AppText.kecilTebal.copyWith(
                              color: AppColors.teksTerbalik,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.s12),
            Text(
              'Pastikan 4 poin keselamatan K3 berikut layak sebelum memulai perjalanan:',
              style: AppText.isi.copyWith(
                fontSize: 14,
                height: 1.4,
                color: AppColors.teksSekunder,
              ),
            ),
            const SizedBox(height: AppSpace.s16),
            for (var i = 0; i < _poinP2h.length; i++) ...[
              _KartuPoinP2h(
                nilai: _centang[i],
                teks: _poinP2h[i],
                onTap: _terkunci ? null : () => _ubahCentang(i),
              ),
              const SizedBox(height: 10),
            ],
            if (_pesanGagal case final teksGagal?) ...[
              const SizedBox(height: 4),
              BannerPeringatan(teksGagal, bahaya: true),
            ],
            const SizedBox(height: AppSpace.s8),
            StartSessionButton(
              state: _statusTombol,
              enabled: _semuaAman,
              onPressed: _mulaiDariSheet,
            ),
            const SizedBox(height: AppSpace.s4),
            AnimatedOpacity(
              opacity: _terkunci ? 0.38 : 1.0,
              duration: const Duration(milliseconds: 180),
              child: TextButton(
                onPressed: _terkunci ? null : () => Navigator.pop(context),
                style: TextButton.styleFrom(
                  minimumSize: const Size(
                    double.infinity,
                    AppUkuran.targetSentuh,
                  ),
                  foregroundColor: AppColors.teksSekunder,
                  disabledForegroundColor: AppColors.teksSekunder,
                  textStyle: AppText.label,
                ),
                child: const Text('Batal'),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _KartuPoinP2h extends StatelessWidget {
  const _KartuPoinP2h({
    required this.nilai,
    required this.teks,
    required this.onTap,
  });

  final bool nilai;
  final String teks;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    checked: nilai,
    button: true,
    child: Material(
      color: nilai ? AppColors.p2hKartuAktif : AppColors.permukaan,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.brKartuBesar,
        side: BorderSide(
          color: nilai ? AppColors.p2hGarisAktif : AppColors.garis,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.s16,
            vertical: 14,
          ),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: nilai
                      ? AppColors.oranyeTombolMasuk
                      : AppColors.permukaan,
                  borderRadius: AppRadius.brKecil,
                  border: nilai
                      ? null
                      : Border.all(color: AppColors.garisKuat, width: 1.8),
                ),
                child: nilai
                    ? const Icon(
                        Icons.check_rounded,
                        size: 18,
                        color: AppColors.teksTerbalik,
                      )
                    : null,
              ),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: Text(
                  teks,
                  style: AppText.label.copyWith(
                    fontWeight: FontWeight.w700,
                    height: 1.32,
                    color: nilai ? AppColors.teks : AppColors.teksSekunder,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _KartuTipsPasangHomeScreen extends StatelessWidget {
  const _KartuTipsPasangHomeScreen({required this.ios, required this.onTutup});
  final bool ios;
  final VoidCallback onTutup;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
    decoration: BoxDecoration(
      color: AppColors.p2hKartuAktif,
      borderRadius: AppRadius.brKartuBesar,
      border: Border.all(color: AppColors.p2hGarisAktif),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: const BoxDecoration(
            color: AppColors.permukaan,
            shape: BoxShape.circle,
          ),
          child: Icon(
            ios ? Icons.ios_share_rounded : Icons.install_mobile_rounded,
            size: 19,
            color: AppColors.oranyeTombolMasuk,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pasang Tracker Go di Layar Utama',
                style: AppText.kecilTebal.copyWith(color: AppColors.teks),
              ),
              const SizedBox(height: 3),
              Text(
                ios
                    ? 'Ketuk ikon Bagikan di bawah Safari lalu pilih "Tambahkan ke Layar Utama" agar tampil layar penuh seperti aplikasi.'
                    : 'Buka menu browser lalu pilih "Tambahkan ke Layar Utama / Instal Aplikasi" agar tampil layar penuh.',
                style: AppText.mikro.copyWith(
                  color: AppColors.oranyeSubteks,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Tutup tips',
          visualDensity: VisualDensity.compact,
          onPressed: onTutup,
          icon: const Icon(
            Icons.close_rounded,
            size: 18,
            color: AppColors.teksSekunder,
          ),
        ),
      ],
    ),
  );
}
