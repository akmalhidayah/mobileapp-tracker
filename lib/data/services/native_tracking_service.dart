import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';

import '../dummy/dummy_data.dart';
import '../models/area_kerja.dart';
import '../models/snapshot_sesi.dart';
import '../models/status_perjalanan.dart';
import '../models/titik_gps.dart';
import 'akun_sopir_api.dart';
import 'tracking_service.dart';

/// Adapter Flutter ke modul ForegroundService + SQLite native Kotlin Android.
class NativeTrackingService implements TrackingService {
  NativeTrackingService({
    required this.api,
    AreaKerja? areaMuat,
    AreaKerja? areaBongkar,
    this._kanalMetode = const MethodChannel('com.tonasa.tracker/pelacakan'),
    this._kanalAliran = const EventChannel(
      'com.tonasa.tracker/pelacakan_aliran',
    ),
    bool dengarkanAliran = true,
  }) : _areaMuat = areaMuat ?? DummyData.areaMuat,
       _areaBongkar = areaBongkar ?? DummyData.areaBongkar {
    if (dengarkanAliran) {
      _langganan = _kanalAliran.receiveBroadcastStream().listen(
        _terimaPayload,
        onError: (_) {},
      );
    }
  }

  final AkunSopirApi api;
  final AreaKerja _areaMuat;
  final AreaKerja _areaBongkar;
  List<AreaKerja>? _areaOperasiServer;
  String? _areaOperasiJsonNative;
  final MethodChannel _kanalMetode;
  final EventChannel _kanalAliran;

  List<AreaKerja> get areaOperasiAktif =>
      _areaOperasiServer ?? [_areaMuat, _areaBongkar];

  AreaKerja get areaMuatAktif =>
      areaOperasiAktif
          .where((area) => area.jenis == JenisArea.muat)
          .firstOrNull ??
      _areaMuat;
  AreaKerja get areaBongkarAktif =>
      areaOperasiAktif
          .where((area) => area.jenis == JenisArea.bongkar)
          .firstOrNull ??
      _areaBongkar;

  final _pengendali = StreamController<SnapshotSesi>.broadcast(sync: true);
  StreamSubscription<Object?>? _langganan;
  SnapshotSesi? _terkini;
  List<SnapshotSesi> _riwayat = const [];
  int? _pengemudiIdAktif;
  bool _dibuang = false;
  bool _p2hBerikutnya = false;

  void siapkanP2hBerikutnya(bool nilai) {
    _p2hBerikutnya = nilai;
  }

  String get _apiUrl => api.alamat.toString();
  String get _apiOrigin => api.alamat.origin;

  @override
  bool get pelacakanTersedia => true;

  @override
  Stream<SnapshotSesi> get perubahan => _pengendali.stream;

  @override
  SnapshotSesi? get terkini => _terkini;

  @override
  List<SnapshotSesi> get riwayat => _riwayat;

  Future<void> aturKonteksAkun({required int? pengemudiId}) async {
    if (_dibuang) return;
    if (pengemudiId == null || pengemudiId <= 0) {
      await bersihkanKonteksAkun(hapusToken: false);
      return;
    }
    _pengemudiIdAktif = pengemudiId;
    _areaOperasiServer = null;
    _areaOperasiJsonNative = null;
    _terkini = null;
    _riwayat = const [];
    await muatStatusAwal();
  }

  Future<void> bersihkanKonteksAkun({bool hapusToken = false}) async {
    final idLama = _pengemudiIdAktif;
    _pengemudiIdAktif = null;
    _areaOperasiServer = null;
    _areaOperasiJsonNative = null;
    _terkini = null;
    _riwayat = const [];
    if (_dibuang) return;
    try {
      await _kanalMetode.invokeMethod<void>('bersihkanKonteksAkun', {
        'pengemudiId': ?idLama,
        'apiUrl': _apiUrl,
        'hapusToken': hapusToken,
      });
    } on MissingPluginException {
      // Abaikan pada host non-Android.
    }
  }

