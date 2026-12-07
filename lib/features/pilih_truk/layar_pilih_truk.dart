import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/nama_rute.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_space.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/komponen.dart';
import '../../core/widgets/visual_identitas.dart';
import '../../data/models/truk.dart';

class LayarPilihTruk extends StatefulWidget {
  const LayarPilihTruk({super.key});
  @override
  State<LayarPilihTruk> createState() => _LayarPilihTrukState();
}

class _LayarPilihTrukState extends State<LayarPilihTruk> {
  static const int _batasPencarian = 6;
  String _kata = '';

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final vendor = s.supir?.vendor;
    if (vendor == null) return const SizedBox.shrink();
    final semua = s.daftarTruk;
    final trukAktif = s.truk;
    final contohScan = semua.isEmpty
        ? null
        : semua.length > 1
        ? semua[1]
        : semua.first;
    final tampil = [
      for (final t in semua)
        if (t.nomor.toLowerCase().contains(_kata.trim().toLowerCase())) t,
    ];

    Future<void> pilih(Truk truk) async {
      final berhasil = await s.pilihTruk(truk);
      if (context.mounted && (berhasil || !s.sudahMasuk)) {
        buka(context, s.ruteSemestinya, ganti: true);
      }
    }

    return Layar(
      judul: 'Pilih truk',
      judulVendorUtama: true,
      logo: true,
      kembali: trukAktif != null,
      children: [
        const BannerPembaruanAplikasi(),
        Container(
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
                    width: 42,
                    height: 42,
                    decoration: const BoxDecoration(
                      color: AppColors.aksenLembut,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.local_shipping_rounded,
                      color: AppColors.oranyeTombolMasuk,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: AppSpace.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ARMADA ${vendor.namaSingkat.toUpperCase()}',
                          style: AppText.penanda.copyWith(
                            color: AppColors.aksenTeks,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text('Truk yang Anda bawa', style: AppText.subjudul),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.s12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Pilih nomor lambung kendaraan yang Anda operasikan hari ini.',
                          style: AppText.kecil,
                        ),
                        if (trukAktif != null) ...[
                          const SizedBox(height: AppSpace.s8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: const BoxDecoration(
                              color: AppColors.gelap,
                              borderRadius: AppRadius.brChip,
                            ),
                            child: Text(
                              'Unit aktif · ${trukAktif.nomor}',
                              style: AppText.mikro.copyWith(
                                color: AppColors.teksTerbalik,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpace.s8),
                  const IlustrasiTruk(tinggi: 82, lebar: 122),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.s8),
        if (s.loginDemo)
          Tombol(
            contohScan == null
                ? 'Scan QR · belum ada unit'
                : 'Scan QR · simulasi ${contohScan.nomor}',
            ikon: Icons.qr_code_scanner,
            onTap: contohScan == null ? null : () => pilih(contohScan),
          ),
        if (!s.loginDemo)
          Tombol(
            'Muat ulang penugasan',
            sekunder: true,
            ikon: Icons.refresh_rounded,
            onTap: s.akunSibuk
                ? null
                : () async {
                    await s.muatPenugasan();
                    if (context.mounted && !s.sudahMasuk) {
                      buka(context, NamaRute.masuk, ganti: true);
                    }
                  },
          ),
        if (s.pesanAkun case final pesan?) ...[
          const SizedBox(height: AppSpace.s12),
          BannerPeringatan(pesan),
        ],
        const SizedBox(height: AppSpace.s20),
        Row(
          children: [
            Expanded(child: Text('Daftar Armada', style: AppText.nomorTruk)),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.p2hKartuAktif,
                borderRadius: AppRadius.brChip,
                border: Border.all(color: AppColors.p2hGarisAktif),
              ),
              child: Text(
                '${semua.length} unit',
                style: AppText.mikro.copyWith(
                  color: AppColors.aksenTeks,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.s12),
        if (semua.length > _batasPencarian) ...[
          TextField(
            onChanged: (v) => setState(() => _kata = v),
            textInputAction: TextInputAction.search,
            style: AppText.isi,
            decoration: InputDecoration(
              hintText: 'Cari nomor lambung, mis. DT-3',
              hintStyle: AppText.kecil,
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: AppColors.oranyeTombolMasuk,
              ),
              filled: true,
              fillColor: AppColors.permukaan,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpace.s16,
                vertical: 14,
              ),
              enabledBorder: const OutlineInputBorder(
                borderRadius: AppRadius.brChip,
                borderSide: BorderSide(color: AppColors.garis),
              ),
              focusedBorder: const OutlineInputBorder(
                borderRadius: AppRadius.brChip,
                borderSide: BorderSide(
                  color: AppColors.oranyeTombolMasuk,
                  width: 1.6,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpace.s12),
        ],
        if (tampil.isEmpty)
          Container(
            padding: const EdgeInsets.all(AppSpace.s20),
            decoration: BoxDecoration(
              color: AppColors.permukaan,
              borderRadius: AppRadius.brKartuBesar,
              border: Border.all(color: AppColors.garis),
            ),
            child: Text(
              semua.isEmpty
                  ? 'Belum ada truk yang ditugaskan. Hubungi admin.'
                  : 'Tidak ada nomor lambung "$_kata" di armada ${vendor.namaSingkat}.',
              textAlign: TextAlign.center,
              style: AppText.kecil,
            ),
          ),
        for (final t in tampil)
          BarisTruk(
            truk: t,
            namaVendor: vendor.namaSingkat,
            terpilih: trukAktif?.nomor == t.nomor,
            onTap: s.akunSibuk ? null : () => pilih(t),
          ),
      ],
    );
  }
}
