import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/nama_rute.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_space.dart';
import '../../core/theme/app_text.dart';
import '../../core/theme/app_ukuran.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/ikon_cuaca_ilustrasi.dart';
import '../../core/widgets/komponen.dart';
import '../../data/services/akun_sopir_api.dart';
import '../../state/app_state.dart';

class LayarBeranda extends StatefulWidget {
  const LayarBeranda({super.key});

  @override
  State<LayarBeranda> createState() => _LayarBerandaState();
}

class _LayarBerandaState extends State<LayarBeranda> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(AppScope.baca(context).segarkanCuacaRute());
      }
    });
  }

  Future<void> _konfirmasiKeluar(BuildContext context) async {
    final state = AppScope.baca(context);
    final ya = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Yakin ingin keluar?'),
        content: const Text(
          'Anda perlu memasukkan nomor HP dan PIN untuk masuk kembali.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Ya, keluar'),
          ),
        ],
      ),
    );
    if (ya != true || !context.mounted) return;
    final berhasil = await state.keluar();
    if (!context.mounted) return;
    if (berhasil) {
      buka(context, NamaRute.masuk, ganti: true);
    } else if (state.pesanAkun case final teks?) {
      pesan(context, teks);
    }
  }

  Future<void> _tekanMulai(BuildContext context) async {
    final s = AppScope.baca(context);
    var p2hLayak = false;
    if (!s.loginDemo) {
      final lanjut = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: AppColors.permukaan,
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadius.brLembarBawah,
        ),
        builder: (_) => _SheetCeklisP2h(nomorTruk: s.truk?.nomor ?? ''),
      );
      if (lanjut != true || !context.mounted) return;
      p2hLayak = true;
    }
    final ok = await s.mulaiSesi(p2hLayak: p2hLayak);
    if (!context.mounted) return;
    if (ok) {
      buka(context, NamaRute.sesi, ganti: true);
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
    final adaRingkasan = s.ringkasanTerakhir != null;
    final bolehTekanMulai = s.bolehMulai;
    return Layar(
      logo: true,
      tampilkanIndikatorDemo: false,
      padding: const EdgeInsets.fromLTRB(
        AppSpace.s12,
        AppSpace.s8,
        AppSpace.s12,
        AppSpace.s24,
      ),
      aksiSetelahLogo: Padding(
        padding: const EdgeInsets.only(right: AppSpace.s8),
        child: IconButton(
          tooltip: 'Profil',
          onPressed: s.akunSibuk ? null : () => buka(context, NamaRute.profil),
          icon: CircleAvatar(
            radius: 16,
            backgroundColor: AppColors.aksenLembut,
            foregroundColor: AppColors.aksenTeks,
            foregroundImage: s.supir!.fotoProfil == null
                ? null
                : MemoryImage(s.supir!.fotoProfil!),
            child: const Icon(Icons.person_outline_rounded, size: 20),
          ),
        ),
      ),
      aksiKiri: TextButton.icon(
        onPressed: s.akunSibuk ? null : () => _konfirmasiKeluar(context),
        style: TextButton.styleFrom(
          foregroundColor: AppColors.aksenTeks,
          minimumSize: const Size(0, AppUkuran.targetSentuh),
        ),
        icon: const Icon(Icons.logout_rounded, size: AppUkuran.ikonKecil),
        label: const Text('Keluar'),
      ),
      children: [
        const BannerPembaruanAplikasi(),
        _KartuHeroSopirCuaca(
          namaSopir: s.supir!.nama,
          namaVendor: s.supir!.vendor.namaSingkat,
          cuaca: s.cuacaRute,
          sedangMuat: s.sedangMuatCuaca,
          bisaSegarkan: !s.loginDemo && s.kesiapanAsli,
          onSegarkan: () => s.segarkanCuacaRute(paksa: true),
          onInfo: s.cuacaRute == null
              ? null
              : () => _bukaInfoCuaca(context, s.cuacaRute!),
        ),
        const SizedBox(height: AppSpace.s12),
        KartuTruk(
          truk: s.truk!,
          namaVendor: s.supir!.vendor.namaSingkat,
          onGanti: () => buka(context, NamaRute.pilihTruk),
        ),
        if (s.pelacakanTersedia) ...[
          Row(
            mainAxisAlignment: adaRingkasan
                ? MainAxisAlignment.spaceBetween
                : MainAxisAlignment.center,
            children: [
              Flexible(
                flex: 5,
                child: ChipKesiapan(siap: s.semuaSiap, jumlah: s.jumlahSiap),
              ),
              if (adaRingkasan) ...[
                const SizedBox(width: AppSpace.s8),
                Flexible(
                  flex: 6,
                  child: TextButton(
                    onPressed: () => buka(context, NamaRute.riwayat),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.aksenTeks,
                      minimumSize: const Size(0, AppUkuran.targetSentuh),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.s8,
                      ),
                      textStyle: AppText.kecilTebal,
                    ),
                    child: const Text('Riwayat sesi', textAlign: TextAlign.end),
                  ),
                ),
              ],
            ],
          ),
          if (!s.semuaSiap)
            Tombol(
              'Periksa kesiapan HP',
              sekunder: true,
              onTap: () => buka(context, NamaRute.kesiapan),
            ),
          if (s.opsiPengembangAktif) ...[
            const SizedBox(height: AppSpace.s12),
            BannerPeringatan(
              'Fitur Opsi Pengembang sedang aktif di HP ini. Matikan Opsi Pengembang sebelum memulai sesi kerja.',
              bahaya: true,
              aksiLabel: s.kesiapanAsli ? 'Buka Opsi Pengembang' : null,
              onAksi: s.kesiapanAsli
                  ? () => s.bukaPengaturanOpsiPengembang()
                  : null,
            ),
          ],
          const SizedBox(height: AppSpace.s8),
          _KartuCapaianHarian(rekap: s.rekapHariIni()),
        ] else
          const BannerPeringatan(
            'Pelacakan lokasi operasional hanya tersedia pada aplikasi Android. Akun dan penugasan nomor lambung Anda tetap aktif.',
          ),
        const SizedBox(height: AppSpace.s20),
        Center(
          child: Container(
            width: AppUkuran.tombolMulai,
            height: AppUkuran.tombolMulai,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.aksenLembut,
                width: AppUkuran.cincinMulai,
              ),
              boxShadow: bolehTekanMulai
                  ? [
                      BoxShadow(
                        color: AppColors.aksen.withValues(alpha: 0.28),
                        blurRadius: 22,
                        offset: const Offset(0, 8),
                      ),
                    ]
                  : null,
            ),
            child: FilledButton(
              style: FilledButton.styleFrom(
                shape: const CircleBorder(),
                padding: const EdgeInsets.all(AppSpace.s12),
                backgroundColor: AppColors.aksen,
                foregroundColor: AppColors.teks,
                disabledBackgroundColor: AppColors.nonaktif,
                disabledForegroundColor: AppColors.teksNonaktif,
              ),
              onPressed: bolehTekanMulai ? () => _tekanMulai(context) : null,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.play_arrow_rounded,
                      size: AppUkuran.ikonBesar,
                    ),
                    Text(
                      s.sibuk ? 'Memulai…' : 'Mulai',
                      style: AppText.subjudulBesar,
                      textAlign: TextAlign.center,
                    ),
                    Text(
                      'sesi kerja',
                      style: AppText.kecilTebal,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpace.s16),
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
            (s.adaPenutupanBelumTerkonfirmasi || s.pendingLama > 0)) ...[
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
        if (s.pesanAkun case final teksPesan?) BannerPeringatan(teksPesan),
      ],
    );
  }
}

