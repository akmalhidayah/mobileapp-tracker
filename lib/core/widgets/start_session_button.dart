import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';

enum StartSessionState { idle, lockingGps, departing }

class StartSessionButton extends StatefulWidget {
  const StartSessionButton({
    super.key,
    required this.state,
    required this.enabled,
    required this.onPressed,
    this.idleLabel = 'Semua Aman · Mulai Jalan',
    this.lockingLabel = 'Mengunci GPS · Siap Jalan...',
    this.departingLabel = 'Berangkat!',
  });

  final StartSessionState state;
  final bool enabled;
  final VoidCallback? onPressed;
  final String idleLabel;
  final String lockingLabel;
  final String departingLabel;

  @override
  State<StartSessionButton> createState() => _StartSessionButtonState();
}

class _StartSessionButtonState extends State<StartSessionButton>
    with TickerProviderStateMixin {
  late final AnimationController _loopController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  late final AnimationController _departController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 550),
  );

  @override
  void initState() {
    super.initState();
    if (widget.state != StartSessionState.idle) {
      _sinkronAnimasi(kurangiGerak: false);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _loopController.stop();
      if (widget.state == StartSessionState.departing) {
        _departController.value = 1.0;
      }
    } else if (widget.state == StartSessionState.lockingGps &&
        !_loopController.isAnimating) {
      _loopController.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant StartSessionButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state == widget.state) return;
    _sinkronAnimasi(kurangiGerak: MediaQuery.disableAnimationsOf(context));
  }

  void _sinkronAnimasi({required bool kurangiGerak}) {
    switch (widget.state) {
      case StartSessionState.idle:
        _loopController.stop();
        _loopController.value = 0;
        _departController.stop();
        _departController.value = 0;
      case StartSessionState.lockingGps:
        _departController.stop();
        _departController.value = 0;
        if (!kurangiGerak) {
          _loopController.duration = const Duration(milliseconds: 900);
          _loopController.repeat();
        }
      case StartSessionState.departing:
        if (kurangiGerak) {
          _loopController.stop();
          _departController.value = 1.0;
        } else {
          _loopController.duration = const Duration(milliseconds: 280);
          _loopController.repeat();
          _departController.forward(from: 0);
        }
    }
  }

  @override
  void dispose() {
    _loopController.dispose();
    _departController.dispose();
    super.dispose();
  }

  static double _hitungGeserBerangkat(double t) {
    if (t <= 0) return 0;
    if (t < 0.24) {
      return -12.0 * Curves.easeOutCubic.transform(t / 0.24);
    }
    final p = Curves.easeInCubic.transform((t - 0.24) / 0.76);
    return -12.0 + 432.0 * p;
  }

  static double _hitungSudutBerangkat(double t) {
    if (t <= 0) return 0;
    if (t < 0.26) return -0.055 * Curves.easeOut.transform(t / 0.26);
    if (t < 0.52) return -0.055;
    final sisa = 1.0 - ((t - 0.52) / 0.48).clamp(0.0, 1.0);
    return -0.055 * sisa;
  }

  void _ketuk() {
    if (widget.state != StartSessionState.idle ||
        !widget.enabled ||
        widget.onPressed == null) {
      return;
    }
    HapticFeedback.mediumImpact();
    widget.onPressed!();
  }

  @override
  Widget build(BuildContext context) {
    final kurangiGerak = MediaQuery.disableAnimationsOf(context);
    final durasiFade = kurangiGerak
        ? Duration.zero
        : const Duration(milliseconds: 190);
    final durasiCepat = kurangiGerak
        ? Duration.zero
        : const Duration(milliseconds: 130);
    final durasiSlide = kurangiGerak
        ? Duration.zero
        : const Duration(milliseconds: 440);

    final isIdle = widget.state == StartSessionState.idle;
    final isLocking = widget.state == StartSessionState.lockingGps;
    final isDeparting = widget.state == StartSessionState.departing;
    final dapatDitekan = isIdle && widget.enabled && widget.onPressed != null;

    return Semantics(
      button: true,
      enabled: dapatDitekan,
      label: switch (widget.state) {
        StartSessionState.idle => widget.idleLabel,
        StartSessionState.lockingGps => widget.lockingLabel,
        StartSessionState.departing => widget.departingLabel,
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: Material(
          color: !widget.enabled && isIdle
              ? AppColors.nonaktif
              : AppColors.oranyeTombolMasuk,
          elevation: 0,
          child: InkWell(
            onTap: dapatDitekan ? _ketuk : null,
            child: SizedBox(
              width: double.infinity,
              height: 56,
              child: AnimatedBuilder(
                animation: Listenable.merge([
                  _loopController,
                  _departController,
                ]),
                builder: (context, _) {
                  final fase = _loopController.value;
                  final tDepart = _departController.value;
                  final getarMesin = isLocking && !kurangiGerak
                      ? math.sin(fase * 2 * math.pi * 3) * 1.2
                      : 0.0;
                  final dxDepart = isDeparting
                      ? _hitungGeserBerangkat(tDepart)
                      : 0.0;
                  final sudutTruk = isDeparting
                      ? _hitungSudutBerangkat(tDepart)
                      : 0.0;
                  final opasitasJalan = isIdle
                      ? 0.0
                      : isDeparting
                      ? (1.0 - ((tDepart - 0.55) / 0.45).clamp(0.0, 1.0))
                      : 1.0;
                  final opasitasBerangkat = isDeparting
                      ? ((tDepart - 0.32) / 0.32).clamp(0.0, 1.0)
                      : 0.0;

                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      // State idle: Ikon tameng + "Semua Aman · Mulai Jalan"
                      AnimatedOpacity(
                        opacity: isIdle ? 1.0 : 0.0,
                        duration: durasiFade,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.verified_user_rounded,
                                size: 20,
                                color: !widget.enabled
                                    ? AppColors.teksNonaktif
                                    : AppColors.teksTerbalik,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  widget.idleLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: AppText.tombol.copyWith(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: !widget.enabled
                                        ? AppColors.teksNonaktif
                                        : AppColors.teksTerbalik,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Garis jalan putus-putus putih di bagian bawah dalam tombol
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 7,
                        child: IgnorePointer(
                          child: Opacity(
                            opacity: opasitasJalan,
                            child: CustomPaint(
                              size: const Size(double.infinity, 3),
                              painter: _PelukisJalanSesi(
                                fase: (fase * 2) % 1.0,
                              ),
                            ),
                          ),
                        ),
                      ),

                      // State lockingGps & departing: Dump truck + gelombang sinyal GPS + teks
                      IgnorePointer(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              AnimatedSlide(
                                offset: isIdle
                                    ? const Offset(-2.4, 0)
                                    : Offset.zero,
                                duration: durasiSlide,
                                curve: Curves.easeOutBack,
                                child: AnimatedOpacity(
                                  opacity: isIdle ? 0.0 : 1.0,
                                  duration: durasiFade,
                                  child: Transform.translate(
                                    offset: Offset(dxDepart, getarMesin - 1),
                                    child: Transform.rotate(
                                      angle: sudutTruk,
                                      alignment: Alignment.bottomLeft,
                                      child: SizedBox(
                                        height: 50,
                                        child: Stack(
                                          clipBehavior: Clip.none,
                                          alignment: Alignment.bottomCenter,
                                          children: [
                                            Image.asset(
                                              'assets/images/dump_truck_start.png',
                                              height: 44,
                                              fit: BoxFit.contain,
                                              excludeFromSemantics: true,
                                              errorBuilder: (_, _, _) =>
                                                  Transform.flip(
                                                    flipX: true,
                                                    child: Image.asset(
                                                      'assets/images/truk_tambang.png',
                                                      height: 40,
                                                      fit: BoxFit.contain,
                                                      excludeFromSemantics:
                                                          true,
                                                      errorBuilder: (_, _, _) =>
                                                          const Padding(
                                                            padding:
                                                                EdgeInsets.symmetric(
                                                                  horizontal: 6,
                                                                ),
                                                            child: Icon(
                                                              Icons
                                                                  .local_shipping_rounded,
                                                              size: 30,
                                                              color: AppColors
                                                                  .teksTerbalik,
                                                            ),
                                                          ),
                                                    ),
                                                  ),
                                            ),
                                            if (isLocking)
                                              Positioned(
                                                top: -2,
                                                right: 12,
                                                child: CustomPaint(
                                                  size: const Size(22, 16),
                                                  painter:
                                                      _PelukisGelombangSinyalGps(
                                                        fase: fase,
                                                      ),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: AnimatedOpacity(
                                  opacity: isLocking ? 1.0 : 0.0,
                                  duration: isDeparting
                                      ? durasiCepat
                                      : durasiFade,
                                  child: Text(
                                    widget.lockingLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppText.isi.copyWith(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.teksTerbalik,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // State departing: Teks tengah "Berangkat!" + centang putih
                      if (isDeparting)
                        IgnorePointer(
                          child: Opacity(
                            opacity: opasitasBerangkat,
                            child: Transform.scale(
                              scale: 0.92 + 0.08 * opasitasBerangkat,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.check_circle_rounded,
                                    color: AppColors.teksTerbalik,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    widget.departingLabel,
                                    style: AppText.tombol.copyWith(
                                      fontSize: 16.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.teksTerbalik,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PelukisJalanSesi extends CustomPainter {
  const _PelukisJalanSesi({required this.fase});
  final double fase;

  @override
  void paint(Canvas canvas, Size size) {
    const panjang = 10.0;
    const celah = 8.0;
    const periode = panjang + celah;
    final geser = fase * periode;

    final cat = Paint()
      ..color = AppColors.teksTerbalik.withValues(alpha: 0.65)
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final y = size.height / 2;
    for (var x = -periode - geser; x < size.width + periode; x += periode) {
      canvas.drawLine(Offset(x, y), Offset(x + panjang, y), cat);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PelukisJalanSesi oldDelegate) =>
      oldDelegate.fase != fase;
}

class _PelukisGelombangSinyalGps extends CustomPainter {
  const _PelukisGelombangSinyalGps({required this.fase});
  final double fase;

  @override
  void paint(Canvas canvas, Size size) {
    final pusat = Offset(size.width * 0.42, size.height * 0.92);
    // Titik pemancar kecil
    canvas.drawCircle(
      pusat,
      1.8,
      Paint()..color = AppColors.suksesTerang,
    );

    // 3 lengkungan gelombang sinyal GPS berkedip berurutan
    for (var i = 0; i < 3; i++) {
      final lokal = ((fase - i * 0.22) % 1.0 + 1.0) % 1.0;
      final aktif = math.sin(lokal * math.pi).clamp(0.0, 1.0);
      final warnaDasar = i.isEven
          ? AppColors.suksesTerang
          : AppColors.teksTerbalik;
      final cat = Paint()
        ..color = warnaDasar.withValues(alpha: 0.22 + 0.78 * aktif)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7
        ..strokeCap = StrokeCap.round;
      final radius = 4.5 + i * 3.8;
      canvas.drawArc(
        Rect.fromCircle(center: pusat, radius: radius),
        -math.pi * 0.82,
        math.pi * 0.64,
        false,
        cat,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _PelukisGelombangSinyalGps oldDelegate) =>
      oldDelegate.fase != fase;
}
