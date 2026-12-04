import 'dart:async';
import 'dart:math' as math;

import '../../core/utils/geo.dart';
import '../dummy/dummy_data.dart';
import '../models/area_kerja.dart';
import '../models/rute.dart';
import '../models/snapshot_sesi.dart';
import '../models/status_perjalanan.dart';
import '../models/titik_gps.dart';
import 'akun_sopir_api.dart';
import 'konfigurasi_simulasi.dart';
import 'mesin_ritase.dart';
import 'tracking_service.dart';

class _AntreanSesi {
  _AntreanSesi({required this.sessionId, required this.trukId});

  final String sessionId;
  final int trukId;
  final List<TitikGps> pending = [];
  final List<Map<String, Object?>> events = [];
  ({DateTime waktu, bool otomatis})? selesaiPending;
  DateTime? waktuAck;
  StatusPerjalanan? statusServer;
  int ritaseServer = 0;
  bool perluDicekServer = false;
}

/// Layanan pelacakan Tahap 1: membangkitkan titik simulasi sesuai interval
/// server dan menyinkronkannya ke endpoint shift & telemetri Django.
class ApiTrackingService implements TrackingService, KendaliSimulasi {
  ApiTrackingService({
    required this.api,
    Rute? rute,
    AreaKerja? areaMuat,
    AreaKerja? areaBongkar,
    this.detikDiam = 65,
    this.detikSekaliJalan = 180,
    DateTime Function()? jam,
    this.timerAktif = true,
    int rekamBergerakAwalDetik = 30,
    int rekamDiamAwalDetik = 120,
    int uploadAwalDetik = 30,
    this.konfigurasiBatas = KonfigurasiSimulasi.demo,
  }) : _jam = jam ?? DateTime.now,
       _rekamBergerakDetik = rekamBergerakAwalDetik,
       _rekamDiamDetik = rekamDiamAwalDetik,
       _uploadDetik = uploadAwalDetik,
       _areaMuat = areaMuat ?? DummyData.areaMuat,
       _areaBongkar = areaBongkar ?? DummyData.areaBongkar {
    _lintasan = Lintasan((rute ?? DummyData.ruteHauling).garis);
    _mesin = _buatMesin();
  }

  static const int _maksTitikPerPaket = 500;
  static const int _ambangMulaiIdleDetik = 120;

  final AkunSopirApi api;
  final int detikDiam;
  final int detikSekaliJalan;
  final bool timerAktif;
  final KonfigurasiSimulasi konfigurasiBatas;
  final DateTime Function() _jam;
  final AreaKerja _areaMuat;
  final AreaKerja _areaBongkar;

  late final Lintasan _lintasan;
  late MesinRitase _mesin;

  final _pengendali = StreamController<SnapshotSesi>.broadcast(sync: true);
  final Map<String, _AntreanSesi> _antreanSesi = {};
  final Set<String> _ack = {};
  final Map<String, SnapshotSesi> _arsip = {};
  final List<TitikGps> _jejak = [];

  Timer? _timer;
  Future<void>? _pengiriman;
  int _rekamBergerakDetik;
  int _rekamDiamDetik;
  int _uploadDetik;

  bool _aktif = false;
  bool _dibuang = false;
  bool _gpsMati = false;
  bool _izinDicabut = false;
  bool _offline = false;
  bool _gagalUpload = false;
  bool _gagalKirim = false;
  bool _charging = true;
  bool _otomatis = false;
  bool _pengingat = false;
  bool _bateraiRendahTercatat = false;

  int _baterai = 72;
  int _percepatan = 1;
  int _detik = 0;
  int _seq = 0;
  int _generasi = 0;
  int _detikDiamBerturut = 0;
  int _detikSejakRekam = 0;
  int _detikSejakUpload = 0;

  String _sessionId = '';
  String _nomorTruk = '';
  String? _kendalaAktif;
  bool _p2hBerikutnya = false;

  void siapkanP2hBerikutnya(bool nilai) {
    _p2hBerikutnya = nilai;
  }
  DateTime _mulaiPada = DateTime.fromMillisecondsSinceEpoch(0);
  double _meter = 0;
  double _arah = 0;
  bool _menujuBongkar = false;
  int _sisaDiam = 0;
  TitikGps? _posisi;

