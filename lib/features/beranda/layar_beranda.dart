import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/nama_rute.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_space.dart';
import '../../core/theme/app_text.dart';
import '../../core/theme/app_ukuran.dart';
import '../../core/utils/format.dart';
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
                              const _IkonCuacaIlustrasi(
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
        _IkonCuacaIlustrasi(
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

class _IkonCuacaIlustrasi extends StatelessWidget {
  const _IkonCuacaIlustrasi({
    required this.kategori,
    required this.siang,
    required this.anginKmh,
  });

  final String kategori;
  final bool siang;
  final int anginKmh;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 54,
    height: 54,
    child: CustomPaint(
      painter: _PelukisIkonCuacaIlustrasi(
        kategori: kategori,
        siang: siang,
        berangin: anginKmh >= 26,
      ),
    ),
  );
}

class _PelukisIkonCuacaIlustrasi extends CustomPainter {
  const _PelukisIkonCuacaIlustrasi({
    required this.kategori,
    required this.siang,
    required this.berangin,
  });

  final String kategori;
  final bool siang;
  final bool berangin;

  static Path _bentukAwan(Rect r) {
    final w = r.width;
    final h = r.height;
    final dasar = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            r.left + w * 0.08,
            r.top + h * 0.44,
            w * 0.84,
            h * 0.50,
          ),
          Radius.circular(h * 0.25),
        ),
      );
    final kubahKiri = Path()
      ..addOval(
        Rect.fromCircle(
          center: Offset(r.left + w * 0.30, r.top + h * 0.50),
          radius: w * 0.21,
        ),
      );
    final kubahUtama = Path()
      ..addOval(
        Rect.fromCircle(
          center: Offset(r.left + w * 0.54, r.top + h * 0.36),
          radius: w * 0.26,
        ),
      );
    final kubahKanan = Path()
      ..addOval(
        Rect.fromCircle(
          center: Offset(r.left + w * 0.74, r.top + h * 0.55),
          radius: w * 0.17,
        ),
      );

    var gabungan = Path.combine(PathOperation.union, dasar, kubahKiri);
    gabungan = Path.combine(PathOperation.union, gabungan, kubahUtama);
    gabungan = Path.combine(PathOperation.union, gabungan, kubahKanan);
    return gabungan;
  }

  void _gambarAwan(
    Canvas canvas,
    Rect kotak, {
    bool mendung = false,
    bool bayangBelakang = false,
  }) {
    final jalur = _bentukAwan(kotak);
    final warna = bayangBelakang
        ? const [AppColors.cuacaAwanMendungGelap, AppColors.cuacaAwanBelakang]
        : (mendung
              ? const [
                  AppColors.cuacaAwanMendungTerang,
                  AppColors.cuacaAwanMendungGelap,
                ]
              : const [AppColors.cuacaAwanTerang, AppColors.cuacaAwanBayang]);

    final kuas = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: warna,
      ).createShader(kotak);
    canvas.drawPath(jalur, kuas);
  }

  void _gambarMatahari(Canvas canvas, Offset pusat, double radius) {
    final kuasSinar = Paint()
      ..color = AppColors.cuacaMatahariTerang
      ..style = PaintingStyle.fill;

    for (var i = 0; i < 8; i++) {
      final sudut = i * math.pi / 4;
      final arahX = math.cos(sudut);
      final arahY = math.sin(sudut);
      final tegakX = -arahY;
      final tegakY = arahX;

      final pangkal = radius * 1.18;
      final ujung = radius * 1.56;
      final lebarSetengah = radius * 0.22;

      final p1 = Offset(
        pusat.dx + arahX * ujung,
        pusat.dy + arahY * ujung,
      );
      final p2 = Offset(
        pusat.dx + arahX * pangkal + tegakX * lebarSetengah,
        pusat.dy + arahY * pangkal + tegakY * lebarSetengah,
      );
      final p3 = Offset(
        pusat.dx + arahX * pangkal - tegakX * lebarSetengah,
        pusat.dy + arahY * pangkal - tegakY * lebarSetengah,
      );
      final segitiga = Path()
        ..moveTo(p1.dx, p1.dy)
        ..lineTo(p2.dx, p2.dy)
        ..lineTo(p3.dx, p3.dy)
        ..close();
      canvas.drawPath(segitiga, kuasSinar);
    }

    final kotakInti = Rect.fromCircle(center: pusat, radius: radius);
    final kuasInti = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AppColors.cuacaMatahariTerang, AppColors.cuacaMatahariInti],
      ).createShader(kotakInti);
    canvas.drawCircle(pusat, radius, kuasInti);
  }

  void _gambarBulan(
    Canvas canvas,
    Offset pusat,
    double radius, {
    bool denganBintang = false,
  }) {
    final luar = Path()..addOval(Rect.fromCircle(center: pusat, radius: radius));
    final pemotong = Path()
      ..addOval(
        Rect.fromCircle(
          center: pusat + Offset(radius * 0.44, -radius * 0.30),
          radius: radius * 0.84,
        ),
      );
    final sabit = Path.combine(PathOperation.difference, luar, pemotong);
    final kotak = Rect.fromCircle(center: pusat, radius: radius);
    final kuasBulan = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AppColors.cuacaBulanTerang, AppColors.cuacaBulanInti],
      ).createShader(kotak);
    canvas.drawPath(sabit, kuasBulan);

    if (denganBintang) {
      final b = pusat + Offset(radius * 0.56, -radius * 0.34);
      final rLuar = radius * 0.32;
      final rDalam = radius * 0.11;
      final bintang = Path();
      for (var i = 0; i < 8; i++) {
        final r = i.isEven ? rLuar : rDalam;
        final sdt = (i * math.pi / 4) - math.pi / 2;
        final x = b.dx + math.cos(sdt) * r;
        final y = b.dy + math.sin(sdt) * r;
        if (i == 0) {
          bintang.moveTo(x, y);
        } else {
          bintang.lineTo(x, y);
        }
      }
      bintang.close();
      canvas.drawPath(
        bintang,
        Paint()..color = AppColors.cuacaMatahariTerang,
      );
    }
  }

  void _gambarGarisHujan(
    Canvas canvas,
    List<Offset> titikAtas, {
    double panjang = 7.0,
    double tebal = 2.6,
  }) {
    final kuas = Paint()
      ..color = AppColors.cuacaTetesTerang
      ..strokeWidth = tebal
      ..strokeCap = StrokeCap.round;
    for (final p in titikAtas) {
      canvas.drawLine(p, p + Offset(-panjang * 0.42, panjang), kuas);
    }
  }

  void _gambarButirGerimis(Canvas canvas, List<Offset> titik, double radius) {
    for (final p in titik) {
      final r = Rect.fromCircle(center: p, radius: radius);
      canvas.drawCircle(
        p,
        radius,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.cuacaTetesTerang, AppColors.cuacaTetesInti],
          ).createShader(r),
      );
    }
  }

  void _gambarAngin(Canvas canvas, double s) {
    final kuas = Paint()
      ..color = AppColors.cuacaTetesTerang
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.042
      ..strokeCap = StrokeCap.round;

    final a1 = Path()
      ..moveTo(s * 0.18, s * 0.72)
      ..lineTo(s * 0.74, s * 0.72)
      ..arcToPoint(
        Offset(s * 0.74, s * 0.61),
        radius: Radius.circular(s * 0.055),
        clockwise: false,
      );
    final a2 = Path()
      ..moveTo(s * 0.28, s * 0.82)
      ..lineTo(s * 0.64, s * 0.82)
      ..arcToPoint(
        Offset(s * 0.64, s * 0.92),
        radius: Radius.circular(s * 0.05),
      );
    canvas.drawPath(a1, kuas);
    canvas.drawPath(a2, kuas);
  }

  void _gambarPetir(Canvas canvas, double s) {
    final p = Path()
      ..moveTo(s * 0.51, s * 0.56)
      ..lineTo(s * 0.41, s * 0.74)
      ..lineTo(s * 0.50, s * 0.74)
      ..lineTo(s * 0.45, s * 0.93)
      ..lineTo(s * 0.62, s * 0.70)
      ..lineTo(s * 0.52, s * 0.70)
      ..close();
    final kotak = Rect.fromLTWH(s * 0.40, s * 0.56, s * 0.24, s * 0.38);
    canvas.drawPath(
      p,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.cuacaPetirTerang, AppColors.cuacaPetirInti],
        ).createShader(kotak),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;

    switch (kategori) {
      case 'cerah':
        if (siang) {
          _gambarMatahari(canvas, Offset(s * 0.50, s * 0.50), s * 0.24);
        } else {
          _gambarBulan(
            canvas,
            Offset(s * 0.47, s * 0.52),
            s * 0.30,
            denganBintang: true,
          );
        }
      case 'cerah_berawan':
        if (siang) {
          _gambarMatahari(canvas, Offset(s * 0.31, s * 0.34), s * 0.18);
          _gambarAwan(
            canvas,
            Rect.fromLTWH(s * 0.12, s * 0.28, s * 0.80, s * 0.54),
          );
        } else {
          _gambarBulan(canvas, Offset(s * 0.68, s * 0.33), s * 0.19);
          _gambarAwan(
            canvas,
            Rect.fromLTWH(s * 0.08, s * 0.28, s * 0.80, s * 0.54),
          );
        }
      case 'kabut':
        _gambarAwan(
          canvas,
          Rect.fromLTWH(s * 0.10, s * 0.14, s * 0.80, s * 0.50),
        );
        _gambarAngin(canvas, s);
      case 'gerimis':
        _gambarAwan(
          canvas,
          Rect.fromLTWH(s * 0.10, s * 0.14, s * 0.80, s * 0.52),
        );
        _gambarButirGerimis(
          canvas,
          [
            Offset(s * 0.33, s * 0.79),
            Offset(s * 0.50, s * 0.81),
            Offset(s * 0.67, s * 0.79),
          ],
          s * 0.048,
        );
      case 'hujan':
        if (siang) {
          _gambarMatahari(canvas, Offset(s * 0.29, s * 0.27), s * 0.16);
        } else {
          _gambarBulan(canvas, Offset(s * 0.70, s * 0.26), s * 0.17);
        }
        _gambarAwan(
          canvas,
          Rect.fromLTWH(s * 0.10, s * 0.20, s * 0.80, s * 0.48),
        );
        _gambarGarisHujan(
          canvas,
          [
            Offset(s * 0.36, s * 0.73),
            Offset(s * 0.51, s * 0.73),
            Offset(s * 0.66, s * 0.73),
          ],
          panjang: s * 0.15,
          tebal: s * 0.052,
        );
      case 'hujan_lebat':
        _gambarAwan(
          canvas,
          Rect.fromLTWH(s * 0.09, s * 0.12, s * 0.82, s * 0.50),
          mendung: true,
        );
        _gambarGarisHujan(
          canvas,
          [
            Offset(s * 0.29, s * 0.67),
            Offset(s * 0.43, s * 0.67),
            Offset(s * 0.57, s * 0.67),
            Offset(s * 0.71, s * 0.67),
            Offset(s * 0.25, s * 0.82),
            Offset(s * 0.39, s * 0.82),
            Offset(s * 0.53, s * 0.82),
            Offset(s * 0.67, s * 0.82),
          ],
          panjang: s * 0.11,
          tebal: s * 0.046,
        );
      case 'petir':
        _gambarAwan(
          canvas,
          Rect.fromLTWH(s * 0.09, s * 0.11, s * 0.82, s * 0.49),
          mendung: true,
        );
        _gambarGarisHujan(
          canvas,
          [
            Offset(s * 0.27, s * 0.68),
            Offset(s * 0.36, s * 0.68),
            Offset(s * 0.67, s * 0.68),
            Offset(s * 0.76, s * 0.68),
          ],
          panjang: s * 0.12,
          tebal: s * 0.044,
        );
        _gambarPetir(canvas, s);
      default:
        if (berangin) {
          _gambarAwan(
            canvas,
            Rect.fromLTWH(s * 0.10, s * 0.14, s * 0.80, s * 0.50),
          );
          _gambarAngin(canvas, s);
        } else {
          _gambarAwan(
            canvas,
            Rect.fromLTWH(s * 0.06, s * 0.18, s * 0.68, s * 0.46),
            bayangBelakang: true,
          );
          _gambarAwan(
            canvas,
            Rect.fromLTWH(s * 0.20, s * 0.30, s * 0.74, s * 0.50),
            mendung: true,
          );
        }
    }
  }

  @override
  bool shouldRepaint(covariant _PelukisIkonCuacaIlustrasi lama) =>
      lama.kategori != kategori ||
      lama.siang != siang ||
      lama.berangin != berangin;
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
