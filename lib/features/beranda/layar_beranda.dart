import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/nama_rute.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_space.dart';
import '../../core/theme/app_text.dart';
import '../../core/theme/app_ukuran.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/komponen.dart';
import '../../data/services/akun_sopir_api.dart';
import '../../state/app_state.dart';

class LayarBeranda extends StatefulWidget {
  const LayarBeranda({super.key});

  @override
  State<LayarBeranda> createState() => _LayarBerandaState();
}

class _LayarBerandaState extends State<LayarBeranda> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(AppScope.baca(context).segarkanCuacaRute());
      }
    });
  }

  Future<void> _konfirmasiKeluar(BuildContext context) async {
    final state = AppScope.baca(context);
    final ya = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Yakin ingin keluar?'),
        content: const Text(
          'Anda perlu memasukkan nomor HP dan PIN untuk masuk kembali.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Ya, keluar'),
          ),
        ],
      ),
    );
    if (ya != true || !context.mounted) return;
    final berhasil = await state.keluar();
    if (!context.mounted) return;
    if (berhasil) {
      buka(context, NamaRute.masuk, ganti: true);
    } else if (state.pesanAkun case final teks?) {
      pesan(context, teks);
    }
  }

  Future<void> _tekanMulai(BuildContext context) async {
    final s = AppScope.baca(context);
    var p2hLayak = false;
    if (!s.loginDemo) {
      final lanjut = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: AppColors.permukaan,
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadius.brLembarBawah,
        ),
        builder: (_) => _SheetCeklisP2h(nomorTruk: s.truk?.nomor ?? ''),
      );
      if (lanjut != true || !context.mounted) return;
      p2hLayak = true;
    }
    final ok = await s.mulaiSesi(p2hLayak: p2hLayak);
    if (!context.mounted) return;
    if (ok) {
      buka(context, NamaRute.sesi, ganti: true);
    } else if (!s.sudahMasuk || !s.sudahSetuju || s.truk == null) {
      buka(context, s.ruteSemestinya, ganti: true);
    } else {
      pesan(
        context,
        s.pesanAkun ?? 'Sesi belum dapat dimulai. Periksa kesiapan HP.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final adaRingkasan = s.ringkasanTerakhir != null;
    final bolehTekanMulai = s.bolehMulai;
    return Layar(
      logo: true,
      tampilkanIndikatorDemo: false,
      padding: const EdgeInsets.fromLTRB(
        AppSpace.s20,
        AppSpace.s12,
        AppSpace.s20,
        AppSpace.s24,
      ),
      aksiSetelahLogo: Padding(
        padding: const EdgeInsets.only(right: AppSpace.s8),
        child: IconButton(
          tooltip: 'Profil',
          onPressed: s.akunSibuk ? null : () => buka(context, NamaRute.profil),
          icon: CircleAvatar(
            radius: 16,
            backgroundColor: AppColors.aksenLembut,
            foregroundColor: AppColors.aksenTeks,
            foregroundImage: s.supir!.fotoProfil == null
                ? null
                : MemoryImage(s.supir!.fotoProfil!),
            child: const Icon(Icons.person_outline_rounded, size: 20),
          ),
        ),
      ),
      aksiKiri: TextButton.icon(
        onPressed: s.akunSibuk ? null : () => _konfirmasiKeluar(context),
        style: TextButton.styleFrom(
          foregroundColor: AppColors.aksenTeks,
          minimumSize: const Size(0, AppUkuran.targetSentuh),
        ),
        icon: const Icon(Icons.logout_rounded, size: AppUkuran.ikonKecil),
        label: const Text('Keluar'),
      ),
      children: [
        const BannerPembaruanAplikasi(),
        _KartuHeroSopirCuaca(
          namaSopir: s.supir!.nama,
          namaVendor: s.supir!.vendor.namaSingkat,
          cuaca: s.cuacaRute,
          sedangMuat: s.sedangMuatCuaca,
          bisaSegarkan: !s.loginDemo && s.kesiapanAsli,
          onSegarkan: () => s.segarkanCuacaRute(paksa: true),
        ),
        const SizedBox(height: AppSpace.s12),
        KartuTruk(
          truk: s.truk!,
          namaVendor: s.supir!.vendor.namaSingkat,
          onGanti: () => buka(context, NamaRute.pilihTruk),
        ),
        if (s.pelacakanTersedia) ...[
          Row(
            mainAxisAlignment: adaRingkasan
                ? MainAxisAlignment.spaceBetween
                : MainAxisAlignment.center,
            children: [
              Flexible(
                flex: 5,
                child: ChipKesiapan(siap: s.semuaSiap, jumlah: s.jumlahSiap),
              ),
              if (adaRingkasan) ...[
                const SizedBox(width: AppSpace.s8),
                Flexible(
                  flex: 6,
                  child: TextButton(
                    onPressed: () => buka(context, NamaRute.riwayat),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.aksenTeks,
                      minimumSize: const Size(0, AppUkuran.targetSentuh),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.s8,
                      ),
                      textStyle: AppText.kecilTebal,
                    ),
                    child: const Text('Riwayat sesi', textAlign: TextAlign.end),
                  ),
                ),
              ],
            ],
          ),
          if (!s.semuaSiap)
            Tombol(
              'Periksa kesiapan HP',
              sekunder: true,
              onTap: () => buka(context, NamaRute.kesiapan),
            ),
          if (s.opsiPengembangAktif) ...[
            const SizedBox(height: AppSpace.s12),
            BannerPeringatan(
              'Fitur Opsi Pengembang sedang aktif di HP ini. Matikan Opsi Pengembang sebelum memulai sesi kerja.',
              bahaya: true,
              aksiLabel: s.kesiapanAsli ? 'Buka Opsi Pengembang' : null,
              onAksi: s.kesiapanAsli
                  ? () => s.bukaPengaturanOpsiPengembang()
                  : null,
            ),
          ],
          const SizedBox(height: AppSpace.s8),
          _KartuCapaianHarian(rekap: s.rekapHariIni()),
        ] else
          const BannerPeringatan(
            'Pelacakan lokasi operasional hanya tersedia pada aplikasi Android. Akun dan penugasan nomor lambung Anda tetap aktif.',
          ),
        const SizedBox(height: AppSpace.s20),
        Center(
          child: Container(
            width: AppUkuran.tombolMulai,
            height: AppUkuran.tombolMulai,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.aksenLembut,
                width: AppUkuran.cincinMulai,
              ),
              boxShadow: bolehTekanMulai
                  ? [
                      BoxShadow(
                        color: AppColors.aksen.withValues(alpha: 0.28),
                        blurRadius: 22,
                        offset: const Offset(0, 8),
                      ),
                    ]
                  : null,
            ),
            child: FilledButton(
              style: FilledButton.styleFrom(
                shape: const CircleBorder(),
                padding: const EdgeInsets.all(AppSpace.s12),
                backgroundColor: AppColors.aksen,
                foregroundColor: AppColors.teks,
                disabledBackgroundColor: AppColors.nonaktif,
                disabledForegroundColor: AppColors.teksNonaktif,
              ),
              onPressed: bolehTekanMulai ? () => _tekanMulai(context) : null,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.play_arrow_rounded,
                      size: AppUkuran.ikonBesar,
                    ),
                    Text(
                      s.sibuk ? 'Memulai…' : 'Mulai',
                      style: AppText.subjudulBesar,
                      textAlign: TextAlign.center,
                    ),
                    Text(
                      'sesi kerja',
                      style: AppText.kecilTebal,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpace.s16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.shield_outlined,
              size: AppUkuran.ikonKecil,
              color: AppColors.teksSekunder,
            ),
            const SizedBox(width: AppSpace.s8),
            Flexible(
              child: Text(
                'Lokasi hanya direkam selama sesi aktif.',
                textAlign: TextAlign.center,
                style: AppText.kecil,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.s16),
        if (s.loginDemo && s.pendingLama > 0)
          BannerPeringatan(
            '${s.pendingLama} titik sesi sebelumnya belum terkirim. Antrean tetap tersimpan selama demo ini terbuka.',
          ),
        if (!s.loginDemo &&
            (s.adaPenutupanBelumTerkonfirmasi || s.pendingLama > 0)) ...[
          BannerPeringatan(
            s.adaPenutupanBelumTerkonfirmasi
                ? 'Penutupan shift sebelumnya masih menunggu jaringan (${s.pendingLama} titik tersisa). Data akan disinkronkan otomatis saat online.'
                : '${s.pendingLama} titik lokasi dari sesi sebelumnya sedang menunggu sinkronisasi ke server.',
          ),
          Tombol(
            'Sinkronkan sekarang',
            sekunder: true,
            sibuk: s.sedangSinkronisasi,
            onTap: () => s.kirimSekarang(),
          ),
        ],
        if (s.pesanAkun case final teksPesan?) BannerPeringatan(teksPesan),
      ],
    );
  }
}

