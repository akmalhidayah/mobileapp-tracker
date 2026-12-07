import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'visual_identitas.dart';
import '../../app/app_scope.dart';
import '../../app/nama_rute.dart';
import '../../data/models/truk.dart';
import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_space.dart';
import '../theme/app_text.dart';
import '../theme/app_ukuran.dart';

void buka(
  BuildContext context,
  String rute, {
  bool ganti = false,
  Object? argumen,
}) {
  if (ganti) {
    Navigator.of(context)
        .pushNamedAndRemoveUntil(rute, (_) => false, arguments: argumen);
  } else {
    Navigator.of(context).pushNamed(rute, arguments: argumen);
  }
}

void pesan(BuildContext context, String teks) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(teks)));

class Layar extends StatelessWidget {
  const Layar({
    super.key,
    required this.children,
    this.judul,
    this.kembali = false,
    this.aksi,
    this.aksiSetelahLogo,
    this.aksiKiri,
    this.logo = false,
    this.judulVendorUtama = false,
    this.tampilkanVendor = true,
    this.tampilkanIndikatorDemo = true,
    this.padding = const EdgeInsets.all(AppSpace.layar),
  });
  final String? judul;
  final List<Widget> children;
  final bool kembali;
  final Widget? aksi;
  final Widget? aksiSetelahLogo;
  final Widget? aksiKiri;
  final bool logo;
  final bool judulVendorUtama;
  final bool tampilkanVendor;
  final bool tampilkanIndikatorDemo;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final supir = state.supir;
    final vendor = tampilkanVendor ? supir?.vendor.nama : null;
    final judul = this.judul;
    return Scaffold(
      backgroundColor: AppColors.latarBeranda,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        toolbarHeight: judul == null || vendor == null
            ? null
            : judulVendorUtama
            ? MediaQuery.textScalerOf(context).scale(AppUkuran.headerVendor)
            : AppUkuran.headerVendor,
        leading: kembali
            ? Padding(
                padding: const EdgeInsets.only(left: AppSpace.s12),
                child: Center(
                  child: Tooltip(
                    message: 'Kembali',
                    child: Material(
                      color: AppColors.permukaan,
                      shape: const CircleBorder(
                        side: BorderSide(color: AppColors.garis),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () {
                          if (Navigator.of(context).canPop()) {
                            Navigator.pop(context);
                          } else {
                            buka(
                              context,
                              AppScope.baca(context).ruteSemestinya,
                              ganti: true,
                            );
                          }
                        },
                        child: const SizedBox.square(
                          dimension: 38,
                          child: Icon(Icons.arrow_back_rounded, size: 20),
                        ),
                      ),
                    ),
                  ),
                ),
              )
            : null,
        titleSpacing: judul == null ? AppSpace.s8 : null,
        excludeHeaderSemantics: judul == null,
        title: judul == null
            ? aksiKiri
            : supir != null && vendor != null && judulVendorUtama
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    supir.vendor.nama,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.nomorTruk,
                  ),
                  const SizedBox(height: AppSpace.s4),
                  Text(
                    'Hai, ${supir.nama}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.kecil,
                  ),
                ],
              )
            : vendor == null
            ? Text(judul)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(judul, maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: AppSpace.s4),
                  Row(
                    children: [
                      const Icon(
                        Icons.business_rounded,
                        size: AppUkuran.ikonKecil,
                        color: AppColors.aksenTeks,
                      ),
                      const SizedBox(width: AppSpace.s4),
                      Expanded(
                        child: Text(
                          vendor,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.kecilTebal.copyWith(
                            color: AppColors.aksenTeks,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
        actions: [
          ?aksi,
          if (logo)
            Padding(
              padding: const EdgeInsets.only(right: AppSpace.s12),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.permukaan,
                  borderRadius: AppRadius.brChip,
                  border: Border.all(color: AppColors.garis),
                ),
                child: const LogoPerusahaan(ringkas: true),
              ),
            ),
          ?aksiSetelahLogo,
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: padding,
          children: [
            ...children,
            if (tampilkanIndikatorDemo && state.loginDemo) ...[
              const SizedBox(height: AppSpace.s24),
              const IndikatorDemo(),
            ],
          ],
        ),
      ),
    );
  }
}

class IndikatorDemo extends StatelessWidget {
  const IndikatorDemo({super.key});
  @override
  Widget build(BuildContext context) {
    if (!AppScope.of(context).loginDemo) return const SizedBox.shrink();
    return Text(
      'Mode demo · data simulasi\nData dapat hilang saat refresh / restart.',
      textAlign: TextAlign.center,
      style: AppText.mikro,
    );
  }
}