  MesinRitase _buatMesin() => MesinRitase(
    areaMuat: _areaMuat,
    areaBongkar: _areaBongkar,
    jedaMaksimum: Duration(
      seconds: math.max(_rekamBergerakDetik, _rekamDiamDetik) * 2 + 10,
    ),
  );

  bool get berjalan => _aktif;
  int get rekamBergerakDetik => _rekamBergerakDetik;
  int get rekamDiamDetik => _rekamDiamDetik;
  int get uploadDetik => _uploadDetik;
  DateTime get _sekarang => _mulaiPada.add(Duration(seconds: _detik));

  List<TitikGps> get antrean =>
      List.unmodifiable([for (final q in _antreanSesi.values) ...q.pending]);

  @override
  bool get pelacakanTersedia => true;

  @override
  Stream<SnapshotSesi> get perubahan => _pengendali.stream;

  @override
  SnapshotSesi? get terkini => _sessionId.isEmpty ? null : snapshot;

  @override
  List<SnapshotSesi> get riwayat => [
    for (final s in _arsip.values) _salinHitungan(s),
    if (_sessionId.isNotEmpty && !_aktif) snapshot,
  ];

  int _pendingUntuk(String id) => _antreanSesi[id]?.pending.length ?? 0;
  int _ackUntuk(String id) => _ack.where((e) => e.startsWith('$id:')).length;

  SnapshotSesi _salinHitungan(SnapshotSesi s) {
    final q = _antreanSesi[s.sessionId];
    return SnapshotSesi(
      sessionId: s.sessionId,
      nomorTruk: s.nomorTruk,
      waktu: s.waktu,
      durasi: s.durasi,
      posisi: s.posisi,
      jejak: s.jejak,
      status: q?.statusServer ?? s.status,
      ritase: math.max(s.ritase, q?.ritaseServer ?? 0),
      belumTerkirim: _pendingUntuk(s.sessionId),
      titikTerkirim: _ackUntuk(s.sessionId),
      kirimTerakhir: q?.waktuAck ?? s.kirimTerakhir,
      gpsAktif: s.gpsAktif,
      baterai: s.baterai,
      sedangDicas: s.sedangDicas,
      izinLokasi: s.izinLokasi,
      otomatis: s.otomatis,
      pengingat12Jam: s.pengingat12Jam,
      perluDicek: s.perluDicek || (q?.perluDicekServer ?? false),
      selesaiTerkonfirmasi: q?.selesaiPending == null,
      sedangKirim: _pengiriman != null,
      gagalKirim: _gagalKirim,
    );
  }

  SnapshotSesi get snapshot {
    final q = _antreanSesi[_sessionId];
    final semuaTerkirim =
        (q?.pending.isEmpty ?? true) && q?.statusServer != null;
    return SnapshotSesi(
      sessionId: _sessionId,
      nomorTruk: _nomorTruk,
      aktif: _aktif,
      waktu: _sekarang,
      durasi: Duration(seconds: _detik),
      posisi: _posisi,
      jejak: List.unmodifiable(_jejak),
      status: semuaTerkirim ? q!.statusServer! : _mesin.status,
      ritase: math.max(_mesin.ritase, q?.ritaseServer ?? 0),
      belumTerkirim: _pendingUntuk(_sessionId),
      titikTerkirim: _ackUntuk(_sessionId),
      kirimTerakhir: q?.waktuAck,
      gpsAktif: !_gpsMati,
      izinLokasi: !_izinDicabut,
      baterai: _baterai,
      sedangDicas: _charging,
      sedangKirim: _pengiriman != null,
      gagalKirim: _gagalKirim,
      pengingat12Jam: _pengingat,
      otomatis: _otomatis,
      perluDicek: _mesin.perluDicek || (q?.perluDicekServer ?? false),
      selesaiTerkonfirmasi: _aktif || q?.selesaiPending == null,
      kendalaAktif: _aktif ? _kendalaAktif : null,
    );
  }

  void _pancarkan() {
    if (!_dibuang && _sessionId.isNotEmpty) _pengendali.add(snapshot);
  }

  void _catatKejadian(String jenis) {
    if (!_aktif || _sessionId.isEmpty) return;
    final q = _antreanSesi[_sessionId];
    if (q == null) return;
    q.events.add({'t': _sekarang.toUtc().toIso8601String(), 'type': jenis});
  }

  void _terapkanKonfigurasi(KonfigurasiTelemetri konfigurasi) {
    _rekamBergerakDetik = konfigurasi.rekamBergerakDetik;
    _rekamDiamDetik = konfigurasi.rekamDiamDetik;
    _uploadDetik = konfigurasi.uploadDetik;
  }