class _KartuHeroSopirCuaca extends StatelessWidget {
  const _KartuHeroSopirCuaca({
    required this.namaSopir,
    required this.namaVendor,
    required this.cuaca,
    required this.sedangMuat,
    required this.bisaSegarkan,
    required this.onSegarkan,
    this.onInfo,
  });

  final String namaSopir;
  final String namaVendor;
  final InfoCuacaRute? cuaca;
  final bool sedangMuat;
  final bool bisaSegarkan;
  final VoidCallback onSegarkan;
  final VoidCallback? onInfo;

  static String _sapaanWaktu() {
    final jamWita = DateTime.now().toUtc().add(const Duration(hours: 8)).hour;
    if (jamWita >= 4 && jamWita < 11) return 'Selamat Pagi';
    if (jamWita >= 11 && jamWita < 15) return 'Selamat Siang';
    if (jamWita >= 15 && jamWita < 19) return 'Selamat Sore';
    return 'Selamat Malam';
  }

  @override
  Widget build(BuildContext context) {
    final infoCuaca = cuaca;

    return Container(
      decoration: BoxDecoration(
        borderRadius: AppRadius.brKartu,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.unguBrandTerang,
            AppColors.unguBrand,
            AppColors.unguBrandTua,
          ],
          stops: [0, 0.54, 1],
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.unguBrandTua.withValues(alpha: 0.22),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: AppRadius.brKartu,
        child: Stack(
          children: [
            const Positioned.fill(
              child: ExcludeSemantics(
                child: IgnorePointer(
                  child: CustomPaint(painter: _PelukisIlustrasiStatisHero()),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpace.s16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_sapaanWaktu()}, $namaSopir',
                              style: AppText.subjudul.copyWith(
                                color: AppColors.teksTerbalik,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Siap untuk perjalanan hari ini?',
                              style: AppText.kecil.copyWith(
                                color: AppColors.teksTerbalikSekunder,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpace.s8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.heroKaca,
                          borderRadius: AppRadius.brChip,
                          border: Border.all(color: AppColors.heroGaris),
                        ),
                        child: Text(
                          namaVendor,
                          style: AppText.mikro.copyWith(
                            color: AppColors.teksTerbalik,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.s12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.s12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.unguPodCuaca.withValues(alpha: 0.72),
                      borderRadius: AppRadius.brInput,
                      border: Border.all(color: AppColors.heroGaris),
                    ),
                    child: infoCuaca != null
                        ? _BarisCuacaUtama(
                            cuaca: infoCuaca,
                            sedangMuat: sedangMuat,
                            bisaSegarkan: bisaSegarkan,
                            onSegarkan: onSegarkan,
                            onInfo: onInfo,
                          )
                        : Row(
                            children: [
                              const IkonCuacaIlustrasi(
                                kategori: 'cerah_berawan',
                                siang: true,
                                anginKmh: 0,
                              ),
                              const SizedBox(width: AppSpace.s12),
                              Expanded(
                                child: Text(
                                  sedangMuat
                                      ? 'Memuat cuaca daerah Anda…'
                                      : 'Cuaca lokasi siap dimuat saat online.',
                                  style: AppText.kecilTebal.copyWith(
                                    color: AppColors.teksTerbalik,
                                  ),
                                ),
                              ),
                              if (bisaSegarkan && !sedangMuat)
                                _TombolIkonMini(
                                  ikon: Icons.refresh_rounded,
                                  tooltip: 'Segarkan cuaca',
                                  onTap: onSegarkan,
                                ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BarisCuacaUtama extends StatelessWidget {
  const _BarisCuacaUtama({
    required this.cuaca,
    required this.sedangMuat,
    required this.bisaSegarkan,
    required this.onSegarkan,
    this.onInfo,
  });

  final InfoCuacaRute cuaca;
  final bool sedangMuat;
  final bool bisaSegarkan;
  final VoidCallback onSegarkan;
  final VoidCallback? onInfo;

  @override
  Widget build(BuildContext context) {
    final titik = cuaca.lokasiAnda;
    final adaPeringatan =
        cuaca.tingkat == 'waspada' || cuaca.tingkat == 'bahaya';

    return Row(
      children: [
        IkonCuacaIlustrasi(
          kategori: titik.kategori,
          siang: titik.siang,
          anginKmh: titik.anginKmh,
        ),
        const SizedBox(width: AppSpace.s12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.place_rounded,
                    size: 13,
                    color: AppColors.cuacaHujan,
                  ),
                  const SizedBox(width: 3),
                  Expanded(
                    child: Text(
                      titik.nama,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.mikro.copyWith(
                        color: AppColors.teksTerbalikSekunder,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 2,
                children: [
                  Text(
                    '${titik.suhuC}°C',
                    style: AppText.subjudulBesar.copyWith(
                      color: AppColors.teksTerbalik,
                    ),
                  ),
                  Text(
                    titik.kondisi,
                    style: AppText.label.copyWith(
                      color: AppColors.teksTerbalik,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpace.s4),
        if (onInfo != null)
          _TombolIkonMini(
            ikon: Icons.info_outline_rounded,
            tooltip: 'Info cuaca rute & K3',
            tandaPerhatian: adaPeringatan,
            bahaya: cuaca.tingkat == 'bahaya',
            onTap: onInfo!,
          ),
        if (bisaSegarkan) ...[
          const SizedBox(width: 4),
          _TombolIkonMini(
            ikon: Icons.refresh_rounded,
            tooltip: 'Segarkan cuaca',
            redup: sedangMuat,
            onTap: sedangMuat ? null : onSegarkan,
          ),
        ],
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
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: AppColors.heroKaca,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.heroGaris),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                ikon,
                size: 18,
                color: redup
                    ? AppColors.teksTerbalikSekunder
                    : AppColors.teksTerbalik,
              ),
              if (tandaPerhatian)
                Positioned(
                  top: 5,
                  right: 5,
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: bahaya
                          ? AppColors.cuacaBahaya
                          : AppColors.cuacaCerah,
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

class _PelukisIlustrasiStatisHero extends CustomPainter {
  const _PelukisIlustrasiStatisHero();

  @override
  void paint(Canvas canvas, Size size) {
    final pendarKanan = Paint()
      ..color = AppColors.unguBrandAksen.withValues(alpha: 0.22);
    canvas.drawCircle(
      Offset(size.width * 0.90, -10),
      78,
      pendarKanan,
    );
    canvas.drawCircle(
      Offset(size.width * 0.76, 12),
      42,
      Paint()..color = AppColors.permukaan.withValues(alpha: 0.05),
    );
    canvas.drawCircle(
      Offset(size.width * 0.12, size.height + 16),
      64,
      Paint()..color = AppColors.unguBrandAksen.withValues(alpha: 0.14),
    );
  }

  @override
  bool shouldRepaint(covariant _PelukisIlustrasiStatisHero oldDelegate) =>
      false;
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
      'waspada' => AppColors.aksenLembut,
      _ => AppColors.suksesLembut,
    };

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.layar,
          AppSpace.s16,
          AppSpace.layar,
          AppSpace.s24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: const BoxDecoration(
                  color: AppColors.garisKuat,
                  borderRadius: AppRadius.brChip,
                ),
              ),
            ),
            const SizedBox(height: AppSpace.s16),
            Row(
              children: [
                Expanded(
                  child: Text('Rincian Cuaca Rute & K3', style: AppText.subjudul),
                ),
                if (cuaca.diperbarui.isNotEmpty)
                  Text(cuaca.diperbarui, style: AppText.mikro),
              ],
            ),
            const SizedBox(height: AppSpace.s12),
            _KartuDetailTitikCuaca(
              peran: 'POSISI ANDA',
              titik: cuaca.lokasiAnda,
            ),
            const SizedBox(height: AppSpace.s8),
            Row(
              children: [
                Expanded(
                  child: _KartuDetailTitikCuaca(
                    peran: 'AREA MUAT',
                    titik: cuaca.muat,
                    ringkas: true,
                  ),
                ),
                const SizedBox(width: AppSpace.s8),
                Expanded(
                  child: _KartuDetailTitikCuaca(
                    peran: 'AREA BONGKAR',
                    titik: cuaca.bongkar,
                    ringkas: true,
                  ),
                ),
              ],
            ),
            if (cuaca.pesanK3.isNotEmpty) ...[
              const SizedBox(height: AppSpace.s12),
              Container(
                padding: const EdgeInsets.all(AppSpace.s12),
                decoration: BoxDecoration(
                  color: warnaK3Latar,
                  borderRadius: AppRadius.brInput,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      cuaca.tingkat == 'bahaya' || cuaca.tingkat == 'waspada'
                          ? Icons.warning_amber_rounded
                          : Icons.verified_user_outlined,
                      size: 18,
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
            const SizedBox(height: AppSpace.s16),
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
  });

  final String peran;
  final TitikCuaca titik;
  final bool ringkas;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpace.s12),
    decoration: BoxDecoration(
      color: AppColors.latar,
      borderRadius: AppRadius.brInput,
      border: Border.all(color: AppColors.garis),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(peran, style: AppText.penanda),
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

class _KartuCapaianHarian extends StatelessWidget {
  const _KartuCapaianHarian({required this.rekap});
  final RekapHarianSopir rekap;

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
    return Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.permukaan,
        borderRadius: AppRadius.brKartu,
        border: Border.all(color: AppColors.garis),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.fact_check_outlined,
                size: AppUkuran.ikonKecil,
                color: AppColors.aksenTeks,
              ),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Text('CAPAIAN HARI INI (WITA)', style: AppText.penanda),
              ),
              if (rekap.jumlahSesi > 0)
                Text('${rekap.jumlahSesi} sesi', style: AppText.mikro),
            ],
          ),
          const SizedBox(height: AppSpace.s8),
          Row(
            children: [
              Expanded(
                child: _KolomCapaian(
                  ikon: Icons.repeat_rounded,
                  nilai: '${rekap.totalRitase} ret',
                  label: 'Ritase',
                ),
              ),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: _KolomCapaian(
                  ikon: Icons.scale_outlined,
                  nilai: '$teksTon ton',
                  label: 'Muatan',
                ),
              ),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: _KolomCapaian(
                  ikon: Icons.schedule_rounded,
                  nilai: _formatJamKerja(rekap.totalDurasi),
                  label: 'Durasi kerja',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _KolomCapaian extends StatelessWidget {
  const _KolomCapaian({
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
      vertical: AppSpace.s8,
    ),
    decoration: const BoxDecoration(
      color: AppColors.latar,
      borderRadius: AppRadius.brKecil,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(nilai, style: AppText.label),
        ),
        const SizedBox(height: 2),
        Row(
          children: [
            Icon(ikon, size: 12, color: AppColors.aksenTeks),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.mikro,
              ),
            ),
          ],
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

  bool get _semuaAman => _centang.every((v) => v);

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.layar,
        AppSpace.s16,
        AppSpace.layar,
        AppSpace.s24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: const BoxDecoration(
                color: AppColors.garisKuat,
                borderRadius: AppRadius.brChip,
              ),
            ),
          ),
          const SizedBox(height: AppSpace.s16),
          Text(
            widget.nomorTruk.isEmpty
                ? 'Cek Kesiapan Unit (P2H)'
                : 'Cek Kesiapan Unit · ${widget.nomorTruk}',
            style: AppText.subjudul,
          ),
          const SizedBox(height: AppSpace.s4),
          Text(
            'Pastikan 4 poin keselamatan K3 berikut layak sebelum memulai perjalanan:',
            style: AppText.kecil,
          ),
          const SizedBox(height: AppSpace.s12),
          for (var i = 0; i < _poinP2h.length; i++)
            KotakCentang(
              nilai: _centang[i],
              teks: _poinP2h[i],
              onChanged: (v) => setState(() => _centang[i] = v),
            ),
          const SizedBox(height: AppSpace.s8),
          Tombol(
            'Semua Aman · Mulai Jalan',
            ikon: Icons.verified_user_outlined,
            onTap: _semuaAman ? () => Navigator.pop(context, true) : null,
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
        ],
      ),
    ),
  );
}