  Future<void> muatStatusAwal() async {
    final id = _pengemudiIdAktif;
    if (_dibuang || id == null || id <= 0) return;
    await sinkronkanKredensial();
    try {
      final hasil = await _kanalMetode.invokeMethod<Object?>('ambilStatus', {
        'pengemudiId': id,
        'apiUrl': _apiUrl,
      });
      _terimaPayload(hasil);
    } on MissingPluginException {
      // Abaikan bila dijalankan pada lingkungan uji tanpa host Android.
    }
  }

  Future<void> sinkronkanKredensial() async {
    final id = _pengemudiIdAktif;
    final token = api.token;
    if (_dibuang ||
        id == null ||
        id <= 0 ||
        token == null ||
        token.isEmpty ||
        (api.pengemudiId != null && api.pengemudiId != id)) {
      return;
    }
    try {
      await _kanalMetode.invokeMethod<void>('perbaruiKredensial', {
        'pengemudiId': id,
        'apiUrl': _apiUrl,
        'authToken': token,
      });
    } on MissingPluginException {
      // Abaikan pada host non-Android.
    }
  }

  @override
  Future<void> mulai({required String nomorTruk, int? trukId}) async {
    if (_dibuang) throw StateError('Layanan sudah ditutup');
    if (_terkini?.aktif == true) return;
    if (trukId == null) {
      throw const KesalahanAkun('Nomor lambung tidak tersedia.');
    }
    final pengemudiId = _pengemudiIdAktif ?? api.pengemudiId;
    if (pengemudiId == null || pengemudiId <= 0) {
      throw const KesalahanAkun(
        'Identitas pengemudi belum tersedia. Masuk kembali.',
      );
    }
    final token = api.token;
    if (token == null || token.isEmpty) {
      throw const KesalahanAkun(
        'Sesi login sudah habis. Masuk kembali.',
        sesiHabis: true,
      );
    }

    _pengemudiIdAktif = pengemudiId;
    final info = await api.mulaiShift(trukId: trukId);
    if (_dibuang) return;
    final areaOperasi = info.areaOperasi;
    _areaOperasiServer = areaOperasi;
    _areaOperasiJsonNative = null;

    final muatAktif = areaMuatAktif;
    final bongkarAktif = areaBongkarAktif;
    final p2hLayak = _p2hBerikutnya;
    _p2hBerikutnya = false;

    try {
      final hasil = await _kanalMetode.invokeMethod<Object?>('mulaiShift', {
        'sessionId': info.sessionId,
        'pengemudiId': pengemudiId,
        'trukId': info.trukId,
        'nomorTruk': nomorTruk,
        'mulaiMs': info.mulai.millisecondsSinceEpoch,
        'apiUrl': _apiUrl,
        'authToken': token,
        'p2hLayak': p2hLayak,
        'rekamBergerakDetik': info.konfigurasi.rekamBergerakDetik,
        'rekamDiamDetik': info.konfigurasi.rekamDiamDetik,
        'uploadDetik': info.konfigurasi.uploadDetik,
        'poligonMuat': [
          for (final p in muatAktif.poligon) [p.latitude, p.longitude],
        ],
        'poligonBongkar': [
          for (final p in bongkarAktif.poligon) [p.latitude, p.longitude],
        ],
        'durasiMuatDetik': muatAktif.durasiMinimum.inSeconds,
        'durasiBongkarDetik': bongkarAktif.durasiMinimum.inSeconds,
        if (areaOperasi != null)
          'areaOperasiJson': jsonEncode([
            for (final area in areaOperasi)
              {
                'jenis': area.jenis.name,
                'nama': area.nama,
                'poligon': [
                  for (final titik in area.poligon)
                    [titik.latitude, titik.longitude],
                ],
                'durasi_minimum_detik': area.durasiMinimum.inSeconds,
              },
          ]),
      });
      _terimaPayload(hasil);
    } on PlatformException catch (error) {
      await api.selesaiShift(sessionId: info.sessionId);
      throw KesalahanAkun(
        error.message ?? 'Layanan lokasi belum dapat dimulai. Periksa GPS.',
      );
    }
  }

