import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/nama_rute.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_space.dart';
import '../../core/theme/app_text.dart';
import '../../core/theme/app_ukuran.dart';
import '../../core/widgets/komponen.dart';
import '../../core/widgets/visual_identitas.dart';

const _informasi = [
  (
    ikon: Icons.location_on_outlined,
    judul: 'Data yang direkam',
    ringkas: 'Lokasi & status perangkat',
    rincian:
        'Selama sesi kerja, aplikasi merekam lokasi, waktu, kecepatan, '
        'arah, akurasi GPS, dan status baterai.',
    catatan: 'Data ini digunakan untuk mengikuti perjalanan truk selama sesi.',
  ),
  (
    ikon: Icons.schedule_rounded,
    judul: 'Waktu perekaman',
    ringkas: 'Hanya selama sesi aktif',
    rincian:
        'Perekaman baru dimulai setelah Anda menekan Mulai sesi kerja '
        'dan berhenti saat Anda menyelesaikan sesi.',
    catatan:
        'Sesi berhenti otomatis pada 16 jam. Tidak ada rekaman lokasi '
        'di luar sesi kerja.',
  ),
  (
    ikon: Icons.insights_outlined,
    judul: 'Penggunaan data',
    ringkas: 'Perjalanan & perhitungan ritase',
    rincian: 'Data digunakan untuk memantau perjalanan dan menghitung ritase.',
    catatan:
        'Data perjalanan disimpan secara aman pada server operasional '
        'perusahaan sesuai ketentuan perlindungan data kerja.',
  ),
  (
    ikon: Icons.lock_outline_rounded,
    judul: 'Yang tidak direkam',
    ringkas: 'Kontak, foto & pesan pribadi',
    rincian:
        'Aplikasi tidak merekam kontak, foto, pesan, atau aktivitas '
        'pribadi lainnya.',
    catatan: 'Tidak ada rekaman lokasi di luar sesi kerja.',
  ),
];

class LayarPersetujuan extends StatefulWidget {
  const LayarPersetujuan({super.key});
  @override
  State<LayarPersetujuan> createState() => _LayarPersetujuanState();
}

class _LayarPersetujuanState extends State<LayarPersetujuan> {
  bool setuju = false;
  bool _rincianTerbuka = false;