class Tombol extends StatelessWidget {
  const Tombol(
    this.teks, {
    super.key,
    this.onTap,
    this.sekunder = false,
    this.bahaya = false,
    this.sibuk = false,
    this.ikon,
  });
  final String teks;
  final VoidCallback? onTap;
  final bool sekunder, bahaya, sibuk;
  final IconData? ikon;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpace.s8),
    child: SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: sibuk ? null : onTap,
        style: FilledButton.styleFrom(
          elevation: 0,
          minimumSize: const Size(0, AppUkuran.tombol),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.s20,
            vertical: 14,
          ),
          backgroundColor: bahaya
              ? AppColors.merahSelesaiSesi
              : sekunder
              ? AppColors.permukaan
              : AppColors.oranyeTombolMasuk,
          foregroundColor: sekunder ? AppColors.teks : AppColors.teksTerbalik,
          disabledBackgroundColor: AppColors.nonaktif,
          disabledForegroundColor: AppColors.teksNonaktif,
          shape: StadiumBorder(
            side: sekunder
                ? const BorderSide(color: AppColors.garisKuat)
                : BorderSide.none,
          ),
          textStyle: AppText.tombol,
        ),
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpace.s8,
          children: [
            if (sibuk)
              const SizedBox(
                width: AppUkuran.ikonKecil,
                height: AppUkuran.ikonKecil,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            if (ikon != null && !sibuk) Icon(ikon),
            Text(teks, textAlign: TextAlign.center),
          ],
        ),
      ),
    ),
  );
}

class TombolKecil extends StatelessWidget {
  const TombolKecil(this.teks, {super.key, this.onTap});
  final String teks;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onTap,
    style: TextButton.styleFrom(
      minimumSize: const Size(AppUkuran.targetSentuh, AppUkuran.targetSentuh),
      foregroundColor: AppColors.aksenTeks,
    ),
    child: Text(teks),
  );
}

class KartuInfo extends StatelessWidget {
  const KartuInfo({
    super.key,
    required this.child,
    this.warna = AppColors.permukaan,
    this.padding = const EdgeInsets.all(AppSpace.s16),
  });
  final Widget child;
  final Color warna;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: AppSpace.s12),
    padding: padding,
    decoration: BoxDecoration(
      color: warna,
      borderRadius: AppRadius.brKartu,
      border: Border.all(color: AppColors.garis),
    ),
    child: child,
  );
}

class InputBerlabel extends StatelessWidget {
  const InputBerlabel({
    super.key,
    required this.label,
    required this.controller,
    this.rahasia = false,
    this.validator,
    this.onSubmit,
  });
  final String label;
  final TextEditingController controller;
  final bool rahasia;
  final String? Function(String?)? validator;
  final VoidCallback? onSubmit;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpace.s16),
    child: TextFormField(
      controller: controller,
      obscureText: rahasia,
      keyboardType: rahasia ? TextInputType.number : TextInputType.phone,
      autocorrect: false,
      enableSuggestions: false,
      textInputAction: rahasia ? TextInputAction.done : TextInputAction.next,
      onFieldSubmitted: (_) => onSubmit?.call(),
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: AppColors.permukaan,
        contentPadding: const EdgeInsets.all(AppSpace.s16),
        border: const OutlineInputBorder(
          borderRadius: AppRadius.brInput,
          borderSide: BorderSide(color: AppColors.garisKuat),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: AppRadius.brInput,
          borderSide: BorderSide(color: AppColors.aksenTeks, width: 2),
        ),
      ),
    ),
  );
}

class KotakCentang extends StatelessWidget {
  const KotakCentang({
    super.key,
    required this.nilai,
    required this.teks,
    required this.onChanged,
  });
  final bool nilai;
  final String teks;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => Material(
    color: nilai ? AppColors.p2hKartuAktif : AppColors.latarBeranda,
    shape: RoundedRectangleBorder(
      borderRadius: AppRadius.brKartu,
      side: BorderSide(
        color: nilai ? AppColors.p2hGarisAktif : AppColors.garis,
      ),
    ),
    clipBehavior: Clip.antiAlias,
    child: CheckboxListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpace.s12,
        vertical: 2,
      ),
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.brKartu),
      controlAffinity: ListTileControlAffinity.leading,
      activeColor: AppColors.oranyeTombolMasuk,
      checkColor: AppColors.teksTerbalik,
      side: const BorderSide(color: AppColors.garisKuat, width: 1.6),
      checkboxShape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(6)),
      ),
      value: nilai,
      onChanged: (v) => onChanged(v ?? false),
      title: Text(
        teks,
        style: AppText.kecilTebal.copyWith(
          color: AppColors.teks,
          height: 1.35,
        ),
      ),
    ),
  );
}

