import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_text.dart';

/// Gelombang radar konsentris oranye (#E65100) & hijau aktif (#22C55E) pada
/// titik marker truk saat sesi baru saja dimulai (~3 pancaran lalu berhenti).
class GpsRadarPulse extends StatefulWidget {
  const GpsRadarPulse({
    super.key,
    this.ukuran = 210,
    this.jumlahPancaran = 3,
  });

  final double ukuran;
  final int jumlahPancaran;

  @override
  State<GpsRadarPulse> createState() => _GpsRadarPulseState();
}

class _GpsRadarPulseState extends State<GpsRadarPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );
  bool _selesai = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        setState(() => _selesai = true);
        return;
      }
      _controller.forward().whenComplete(() {
        if (mounted) setState(() => _selesai = true);
      });
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_selesai) return const SizedBox.shrink();
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (_, _) => CustomPaint(
            size: Size.square(widget.ukuran),
            painter: _PelukisRadarGps(
              progresTotal: _controller.value,
              jumlahPancaran: widget.jumlahPancaran,
            ),
          ),
        ),
      ),
    );
  }
}

class _PelukisRadarGps extends CustomPainter {
  const _PelukisRadarGps({
    required this.progresTotal,
    required this.jumlahPancaran,
  });

  final double progresTotal;
  final int jumlahPancaran;

