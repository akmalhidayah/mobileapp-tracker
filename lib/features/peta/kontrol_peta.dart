import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_space.dart';
import '../../core/theme/app_text.dart';
import '../../core/theme/app_ukuran.dart';
import '../../data/models/status_perjalanan.dart';

enum GayaPetaDasar {
  ringkas('ringkas', 'Ringkas'),
  jalan('jalan', 'Jalan'),
  satelit('satelit', 'Satelit');

  const GayaPetaDasar(this.kode, this.label);
  final String kode;
  final String label;

  static GayaPetaDasar dariKode(String? kode) => switch (kode) {
    'jalan' => GayaPetaDasar.jalan,
    'satelit' => GayaPetaDasar.satelit,
    _ => GayaPetaDasar.ringkas,
  };
}

Color warnaStatusPeta(StatusPerjalanan status) => switch (status) {
  StatusPerjalanan.kosong => AppColors.info,
  StatusPerjalanan.diLoading => AppColors.sukses,
  StatusPerjalanan.bermuatan => AppColors.aksenTeks,
  StatusPerjalanan.diDumping => AppColors.titikBongkar,
};

class TombolPeta extends StatelessWidget {
  const TombolPeta({
    super.key,
    required this.label,
    required this.ikon,
    required this.onTap,
    this.aktif = false,
    this.hanyaIkon = false,
  });

  final String label;
  final IconData ikon;
  final VoidCallback? onTap;
  final bool aktif, hanyaIkon;

  @override
  Widget build(BuildContext context) {
    final gaya = OutlinedButton.styleFrom(
      elevation: 0,
      backgroundColor: aktif ? AppColors.p2hKartuAktif : AppColors.sesiKacaTerang,
      foregroundColor: aktif ? AppColors.aksenTeks : AppColors.teks,
      side: BorderSide(
        color: aktif ? AppColors.oranyeTombolMasuk : AppColors.sesiGarisKacaTerang,
      ),
      padding: EdgeInsets.symmetric(horizontal: hanyaIkon ? 0 : 10),
      minimumSize: const Size(38, 36),
      tapTargetSize: MaterialTapTargetSize.padded,
      shape: const StadiumBorder(),
      textStyle: AppText.kecilTebal,
    );
    final gambar = Icon(ikon, size: AppUkuran.ikonKecil);
    return hanyaIkon
        ? Tooltip(
            message: label,
            child: OutlinedButton(onPressed: onTap, style: gaya, child: gambar),
          )
        : OutlinedButton.icon(
            onPressed: onTap,
            style: gaya,
            icon: gambar,
            label: Text(label),
          );
  }
}

class PemilihGayaPeta extends StatelessWidget {
  const PemilihGayaPeta({
    super.key,
    required this.gaya,
    required this.onPilih,
    this.nonaktif = false,
  });

  final GayaPetaDasar gaya;
  final ValueChanged<GayaPetaDasar> onPilih;
  final bool nonaktif;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.sesiKacaTerang,
    elevation: 0,
    shape: const StadiumBorder(
      side: BorderSide(color: AppColors.sesiGarisKacaTerang),
    ),
    clipBehavior: Clip.antiAlias,
    child: Padding(
      padding: const EdgeInsets.all(3),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final item in GayaPetaDasar.values)
              _ItemGayaPeta(
                label: item.label,
                aktif: gaya == item,
                onTap: nonaktif ? null : () => onPilih(item),
              ),
          ],
        ),
      ),
    ),
  );
}

class _ItemGayaPeta extends StatelessWidget {
  const _ItemGayaPeta({
    required this.label,
    required this.aktif,
    required this.onTap,
  });

  final String label;
  final bool aktif;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: aktif,
    child: InkWell(
      borderRadius: AppRadius.brChip,
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: aktif ? AppColors.oranyeTombolMasuk : AppColors.transparan,
          borderRadius: AppRadius.brChip,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 6,
          ),
          child: Text(
            label,
            style: AppText.mikro.copyWith(
              fontWeight: FontWeight.w700,
              color: aktif
                  ? AppColors.teksTerbalik
                  : onTap == null
                  ? AppColors.teksNonaktif
                  : AppColors.teks,
            ),
          ),
        ),
      ),
    ),
  );
}

class TombolKompasPeta extends StatelessWidget {
  const TombolKompasPeta({
    super.key,
    required this.rotasiDerajat,
    required this.onTap,
    this.mengikutiArah = false,
  });

  final double rotasiDerajat;
  final VoidCallback? onTap;
  final bool mengikutiArah;

