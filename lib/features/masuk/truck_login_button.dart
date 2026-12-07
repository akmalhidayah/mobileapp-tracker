import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';

enum LoginButtonState { idle, loading, success }

class TruckLoginButton extends StatefulWidget {
  const TruckLoginButton({
    super.key,
    required this.state,
    required this.onPressed,
    this.idleLabel = 'Masuk',
    this.loadingLabel = 'Memeriksa Akun...',
    this.successLabel = 'Siap Jalan!',
  });

  final LoginButtonState state;
  final VoidCallback? onPressed;
  final String idleLabel;
  final String loadingLabel;
  final String successLabel;

  @override
  State<TruckLoginButton> createState() => _TruckLoginButtonState();
}

class _TruckLoginButtonState extends State<TruckLoginButton>
    with TickerProviderStateMixin {
  late final AnimationController _roadController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 680),
  );

  late final AnimationController _launchController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );

  @override
  void initState() {
    super.initState();
    if (widget.state != LoginButtonState.idle) {
      _mulaiAnimasiSesuaiState(kurangiGerak: false);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _roadController.stop();
      if (widget.state == LoginButtonState.success) {
        _launchController.value = 1.0;
      }
    } else if (widget.state == LoginButtonState.loading &&
        !_roadController.isAnimating) {
      _roadController.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant TruckLoginButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state == widget.state) return;
    _mulaiAnimasiSesuaiState(
      kurangiGerak: MediaQuery.disableAnimationsOf(context),
    );
  }

  void _mulaiAnimasiSesuaiState({required bool kurangiGerak}) {
    switch (widget.state) {
      case LoginButtonState.idle:
        _roadController.stop();
        _roadController.value = 0;
        _launchController.stop();
        _launchController.value = 0;
      case LoginButtonState.loading:
        _launchController.stop();
        _launchController.value = 0;
        if (!kurangiGerak) {
          _roadController.duration = const Duration(milliseconds: 680);
          _roadController.repeat();
        }
      case LoginButtonState.success:
        if (kurangiGerak) {
          _roadController.stop();
          _launchController.value = 1.0;
        } else {
          _roadController.duration = const Duration(milliseconds: 260);
          _roadController.repeat();
          _launchController.forward(from: 0);
        }
    }
  }

  @override
  void dispose() {
    _roadController.dispose();
    _launchController.dispose();
    super.dispose();
  }

  static double _hitungGeserMelesat(double t) {
    if (t <= 0) return 0;
    if (t < 0.26) {
      final p = Curves.easeOutCubic.transform(t / 0.26);
      return -14.0 * p;
    }
    final p = Curves.easeInCubic.transform((t - 0.26) / 0.74);
    return -14.0 + 434.0 * p;
  }

  static double _hitungSudutMendongak(double t) {
    if (t <= 0) return 0;
    if (t < 0.28) {
      return -0.065 * Curves.easeOut.transform(t / 0.28);
    }
    if (t < 0.55) {
      return -0.065;
    }
    final sisa = 1.0 - ((t - 0.55) / 0.45).clamp(0.0, 1.0);
    return -0.065 * sisa;
  }

  @override
  Widget build(BuildContext context) {
    final kurangiGerak = MediaQuery.disableAnimationsOf(context);
    final durasiFade = kurangiGerak
        ? Duration.zero
        : const Duration(milliseconds: 200);
    final durasiCepat = kurangiGerak
        ? Duration.zero
        : const Duration(milliseconds: 140);
    final durasiSlide = kurangiGerak
        ? Duration.zero
        : const Duration(milliseconds: 460);

    final isIdle = widget.state == LoginButtonState.idle;
    final isLoading = widget.state == LoginButtonState.loading;
    final isSuccess = widget.state == LoginButtonState.success;
    final dapatDitekan = isIdle && widget.onPressed != null;

    return Semantics(
      button: true,
      enabled: dapatDitekan,
      label: switch (widget.state) {
        LoginButtonState.idle => widget.idleLabel,
        LoginButtonState.loading => widget.loadingLabel,
        LoginButtonState.success => widget.successLabel,
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: Material(
          color: widget.onPressed == null && isIdle
              ? AppColors.nonaktif
              : AppColors.oranyeTombolAnimasi,
          elevation: 0,
          child: InkWell(
            onTap: dapatDitekan ? widget.onPressed : null,
            child: SizedBox(
              width: double.infinity,
              height: 58,
              child: AnimatedBuilder(
                animation: Listenable.merge([
                  _roadController,
                  _launchController,
                ]),
                builder: (context, _) {
                  final faseJalan = _roadController.value;
                  final tLaunch = _launchController.value;
                  final getarMesin = isLoading && !kurangiGerak
                      ? math.sin(faseJalan * 2 * math.pi * 2) * 1.2
                      : 0.0;
                  final dxLaunch = isSuccess
                      ? _hitungGeserMelesat(tLaunch)
                      : 0.0;
                  final sudutTruk = isSuccess
                      ? _hitungSudutMendongak(tLaunch)
                      : 0.0;
                  final opasitasJalan = isIdle
                      ? 0.0
                      : isSuccess
                      ? (1.0 - ((tLaunch - 0.55) / 0.45).clamp(0.0, 1.0))
                      : 1.0;
                  final opasitasSukses = isSuccess
                      ? ((tLaunch - 0.34) / 0.32).clamp(0.0, 1.0)
                      : 0.0;

                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      // State 1: Teks "Masuk"
                      AnimatedOpacity(
                        opacity: isIdle ? 1.0 : 0.0,
                        duration: durasiFade,
                        child: Text(
                          widget.idleLabel,
                          textAlign: TextAlign.center,
                          style: AppText.tombol.copyWith(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: widget.onPressed == null && isIdle
                                ? AppColors.teksNonaktif
                                : AppColors.teksTerbalik,
                          ),
                        ),
                      ),

                      // Garis jalan putus-putus putih di bagian bawah (bottom: 8)
                      Positioned(
                        left: 18,
                        right: 18,
                        bottom: 8,
                        child: IgnorePointer(
                          child: Opacity(
                            opacity: opasitasJalan,
                            child: CustomPaint(
                              size: const Size(double.infinity, 3),
                              painter: _PelukisGarisJalan(fase: faseJalan),
                            ),
                          ),
                        ),
                      ),

                      // State 2 & 3: Truk berjalan + teks "Memeriksa Akun..."
                      IgnorePointer(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              AnimatedSlide(
                                offset: isIdle
                                    ? const Offset(-2.2, 0)
                                    : Offset.zero,
                                duration: durasiSlide,
                                curve: Curves.easeOutBack,
                                child: Transform.translate(
                                  offset: Offset(dxLaunch, getarMesin - 2),
                                  child: Transform.rotate(
                                    angle: sudutTruk,
                                    alignment: Alignment.bottomLeft,
                                    child: Image.asset(
                                      'assets/images/truk_tonasa.png',
                                      height: 44,
                                      fit: BoxFit.contain,
                                      excludeFromSemantics: true,
                                      errorBuilder: (_, _, _) => const Padding(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 6,
                                        ),
                                        child: Icon(
                                          Icons.local_shipping_rounded,
                                          size: 32,
                                          color: AppColors.teksTerbalik,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Flexible(
                                child: AnimatedOpacity(
                                  opacity: isLoading ? 1.0 : 0.0,
                                  duration: isSuccess ? durasiCepat : durasiFade,
                                  child: Text(
                                    widget.loadingLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppText.isi.copyWith(
                                      fontSize: 15,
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

                      // State 3: Teks tengah "Siap Jalan!" + centang putih
                      if (isSuccess)
                        IgnorePointer(
                          child: Opacity(
                            opacity: opasitasSukses,
                            child: Transform.scale(
                              scale: 0.92 + 0.08 * opasitasSukses,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.check_circle_rounded,
                                    color: AppColors.teksTerbalik,
                                    size: 21,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    widget.successLabel,
                                    style: AppText.tombol.copyWith(
                                      fontSize: 17,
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

class _PelukisGarisJalan extends CustomPainter {
  const _PelukisGarisJalan({required this.fase});
  final double fase;

  @override
  void paint(Canvas canvas, Size size) {
    const panjangStrip = 11.0;
    const celahStrip = 8.0;
    const periode = panjangStrip + celahStrip;
    final geserKiri = fase * periode;

    final cat = Paint()
      ..color = AppColors.teksTerbalik.withValues(alpha: 0.68)
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final y = size.height / 2;
    for (var x = -periode - geserKiri; x < size.width + periode; x += periode) {
      canvas.drawLine(Offset(x, y), Offset(x + panjangStrip, y), cat);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PelukisGarisJalan oldDelegate) =>
      oldDelegate.fase != fase;
}
