import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/nama_rute.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_space.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/komponen.dart';
import '../../core/widgets/visual_identitas.dart';
import '../../data/services/akun_sopir_api.dart';
import '../masuk/layar_masuk.dart';

/// Halaman pembuka / Onboarding ("Tracker Go Tonasa") sebelum pengguna masuk.
class LayarAwal extends StatefulWidget {
  const LayarAwal({super.key, this.bukaLogin = false});
  final bool bukaLogin;

  @override
  State<LayarAwal> createState() => _LayarAwalState();
}

class _LayarAwalState extends State<LayarAwal> {
  static const List<String> _daftarAset = [
    'assets/images/bg_tonasa.png',
    'assets/images/char_sopir.png',
    'assets/images/icon_app.png',
    'assets/images/logo_sig_tonasa.png',
    'assets/images/dump_truck_start.png',
  ];

  bool _isLoginSheetOpen = false;
  bool _sudahPrecache = false;
  int _ketukLogo = 0;

  @override
  void initState() {
    super.initState();
    if (widget.bukaLogin) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && ModalRoute.of(context)?.isCurrent == true) {
          _bukaLogin();
        }
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_sudahPrecache) {
      _sudahPrecache = true;
      for (final path in _daftarAset) {
        unawaited(
          precacheImage(AssetImage(path), context, onError: (_, _) {}),
        );
      }
    }
  }

  Future<void> _bukaLogin() async {
    if (_isLoginSheetOpen) return;
    setState(() => _isLoginSheetOpen = true);
    try {
      final kurangiGerak = MediaQuery.disableAnimationsOf(context);
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: false,
        showDragHandle: false,
        elevation: 0,
        backgroundColor: AppColors.permukaan,
        barrierColor: AppColors.transparan,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        ),
        clipBehavior: Clip.antiAlias,
        constraints: BoxConstraints(
          minWidth: MediaQuery.sizeOf(context).width,
          maxWidth: MediaQuery.sizeOf(context).width,
        ),
        sheetAnimationStyle: AnimationStyle(
          duration: kurangiGerak
              ? Duration.zero
              : const Duration(milliseconds: 360),
          reverseDuration: kurangiGerak
              ? Duration.zero
              : const Duration(milliseconds: 240),
        ),
        builder: (_) => const FormMasuk(),
      );
    } finally {
      if (mounted) setState(() => _isLoginSheetOpen = false);
    }
  }

  void _bukaDebug() {
    if (kDebugMode && ++_ketukLogo == 5) {
      _ketukLogo = 0;
      buka(context, NamaRute.debug);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ukuranLayar = MediaQuery.sizeOf(context);
    final kurangiGerak = MediaQuery.disableAnimationsOf(context);
    final durasiTransisi = kurangiGerak
        ? Duration.zero
        : const Duration(milliseconds: 320);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: AppColors.awalGelapBawah,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Layer 1: Background pabrik silo & truk Semen Tonasa (sama persis di Awal & Login)
            ExcludeSemantics(
              child: IgnorePointer(
                child: Image.asset(
                  'assets/images/bg_tonasa.png',
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) =>
                      const ColoredBox(color: AppColors.oranyeAwalInti),
                ),
              ),
            ),

            // Layer 3: Karakter 3D pekerja/sopir (memudar halus saat sheet login dibuka)
            Positioned(
              right: -6,
              bottom: ukuranLayar.height * 0.20,
              height: ukuranLayar.height * 0.62,
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: AnimatedSlide(
                    offset: _isLoginSheetOpen
                        ? const Offset(0, 0.07)
                        : Offset.zero,
                    duration: durasiTransisi,
                    curve: Curves.easeInOutCubic,
                    child: AnimatedScale(
                      scale: _isLoginSheetOpen ? 0.94 : 1.0,
                      duration: durasiTransisi,
                      curve: Curves.easeInOutCubic,
                      child: AnimatedOpacity(
                        opacity: _isLoginSheetOpen ? 0.0 : 1.0,
                        duration: durasiTransisi,
                        curve: Curves.easeOut,
                        child: Image.asset(
                          'assets/images/char_sopir.png',
                          fit: BoxFit.contain,
                          alignment: Alignment.bottomRight,
                          gaplessPlayback: true,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // Logo Ikon Aplikasi di tengah atas saat BottomSheet Login terbuka
            IgnorePointer(
              child: SafeArea(
                child: Align(
                  alignment: const Alignment(0, -0.60),
                  child: AnimatedScale(
                    scale: _isLoginSheetOpen ? 1.0 : 0.82,
                    duration: durasiTransisi,
                    curve: Curves.easeOutBack,
                    child: AnimatedOpacity(
                      opacity: _isLoginSheetOpen ? 1.0 : 0.0,
                      duration: durasiTransisi,
                      child: const _IkonAplikasiTonasa(ukuran: 110),
                    ),
                  ),
                ),
              ),
            ),

            // Layer 4: Overlay gradasi hitam bawah (~55% tinggi layar dari bawah)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: ukuranLayar.height * 0.56,
              child: IgnorePointer(
                child: AnimatedOpacity(
                  opacity: _isLoginSheetOpen ? 0.0 : 1.0,
                  duration: durasiTransisi,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          AppColors.transparan,
                          AppColors.awalHitamPekat.withValues(alpha: 0.85),
                          AppColors.awalGelapBawah,
                        ],
                        stops: const [0.0, 0.58, 1.0],
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // Layer 2: Badge kapsul putih SIG & Semen Tonasa di pojok kanan atas
            SafeArea(
              child: Align(
                alignment: Alignment.topRight,
                child: Padding(
                  padding: const EdgeInsets.only(
                    top: AppSpace.s12,
                    right: AppSpace.s24,
                  ),
                  child: _BadgeLogoSigTonasa(onTap: _bukaDebug),
                ),
              ),
            ),

            // Layer 5: Konten Onboarding bawah
            SafeArea(
              child: IgnorePointer(
                ignoring: _isLoginSheetOpen,
                child: AnimatedOpacity(
                  opacity: _isLoginSheetOpen ? 0.0 : 1.0,
                  duration: durasiTransisi,
                  child: LayoutBuilder(
                    builder: (context, batas) => SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: batas.maxHeight,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpace.s24,
                            64,
                            AppSpace.s24,
                            AppSpace.s20,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const BannerPembaruanAplikasi(),
                              const _IkonAplikasiTonasa(ukuran: 68),
                              const SizedBox(height: AppSpace.s12),
                              Semantics(
                                header: true,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Tracker Go',
                                      style: AppText.judul.copyWith(
                                        fontSize: 32,
                                        fontWeight: FontWeight.w700,
                                        height: 1.08,
                                        color: AppColors.teksTerbalik,
                                      ),
                                    ),
                                    Text(
                                      'Tonasa',
                                      style: AppText.judulBesar.copyWith(
                                        fontSize: 52,
                                        fontWeight: FontWeight.w800,
                                        height: 1.05,
                                        letterSpacing: -0.8,
                                        color: AppColors.teksTerbalik,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: AppSpace.s12),
                              Text(
                                'Pantau sesi kerja, rute, dan ritase armada secara real-time.',
                                style: AppText.isi.copyWith(
                                  fontSize: 15,
                                  height: 1.4,
                                  color: AppColors.awalTeksSekunder,
                                ),
                              ),
                              const SizedBox(height: 28),
                              _TombolMulaiOnboarding(onTap: _bukaLogin),
                              const SizedBox(height: 18),
                              Center(
                                child: Text(
                                  'Versi $versiAplikasiSaatIni',
                                  textAlign: TextAlign.center,
                                  style: AppText.mikro.copyWith(
                                    fontSize: 13,
                                    color: AppColors.awalTeksVersi,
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
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BadgeLogoSigTonasa extends StatelessWidget {
  const _BadgeLogoSigTonasa({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Image.asset(
      'assets/images/logo_sig_tonasa.png',
      height: 40,
      fit: BoxFit.contain,
      semanticLabel: 'SIG dan Semen Tonasa',
      errorBuilder: (_, _, _) => DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.permukaan.withValues(alpha: 0.96),
          borderRadius: AppRadius.brChip,
        ),
        child: const LogoPerusahaan(ringkas: true),
      ),
    ),
  );
}

class _IkonAplikasiTonasa extends StatelessWidget {
  const _IkonAplikasiTonasa({required this.ukuran});
  final double ukuran;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(ukuran * 0.23),
    child: Image.asset(
      'assets/images/icon_app.png',
      width: ukuran,
      height: ukuran,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => Container(
        width: ukuran,
        height: ukuran,
        color: AppColors.aksen,
        alignment: Alignment.center,
        child: Icon(
          Icons.local_shipping_rounded,
          size: ukuran * 0.48,
          color: AppColors.permukaan,
        ),
      ),
    ),
  );
}

class _TombolMulaiOnboarding extends StatelessWidget {
  const _TombolMulaiOnboarding({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: Material(
      color: AppColors.permukaan,
      elevation: 0,
      borderRadius: BorderRadius.circular(30),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(30),
        child: SizedBox(
          width: double.infinity,
          height: 58,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 60),
                child: Text(
                  'Mulai',
                  textAlign: TextAlign.center,
                  style: AppText.tombol.copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.oranyeMulaiTua,
                  ),
                ),
              ),
              Positioned(
                right: 7,
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    color: AppColors.oranyeMulaiTua,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.keyboard_double_arrow_right_rounded,
                    color: AppColors.teksTerbalik,
                    size: 24,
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