class BarisCek extends StatelessWidget {
  const BarisCek({
    super.key,
    required this.judul,
    required this.keterangan,
    required this.siap,
    required this.onAtur,
    this.ikon = Icons.settings_outlined,
  });
  final String judul, keterangan;
  final bool siap;
  final VoidCallback onAtur;
  final IconData ikon;
  @override
  Widget build(BuildContext context) => KartuInfo(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            IkonBidang(
              ikon,
              warna: siap ? AppColors.sukses : AppColors.aksenTeks,
              latar: siap ? AppColors.suksesLembut : AppColors.aksenLembut,
            ),
            Positioned(
              right: -AppSpace.s4,
              bottom: -AppSpace.s4,
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  color: AppColors.permukaan,
                  shape: BoxShape.circle,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.s4 / 2),
                  child: Icon(
                    siap ? Icons.check_circle_rounded : Icons.error_rounded,
                    size: AppUkuran.ikonKecil,
                    color: siap ? AppColors.sukses : AppColors.bahaya,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(width: AppSpace.s12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(judul, style: AppText.label),
              const SizedBox(height: AppSpace.s4),
              Text(keterangan, style: AppText.kecil),
            ],
          ),
        ),
        TombolKecil('Atur', onTap: onAtur),
      ],
    ),
  );
}

class AvatarSopir extends StatelessWidget {
  const AvatarSopir({
    super.key,
    required this.foto,
    required this.radius,
    this.tebalBingkai = 0,
  });

  final Uint8List? foto;
  final double radius;
  final double tebalBingkai;

  @override
  Widget build(BuildContext context) {
    final ukuran = radius * 2;
    final isi = ClipOval(
      child: SizedBox.square(
        dimension: ukuran,
        child: foto != null
            ? Image.memory(
                foto!,
                width: ukuran,
                height: ukuran,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => _AvatarDefault(ukuran: ukuran),
              )
            : _AvatarDefault(ukuran: ukuran),
      ),
    );
    if (tebalBingkai <= 0) return isi;
    return Container(
      padding: EdgeInsets.all(tebalBingkai),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.permukaan,
        border: Border.all(color: AppColors.garis),
      ),
      child: isi,
    );
  }
}

class _AvatarDefault extends StatelessWidget {
  const _AvatarDefault({required this.ukuran});
  final double ukuran;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AppColors.avatarLatarAtas, AppColors.avatarLatarBawah],
      ),
    ),
    child: CustomPaint(
      size: Size.square(ukuran),
      painter: const _PelukisAvatarSopir(),
    ),
  );
}

class _PelukisAvatarSopir extends CustomPainter {
  const _PelukisAvatarSopir();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final catUtama = Paint()..color = AppColors.avatarSiluet;
    final catTerang = Paint()
      ..color = AppColors.permukaan.withValues(alpha: 0.25);

    canvas.drawCircle(Offset(w * 0.28, h * 0.24), w * 0.22, catTerang);
    canvas.drawCircle(Offset(w * 0.5, h * 0.37), w * 0.175, catUtama);

    final bahu = Path()
      ..moveTo(w * 0.17, h * 1.02)
      ..quadraticBezierTo(w * 0.22, h * 0.63, w * 0.5, h * 0.63)
      ..quadraticBezierTo(w * 0.78, h * 0.63, w * 0.83, h * 1.02)
      ..close();
    canvas.drawPath(bahu, catUtama);
  }

  @override
  bool shouldRepaint(covariant _PelukisAvatarSopir oldDelegate) => false;
}