  Future<void> _bacaRincian(int indeks) async {
    if (_rincianTerbuka) return;
    _rincianTerbuka = true;
    final item = _informasi[indeks];
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: AppColors.permukaan,
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadius.brLembarBawah,
        ),
        clipBehavior: Clip.antiAlias,
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width,
        ),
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
                      decoration: const BoxDecoration(
                        color: AppColors.aksenLembut,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        item.ikon,
                        color: AppColors.oranyeTombolMasuk,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: AppSpace.s12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'PRIVASI · ${indeks + 1} DARI ${_informasi.length}',
                            style: AppText.penanda.copyWith(
                              color: AppColors.aksenTeks,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Semantics(
                            header: true,
                            child: Text(item.judul, style: AppText.subjudul),
                          ),
                        ],
                      ),
                    ),
                    Tooltip(
                      message: 'Tutup rincian',
                      child: Material(
                        color: AppColors.latarBeranda,
                        shape: const CircleBorder(
                          side: BorderSide(color: AppColors.garis),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => Navigator.pop(lembar),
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
                const SizedBox(height: AppSpace.s16),
                Text(item.rincian, style: AppText.isiBesar),
                const SizedBox(height: AppSpace.s16),
                Container(
                  padding: const EdgeInsets.all(AppSpace.s16),
                  decoration: BoxDecoration(
                    color: AppColors.p2hKartuAktif,
                    borderRadius: AppRadius.brKartuBesar,
                    border: Border.all(color: AppColors.p2hGarisAktif),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.verified_user_rounded,
                        size: 20,
                        color: AppColors.oranyeTombolMasuk,
                      ),
                      const SizedBox(width: AppSpace.s12),
                      Expanded(child: Text(item.catatan, style: AppText.isi)),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpace.s16),
                Tombol('Mengerti', onTap: () => Navigator.pop(lembar)),
              ],
            ),
          ),
        ),
      );
    } finally {
      _rincianTerbuka = false;
    }
  }

  Future<void> _tolak() async {
    final state = AppScope.baca(context);
    final berhasil = await state.keluar();
    if (!mounted) return;
    if (berhasil) {
      buka(context, NamaRute.awal, ganti: true);
    } else if (state.pesanAkun case final pesan?) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(pesan)));
    }
  }

  Future<void> _setujui() async {
    final state = AppScope.baca(context);
    final berhasil = await state.setuju();
    if (!mounted) return;
    if (berhasil || !state.sudahMasuk) {
      buka(context, state.ruteSemestinya, ganti: true);
    } else if (state.pesanAkun case final pesan?) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(pesan)));
    }
  }

  Widget _pilihanPersetujuan({required bool menempelBawah}) => Container(
    padding: EdgeInsets.fromLTRB(
      AppSpace.layar,
      AppSpace.s12,
      AppSpace.layar,
      menempelBawah ? AppSpace.s8 : AppSpace.s12,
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
        Material(
          type: MaterialType.transparency,
          child: KotakCentang(
            nilai: setuju,
            teks:
                'Saya memahami dan menyetujui penggunaan data selama sesi kerja.',
            onChanged: (v) {
              HapticFeedback.selectionClick();
              setState(() => setuju = v);
            },
          ),
        ),
        const SizedBox(height: AppSpace.s4),
        Tombol(
          'Setuju dan lanjut',
          ikon: Icons.verified_user_rounded,
          sibuk: AppScope.of(context).akunSibuk,
          onTap: setuju && !AppScope.of(context).akunSibuk ? _setujui : null,
        ),
        const SizedBox(height: 2),
        TextButton(
          onPressed: AppScope.of(context).akunSibuk ? null : _tolak,
          style: TextButton.styleFrom(
            minimumSize: const Size(double.infinity, AppUkuran.targetSentuh),
            foregroundColor: AppColors.teksSekunder,
            shape: const StadiumBorder(),
            textStyle: AppText.label,
          ),
          child: const Text('Tidak setuju'),
        ),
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
        title: const Text('Persetujuan'),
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
            final pilihanTetap =
                batas.maxHeight >= 600 &&
                MediaQuery.textScalerOf(context).scale(15) <= 19.5;
            return Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.layar,
                      AppSpace.s8,
                      AppSpace.layar,
                      AppSpace.s16,
                    ),
                    children: [
                      const BannerPembaruanAplikasi(),
                      const _HeaderPrivasi(),
                      const SizedBox(height: AppSpace.s16),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'RINCIAN PENGGUNAAN DATA',
                              style: AppText.penanda.copyWith(
                                color: AppColors.aksenTeks,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.p2hKartuAktif,
                              borderRadius: AppRadius.brChip,
                              border: Border.all(
                                color: AppColors.p2hGarisAktif,
                              ),
                            ),
                            child: Text(
                              '${_informasi.length} poin',
                              style: AppText.mikro.copyWith(
                                color: AppColors.aksenTeks,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpace.s8),
                      for (var i = 0; i < _informasi.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _KartuPrivasi(
                            indeks: i,
                            onTap: () => _bacaRincian(i),
                          ),
                        ),
                      if (s.loginDemo) ...[
                        const SizedBox(height: AppSpace.s8),
                        const IndikatorDemo(),
                      ],
                      if (!pilihanTetap) ...[
                        const SizedBox(height: AppSpace.s12),
                        _pilihanPersetujuan(menempelBawah: false),
                      ],
                    ],
                  ),
                ),
                if (pilihanTetap) _pilihanPersetujuan(menempelBawah: true),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _HeaderPrivasi extends StatelessWidget {
  const _HeaderPrivasi();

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
              decoration: const BoxDecoration(
                color: AppColors.aksenLembut,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.verified_user_rounded,
                color: AppColors.oranyeTombolMasuk,
                size: 23,
              ),
            ),
            const SizedBox(width: AppSpace.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'PERLINDUNGAN DATA KERJA',
                    style: AppText.penanda.copyWith(
                      color: AppColors.aksenTeks,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Semantics(
                    header: true,
                    child: Text(
                      'Privasi Anda penting',
                      style: AppText.subjudul,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.s12),
        Text(
          'Kenali penggunaan data lokasi operasional Anda. Ketuk masing-masing kartu di bawah untuk membaca rinciannya.',
          style: AppText.kecil.copyWith(height: 1.4),
        ),
      ],
    ),
  );
}

class _KartuPrivasi extends StatelessWidget {
  const _KartuPrivasi({required this.indeks, required this.onTap});
  final int indeks;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final item = _informasi[indeks];
    return Semantics(
      button: true,
      hint: 'Buka rincian ${item.judul.toLowerCase()}',
      child: Material(
        color: AppColors.permukaan,
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadius.brKartuBesar,
          side: BorderSide(color: AppColors.garis),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.s16,
              vertical: 13,
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(
                    color: AppColors.aksenLembut,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    item.ikon,
                    color: AppColors.oranyeTombolMasuk,
                    size: 20,
                  ),
                ),
                const SizedBox(width: AppSpace.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.judul, style: AppText.label),
                      const SizedBox(height: 2),
                      Text(item.ringkas, style: AppText.kecil),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpace.s8),
                Container(
                  width: 28,
                  height: 28,
                  decoration: const BoxDecoration(
                    color: AppColors.latarBeranda,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: AppColors.teksSekunder,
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