class _KartuHeroSopirCuaca extends StatelessWidget {
  const _KartuHeroSopirCuaca({
    required this.namaSopir,
    required this.namaVendor,
    required this.cuaca,
    required this.sedangMuat,
    required this.bisaSegarkan,
    required this.onSegarkan,
  });

  final String namaSopir;
  final String namaVendor;
  final InfoCuacaRute? cuaca;
  final bool sedangMuat;
  final bool bisaSegarkan;
  final VoidCallback onSegarkan;

  static String _sapaanWita() {
    final jamWita = DateTime.now().toUtc().add(const Duration(hours: 8)).hour;
    if (jamWita >= 4 && jamWita < 11) return 'SELAMAT PAGI';
    if (jamWita >= 11 && jamWita < 15) return 'SELAMAT SIANG';
    if (jamWita >= 15 && jamWita < 19) return 'SELAMAT SORE';
    return 'SELAMAT MALAM';
  }

  static (IconData, Color) _ikonDanWarna(String kategori, String tingkat) {
    if (kategori == 'petir') {
      return (Icons.thunderstorm_rounded, AppColors.cuacaBahaya);
    }
    if (kategori == 'hujan' ||
        kategori == 'hujan_lebat' ||
        kategori == 'gerimis') {
      return (
        Icons.water_drop_rounded,
        tingkat == 'bahaya' ? AppColors.cuacaBahaya : AppColors.cuacaHujan,
      );
    }
    if (kategori == 'cerah') {
      return (Icons.wb_sunny_rounded, AppColors.cuacaCerah);
    }
    return (Icons.wb_cloudy_rounded, AppColors.cuacaCerah);
  }

