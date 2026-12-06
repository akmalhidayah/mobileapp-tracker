import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

class IkonCuacaIlustrasi extends StatelessWidget {
  const IkonCuacaIlustrasi({
    super.key,
    required this.kategori,
    required this.siang,
    required this.anginKmh,
    this.ukuran = 54,
  });

  final String kategori;
  final bool siang;
  final int anginKmh;
  final double ukuran;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: ukuran,
    height: ukuran,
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
    if (!bayangBelakang) {
      canvas.drawPath(
        jalur.shift(const Offset(0, 1.4)),
        Paint()
          ..color = AppColors.cuacaAwanMendungGelap.withValues(alpha: 0.24)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2),
      );
    }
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