  @override
  bool get simulasiGpsMati => _gpsMati;
  @override
  set simulasiGpsMati(bool v) {
    if (v == _gpsMati) return;
    _gpsMati = v;
    if (_aktif) {
      _catatKejadian(v ? 'gps_off' : 'gps_on');
      if (v) _mesin.dataHilang();
    }
    _pancarkan();
  }

  @override
  bool get izinDicabut => _izinDicabut;
  @override
  set izinDicabut(bool v) {
    if (v == _izinDicabut) return;
    _izinDicabut = v;
    if (v && _aktif) {
      _catatKejadian('permission_revoked');
      _mesin.dataHilang();
    }
    _pancarkan();
  }

  @override
  bool get uploadOffline => _offline;
  @override
  set uploadOffline(bool v) {
    _offline = v;
    _pancarkan();
  }

  @override
  bool get gagalUpload => _gagalUpload;
  @override
  set gagalUpload(bool v) {
    _gagalUpload = v;
    _pancarkan();
  }

  @override
  int get baterai => _baterai;
  @override
  set baterai(int v) {
    _baterai = v.clamp(0, 100);
    _periksaBateraiRendah();
    _pancarkan();
  }

  @override
  bool get charging => _charging;
  @override
  set charging(bool v) {
    _charging = v;
    _periksaBateraiRendah();
    _pancarkan();
  }

  void _periksaBateraiRendah() {
    final kritis = _baterai < 15 && !_charging;
    if (kritis && !_bateraiRendahTercatat) {
      _bateraiRendahTercatat = true;
      _catatKejadian('low_battery');
    } else if (!kritis) {
      _bateraiRendahTercatat = false;
    }
  }

  @override
  int get percepatan => _percepatan;
  @override
  set percepatan(int v) {
    _percepatan = v == 5 ? 5 : 1;
    if (_aktif) _pasangTimer();
  }

  void _pasangTimer() {
    _timer?.cancel();
    if (timerAktif) {
      _timer = Timer.periodic(
        Duration(milliseconds: 1000 ~/ _percepatan),
        (_) => maju(),
      );
    }
  }

  @override
  Future<void> mulai({required String nomorTruk, int? trukId}) async {
    if (_dibuang) throw StateError('Layanan sudah ditutup');
    if (_aktif) return;
    if (_gpsMati || _izinDicabut) throw StateError('Lokasi belum siap');
    if (trukId == null) {
      throw const KesalahanAkun('Nomor lambung tidak tersedia.');
    }

    final generasi = _generasi;
    final info = await api.mulaiShift(
      trukId: trukId,
      mulai: _jam(),
      simulasi: true,
    );
    if (_dibuang || generasi != _generasi) return;

    if (_sessionId.isNotEmpty) _arsip[_sessionId] = snapshot;
    _terapkanKonfigurasi(info.konfigurasi);
    _mesin = _buatMesin();

    _sessionId = info.sessionId;
    _nomorTruk = nomorTruk;
    _mulaiPada = info.mulai.toLocal();
    _detik = 0;
    _seq = 0;
    _detikDiamBerturut = 0;
    _detikSejakRekam = 0;
    _detikSejakUpload = 0;
    _meter = _lintasan.panjang * 0.3;
    _menujuBongkar = false;
    _sisaDiam = 0;
    _arah = (_lintasan.arahPada(_meter) + 180) % 360;
    _jejak.clear();
    _posisi = null;
    _otomatis = false;
    _pengingat = false;
    _bateraiRendahTercatat = false;
    _kendalaAktif = null;

    _antreanSesi.putIfAbsent(
      _sessionId,
      () => _AntreanSesi(sessionId: _sessionId, trukId: info.trukId),
    );
    _aktif = true;
    if (_p2hBerikutnya) {
      _p2hBerikutnya = false;
      _catatKejadian('pre_trip_ok');
    }
    _rekam(0);
    _periksaBateraiRendah();
    _pasangTimer();
    _pancarkan();
    unawaited(kirimSekarang());
  }

