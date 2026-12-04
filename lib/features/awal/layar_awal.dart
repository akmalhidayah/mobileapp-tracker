import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/nama_rute.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_space.dart';
import '../../core/theme/app_text.dart';
import '../../core/theme/app_ukuran.dart';
import '../../core/widgets/komponen.dart';
import '../../core/widgets/visual_identitas.dart';
import '../../data/services/akun_sopir_api.dart';
import '../masuk/layar_masuk.dart';

/// Halaman pembuka sebelum pengguna masuk dengan nomor HP/PIN atau akun Google.
class LayarAwal extends StatefulWidget {
  const LayarAwal({super.key, this.bukaLogin = false});
  final bool bukaLogin;

  @override
  State<LayarAwal> createState() => _LayarAwalState();
}

class _LayarAwalState extends State<LayarAwal> {
  bool _loginTerbuka = false;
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

  Future<void> _bukaLogin() async {
    if (_loginTerbuka) return;
    setState(() => _loginTerbuka = true);
    try {
      final kurangiGerak = MediaQuery.disableAnimationsOf(context);
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: false,
        backgroundColor: AppColors.permukaan,
        barrierColor: AppColors.unguBrandTua.withValues(alpha: 0.24),
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.brLogin),
        clipBehavior: Clip.antiAlias,
        constraints: BoxConstraints(
          minWidth: MediaQuery.sizeOf(context).width,
          maxWidth: MediaQuery.sizeOf(context).width,
        ),
        sheetAnimationStyle: AnimationStyle(
          duration: kurangiGerak
              ? Duration.zero
              : const Duration(milliseconds: 380),
          reverseDuration: kurangiGerak
              ? Duration.zero
              : const Duration(milliseconds: 250),
        ),
        builder: (_) => const FormMasuk(),
      );
    } finally {
      if (mounted) setState(() => _loginTerbuka = false);
    }
  }

  void _bukaDebug() {
    if (kDebugMode && ++_ketukLogo == 5) {
      _ketukLogo = 0;
      buka(context, NamaRute.debug);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.unguBrandTua,
    body: Stack(
      fit: StackFit.expand,
      children: [
        const _LatarHeroAwal(),
        SafeArea(
          child: LayoutBuilder(
            builder: (context, batas) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: batas.maxHeight),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.s24,
                    AppSpace.s16,
                    AppSpace.s24,
                    AppSpace.s24,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: Alignment.centerRight,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: AppColors.permukaan.withValues(alpha: 0.95),
                            borderRadius: AppRadius.brChip,
                          ),
                          child: LogoPerusahaan(
                            ringkas: true,
                            onTap: _bukaDebug,
                          ),
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.symmetric(
                          vertical: _loginTerbuka ? AppSpace.s16 : AppSpace.s32,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _LambangTracker(ukuran: _loginTerbuka ? 72 : 92),
                            if (!_loginTerbuka) ...[
                              const SizedBox(height: AppSpace.s24),
                              Semantics(
                                header: true,
                                child: Text(
                                  'Tracker Clinker\nTonasa',
                                  textAlign: TextAlign.center,
                                  style: AppText.judulBesar.copyWith(
                                    color: AppColors.teksTerbalik,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (!_loginTerbuka) const BannerPembaruanAplikasi(),
                          FilledButton(
                            onPressed: _loginTerbuka ? null : _bukaLogin,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, AppUkuran.tombol),
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpace.s24,
                                vertical: AppSpace.s16,
                              ),
                              backgroundColor: AppColors.permukaan,
                              foregroundColor: AppColors.unguBrand,
                              disabledBackgroundColor: AppColors.permukaan
                                  .withValues(alpha: 0.72),
                              disabledForegroundColor: AppColors.unguBrand,
                              shape: const StadiumBorder(),
                              textStyle: AppText.tombol,
                            ),
                            child: const Text('Mulai'),
                          ),
                          const SizedBox(height: AppSpace.s12),
                          GestureDetector(
                            onTap: _loginTerbuka ? null : _bukaLogin,
                            behavior: HitTestBehavior.opaque,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: AppSpace.s4,
                              ),
                              child: Text(
                                'Sudah memiliki akun sopir? Ketuk untuk masuk',
                                textAlign: TextAlign.center,
                                style: AppText.mikro.copyWith(
                                  color: AppColors.teksTerbalikSekunder,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpace.s8),
                          Text(
                            'Versi $versiAplikasiSaatIni',
                            textAlign: TextAlign.center,
                            style: AppText.mikro.copyWith(
                              color: AppColors.teksTerbalikSekunder,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _LambangTracker extends StatelessWidget {
  const _LambangTracker({required this.ukuran});
  final double ukuran;

  @override
  Widget build(BuildContext context) => Container(
    width: ukuran,
    height: ukuran,
    padding: const EdgeInsets.all(6),
    decoration: BoxDecoration(
      color: AppColors.permukaan.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(ukuran * 0.3),
      border: Border.all(
        color: AppColors.permukaan.withValues(alpha: 0.34),
        width: 1.4,
      ),
      boxShadow: [
        BoxShadow(
          color: AppColors.gelap.withValues(alpha: 0.28),
          blurRadius: 24,
          offset: const Offset(0, 10),
        ),
      ],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(ukuran * 0.24),
      child: ColoredBox(
        color: AppColors.permukaan,
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: Image.asset(
            'assets/branding/app_icon.png',
            fit: BoxFit.contain,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => Container(
              color: AppColors.aksen,
              alignment: Alignment.center,
              child: const Icon(
                Icons.local_shipping_rounded,
                size: AppUkuran.ikonBesar,
                color: AppColors.permukaan,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _LatarHeroAwal extends StatelessWidget {
  const _LatarHeroAwal();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: IgnorePointer(
      child: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.unguBrandTerang,
                    AppColors.unguBrand,
                    AppColors.unguBrandTua,
                  ],
                  stops: [0, 0.52, 1],
                ),
              ),
            ),
            Opacity(
              opacity: 0.18,
              child: Image.asset(
                'assets/images/bg_start.png',
                fit: BoxFit.cover,
                alignment: Alignment.center,
              ),
            ),
            Positioned(
              top: -70,
              left: -60,
              child: _KapsulMiring(
                lebar: 250,
                tinggi: 112,
                warna: AppColors.unguBrandAksen.withValues(alpha: 0.32),
              ),
            ),
            Positioned(
              top: 150,
              right: -85,
              child: _KapsulMiring(
                lebar: 260,
                tinggi: 108,
                warna: AppColors.unguBrandAksen.withValues(alpha: 0.24),
              ),
            ),
            Positioned(
              bottom: 90,
              left: -80,
              child: _KapsulMiring(
                lebar: 240,
                tinggi: 98,
                warna: AppColors.unguBrandAksen.withValues(alpha: 0.2),
              ),
            ),
            Positioned(top: 46, left: 24, child: _GarisMiring(panjang: 120)),
            Positioned(top: 68, right: 28, child: _GarisMiring(panjang: 140)),
            Positioned(
              bottom: 180,
              right: 20,
              child: _GarisMiring(panjang: 115),
            ),
          ],
        ),
      ),
    ),
  );
}

class _KapsulMiring extends StatelessWidget {
  const _KapsulMiring({
    required this.lebar,
    required this.tinggi,
    required this.warna,
  });
  final double lebar;
  final double tinggi;
  final Color warna;

  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: -0.68,
    child: Container(
      width: lebar,
      height: tinggi,
      decoration: BoxDecoration(color: warna, borderRadius: AppRadius.brChip),
    ),
  );
}

class _GarisMiring extends StatelessWidget {
  const _GarisMiring({required this.panjang});
  final double panjang;

  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: -0.68,
    child: Container(
      width: panjang,
      height: 1.2,
      color: AppColors.teksTerbalik.withValues(alpha: 0.16),
    ),
  );
}