class KartuTruk extends StatelessWidget {
  const KartuTruk({
    super.key,
    required this.truk,
    this.onGanti,
    this.namaVendor,
  });
  final Truk truk;
  final VoidCallback? onGanti;
  final String? namaVendor;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: AppSpace.s16),
    decoration: BoxDecoration(
      color: AppColors.permukaan,
      borderRadius: AppRadius.brKartuBesar,
      border: Border.all(color: AppColors.garis),
    ),
    clipBehavior: Clip.antiAlias,
    child: Stack(
      children: [
        const Positioned.fill(
          child: ExcludeSemantics(
            child: IgnorePointer(
              child: CustomPaint(painter: _PelukisJalurLatarTruk()),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.s16,
            AppSpace.s16,
            AppSpace.s12,
            AppSpace.s16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: const BoxDecoration(
                      color: AppColors.aksenLembut,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.local_shipping_rounded,
                      color: AppColors.oranyeTombolMasuk,
                      size: 22,
                    ),
                  ),
                  if (onGanti != null)
                    FilledButton.icon(
                      onPressed: onGanti,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.gelap,
                        foregroundColor: AppColors.teksTerbalik,
                        minimumSize: const Size(0, 38),
                        tapTargetSize: MaterialTapTargetSize.padded,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.s16,
                          vertical: AppSpace.s8,
                        ),
                        shape: const StadiumBorder(),
                        textStyle: AppText.kecilTebal,
                      ),
                      icon: const Icon(Icons.swap_horiz_rounded, size: 17),
                      label: const Text('Ganti'),
                    ),
                ],
              ),
              const SizedBox(height: AppSpace.s8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: AppSpace.s4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            truk.nomor,
                            style: AppText.judulBesar.copyWith(
                              fontSize: 30,
                              height: 1.08,
                            ),
                          ),
                          if (namaVendor != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              namaVendor!,
                              style: AppText.isi.copyWith(
                                color: AppColors.teksSekunder,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                          const SizedBox(height: 4),
                          Text(truk.keterangan, style: AppText.kecil),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpace.s8),
                  const IlustrasiTruk(tinggi: 98, lebar: 144),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _PelukisJalurLatarTruk extends CustomPainter {
  const _PelukisJalurLatarTruk();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final jalur = Path()
      ..moveTo(w * 0.44, -14)
      ..lineTo(w * 0.36, h * 0.42)
      ..quadraticBezierTo(w * 0.34, h * 0.56, w * 0.48, h * 0.52)
      ..lineTo(w * 0.86, h * 0.36)
      ..quadraticBezierTo(w * 0.98, h * 0.32, w * 0.94, h * 0.50)
      ..lineTo(w * 0.72, h + 18);

    canvas.drawPath(
      jalur,
      Paint()
        ..color = AppColors.jalurDekorTruk
        ..style = PaintingStyle.stroke
        ..strokeWidth = 28
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _PelukisJalurLatarTruk oldDelegate) => false;
}

class BarisTruk extends StatelessWidget {
  const BarisTruk({
    super.key,
    required this.truk,
    required this.onTap,
    this.namaVendor,
    this.terpilih = false,
  });
  final Truk truk;
  final VoidCallback? onTap;
  final String? namaVendor;
  final bool terpilih;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpace.s12),
    child: Material(
      color: terpilih ? AppColors.p2hKartuAktif : AppColors.permukaan,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.brKartuBesar,
        side: BorderSide(
          color: terpilih ? AppColors.oranyeTombolMasuk : AppColors.garis,
          width: terpilih ? 1.4 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.s12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.s8,
                  vertical: AppSpace.s4,
                ),
                decoration: BoxDecoration(
                  color: terpilih
                      ? AppColors.permukaan
                      : AppColors.latarBeranda,
                  borderRadius: AppRadius.brInput,
                  border: Border.all(
                    color: terpilih ? AppColors.p2hGarisAktif : AppColors.garis,
                  ),
                ),
                child: const IlustrasiTruk(
                  tinggi: AppUkuran.tombol,
                  lebar: AppUkuran.thumbnailTruk,
                ),
              ),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(truk.nomor, style: AppText.nomorTruk),
                    const SizedBox(height: 2),
                    Text(truk.keterangan, style: AppText.kecil),
                    if (namaVendor != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        namaVendor!,
                        style: AppText.mikro.copyWith(
                          color: AppColors.aksenTeks,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpace.s8),
              if (terpilih)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: const BoxDecoration(
                    color: AppColors.oranyeTombolMasuk,
                    borderRadius: AppRadius.brChip,
                  ),
                  child: Text(
                    'Dipakai',
                    style: AppText.mikro.copyWith(
                      color: AppColors.teksTerbalik,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                )
              else
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: AppColors.latarBeranda,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.garis),
                  ),
                  child: const Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: AppColors.teks,
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class ChipKesiapan extends StatelessWidget {
  const ChipKesiapan({super.key, required this.siap, required this.jumlah});
  final bool siap;
  final int jumlah;
  @override
  Widget build(BuildContext context) => Center(
    widthFactor: 1,
    child: Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.s16,
        vertical: AppSpace.s8,
      ),
      decoration: BoxDecoration(
        color: siap ? AppColors.suksesLembut : AppColors.bahayaLembut,
        borderRadius: AppRadius.brChip,
      ),
      child: Text(
        siap ? '✓  HP siap · 5/5' : 'HP belum siap · $jumlah/5',
        textAlign: TextAlign.center,
        style: AppText.kecilTebal.copyWith(
          color: siap ? AppColors.sukses : AppColors.bahaya,
        ),
      ),
    ),
  );
}

