import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_space.dart';
import '../../core/theme/app_text.dart';
import '../../core/utils/format.dart';
import '../../core/utils/geo.dart';
import '../../core/widgets/komponen.dart';
import '../../core/widgets/visual_identitas.dart';
import '../../data/models/status_perjalanan.dart';
import 'kontrol_peta.dart';
import 'peta_sesi.dart';

class LayarPeta extends StatelessWidget {
  const LayarPeta({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context), s = state.sesi!;
    final media = MediaQuery.of(context);
    final atasAman = media.padding.top;
    final bawahAman = media.padding.bottom;
    final skalaTeks = media.textScaler.scale(1.0).clamp(1.0, 1.4);
    final bongkar =
        s.status == StatusPerjalanan.bermuatan ||
        s.status == StatusPerjalanan.diDumping;
    final tujuan = bongkar ? state.areaBongkar : state.areaMuat;
    final status = s.lokasiTersedia ? s.status.tahap : 'Lokasi usang';
    final warna = s.lokasiTersedia
        ? warnaStatusPeta(s.status)
        : AppColors.teksSekunder;
    final posisi = s.posisi;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: AppColors.latarLuar,
        body: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: PetaSesi(
                snapshot: s,
                tileGagal: state.tileGagal,
                penuh: true,
                paddingKontrol: EdgeInsets.only(
                  top: atasAman + 52,
                  bottom: bawahAman + 136 * skalaTeks,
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
              child: Row(
                children: [
                  Tooltip(
                    message: 'Kembali',
                    child: ClipOval(
                      child: BackdropFilter(
                        filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                        child: Material(
                          color: AppColors.sesiKacaTerang,
                          shape: const CircleBorder(
                            side: BorderSide(
                              color: AppColors.sesiGarisKacaTerang,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () {
                              if (Navigator.of(context).canPop()) {
                                Navigator.pop(context);
                              } else {
                                buka(context, state.ruteSemestinya, ganti: true);
                              }
                            },
                            child: const SizedBox.square(
                              dimension: 40,
                              child: Icon(Icons.arrow_back_rounded, size: 20),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpace.s8),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: AppRadius.brChip,
                      child: BackdropFilter(
                        filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                        child: Container(
                          height: 40,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpace.s12,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.sesiKacaTerang,
                            borderRadius: AppRadius.brChip,
                            border: Border.all(
                              color: AppColors.sesiGarisKacaTerang,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: s.lokasiTersedia
                                      ? AppColors.sukses
                                      : AppColors.aksen,
                                ),
                              ),
                              const SizedBox(width: AppSpace.s8),
                              Expanded(
                                child: Text(
                                  'Peta perjalanan',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppText.label,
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
                      filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppColors.sesiKacaTerang,
                          borderRadius: AppRadius.brChip,
                          border: Border.all(
                            color: AppColors.sesiGarisKacaTerang,
                          ),
                        ),
                        child: const LogoPerusahaan(ringkas: true),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              left: AppSpace.s12,
              right: AppSpace.s12,
              bottom: bawahAman + AppSpace.s12,
              child: ClipRRect(
                borderRadius: const BorderRadius.all(Radius.circular(22)),
                child: BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.s16,
                      vertical: AppSpace.s12,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.sesiKacaTerang,
                      borderRadius: const BorderRadius.all(Radius.circular(22)),
                      border: Border.all(color: AppColors.sesiGarisKacaTerang),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: const BoxDecoration(
                                color: AppColors.aksenLembut,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.local_shipping_rounded,
                                color: AppColors.oranyeTombolMasuk,
                                size: 19,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(s.nomorTruk, style: AppText.nomorTruk),
                                  Text(
                                    'Tujuan · ${tujuan.nama}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppText.mikro,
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
                                color: warna.withValues(alpha: .13),
                                borderRadius: AppRadius.brChip,
                                border: Border.all(
                                  color: warna.withValues(alpha: .32),
                                ),
                              ),
                              child: Text(
                                status,
                                style: AppText.kecilTebal.copyWith(
                                  color: warna,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Divider(height: 1, color: AppColors.garis),
                        ),
                        IntrinsicHeight(
                          child: Row(
                            children: [
                              Expanded(
                                child: _NilaiPeta(
                                  ikon: Icons.speed_rounded,
                                  warnaIkon: AppColors.oranyeTombolMasuk,
                                  label: state.loginDemo
                                      ? 'Kecepatan simulasi'
                                      : 'Kecepatan',
                                  nilai: posisi == null || !s.lokasiTersedia
                                      ? '—'
                                      : formatKecepatan(posisi.kecepatan),
                                ),
                              ),
                              Container(
                                width: 1,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: AppSpace.s12,
                                ),
                                color: AppColors.garis,
                              ),
                              Expanded(
                                child: _NilaiPeta(
                                  ikon: Icons.straighten_rounded,
                                  warnaIkon: AppColors.info,
                                  label: state.loginDemo
                                      ? 'Jarak lurus (simulasi)'
                                      : 'Jarak lurus ke tujuan',
                                  nilai: posisi == null
                                      ? '—'
                                      : formatJarak(
                                          jarakMeter(
                                            posisi.posisi,
                                            tujuan.posisi,
                                          ),
                                        ),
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
        ),
      ),
    );
  }
}

class _NilaiPeta extends StatelessWidget {
  const _NilaiPeta({
    required this.ikon,
    required this.warnaIkon,
    required this.label,
    required this.nilai,
  });

  final IconData ikon;
  final Color warnaIkon;
  final String label, nilai;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(ikon, size: 18, color: warnaIkon),
      const SizedBox(width: AppSpace.s8),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.mikro,
            ),
            const SizedBox(height: 2),
            Text(nilai, style: AppText.label),
          ],
        ),
      ),
    ],
  );
}