  @override
  Future<void> selesai() async {
    if (_dibuang) return;
    await sinkronkanKredensial();
    final hasil = await _kanalMetode.invokeMethod<Object?>('selesaiShift', {
      'pengemudiId': ?_pengemudiIdAktif,
      'apiUrl': _apiUrl,
    });
    _terimaPayload(hasil);
  }

  @override
  Future<void> kirimSekarang() async {
    if (_dibuang) return;
    await sinkronkanKredensial();
    final hasil = await _kanalMetode.invokeMethod<Object?>('kirimSekarang', {
      'pengemudiId': ?_pengemudiIdAktif,
      'apiUrl': _apiUrl,
    });
    _terimaPayload(hasil);
  }

  @override
  Future<void> laporKendala(String jenis) async {
    if (_dibuang || !SnapshotSesi.jenisKendalaDiizinkan.contains(jenis)) return;
    await sinkronkanKredensial();
    final hasil = await _kanalMetode.invokeMethod<Object?>('laporKendala', {
      'jenis': jenis,
      'pengemudiId': ?_pengemudiIdAktif,
      'apiUrl': _apiUrl,
    });
    _terimaPayload(hasil);
  }

  @override
  Future<void> reset() async {
    if (_dibuang) return;
    final hasil = await _kanalMetode.invokeMethod<Object?>('reset', {
      'pengemudiId': ?_pengemudiIdAktif,
      'apiUrl': _apiUrl,
    });
    _terkini = null;
    _riwayat = const [];
    _terimaPayload(hasil);
  }

  bool _milikAkunAktif(Map<Object?, Object?> item) {
    final idAktif = _pengemudiIdAktif;
    if (idAktif == null || idAktif <= 0) return false;
    if (!item.containsKey('pengemudiId')) return true;
    return (item['pengemudiId'] as num?)?.toInt() == idAktif;
  }

  void _terimaPayload(Object? mentah) {
    final idAktif = _pengemudiIdAktif;
    if (_dibuang || idAktif == null || idAktif <= 0 || mentah is! Map) return;
    if (mentah.containsKey('pengemudiId') &&
        (mentah['pengemudiId'] as num?)?.toInt() != idAktif) {
      return;
    }
    final originPayload = mentah['apiOrigin'];
    if (originPayload is String &&
        originPayload.isNotEmpty &&
        originPayload != _apiOrigin) {
      return;
    }

    final terkiniMentah = mentah['terkini'];
    final riwayatMentah = mentah['riwayat'];
    final areaOperasiJson = mentah['areaOperasiJson'];
    if (areaOperasiJson is String &&
        areaOperasiJson != _areaOperasiJsonNative) {
      try {
        final area = AkunSopirApi.bacaAreaOperasi(jsonDecode(areaOperasiJson));
        if (area != null) {
          _areaOperasiServer = area;
          _areaOperasiJsonNative = areaOperasiJson;
        }
      } on FormatException {
        // Pertahankan konfigurasi terakhir bila data tersimpan tidak valid.
      }
    } else if (mentah.containsKey('areaOperasiJson') &&
        areaOperasiJson == null) {
      _areaOperasiServer = null;
      _areaOperasiJsonNative = null;
    }

    _terkini = terkiniMentah is Map && _milikAkunAktif(terkiniMentah)
        ? _uraiSnapshot(terkiniMentah)
        : null;
    _riwayat = riwayatMentah is List
        ? List.unmodifiable([
            for (final item in riwayatMentah)
              if (item is Map && _milikAkunAktif(item)) _uraiSnapshot(item),
          ])
        : const [];

    if (_terkini case final aktif?) {
      _pengendali.add(aktif);
    } else if (_riwayat.isNotEmpty) {
      _pengendali.add(_riwayat.last);
    }
  }