class KartuStatistik extends StatelessWidget {
  const KartuStatistik({
    super.key,
    required this.label,
    required this.nilai,
    required this.ikon,
    this.warna = AppColors.aksenTeks,
    this.latarIkon = AppColors.aksenLembut,
  });
  final Color warna, latarIkon;
  final String label, nilai;
  final IconData ikon;
  @override
  Widget build(BuildContext context) => KartuInfo(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IkonBidang(ikon, warna: warna, latar: latarIkon, ringkas: true),
        const SizedBox(height: AppSpace.s8),
        Text(nilai, style: AppText.subjudulBesar),
        Text(label, style: AppText.kecil),
      ],
    ),
  );
}

class BannerPeringatan extends StatelessWidget {
  const BannerPeringatan(
    this.teks, {
    super.key,
    this.bahaya = false,
    this.aksiLabel,
    this.aksiIkon = Icons.settings_outlined,
    this.onAksi,
  });
  final String teks;
  final bool bahaya;
  final String? aksiLabel;
  final IconData aksiIkon;
  final VoidCallback? onAksi;
  @override
  Widget build(BuildContext context) => KartuInfo(
    warna: bahaya ? AppColors.bahayaLembut : AppColors.aksenLembut,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              bahaya ? Icons.warning_amber_rounded : Icons.info_outline,
              color: bahaya ? AppColors.bahaya : AppColors.aksenTeks,
            ),
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: Text(
                teks,
                style: AppText.kecil.copyWith(
                  color: bahaya ? AppColors.bahaya : AppColors.aksenTeks,
                ),
              ),
            ),
          ],
        ),
        if (aksiLabel != null && onAksi != null) ...[
          const SizedBox(height: AppSpace.s8),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: onAksi,
              style: OutlinedButton.styleFrom(
                foregroundColor: bahaya ? AppColors.bahaya : AppColors.aksenTeks,
                side: BorderSide(
                  color: bahaya ? AppColors.bahaya : AppColors.garisKuat,
                ),
                minimumSize: const Size(0, AppUkuran.targetSentuh),
                textStyle: AppText.kecilTebal,
              ),
              icon: Icon(aksiIkon, size: AppUkuran.ikonKecil),
              label: Text(aksiLabel!),
            ),
          ),
        ],
      ],
    ),
  );
}

class BannerPembaruanAplikasi extends StatelessWidget {
  const BannerPembaruanAplikasi({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final rilisBaru = s.pembaruanAplikasi;
    if (rilisBaru == null) return const SizedBox.shrink();
    final ukuran = rilisBaru.ukuran.isNotEmpty ? ' · ${rilisBaru.ukuran}' : '';
    return BannerPeringatan(
      'Pembaruan aplikasi tersedia (v${rilisBaru.versi}$ukuran). Perbarui aplikasi untuk mendapatkan fitur terbaru.',
      aksiLabel: s.kesiapanAsli ? 'Unduh APK' : null,
      aksiIkon: Icons.system_update_alt_rounded,
      onAksi: s.kesiapanAsli
          ? () async {
              final ok = await s.unduhPembaruanAplikasi();
              if (!ok && context.mounted) {
                pesan(
                  context,
                  'Gagal membuka tautan otomatis. Buka ${rilisBaru.urlUnduh} di browser.',
                );
              }
            }
          : null,
    );
  }
}

class BarisRingkasan extends StatelessWidget {
  const BarisRingkasan(this.label, this.nilai, {super.key});
  final String label, nilai;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpace.s12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Text(label, style: AppText.isi)),
        const SizedBox(width: AppSpace.s12),
        Flexible(
          child: Text(nilai, style: AppText.label, textAlign: TextAlign.end),
        ),
      ],
    ),
  );
}

class LogoMerek extends StatelessWidget {
  const LogoMerek({super.key, this.onTap});
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (final aset in ['logo_semen_tonasa.png', 'logo_sig.png'])
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16),
            child: Image.asset(
              'assets/images/$aset',
              height: AppUkuran.logo,
              width: 100,
              fit: BoxFit.contain,
              semanticLabel: aset.startsWith('logo_sig')
                  ? 'SIG'
                  : 'Semen Tonasa',
              errorBuilder: (_, e, s) => const Text('Logo'),
            ),
          ),
      ],
    ),
  );
}

Widget tombolDebug(BuildContext context) => IconButton(
  tooltip: 'Debug simulasi',
  icon: const Icon(Icons.bug_report_outlined),
  onPressed: () => buka(context, NamaRute.debug),
);
