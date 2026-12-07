import 'dart:async';

import '../dummy/dummy_data.dart';
import '../models/area_kerja.dart';
import '../models/pengaturan_hp.dart';
import '../models/snapshot_sesi.dart';
import 'akun_sopir_api.dart';
import 'layanan_perangkat.dart';
import 'tracking_service.dart';

abstract final class InfoPlatformWeb {
  static bool get aktif => false;
  static bool get pwaTerpasang => false;
  static bool get perangkatIos => false;
  static Uri get originHalaman => Uri.parse('http://127.0.0.1:8000');
  static String? ambilTiketGoogleDariUrl() => null;
  static void mulaiOAuthGoogleSopir(Uri alamatServer) {}
}

class WebLayananPerangkat implements LayananPerangkat {
  const WebLayananPerangkat();

  @override
  bool get pemeriksaanAsli => false;

  @override
  Future<Map<PengaturanHp, bool>> statusKesiapan() async => {
    for (final p in PengaturanHp.values) p: true,
  };

  @override
  Future<StatusPerangkatLengkap> statusLengkap() async => (
    kesiapan: await statusKesiapan(),
    opsiPengembang: false,
  );

  @override
  Future<Map<PengaturanHp, bool>> aturKesiapan(
    PengaturanHp pengaturan,
  ) async => statusKesiapan();

  @override
  Future<StatusPerangkatLengkap> bukaOpsiPengembang() async => statusLengkap();

  @override
  Future<bool> bukaUrlUnduhan(String url) async => false;

  @override
  Future<({double lat, double lon})?> lokasiCuaca() async => null;

  @override
  Future<Map<PengaturanHp, bool>> resetKesiapan() async => statusKesiapan();
}

class WebTrackingService implements TrackingService {
  WebTrackingService({required this.api});

  final AkunSopirApi api;

  List<AreaKerja> get areaOperasiAktif => [
    DummyData.areaMuat,
    DummyData.areaBongkar,
  ];
  AreaKerja get areaMuatAktif => DummyData.areaMuat;
  AreaKerja get areaBongkarAktif => DummyData.areaBongkar;
  bool get penahanLayarAktif => false;

  void siapkanP2hBerikutnya(bool nilai) {}
  Future<void> aturKonteksAkun({required int? pengemudiId}) async {}
  Future<void> bersihkanKonteksAkun({bool hapusToken = false}) async {}

  @override
  bool get pelacakanTersedia => false;

  @override
  Stream<SnapshotSesi> get perubahan => const Stream.empty();

  @override
  SnapshotSesi? get terkini => null;

  @override
  List<SnapshotSesi> get riwayat => const [];

  @override
  Future<void> mulai({required String nomorTruk, int? trukId}) =>
      Future.error(StateError('Pelacakan Web hanya aktif pada browser.'));

  @override
  Future<void> selesai() async {}

  @override
  Future<void> kirimSekarang() async {}

  @override
  Future<void> laporKendala(String jenis) async {}

  @override
  Future<void> reset() async {}

  @override
  void dispose() {}
}
