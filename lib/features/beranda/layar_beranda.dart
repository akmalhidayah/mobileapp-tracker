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

class _KartuHeroSopirCuaca extends StatefulWidget {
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

  @override
  State<_KartuHeroSopirCuaca> createState() => _KartuHeroSopirCuacaState();
}

class _KartuHeroSopirCuacaState extends State<_KartuHeroSopirCuaca>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pengontrol = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 7),
  );

  bool get _dalamLingkunganUji =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sinkronkanAnimasi();
  }

  void _sinkronkanAnimasi() {
    final kurangiGerak = MediaQuery.disableAnimationsOf(context);
    if (!kurangiGerak && !_dalamLingkunganUji) {
      if (!_pengontrol.isAnimating) {
        _pengontrol.repeat();
      }
    } else {
      if (_pengontrol.isAnimating) {
        _pengontrol.stop();
      }
      _pengontrol.value = 0.35;
    }
  }

  @override
  void dispose() {
    _pengontrol.dispose();
    super.dispose();
  }

  static String _sapaanWaktu() {
    final jamWita = DateTime.now().toUtc().add(const Duration(hours: 8)).hour;
    if (jamWita >= 4 && jamWita < 11) return 'Selamat Pagi';
    if (jamWita >= 11 && jamWita < 15) return 'Selamat Siang';
    if (jamWita >= 15 && jamWita < 19) return 'Selamat Sore';
    return 'Selamat Malam';
  }

  @override
  Widget build(BuildContext context) {
    final infoCuaca = widget.cuaca;
    final kategoriAktif = infoCuaca?.lokasiAnda.kategori ?? 'cerah_berawan';

    return Container(
      decoration: BoxDecoration(
        borderRadius: AppRadius.brKartu,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.oranyeHeroTerang,
            AppColors.aksen,
            AppColors.oranyeHeroDalam,
          ],
          stops: [0, 0.52, 1],
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.aksen.withValues(alpha: 0.22),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: AppRadius.brKartu,
        child: Stack(
          children: [
            Positioned.fill(
              child: ExcludeSemantics(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _pengontrol,
                    builder: (_, _) => CustomPaint(
                      painter: _PelukisLatarCuaca(
                        kategori: kategoriAktif,
                        progres: _pengontrol.value,
                      ),
                    ),
                  ),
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
                              '${_sapaanWaktu()}, ${widget.namaSopir}',
                              style: AppText.subjudul.copyWith(
                                color: AppColors.teks,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Siap untuk perjalanan hari ini?',
                              style: AppText.kecilTebal.copyWith(
                                color: AppColors.oranyeSubteks,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpace.s8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.s8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.oranyePodCuaca,
                          borderRadius: AppRadius.brChip,
                          border: Border.all(color: AppColors.oranyeGarisPod),
                        ),
                        child: Text(
                          widget.namaVendor,
                          style: AppText.mikro.copyWith(
                            color: AppColors.aksenTeks,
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
                      color: AppColors.oranyePodCuaca.withValues(alpha: 0.94),
                      borderRadius: AppRadius.brInput,
                      border: Border.all(color: AppColors.oranyeGarisPod),
                    ),
                    child: infoCuaca != null
                        ? _BarisCuacaUtama(
                            cuaca: infoCuaca,
                            sedangMuat: widget.sedangMuat,
                            bisaSegarkan: widget.bisaSegarkan,
                            onSegarkan: widget.onSegarkan,
                            onInfo: widget.onInfo,
                          )
                        : Row(
                            children: [
                              const _IkonCuacaBesar(kategori: 'cerah_berawan'),
                              const SizedBox(width: AppSpace.s12),
                              Expanded(
                                child: Text(
                                  widget.sedangMuat
                                      ? 'Memuat cuaca lokasi Anda…'
                                      : 'Cuaca lokasi siap dimuat saat online.',
                                  style: AppText.kecilTebal.copyWith(
                                    color: AppColors.teks,
                                  ),
                                ),
                              ),
                              if (widget.bisaSegarkan && !widget.sedangMuat)
                                _TombolIkonMini(
                                  ikon: Icons.refresh_rounded,
                                  tooltip: 'Segarkan cuaca',
                                  onTap: widget.onSegarkan,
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
        _IkonCuacaBesar(kategori: titik.kategori),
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
                    color: AppColors.aksenTeks,
                  ),
                  const SizedBox(width: 3),
                  Expanded(
                    child: Text(
                      titik.nama,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.mikro.copyWith(
                        color: AppColors.aksenTeks,
                        fontWeight: FontWeight.w700,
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
                      color: AppColors.teks,
                    ),
                  ),
                  Text(
                    titik.kondisi,
                    style: AppText.label.copyWith(color: AppColors.teks),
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
          const SizedBox(width: 2),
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
            color: AppColors.aksenLembut,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.oranyeGarisPod),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                ikon,
                size: 18,
                color: redup ? AppColors.teksSekunder : AppColors.aksenTeks,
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

class _IkonCuacaBesar extends StatelessWidget {
  const _IkonCuacaBesar({required this.kategori});
  final String kategori;

  @override
  Widget build(BuildContext context) {
    final hujan =
        kategori == 'hujan' ||
        kategori == 'hujan_lebat' ||
        kategori == 'gerimis';
    final petir = kategori == 'petir';
    final cerah = kategori == 'cerah';
    final cerahBerawan = kategori == 'cerah_berawan';

    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: hujan || petir ? AppColors.infoLembut : AppColors.aksenLembut,
        borderRadius: AppRadius.brInput,
        border: Border.all(
          color: hujan || petir ? AppColors.garis : AppColors.oranyeGarisPod,
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (petir)
            const Icon(
              Icons.thunderstorm_rounded,
              size: 34,
              color: AppColors.bahaya,
            )
          else if (hujan) ...[
            const Positioned(
              top: 5,
              child: Icon(
                Icons.cloud_rounded,
                size: 31,
                color: AppColors.info,
              ),
            ),
            const Positioned(
              bottom: 6,
              left: 14,
              child: Icon(
                Icons.water_drop_rounded,
                size: 10,
                color: AppColors.info,
              ),
            ),
            const Positioned(
              bottom: 4,
              child: Icon(
                Icons.water_drop_rounded,
                size: 11,
                color: AppColors.info,
              ),
            ),
            const Positioned(
              bottom: 6,
              right: 14,
              child: Icon(
                Icons.water_drop_rounded,
                size: 10,
                color: AppColors.info,
              ),
            ),
          ] else if (cerah)
            const Icon(
              Icons.wb_sunny_rounded,
              size: 34,
              color: AppColors.aksen,
            )
          else if (cerahBerawan) ...[
            const Positioned(
              top: 7,
              right: 8,
              child: Icon(
                Icons.wb_sunny_rounded,
                size: 22,
                color: AppColors.aksen,
              ),
            ),
            const Positioned(
              bottom: 7,
              left: 8,
              child: Icon(
                Icons.cloud_rounded,
                size: 30,
                color: AppColors.aksenGaris,
              ),
            ),
          ] else ...[
            const Positioned(
              top: 9,
              right: 8,
              child: Icon(
                Icons.cloud_outlined,
                size: 22,
                color: AppColors.aksenTeks,
              ),
            ),
            const Positioned(
              bottom: 8,
              left: 8,
              child: Icon(
                Icons.cloud_rounded,
                size: 30,
                color: AppColors.aksenGaris,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PelukisLatarCuaca extends CustomPainter {
  const _PelukisLatarCuaca({required this.kategori, required this.progres});

  final String kategori;
  final double progres;

  @override
  void paint(Canvas canvas, Size size) {
    final hujan =
        kategori == 'hujan' ||
        kategori == 'hujan_lebat' ||
        kategori == 'gerimis' ||
        kategori == 'petir';
    final cerah = kategori == 'cerah';

    if (cerah) {
      final pusat = Offset(size.width * 0.88, size.height * 0.18);
      final denyut = 0.5 + 0.5 * math.sin(progres * math.pi * 2);
      final kuasLingkar = Paint()
        ..color = AppColors.permukaan.withValues(alpha: 0.14 + 0.06 * denyut);
      canvas.drawCircle(pusat, 44 + 8 * denyut, kuasLingkar);
      canvas.drawCircle(
        pusat,
        72 + 12 * denyut,
        Paint()..color = AppColors.permukaan.withValues(alpha: 0.08),
      );
      final kuasSinar = Paint()
        ..color = AppColors.permukaan.withValues(alpha: 0.16)
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 8; i++) {
        final sudut = (progres * math.pi * 2) + (i * math.pi / 4);
        final r1 = 52.0;
        final r2 = 68.0;
        canvas.drawLine(
          pusat + Offset(math.cos(sudut) * r1, math.sin(sudut) * r1),
          pusat + Offset(math.cos(sudut) * r2, math.sin(sudut) * r2),
          kuasSinar,
        );
      }
      return;
    }

    // Awan lembut melayang pelan di latar atas kartu (untuk berawan maupun hujan).
    final kuasAwan = Paint()
      ..color = AppColors.permukaan.withValues(alpha: hujan ? 0.18 : 0.22);
    for (var i = 0; i < 3; i++) {
      final kecepatan = (i + 1) * 0.33;
      final geser = ((progres * kecepatan) + i * 0.37) % 1.0;
      final cx = -40 + geser * (size.width + 80);
      final cy = 18.0 + i * 18.0;
      final r = 22.0 - i * 3.0;
      canvas.drawCircle(Offset(cx, cy), r, kuasAwan);
      canvas.drawCircle(Offset(cx + r * 0.85, cy + 3), r * 0.8, kuasAwan);
      canvas.drawCircle(Offset(cx - r * 0.8, cy + 4), r * 0.72, kuasAwan);
    }

    if (hujan) {
      final kuasRintik = Paint()
        ..color = AppColors.permukaan.withValues(alpha: 0.34)
        ..strokeWidth = kategori == 'hujan_lebat' || kategori == 'petir'
            ? 2.0
            : 1.6
        ..strokeCap = StrokeCap.round;
      const jumlahRintik = 18;
      for (var i = 0; i < jumlahRintik; i++) {
        final fraksiX = ((i * 0.173) + 0.05) % 1.0;
        final faseY = (progres * 2.0 + (i * 0.137)) % 1.0;
        final x = fraksiX * size.width;
        final y = faseY * (size.height + 24) - 12;
        canvas.drawLine(Offset(x, y), Offset(x - 5, y + 13), kuasRintik);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PelukisLatarCuaca lama) =>
      lama.kategori != kategori || lama.progres != progres;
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