  @override
  Widget build(BuildContext context) {
    final infoCuaca = cuaca;
    return Container(
      padding: const EdgeInsets.all(AppSpace.s16),
      decoration: const BoxDecoration(
        borderRadius: AppRadius.brKartu,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.unguBrandTerang,
            AppColors.unguBrand,
            AppColors.unguBrandTua,
          ],
          stops: [0, 0.55, 1],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${_sapaanWita()} · WITA',
                  style: AppText.penanda.copyWith(
                    color: AppColors.teksTerbalikSekunder,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.s8,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: AppColors.heroKaca,
                  borderRadius: AppRadius.brChip,
                  border: Border.all(color: AppColors.heroGaris),
                ),
                child: Text(
                  namaVendor,
                  style: AppText.mikro.copyWith(
                    color: AppColors.teksTerbalik,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.s4),
          Text(
            'Halo, $namaSopir',
            style: AppText.subjudulBesar.copyWith(
              color: AppColors.teksTerbalik,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Siap untuk perjalanan hari ini?',
            style: AppText.kecil.copyWith(
              color: AppColors.teksTerbalikSekunder,
            ),
          ),
          const SizedBox(height: AppSpace.s12),
          Container(
            padding: const EdgeInsets.all(AppSpace.s12),
            decoration: BoxDecoration(
              color: AppColors.heroKaca,
              borderRadius: AppRadius.brInput,
              border: Border.all(color: AppColors.heroGaris),
            ),
            child: infoCuaca != null
                ? _IsiCuacaRute(
                    cuaca: infoCuaca,
                    sedangMuat: sedangMuat,
                    bisaSegarkan: bisaSegarkan,
                    onSegarkan: onSegarkan,
                    ikonDanWarna: _ikonDanWarna,
                  )
                : Row(
                    children: [
                      const Icon(
                        Icons.wb_cloudy_outlined,
                        size: AppUkuran.ikonKecil,
                        color: AppColors.cuacaCerah,
                      ),
                      const SizedBox(width: AppSpace.s8),
                      Expanded(
                        child: Text(
                          sedangMuat
                              ? 'Memuat cuaca rute Tambang – Biringkassi…'
                              : 'Cuaca koridor rute siap dimuat saat online.',
                          style: AppText.mikro.copyWith(
                            color: AppColors.teksTerbalik,
                          ),
                        ),
                      ),
                      if (bisaSegarkan && !sedangMuat)
                        InkWell(
                          onTap: onSegarkan,
                          borderRadius: AppRadius.brChip,
                          child: const Padding(
                            padding: EdgeInsets.all(4),
                            child: Icon(
                              Icons.refresh_rounded,
                              size: AppUkuran.ikonKecil,
                              color: AppColors.teksTerbalik,
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _IsiCuacaRute extends StatelessWidget {
  const _IsiCuacaRute({
    required this.cuaca,
    required this.sedangMuat,
    required this.bisaSegarkan,
    required this.onSegarkan,
    required this.ikonDanWarna,
  });

  final InfoCuacaRute cuaca;
  final bool sedangMuat;
  final bool bisaSegarkan;
  final VoidCallback onSegarkan;
  final (IconData, Color) Function(String kategori, String tingkat)
      ikonDanWarna;

  @override
  Widget build(BuildContext context) {
    final (ikonMuat, warnaMuat) = ikonDanWarna(
      cuaca.muat.kategori,
      cuaca.tingkat,
    );
    final (ikonBongkar, warnaBongkar) = ikonDanWarna(
      cuaca.bongkar.kategori,
      cuaca.tingkat,
    );
    final peluangMaks = cuaca.muat.peluangHujan > cuaca.bongkar.peluangHujan
        ? cuaca.muat.peluangHujan
        : cuaca.bongkar.peluangHujan;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _TitikCuacaMini(
                label: 'MUAT · TAMBANG',
                suhuKondisi: '${cuaca.muat.suhuC}°C · ${cuaca.muat.kondisi}',
                ikon: ikonMuat,
                warnaIkon: warnaMuat,
              ),
            ),
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: _TitikCuacaMini(
                label: 'BONGKAR · DERMAGA',
                suhuKondisi:
                    '${cuaca.bongkar.suhuC}°C · ${cuaca.bongkar.kondisi}',
                ikon: ikonBongkar,
                warnaIkon: warnaBongkar,
              ),
            ),
            if (bisaSegarkan)
              Semantics(
                button: true,
                label: 'Segarkan cuaca rute',
                child: InkWell(
                  onTap: sedangMuat ? null : onSegarkan,
                  borderRadius: AppRadius.brChip,
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      Icons.refresh_rounded,
                      size: AppUkuran.ikonKecil,
                      color: sedangMuat
                          ? AppColors.teksTerbalikSekunder
                          : AppColors.teksTerbalik,
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (cuaca.pesanK3.isNotEmpty) ...[
          const SizedBox(height: AppSpace.s8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                cuaca.tingkat == 'bahaya' || cuaca.tingkat == 'waspada'
                    ? Icons.warning_amber_rounded
                    : Icons.verified_user_outlined,
                size: 15,
                color: cuaca.tingkat == 'bahaya'
                    ? AppColors.cuacaBahaya
                    : cuaca.tingkat == 'waspada'
                    ? AppColors.cuacaCerah
                    : AppColors.suksesTerang,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  peluangMaks >= 40
                      ? 'Peluang hujan $peluangMaks% · ${cuaca.pesanK3}'
                      : cuaca.pesanK3,
                  style: AppText.mikro.copyWith(color: AppColors.teksTerbalik),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _TitikCuacaMini extends StatelessWidget {
  const _TitikCuacaMini({
    required this.label,
    required this.suhuKondisi,
    required this.ikon,
    required this.warnaIkon,
  });

  final String label;
  final String suhuKondisi;
  final IconData ikon;
  final Color warnaIkon;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppText.mikro.copyWith(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.4,
          color: AppColors.teksTerbalikSekunder,
        ),
      ),
      const SizedBox(height: 2),
      Row(
        children: [
          Icon(ikon, size: 16, color: warnaIkon),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              suhuKondisi,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.kecilTebal.copyWith(color: AppColors.teksTerbalik),
            ),
          ),
        ],
      ),
    ],
  );
}

class _KartuCapaianHarian extends StatelessWidget {
  const _KartuCapaianHarian({required this.rekap});
  final RekapHarianSopir rekap;

  static String _formatJamKerja(Duration durasi) {
    final totalMenit = durasi.inMinutes < 0 ? 0 : durasi.inMinutes;
    final jam = totalMenit ~/ 60;
    final menit = totalMenit % 60;
    if (jam == 0) return '$menit mnt';
    return '$jam j ${menit.toString().padLeft(2, '0')} m';
  }

  @override
  Widget build(BuildContext context) {
    final tonBulat = rekap.estimasiTon == rekap.estimasiTon.round();
    final teksTon = formatAngka(rekap.estimasiTon, desimal: tonBulat ? 0 : 1);
    return Container(
      padding: const EdgeInsets.all(AppSpace.s12),
      decoration: BoxDecoration(
        color: AppColors.permukaan,
        borderRadius: AppRadius.brKartu,
        border: Border.all(color: AppColors.garis),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.fact_check_outlined,
                size: AppUkuran.ikonKecil,
                color: AppColors.aksenTeks,
              ),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: Text('CAPAIAN HARI INI (WITA)', style: AppText.penanda),
              ),
              if (rekap.jumlahSesi > 0)
                Text('${rekap.jumlahSesi} sesi', style: AppText.mikro),
            ],
          ),
          const SizedBox(height: AppSpace.s8),
          Row(
            children: [
              Expanded(
                child: _KolomCapaian(
                  ikon: Icons.repeat_rounded,
                  nilai: '${rekap.totalRitase} ret',
                  label: 'Ritase',
                ),
              ),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: _KolomCapaian(
                  ikon: Icons.scale_outlined,
                  nilai: '$teksTon ton',
                  label: 'Muatan',
                ),
              ),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: _KolomCapaian(
                  ikon: Icons.schedule_rounded,
                  nilai: _formatJamKerja(rekap.totalDurasi),
                  label: 'Durasi kerja',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _KolomCapaian extends StatelessWidget {
  const _KolomCapaian({
    required this.ikon,
    required this.nilai,
    required this.label,
  });
  final IconData ikon;
  final String nilai;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpace.s8,
      vertical: AppSpace.s8,
    ),
    decoration: const BoxDecoration(
      color: AppColors.latar,
      borderRadius: AppRadius.brKecil,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(nilai, style: AppText.label),
        ),
        const SizedBox(height: 2),
        Row(
          children: [
            Icon(ikon, size: 12, color: AppColors.aksenTeks),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.mikro,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _SheetCeklisP2h extends StatefulWidget {
  const _SheetCeklisP2h({required this.nomorTruk});
  final String nomorTruk;

  @override
  State<_SheetCeklisP2h> createState() => _SheetCeklisP2hState();
}

class _SheetCeklisP2hState extends State<_SheetCeklisP2h> {
  static const _poinP2h = [
    'Rem utama, rem tangan & kemudi berfungsi baik',
    'Tekanan ban & baut roda aman',
    'Lampu utama, sein & klakson menyala',
    'Bak dump & terpal penutup clinker siap',
  ];

  final List<bool> _centang = [true, true, true, true];

  bool get _semuaAman => _centang.every((v) => v);

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.layar,
        AppSpace.s16,
        AppSpace.layar,
        AppSpace.s24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: const BoxDecoration(
                color: AppColors.garisKuat,
                borderRadius: AppRadius.brChip,
              ),
            ),
          ),
          const SizedBox(height: AppSpace.s16),
          Text(
            widget.nomorTruk.isEmpty
                ? 'Cek Kesiapan Unit (P2H)'
                : 'Cek Kesiapan Unit · ${widget.nomorTruk}',
            style: AppText.subjudul,
          ),
          const SizedBox(height: AppSpace.s4),
          Text(
            'Pastikan 4 poin keselamatan K3 berikut layak sebelum memulai perjalanan:',
            style: AppText.kecil,
          ),
          const SizedBox(height: AppSpace.s12),
          for (var i = 0; i < _poinP2h.length; i++)
            KotakCentang(
              nilai: _centang[i],
              teks: _poinP2h[i],
              onChanged: (v) => setState(() => _centang[i] = v),
            ),
          const SizedBox(height: AppSpace.s8),
          Tombol(
            'Semua Aman · Mulai Jalan',
            ikon: Icons.verified_user_outlined,
            onTap: _semuaAman ? () => Navigator.pop(context, true) : null,
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
        ],
      ),
    ),
  );
}