  @override
  void paint(Canvas canvas, Size size) {
    final pusat = Offset(size.width / 2, size.height / 2);
    final radiusMaks = size.width / 2;
    final fadeAkhir = (1.0 - ((progresTotal - 0.82) / 0.18).clamp(0.0, 1.0));

    // Lingkaran bantu tipis statis ala radar modern (memudar halus di akhir)
    final catGarisBantu = Paint()
      ..color = AppColors.hijauAktifRadar.withValues(alpha: 0.18 * fadeAkhir)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawCircle(pusat, radiusMaks * 0.34, catGarisBantu);
    canvas.drawCircle(
      pusat,
      radiusMaks * 0.64,
      Paint()
        ..color = AppColors.oranyeTombolAnimasi.withValues(
          alpha: 0.16 * fadeAkhir,
        )
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // 3 gelombang konsentris memancar keluar bergantian (hijau aktif & oranye tema)
    final kecepatan = progresTotal * jumlahPancaran;
    for (var i = 0; i < 3; i++) {
      final mentah = kecepatan - i * 0.36;
      if (mentah < 0) continue;
      final lokal = mentah % 1.0;
      if (mentah >= jumlahPancaran) continue;

      final kurva = Curves.easeOutQuart.transform(lokal);
      final radius = 12.0 + (radiusMaks - 12.0) * kurva;
      final alpha = (0.62 * (1.0 - lokal) * fadeAkhir).clamp(0.0, 0.62);
      final warna = i.isEven
          ? AppColors.hijauAktifRadar
          : AppColors.oranyeTombolAnimasi;

      // Isi pendar tipis di tepi gelombang
      canvas.drawCircle(
        pusat,
        radius,
        Paint()
          ..color = warna.withValues(alpha: alpha * 0.16)
          ..style = PaintingStyle.fill,
      );

      // Cincin tegas gelombang radar
      canvas.drawCircle(
        pusat,
        radius,
        Paint()
          ..color = warna.withValues(alpha: alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4 - 1.1 * kurva,
      );
    }

    // Titik inti radar di pusat
    canvas.drawCircle(
      pusat,
      5.5,
      Paint()
        ..color = AppColors.hijauAktifRadar.withValues(alpha: 0.75 * fadeAkhir),
    );
    canvas.drawCircle(
      pusat,
      3.0,
      Paint()
        ..color = AppColors.oranyeTombolAnimasi.withValues(
          alpha: 0.9 * fadeAkhir,
        ),
    );
  }

  @override
  bool shouldRepaint(covariant _PelukisRadarGps oldDelegate) =>
      oldDelegate.progresTotal != progresTotal;
}

/// Banner sambutan mengambang (~1.8 detik) di bagian atas layar Peta Sesi Aktif.
class KartuSambutanSesiAktif extends StatefulWidget {
  const KartuSambutanSesiAktif({
    super.key,
    required this.nomorTruk,
    this.onSelesai,
  });

  final String nomorTruk;
  final VoidCallback? onSelesai;

  @override
  State<KartuSambutanSesiAktif> createState() => _KartuSambutanSesiAktifState();
}

class _KartuSambutanSesiAktifState extends State<KartuSambutanSesiAktif>
    with SingleTickerProviderStateMixin {
  late final AnimationController _denyutController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  Timer? _timerTutup;
  Timer? _timerIsyaratSelesai;
  Timer? _timerHapus;
  bool _tampil = false;
  bool _hilangPermanen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        setState(() => _hilangPermanen = true);
        widget.onSelesai?.call();
        return;
      }
      HapticFeedback.lightImpact();
      _denyutController.repeat(reverse: true);
      setState(() => _tampil = true);
      _timerTutup = Timer(const Duration(milliseconds: 1800), () {
        if (!mounted) return;
        setState(() => _tampil = false);
        _timerIsyaratSelesai = Timer(const Duration(milliseconds: 150), () {
          if (!mounted) return;
          widget.onSelesai?.call();
        });
        _timerHapus = Timer(const Duration(milliseconds: 340), () {
          if (!mounted) return;
          _denyutController.stop();
          setState(() => _hilangPermanen = true);
        });
      });
    });
  }

  @override
  void dispose() {
    _timerTutup?.cancel();
    _timerIsyaratSelesai?.cancel();
    _timerHapus?.cancel();
    _denyutController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_hilangPermanen) return const SizedBox.shrink();
    const durasi = Duration(milliseconds: 320);

    return IgnorePointer(
      child: AnimatedSlide(
        offset: _tampil ? Offset.zero : const Offset(0, -0.35),
        duration: durasi,
        curve: _tampil ? Curves.easeOutCubic : Curves.easeInCubic,
        child: AnimatedScale(
          scale: _tampil ? 1.0 : 0.94,
          duration: durasi,
          curve: Curves.easeOutCubic,
          child: AnimatedOpacity(
            opacity: _tampil ? 1.0 : 0.0,
            duration: durasi,
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
              decoration: BoxDecoration(
                color: AppColors.permukaan.withValues(alpha: 0.96),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppColors.garisWelcomeSesi),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.gelap.withValues(alpha: 0.10),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: [
                  // Sisi kiri: Lingkaran krem hangat 42x42 + ikon tameng centang oranye
                  Container(
                    width: 42,
                    height: 42,
                    decoration: const BoxDecoration(
                      color: AppColors.kremLencanaSesi,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.verified_user_rounded,
                      color: AppColors.oranyeTombolMasuk,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 12),

                  // Bagian tengah: Titik hijau berdenyut + kode unit & subjudul
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            AnimatedBuilder(
                              animation: _denyutController,
                              builder: (_, _) {
                                final t = _denyutController.value;
                                final skala = 0.88 + 0.24 * math.sin(t * math.pi);
                                return Transform.scale(
                                  scale: skala,
                                  child: Container(
                                    width: 9,
                                    height: 9,
                                    decoration: const BoxDecoration(
                                      color: AppColors.hijauAktifRadar,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                );
                              },
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                widget.nomorTruk.isEmpty
                                    ? 'Sesi Aktif'
                                    : 'Sesi Aktif · ${widget.nomorTruk}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.label.copyWith(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.hitamJudulWelcome,
                                  height: 1.2,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'GPS Terkunci · Selamat bertugas!',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.kecil.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: AppColors.abuSubWelcome,
                            height: 1.25,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Sisi kanan: Gambar dump_truck_start.png proporsional (height: 52)
                  ClipRRect(
                    borderRadius: AppRadius.brKecil,
                    child: Transform.flip(
                      flipX: true,
                      child: Image.asset(
                        'assets/images/dump_truck_start.png',
                        height: 52,
                        fit: BoxFit.contain,
                        excludeFromSemantics: true,
                        errorBuilder: (_, _, _) => Image.asset(
                          'assets/images/truk_tambang.png',
                          height: 48,
                          fit: BoxFit.contain,
                          excludeFromSemantics: true,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.local_shipping_rounded,
                            color: AppColors.oranyeTombolMasuk,
                            size: 32,
                          ),
                        ),
                      ),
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
