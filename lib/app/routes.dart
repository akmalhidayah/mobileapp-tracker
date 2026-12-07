import 'package:material_ui/material_ui.dart';

import 'app_scope.dart';
import 'nama_rute.dart';
import '../features/awal/layar_awal.dart';
import '../features/persetujuan/layar_persetujuan.dart';
import '../features/kesiapan/layar_kesiapan.dart';
import '../features/pilih_truk/layar_pilih_truk.dart';
import '../features/beranda/layar_beranda.dart';
import '../features/profil/layar_profil.dart';
import '../features/sesi_aktif/layar_sesi.dart';
import '../features/peta/layar_peta.dart';
import '../features/ringkasan/layar_ringkasan.dart';
import '../features/ringkasan/layar_riwayat_sesi.dart';
import '../features/debug/layar_debug.dart';
import '../features/galeri/layar_galeri.dart';
export 'nama_rute.dart';

Widget bangunLayarRute(BuildContext context, RouteSettings pengaturan) {
  final nama = AppScope.of(
    context,
  ).lindungiRute(pengaturan.name ?? NamaRute.awal);
  final argumen = pengaturan.arguments;
  return switch (nama) {
    NamaRute.awal => const LayarAwal(),
    NamaRute.persetujuan => const LayarPersetujuan(),
    NamaRute.kesiapan => const LayarKesiapan(),
    NamaRute.pilihTruk => const LayarPilihTruk(),
    NamaRute.beranda => const LayarBeranda(),
    NamaRute.profil => const LayarProfil(),
    NamaRute.sesi => const LayarSesi(),
    NamaRute.peta => const LayarPeta(),
    NamaRute.ringkasan => LayarRingkasan(
      idSesi: argumen is String ? argumen : null,
    ),
    NamaRute.riwayat => const LayarRiwayatSesi(),
    NamaRute.debug => const LayarDebug(),
    NamaRute.galeri => const LayarGaleri(),
    _ => const LayarAwal(bukaLogin: true),
  };
}

Route<dynamic> buatRute(RouteSettings pengaturan) => MaterialPageRoute<void>(
  settings: pengaturan,
  builder: (context) => bangunLayarRute(context, pengaturan),
);
