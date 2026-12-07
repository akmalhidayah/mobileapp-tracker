import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/nama_rute.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_space.dart';
import '../../core/theme/app_text.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/komponen.dart';
import '../../data/models/ringkasan_sesi.dart';

class LayarRiwayatSesi extends StatelessWidget {
  const LayarRiwayatSesi({super.key});

  @override
  Widget build(BuildContext context) {
    final riwayat = [...AppScope.of(context).riwayat]
      ..sort((a, b) => b.mulai.compareTo(a.mulai));
    final perTanggal = <String, List<RingkasanSesi>>{};
    var totalRitase = 0;
    for (final sesi in riwayat) {
      totalRitase += sesi.ritase;
      final tanggal = formatTanggal(waktuWita(sesi.mulai));
      perTanggal.putIfAbsent(tanggal, () => []).add(sesi);
    }

    return Layar(
      judul: 'Riwayat sesi',
      kembali: true,
      logo: true,
      children: [
        if (perTanggal.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.s20,
              vertical: AppSpace.s32,
            ),
            decoration: BoxDecoration(
              color: AppColors.permukaan,
              borderRadius: AppRadius.brKartuBesar,
              border: Border.all(color: AppColors.garis),
            ),
            child: Column(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: const BoxDecoration(
                    color: AppColors.aksenLembut,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.history_rounded,
                    color: AppColors.oranyeTombolMasuk,
                    size: 26,
                  ),
                ),
                const SizedBox(height: AppSpace.s12),
                Text(
                  'Belum ada sesi selesai.',
                  textAlign: TextAlign.center,
                  style: AppText.nomorTruk,
                ),
                const SizedBox(height: AppSpace.s4),
                Text(
                  'Riwayat perjalanan kerja Anda akan muncul di sini setelah menyelesaikan sesi.',
                  textAlign: TextAlign.center,
                  style: AppText.kecil,
                ),
              ],
            ),
          )
        else ...[
          Row(
            children: [
              Expanded(
                child: _KartuRingkasRiwayat(
                  ikon: Icons.event_note_outlined,
                  nilai: '${riwayat.length}',
                  label: 'Total sesi',
                ),
              ),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: _KartuRingkasRiwayat(
                  ikon: Icons.sync_alt_rounded,
                  nilai: '$totalRitase',
                  label: 'Total ritase',
                ),
              ),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: _KartuRingkasRiwayat(
                  ikon: Icons.calendar_today_outlined,
                  nilai: '${perTanggal.length}',
                  label: 'Hari aktif',
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.s16),
          for (final entri in perTanggal.entries)
            Container(
              margin: const EdgeInsets.only(bottom: AppSpace.s12),
              decoration: BoxDecoration(
                color: AppColors.permukaan,
                borderRadius: AppRadius.brKartuBesar,
                border: Border.all(color: AppColors.garis),
              ),
              clipBehavior: Clip.antiAlias,
              child: ExpansionTile(
                key: PageStorageKey(entri.key),
                initiallyExpanded: entri.key == perTanggal.keys.first,
                shape: const Border(),
                collapsedShape: const Border(),
                tilePadding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.s16,
                  vertical: AppSpace.s4,
                ),
                iconColor: AppColors.teks,
                collapsedIconColor: AppColors.teksSekunder,
                leading: Container(
                  width: 38,
                  height: 38,
                  decoration: const BoxDecoration(
                    color: AppColors.aksenLembut,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.calendar_month_outlined,
                    color: AppColors.oranyeTombolMasuk,
                    size: 19,
                  ),
                ),
                title: Text(entri.key, style: AppText.label),
                subtitle: Text(
                  '${entri.value.length} sesi · '
                  '${entri.value.fold(0, (total, sesi) => total + sesi.ritase)} ritase',
                  style: AppText.kecil,
                ),
                children: [
                  const Divider(height: 1, color: AppColors.garis),
                  for (var i = 0; i < entri.value.length; i++) ...[
                    if (i > 0)
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: AppSpace.s16),
                        child: Divider(height: 1, color: AppColors.garis),
                      ),
                    _BarisSesiRiwayat(
                      sesi: entri.value[i],
                      rentang: _rentangWaktu(entri.value[i], entri.key),
                      onTap: () => buka(
                        context,
                        NamaRute.ringkasan,
                        argumen: entri.value[i].sessionId,
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ],
    );
  }

  static String _rentangWaktu(RingkasanSesi sesi, String tanggalMulai) {
    final mulai = waktuWita(sesi.mulai);
    final selesai = waktuWita(sesi.selesai);
    final tanggalSelesai = formatTanggal(selesai);
    final jamSelesai = formatJam(selesai);
    final akhir = tanggalMulai == tanggalSelesai
        ? jamSelesai
        : '$tanggalSelesai, $jamSelesai';
    return '${formatJam(mulai)}–$akhir WITA';
  }
}

class _KartuRingkasRiwayat extends StatelessWidget {
  const _KartuRingkasRiwayat({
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
      vertical: AppSpace.s12,
    ),
    decoration: BoxDecoration(
      color: AppColors.permukaan,
      borderRadius: AppRadius.brKartu,
      border: Border.all(color: AppColors.garis),
    ),
    child: Column(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: const BoxDecoration(
            color: AppColors.aksenLembut,
            shape: BoxShape.circle,
          ),
          child: Icon(ikon, size: 17, color: AppColors.oranyeTombolMasuk),
        ),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(nilai, style: AppText.nomorTruk),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: AppText.mikro,
        ),
      ],
    ),
  );
}

class _BarisSesiRiwayat extends StatelessWidget {
  const _BarisSesiRiwayat({
    required this.sesi,
    required this.rentang,
    required this.onTap,
  });

  final RingkasanSesi sesi;
  final String rentang;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.s16,
        vertical: AppSpace.s12,
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.p2hKartuAktif,
              borderRadius: AppRadius.brTombolKecil,
              border: Border.all(color: AppColors.p2hGarisAktif),
            ),
            child: const Icon(
              Icons.local_shipping_outlined,
              size: 19,
              color: AppColors.aksenTeks,
            ),
          ),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        sesi.truk.nomor,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.label,
                      ),
                    ),
                    const SizedBox(width: AppSpace.s8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: sesi.menungguSinkron
                            ? AppColors.aksenLembut
                            : AppColors.suksesLembut,
                        borderRadius: AppRadius.brChip,
                      ),
                      child: Text(
                        sesi.menungguSinkron ? 'Antre' : 'Sinkron',
                        style: AppText.mikro.copyWith(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: sesi.menungguSinkron
                              ? AppColors.aksenTeks
                              : AppColors.sukses,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text('$rentang · ${sesi.ritase} ret', style: AppText.kecil),
              ],
            ),
          ),
          const SizedBox(width: AppSpace.s8),
          const Icon(
            Icons.chevron_right_rounded,
            color: AppColors.teksSekunder,
          ),
        ],
      ),
    ),
  );
}