  void maju() {
    if (!_aktif || _dibuang) return;
    _detik++;
    if (_detik >= konfigurasiBatas.batas.inSeconds) {
      _otomatis = true;
      unawaited(selesai());
      return;
    }
    if (_detik >= konfigurasiBatas.pengingat.inSeconds) _pengingat = true;

    final kecepatan = _gerak();
    if (kecepatan == 0) {
      _detikDiamBerturut++;
    } else {
      _detikDiamBerturut = 0;
    }

    final intervalRekam = _detikDiamBerturut >= _ambangMulaiIdleDetik
        ? _rekamDiamDetik
        : _rekamBergerakDetik;

    if (!_gpsMati && !_izinDicabut) {
      _detikSejakRekam++;
      if (_detikSejakRekam >= intervalRekam) {
        _detikSejakRekam = 0;
        _rekam(kecepatan);
      }
    }

    _detikSejakUpload++;
    if (_detikSejakUpload >= _uploadDetik) {
      _detikSejakUpload = 0;
      unawaited(kirimSekarang());
    }
    _pancarkan();
  }

  @override
  void lompatKe(Duration durasi) {
    if (!_aktif || _dibuang || durasi.inSeconds <= _detik) return;
    _mesin.dataHilang();
    _detik = math.min(durasi.inSeconds, konfigurasiBatas.batas.inSeconds);
    if (_detik >= konfigurasiBatas.pengingat.inSeconds) _pengingat = true;
    if (_detik >= konfigurasiBatas.batas.inSeconds) {
      _otomatis = true;
      unawaited(selesai());
    } else {
      _pancarkan();
    }
  }

  double _gerak() {
    if (_sisaDiam > 0) {
      _sisaDiam--;
      return 0;
    }
    _meter += (_menujuBongkar ? 1 : -1) * _lintasan.panjang / detikSekaliJalan;
    final sampai = _menujuBongkar ? _meter >= _lintasan.panjang : _meter <= 0;
    if (sampai) {
      _meter = _menujuBongkar ? _lintasan.panjang : 0;
      _menujuBongkar = !_menujuBongkar;
      _sisaDiam = detikDiam;
    }
    final maju = sampai ? !_menujuBongkar : _menujuBongkar;
    _arah = (_lintasan.arahPada(_meter) + (maju ? 0 : 180)) % 360;
    return (32 + 4 * math.sin(_detik / 4)) / 3.6;
  }

  void _rekam(double kecepatan) {
    final p = _lintasan.posisiPada(_meter);
    final t = TitikGps(
      lat: p.latitude,
      lon: p.longitude,
      akurasi: 6 + 2 * math.sin(_detik / 7),
      kecepatan: kecepatan,
      arah: _arah,
      waktu: _sekarang,
      seq: _seq++,
      sessionId: _sessionId,
    );
    _posisi = t;
    _antreanSesi[_sessionId]?.pending.add(t);
    _jejak.add(t);
    if (_jejak.length > SnapshotSesi.maksJejak) _jejak.removeAt(0);
    _mesin.proses(
      t.posisi,
      t.waktu,
      akurasi: t.akurasi,
      kecepatan: t.kecepatan,
    );
  }

  bool _adaPekerjaanSinkronisasi() => _antreanSesi.values.any(
    (q) =>
        q.pending.isNotEmpty || q.events.isNotEmpty || q.selesaiPending != null,
  );

  static StatusPerjalanan _statusDariServer(String kode) => switch (kode) {
    'muat' => StatusPerjalanan.diLoading,
    'bermuatan' => StatusPerjalanan.bermuatan,
    'bongkar' => StatusPerjalanan.diDumping,
    _ => StatusPerjalanan.kosong,
  };

  Map<String, Object?> _serialisasiTitik(TitikGps titik) => {
    'seq': titik.seq,
    't': titik.waktu.toUtc().toIso8601String(),
    'lat': titik.lat,
    'lon': titik.lon,
    'acc': double.parse(titik.akurasi.toStringAsFixed(2)),
    'spd': double.parse(titik.kecepatan.toStringAsFixed(2)),
    'brg': double.parse(titik.arah.toStringAsFixed(1)),
    'bat': _baterai,
    'chg': _charging,
  };