  static SnapshotSesi _uraiSnapshot(Map<Object?, Object?> data) {
    final waktuMs = (data['waktuMs'] as num?)?.toInt() ?? 0;
    final durasiDetik = (data['durasiDetik'] as num?)?.toInt() ?? 0;
    final kirimMs = (data['kirimTerakhirMs'] as num?)?.toInt();
    final posisiMentah = data['posisi'];
    final jejakMentah = data['jejak'];

    return SnapshotSesi(
      sessionId: (data['sessionId'] as String?) ?? '',
      nomorTruk: (data['nomorTruk'] as String?) ?? '',
      aktif: data['aktif'] == true,
      waktu: DateTime.fromMillisecondsSinceEpoch(waktuMs),
      durasi: Duration(seconds: durasiDetik),
      posisi: posisiMentah is Map ? _uraiTitik(posisiMentah) : null,
      jejak: jejakMentah is List
          ? List.unmodifiable([
              for (final item in jejakMentah)
                if (item is Map) _uraiTitik(item),
            ])
          : const [],
      status: _statusDariKode((data['status'] as String?) ?? 'kosong'),
      ritase: (data['ritase'] as num?)?.toInt() ?? 0,
      belumTerkirim: (data['belumTerkirim'] as num?)?.toInt() ?? 0,
      titikTerkirim: (data['titikTerkirim'] as num?)?.toInt() ?? 0,
      kirimTerakhir: kirimMs != null
          ? DateTime.fromMillisecondsSinceEpoch(kirimMs)
          : null,
      gpsAktif: data['gpsAktif'] != false,
      izinLokasi: data['izinLokasi'] != false,
      baterai: (data['baterai'] as num?)?.toInt() ?? 100,
      sedangDicas: data['sedangDicas'] == true,
      sedangKirim: data['sedangKirim'] == true,
      gagalKirim: data['gagalKirim'] == true,
      pengingat12Jam: data['pengingat12Jam'] == true,
      otomatis: data['otomatis'] == true,
      perluDicek: data['perluDicek'] == true,
      selesaiTerkonfirmasi: data['selesaiTerkonfirmasi'] != false,
      opsiPengembangAktif: data['opsiPengembangAktif'] == true,
      lokasiPalsu: data['lokasiPalsu'] == true,
      kendalaAktif: data['kendalaAktif'] as String?,
    );
  }

  static TitikGps _uraiTitik(Map<Object?, Object?> data) {
    final waktuMs = (data['waktuMs'] as num?)?.toInt() ?? 0;
    return TitikGps(
      sessionId: (data['sessionId'] as String?) ?? '',
      seq: (data['seq'] as num?)?.toInt() ?? 0,
      waktu: DateTime.fromMillisecondsSinceEpoch(waktuMs),
      lat: (data['lat'] as num?)?.toDouble() ?? 0,
      lon: (data['lon'] as num?)?.toDouble() ?? 0,
      akurasi: (data['akurasi'] as num?)?.toDouble() ?? 0,
      kecepatan: (data['kecepatan'] as num?)?.toDouble() ?? 0,
      arah: (data['arah'] as num?)?.toDouble() ?? 0,
    );
  }

  static StatusPerjalanan _statusDariKode(String kode) => switch (kode) {
    'muat' => StatusPerjalanan.diLoading,
    'bermuatan' => StatusPerjalanan.bermuatan,
    'bongkar' => StatusPerjalanan.diDumping,
    _ => StatusPerjalanan.kosong,
  };

  @override
  void dispose() {
    if (_dibuang) return;
    _dibuang = true;
    _langganan?.cancel();
    _pengendali.close();
  }
}
