import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/nama_rute.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_space.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/komponen.dart';
import '../../core/widgets/visual_identitas.dart';
import '../../data/models/pengaturan_hp.dart';

IconData _ikonPengaturan(PengaturanHp p) => switch (p) {
  PengaturanHp.izinLokasi => Icons.location_on_outlined,
  PengaturanHp.notifikasi => Icons.notifications_none_rounded,
  PengaturanHp.optimasiBaterai => Icons.battery_charging_full_rounded,
  PengaturanHp.mulaiOtomatis => Icons.autorenew_rounded,
  PengaturanHp.gps => Icons.gps_fixed_rounded,
};

class LayarKesiapan extends StatelessWidget {
  const LayarKesiapan({super.key});

  Future<void> _atur(BuildContext context, PengaturanHp p) async {
    final state = AppScope.baca(context);
    final sudahSiap = state.siap(p);
    final asli = state.kesiapanAsli;
    final web = kIsWeb;
    final ios = web
        ? state.webPerangkatIos
        : defaultTargetPlatform == TargetPlatform.iOS;
    final hasil = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.permukaan,
      shape: const RoundedRectangleBorder(
        borderRadius: AppRadius.brLembarBawah,
      ),
      clipBehavior: Clip.antiAlias,
      constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width),
      sheetAnimationStyle: AnimationStyle(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 280),
        reverseDuration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 210),
      ),
      builder: (lembar) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.layar,
            AppSpace.s12,
            AppSpace.layar,
            AppSpace.s24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 48,
                  height: 5,
                  decoration: const BoxDecoration(
                    color: AppColors.garisKuat,
                    borderRadius: AppRadius.brChip,
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.s16),
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: sudahSiap
                          ? AppColors.suksesLembut
                          : AppColors.aksenLembut,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _ikonPengaturan(p),
                      color: sudahSiap
                          ? AppColors.sukses
                          : AppColors.oranyeTombolMasuk,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: AppSpace.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          web
                              ? (ios
                                    ? 'IZIN SAFARI IPHONE'
                                    : 'IZIN BROWSER WEB')
                              : (ios
                                    ? 'IZIN PERANGKAT IPHONE'
                                    : 'IZIN & PENGATURAN HP'),
                          style: AppText.penanda.copyWith(
                            color: AppColors.aksenTeks,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Semantics(
                          header: true,
                          child: Text(p.judul, style: AppText.subjudul),
                        ),
                      ],
                    ),
                  ),
                  Tooltip(
                    message: 'Tutup pengaturan',
                    child: Material(
                      color: AppColors.latarBeranda,
                      shape: const CircleBorder(
                        side: BorderSide(color: AppColors.garis),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => Navigator.pop(lembar, false),
                        child: const SizedBox.square(
                          dimension: 36,
                          child: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: AppColors.teks,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.s12),
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: sudahSiap
                        ? AppColors.suksesLembut
                        : AppColors.bahayaLembut,
                    borderRadius: AppRadius.brChip,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        sudahSiap
                            ? Icons.check_circle_rounded
                            : Icons.info_outline_rounded,
                        size: 15,
                        color: sudahSiap ? AppColors.sukses : AppColors.bahaya,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          sudahSiap ? p.saatSiap : p.saatBelum,
                          style: AppText.kecilTebal.copyWith(
                            color: sudahSiap
                                ? AppColors.sukses
                                : AppColors.bahaya,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.s16),
              Text('Cara mengatur', style: AppText.label),
              const SizedBox(height: AppSpace.s8),
              Container(
                padding: const EdgeInsets.all(AppSpace.s16),
                decoration: BoxDecoration(
                  color: AppColors.p2hKartuAktif,
                  borderRadius: AppRadius.brKartuBesar,
                  border: Border.all(color: AppColors.p2hGarisAktif),
                ),
                child: Text(
                  web
                      ? (ios
                            ? 'Ketuk tombol "Atur sekarang" di bawah, lalu pilih "Izinkan" (Allow) saat Safari meminta akses Lokasi GPS. Pastikan juga Layanan Lokasi iPhone menyala.'
                            : 'Ketuk tombol "Atur sekarang" di bawah, lalu pilih "Izinkan" (Allow) saat browser meminta akses Lokasi GPS.')
                      : p.langkahUntuk(ios: ios),
                  style: AppText.isi.copyWith(height: 1.45),
                ),
              ),
              const SizedBox(height: AppSpace.s12),
              Text(
                asli
                    ? (web
                          ? 'Izin lokasi diperlukan agar rute truk dan ritase terekam akurat selama sesi aktif.'
                          : ios
                          ? 'Ketuk tombol di bawah untuk meminta izin sistem atau membuka Pengaturan iPhone.'
                          : 'Ketuk tombol di bawah untuk meminta izin sistem atau membuka Pengaturan Android.')
                    : 'Ini simulasi. Tombol di bawah tidak mengubah izin atau pengaturan HP Anda.',
                style: AppText.kecil,
              ),
              if (!web && !ios && p == PengaturanHp.mulaiOtomatis) ...[
                const SizedBox(height: AppSpace.s8),
                Text(
                  'Letak menu Mulai otomatis dapat berbeda menurut merek HP.',
                  style: AppText.kecil,
                ),
              ],
              const SizedBox(height: AppSpace.s16),
              Tombol(
                sudahSiap
                    ? 'Tutup'
                    : asli
                    ? (!web && !ios && p == PengaturanHp.mulaiOtomatis
                          ? 'Buka pengaturan & konfirmasi'
                          : 'Atur sekarang')
                    : 'Simulasikan sudah diatur',
                ikon: sudahSiap ? null : Icons.tune_rounded,
                onTap: () => Navigator.pop(lembar, !sudahSiap),
              ),
            ],
          ),
        ),
      ),
    );
    if (context.mounted && hasil == true) {
      await AppScope.baca(context).tandaiSiap(p);
    }
  }

  Widget _tombolLanjut(
    BuildContext context, {
    required bool siap,
    required bool adaTruk,
    required bool menempelBawah,
  }) => Container(
    padding: EdgeInsets.fromLTRB(
      AppSpace.layar,
      AppSpace.s12,
      AppSpace.layar,
      menempelBawah ? AppSpace.s16 : AppSpace.s12,
    ),
    decoration: BoxDecoration(
      color: AppColors.permukaan,
      borderRadius: menempelBawah ? null : AppRadius.brKartuBesar,
      border: menempelBawah
          ? const Border(top: BorderSide(color: AppColors.garis))
          : Border.all(color: AppColors.garis),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Tombol(
          'Lanjut',
          ikon: Icons.arrow_forward_rounded,
          onTap: siap
              ? () => buka(
                  context,
                  adaTruk ? NamaRute.beranda : NamaRute.pilihTruk,
                  ganti: true,
                )
              : null,
        ),
        if (!siap) ...[
          const SizedBox(height: AppSpace.s8),
          Text(
            'Lengkapi kelima izin perangkat untuk melanjutkan.',
            textAlign: TextAlign.center,
            style: AppText.mikro,
          ),
        ],
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return Scaffold(
      backgroundColor: AppColors.latarBeranda,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: s.truk != null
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
                        onTap: () =>
                            buka(context, NamaRute.beranda, ganti: true),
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
        title: const Text('Kesiapan HP'),
        actions: [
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
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, batas) {
            final tombolTetap =
                batas.maxHeight >= 580 &&
                MediaQuery.textScalerOf(context).scale(15) <= 19.5;
            return Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.layar,
                      AppSpace.s8,
                      AppSpace.layar,
                      AppSpace.s20,
                    ),
                    children: [
                      if (s.pembaruanAplikasi != null)
                        const BannerPembaruanAplikasi(),
                      _HeaderKesiapan(
                        jumlahSiap: s.jumlahSiap,
                        jumlahTotal: s.jumlahPengaturan,
                        semuaSiap: s.semuaSiap,
                      ),
                      if (s.opsiPengembangAktif) ...[
                        const SizedBox(height: AppSpace.s12),
                        BannerPeringatan(
                          'Fitur Opsi Pengembang sedang aktif di HP ini. Matikan Opsi Pengembang untuk mencegah penggunaan lokasi palsu selama shift.',
                          bahaya: true,
                          aksiLabel: s.kesiapanAsli
                              ? 'Buka Opsi Pengembang'
                              : null,
                          onAksi: s.kesiapanAsli
                              ? () => s.bukaPengaturanOpsiPengembang()
                              : null,
                        ),
                      ],
                      const SizedBox(height: AppSpace.s16),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: AppSpace.s8,
                        runSpacing: 4,
                        children: [
                          Text(
                            'DAFTAR IZIN PERANGKAT',
                            style: AppText.penanda.copyWith(
                              color: AppColors.aksenTeks,
                            ),
                          ),
                          Text(
                            'Ketuk kartu untuk mengatur',
                            style: AppText.mikro,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpace.s8),
                      LayoutBuilder(
                        builder: (context, lebar) {
                          final sempit =
                              lebar.maxWidth < 290 ||
                              MediaQuery.textScalerOf(context).scale(15) > 21;
                          final lebarKartu = sempit
                              ? lebar.maxWidth
                              : (lebar.maxWidth - 10) / 2;
                          return Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              for (final p in PengaturanHp.values)
                                SizedBox(
                                  width: p == PengaturanHp.gps
                                      ? lebar.maxWidth
                                      : lebarKartu,
                                  child: _KartuPengaturan(
                                    pengaturan: p,
                                    siap: s.siap(p),
                                    lebarPenuh: p == PengaturanHp.gps || sempit,
                                    onTap: () => _atur(context, p),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                      if (!s.kesiapanAsli) ...[
                        const SizedBox(height: AppSpace.s16),
                        const IndikatorDemo(),
                      ],
                      if (!tombolTetap) ...[
                        const SizedBox(height: AppSpace.s16),
                        _tombolLanjut(
                          context,
                          siap: s.semuaSiap,
                          adaTruk: s.truk != null,
                          menempelBawah: false,
                        ),
                      ],
                    ],
                  ),
                ),
                if (tombolTetap)
                  _tombolLanjut(
                    context,
                    siap: s.semuaSiap,
                    adaTruk: s.truk != null,
                    menempelBawah: true,
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _HeaderKesiapan extends StatelessWidget {
  const _HeaderKesiapan({
    required this.jumlahSiap,
    required this.jumlahTotal,
    required this.semuaSiap,
  });

  final int jumlahSiap;
  final int jumlahTotal;
  final bool semuaSiap;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpace.s16),
    decoration: BoxDecoration(
      color: AppColors.permukaan,
      borderRadius: AppRadius.brKartuBesar,
      border: Border.all(color: AppColors.garis),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: semuaSiap
                    ? AppColors.suksesLembut
                    : AppColors.aksenLembut,
                shape: BoxShape.circle,
              ),
              child: Icon(
                semuaSiap
                    ? Icons.verified_user_rounded
                    : Icons.phonelink_setup_rounded,
                color: semuaSiap
                    ? AppColors.sukses
                    : AppColors.oranyeTombolMasuk,
                size: 23,
              ),
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'KESIAPAN PERANGKAT',
                    style: AppText.penanda.copyWith(
                      color: AppColors.aksenTeks,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Semantics(
                    header: true,
                    child: Text('Siapkan HP Anda', style: AppText.subjudul),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: semuaSiap
                    ? AppColors.suksesLembut
                    : AppColors.p2hKartuAktif,
                borderRadius: AppRadius.brChip,
                border: Border.all(
                  color: semuaSiap
                      ? AppColors.suksesLembut
                      : AppColors.p2hGarisAktif,
                ),
              ),
              child: Text(
                '$jumlahSiap/$jumlahTotal siap',
                style: AppText.kecilTebal.copyWith(
                  color: semuaSiap ? AppColors.sukses : AppColors.aksenTeks,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.s12),
        Text(
          'Pastikan seluruh izin perangkat aktif agar perekaman rute GPS tetap berjalan stabil meski layar terkunci.',
          style: AppText.kecil.copyWith(height: 1.4),
        ),
        const SizedBox(height: AppSpace.s12),
        ClipRRect(
          borderRadius: AppRadius.brChip,
          child: LinearProgressIndicator(
            minHeight: 8,
            value: jumlahTotal == 0 ? 0 : jumlahSiap / jumlahTotal,
            backgroundColor: AppColors.latarBeranda,
            color: semuaSiap ? AppColors.sukses : AppColors.oranyeTombolMasuk,
          ),
        ),
      ],
    ),
  );
}

class _KartuPengaturan extends StatelessWidget {
  const _KartuPengaturan({
    required this.pengaturan,
    required this.siap,
    required this.lebarPenuh,
    required this.onTap,
  });
  final PengaturanHp pengaturan;
  final bool siap, lebarPenuh;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '${pengaturan.judul}, ${siap ? 'siap' : 'perlu diatur'}',
    child: Material(
      color: AppColors.permukaan,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.brKartuBesar,
        side: BorderSide(
          color: siap ? AppColors.garis : AppColors.p2hGarisAktif,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: lebarPenuh
              ? Row(
                  children: [
                    _ikon(),
                    const SizedBox(width: AppSpace.s12),
                    Expanded(child: _label()),
                    const SizedBox(width: AppSpace.s8),
                    _panah(),
                  ],
                )
              : ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 118),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppSpace.s8,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [_ikon(), _panah()],
                      ),
                      _label(),
                    ],
                  ),
                ),
        ),
      ),
    ),
  );

  Widget _ikon() => Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(
      color: siap ? AppColors.suksesLembut : AppColors.aksenLembut,
      shape: BoxShape.circle,
    ),
    child: Icon(
      _ikonPengaturan(pengaturan),
      size: 20,
      color: siap ? AppColors.sukses : AppColors.oranyeTombolMasuk,
    ),
  );

  Widget _panah() => Container(
    width: 26,
    height: 26,
    decoration: BoxDecoration(
      color: siap ? AppColors.suksesLembut : AppColors.latarBeranda,
      shape: BoxShape.circle,
    ),
    child: Icon(
      siap ? Icons.check_rounded : Icons.chevron_right_rounded,
      size: 16,
      color: siap ? AppColors.sukses : AppColors.teksSekunder,
    ),
  );

  Widget _label() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        pengaturan.judul,
        style: AppText.label,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      const SizedBox(height: 3),
      Text(
        siap ? 'Siap' : 'Perlu diatur',
        style: AppText.kecilTebal.copyWith(
          color: siap ? AppColors.sukses : AppColors.oranyeTombolMasuk,
        ),
      ),
    ],
  );
}