  @override
  Future<void> kirimSekarang() {
    if (_dibuang) return Future.value();
    if (_pengiriman != null) return _pengiriman!;
    if (!_adaPekerjaanSinkronisasi()) return Future.value();

    final completer = Completer<void>();
    _pengiriman = completer.future;
    final generasi = _generasi;
    _gagalKirim = false;
    _pancarkan();

    () async {
      try {
        if (_offline || _gagalUpload) {
          throw StateError('Pengiriman ditunda (offline)');
        }
        final daftarSesi = _antreanSesi.values.toList();
        var adaGagal = false;
        for (final q in daftarSesi) {
          try {
            while (q.pending.isNotEmpty || q.events.isNotEmpty) {
              final paketTitik = q.pending.take(_maksTitikPerPaket).toList();
              final paketEvent = q.events.take(100).toList();
              final waktuKirim = _sekarang;
              final hasil = await api.kirimTitik(
                sessionId: q.sessionId,
                trukId: q.trukId,
                points: [for (final t in paketTitik) _serialisasiTitik(t)],
                events: paketEvent,
              );
              if (_dibuang || generasi != _generasi) return;

              _terapkanKonfigurasi(hasil.konfigurasi);
              var terhapus = 0;
              q.pending.removeWhere((t) {
                final diakui = t.seq <= hasil.ackSeq;
                if (diakui) {
                  _ack.add(t.id);
                  terhapus++;
                }
                return diakui;
              });
              if (paketEvent.isNotEmpty) {
                q.events.removeRange(
                  0,
                  math.min(paketEvent.length, q.events.length),
                );
              }
              q.waktuAck = waktuKirim;
              q.statusServer = _statusDariServer(hasil.status);
              q.ritaseServer = hasil.ritase;
              q.perluDicekServer = hasil.perluDicek;
              if (paketTitik.isNotEmpty && terhapus == 0) {
                adaGagal = true;
                break;
              }
            }

            if (q.pending.isEmpty &&
                q.events.isEmpty &&
                q.selesaiPending != null) {
              final infoSelesai = q.selesaiPending!;
              await api.selesaiShift(
                sessionId: q.sessionId,
                selesai: infoSelesai.waktu,
                otomatis: infoSelesai.otomatis,
              );
              if (_dibuang || generasi != _generasi) return;
              q.selesaiPending = null;
            }
          } catch (_) {
            adaGagal = true;
          }
        }
        if (!_dibuang && generasi == _generasi) _gagalKirim = adaGagal;
      } catch (_) {
        if (!_dibuang && generasi == _generasi) _gagalKirim = true;
      } finally {
        if (generasi == _generasi) {
          _pengiriman = null;
          _pancarkan();
        }
        completer.complete();
      }
    }();
    return completer.future;
  }

  @override
  Future<void> laporKendala(String jenis) async {
    if (!_aktif || _dibuang) return;
    if (!SnapshotSesi.jenisKendalaDiizinkan.contains(jenis)) return;
    _catatKejadian(jenis);
    _kendalaAktif = jenis == 'issue_resolved' ? null : jenis;
    _pancarkan();
    unawaited(kirimSekarang());
  }

  @override
  Future<void> selesai() async {
    if (!_aktif || _dibuang) return;
    final generasi = _generasi;
    final id = _sessionId;
    _aktif = false;
    _kendalaAktif = null;
    _timer?.cancel();
    _timer = null;
    _antreanSesi[id]?.selesaiPending = (waktu: _sekarang, otomatis: _otomatis);
    _pancarkan();
    await kirimSekarang();
    if (!_dibuang &&
        generasi == _generasi &&
        !_gagalKirim &&
        _adaPekerjaanSinkronisasi()) {
      await kirimSekarang();
    }
  }

  @override
  Future<void> reset() async {
    _generasi++;
    _timer?.cancel();
    _timer = null;
    _aktif = false;
    _pengiriman = null;
    _antreanSesi.clear();
    _ack.clear();
    _arsip.clear();
    _jejak.clear();
    _sessionId = '';
    _mulaiPada = DateTime.fromMillisecondsSinceEpoch(0);
    _posisi = null;
    _seq = 0;
    _detik = 0;
    _detikDiamBerturut = 0;
    _detikSejakRekam = 0;
    _detikSejakUpload = 0;
    _gpsMati = false;
    _izinDicabut = false;
    _offline = false;
    _gagalUpload = false;
    _gagalKirim = false;
    _charging = true;
    _baterai = 72;
    _percepatan = 1;
    _otomatis = false;
    _pengingat = false;
    _bateraiRendahTercatat = false;
    _kendalaAktif = null;
    _mesin.reset();
  }

  @override
  void dispose() {
    if (_dibuang) return;
    _dibuang = true;
    _generasi++;
    _aktif = false;
    _timer?.cancel();
    _timer = null;
    _pengendali.close();
  }
}