  @override
  Widget build(BuildContext context) {
    final pesan = mengikutiArah
        ? 'Mengikuti arah truk (ketuk untuk Utara di atas)'
        : rotasiDerajat.abs() > 1
        ? 'Putar peta kembali ke Utara'
        : 'Arah peta: Utara di atas';
    return Tooltip(
      message: pesan,
      child: Material(
        color: mengikutiArah ? AppColors.p2hKartuAktif : AppColors.sesiKacaTerang,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.brKartu,
          side: BorderSide(
            color: mengikutiArah
                ? AppColors.oranyeTombolMasuk
                : AppColors.sesiGarisKacaTerang,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: AppUkuran.kompasPeta,
            height: AppUkuran.kompasPeta,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Transform.rotate(
                  angle: rotasiDerajat * math.pi / 180,
                  child: const CustomPaint(
                    size: Size(18, 18),
                    painter: _LukisJarumKompas(),
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  'U',
                  textScaler: TextScaler.noScaling,
                  style: AppText.mikro.copyWith(
                    fontSize: 8.5,
                    height: 1,
                    fontWeight: FontWeight.w800,
                    color: AppColors.bahaya,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LukisJarumKompas extends CustomPainter {
  const _LukisJarumKompas();

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final w = size.width * 0.28;

    final utara = Path()
      ..moveTo(cx, 0.8)
      ..lineTo(cx + w, cy)
      ..lineTo(cx, cy - 1.2)
      ..lineTo(cx - w, cy)
      ..close();
    canvas.drawPath(utara, Paint()..color = AppColors.bahaya);

    final selatan = Path()
      ..moveTo(cx, size.height - 0.8)
      ..lineTo(cx - w, cy)
      ..lineTo(cx, cy + 1.2)
      ..lineTo(cx + w, cy)
      ..close();
    canvas.drawPath(selatan, Paint()..color = AppColors.garisKuat);
  }

  @override
  bool shouldRepaint(covariant _LukisJarumKompas oldDelegate) => false;
}

class KreditPeta extends StatelessWidget {
  const KreditPeta({super.key, this.satelit = false});

  final bool satelit;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: AppColors.kreditPeta,
      borderRadius: AppRadius.brKecil,
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.s8,
        vertical: AppSpace.s4,
      ),
      child: Text(
        satelit
            ? 'Citra satelit © Esri, Maxar'
            : '© OpenStreetMap contributors',
        style: AppText.mikro,
      ),
    ),
  );
}

class LegendaPeta extends StatelessWidget {
  const LegendaPeta({
    super.key,
    this.warnaTruk = AppColors.aksenTeks,
    this.tinggiMaks = 200,
  });

  final Color warnaTruk;
  final double tinggiMaks;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.permukaan,
    elevation: 0,
    shape: const RoundedRectangleBorder(
      borderRadius: AppRadius.brInput,
      side: BorderSide(color: AppColors.garis),
    ),
    clipBehavior: Clip.antiAlias,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: 290, maxHeight: tinggiMaks),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpace.s12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _GrupLegenda('Simbol peta', [
                ('Truk saya', warnaTruk, Icons.local_shipping_outlined),
                ('Area muat', AppColors.sukses, Icons.location_on_rounded),
                (
                  'Area bongkar',
                  AppColors.titikBongkar,
                  Icons.location_on_rounded,
                ),
                (
                  AppScope.of(context).loginDemo
                      ? 'Rute simulasi'
                      : 'Rute angkutan',
                  AppColors.ruteGaris,
                  Icons.horizontal_rule,
                ),
                ('Jejak sesi', AppColors.jejak, Icons.horizontal_rule),
              ]),
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: _GrupLegenda('Status truk', [
                for (final status in StatusPerjalanan.values)
                  (status.tahap, warnaStatusPeta(status), null),
                ('Lokasi usang', AppColors.teksSekunder, null),
              ]),
            ),
          ],
        ),
      ),
    ),
  );
}

class _GrupLegenda extends StatelessWidget {
  const _GrupLegenda(this.judul, this.daftar);

  final String judul;
  final List<(String, Color, IconData?)> daftar;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(judul, style: AppText.kecilTebal),
      for (final (label, warna, ikon) in daftar)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.s4),
          child: Row(
            children: [
              SizedBox(
                width: AppUkuran.simbolLegenda,
                child: Icon(
                  ikon ?? Icons.circle,
                  size: ikon != null ? AppUkuran.simbolLegenda : 8,
                  color: warna,
                ),
              ),
              const SizedBox(width: AppSpace.s4),
              Expanded(child: Text(label, style: AppText.mikro)),
            ],
          ),
        ),
    ],
  );
}
