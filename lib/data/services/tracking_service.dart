import '../models/snapshot_sesi.dart';

abstract class TrackingService {
  bool get pelacakanTersedia;
  Stream<SnapshotSesi> get perubahan;
  SnapshotSesi? get terkini;
  List<SnapshotSesi> get riwayat;
  Future<void> mulai({required String nomorTruk, int? trukId});

  /// Hentikan rekaman dahulu, lalu coba sinkronkan antrean.
  Future<void> selesai();
  Future<void> kirimSekarang();
  Future<void> laporKendala(String jenis);
  Future<void> reset();
  void dispose();
}

/// Dipakai pada platform non-Android di luar mode demo agar koordinat simulasi
/// tidak pernah dikirim ke server operasional, namun login dan penugasan tetap jalan.
class PelacakanTidakTersediaService implements TrackingService {
  @override
  bool get pelacakanTersedia => false;

  @override
  Stream<SnapshotSesi> get perubahan => const Stream.empty();

  @override
  SnapshotSesi? get terkini => null;

  @override
  List<SnapshotSesi> get riwayat => const [];

  @override
  Future<void> mulai({required String nomorTruk, int? trukId}) => Future.error(
    StateError(
      'Pelacakan lokasi operasional hanya tersedia pada aplikasi Android.',
    ),
  );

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

abstract interface class KendaliSimulasi {
  bool get simulasiGpsMati;
  set simulasiGpsMati(bool nilai);
  bool get izinDicabut;
  set izinDicabut(bool nilai);
  bool get uploadOffline;
  set uploadOffline(bool nilai);
  bool get gagalUpload;
  set gagalUpload(bool nilai);
  int get baterai;
  set baterai(int nilai);
  bool get charging;
  set charging(bool nilai);
  int get percepatan;
  set percepatan(int nilai);
  void lompatKe(Duration durasi);
}
