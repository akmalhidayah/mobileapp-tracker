import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math' as math;

import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/utils/geo.dart';
import '../dummy/dummy_data.dart';
import '../models/area_kerja.dart';
import '../models/pengaturan_hp.dart';
import '../models/snapshot_sesi.dart';
import '../models/status_perjalanan.dart';
import '../models/titik_gps.dart';
import 'akun_sopir_api.dart';
import 'layanan_perangkat.dart';
import 'mesin_ritase.dart';
import 'tracking_service.dart';

JSObject? get _jsWindow => globalContext['window'] as JSObject?;
JSObject? get _jsNavigator => globalContext['navigator'] as JSObject?;
JSObject? get _jsDocument => globalContext['document'] as JSObject?;

double? _angkaJs(JSObject obj, String properti) {
  final nilai = obj[properti];
  if (nilai == null || nilai.isUndefinedOrNull) return null;
  if (nilai.typeofEquals('number')) {
    final d = (nilai as JSNumber).toDartDouble;
    return d.isFinite ? d : null;
  }
  return null;
}

bool? _boolJs(JSObject obj, String properti) {
  final nilai = obj[properti];
  if (nilai == null || nilai.isUndefinedOrNull) return null;
  if (nilai.typeofEquals('boolean')) {
    return (nilai as JSBoolean).toDart;
  }
  return null;
}

String? _teksJs(JSObject obj, String properti) {
  final nilai = obj[properti];
  if (nilai == null || nilai.isUndefinedOrNull) return null;
  if (nilai.typeofEquals('string')) {
    return (nilai as JSString).toDart;
  }
  return null;
}

typedef _BacaanGpsBrowser = ({
  double lat,
  double lon,
  double akurasi,
  double? kecepatan,
  double? arah,
  DateTime waktu,
});

_BacaanGpsBrowser? _uraiPosisiJs(JSObject pos) {
  final coords = pos['coords'];
  if (coords == null || coords.isUndefinedOrNull) return null;
  final c = coords as JSObject;
  final lat = _angkaJs(c, 'latitude');
  final lon = _angkaJs(c, 'longitude');
  if (lat == null || lon == null) return null;
  if (lat < -90 || lat > 90 || lon < -180 || lon > 180) return null;
  final akurasi = (_angkaJs(c, 'accuracy') ?? 25.0).clamp(1.0, 5000.0);
  final spdMentah = _angkaJs(c, 'speed');
  final kecepatan = (spdMentah != null && spdMentah >= 0) ? spdMentah : null;
  final hdgMentah = _angkaJs(c, 'heading');
  final arah = (hdgMentah != null && hdgMentah >= 0 && hdgMentah < 360)
      ? hdgMentah
      : null;
  final ts = _angkaJs(pos, 'timestamp');
  final waktu = ts != null && ts > 0
      ? DateTime.fromMillisecondsSinceEpoch(ts.round())
      : DateTime.now();
  return (
    lat: lat,
    lon: lon,
    akurasi: akurasi,
    kecepatan: kecepatan,
    arah: arah,
    waktu: waktu,
  );
}

Future<_BacaanGpsBrowser> _ambilPosisiSekali({
  Duration batasWaktu = const Duration(seconds: 12),
}) {
  final nav = _jsNavigator;
  final geo = nav?['geolocation'];
  if (geo == null || geo.isUndefinedOrNull) {
    return Future.error(
      const KesalahanAkun('Browser ini tidak mendukung layanan lokasi GPS.'),
    );
  }
  final completer = Completer<_BacaanGpsBrowser>();
  final sukses = ((JSObject pos) {
    if (completer.isCompleted) return;
    final hasil = _uraiPosisiJs(pos);
    if (hasil == null) {
      completer.completeError(
        const KesalahanAkun('Data koordinat GPS belum terbaca.'),
      );
      return;
    }
    completer.complete(hasil);
  }).toJS;

  final gagal = ((JSObject err) {
    if (completer.isCompleted) return;
    final kode = _angkaJs(err, 'code')?.round() ?? 0;
    if (kode == 1) {
      completer.completeError(
        const KesalahanAkun(
          'Izin lokasi ditolak di browser. Izinkan akses Lokasi untuk situs ini di Pengaturan Safari / Browser.',
        ),
      );
    } else if (kode == 2) {
      completer.completeError(
        const KesalahanAkun(
          'Sinyal GPS tidak tersedia. Pastikan Layanan Lokasi iPhone / HP menyala.',
        ),
      );
    } else {
      completer.completeError(
        const KesalahanAkun(
          'Penguncian sinyal GPS melebihi batas waktu. Pastikan Anda berada di area dengan sinyal baik.',
        ),
      );
    }
  }).toJS;

  final opsi = <String, Object>{
    'enableHighAccuracy': true,
    'maximumAge': 5000,
    'timeout': batasWaktu.inMilliseconds,
  }.jsify();

  (geo as JSObject).callMethodVarArgs<JSAny?>('getCurrentPosition'.toJS, [
    sukses,
    gagal,
    opsi,
  ]);
  return completer.future;
}

abstract final class InfoPlatformWeb {
  static bool get aktif => true;

  static bool get pwaTerpasang {
    final nav = _jsNavigator;
    if (nav != null && _boolJs(nav, 'standalone') == true) {
      return true;
    }
    final win = _jsWindow;
    if (win != null && win.has('matchMedia')) {
      try {
        final mq = win.callMethodVarArgs<JSObject?>('matchMedia'.toJS, [
          '(display-mode: standalone)'.toJS,
        ]);
        if (mq != null && _boolJs(mq, 'matches') == true) return true;
      } catch (_) {}
    }
    return false;
  }

  static bool get perangkatIos {
    final nav = _jsNavigator;
    if (nav == null) return false;
    final ua = (_teksJs(nav, 'userAgent') ?? '').toLowerCase();
    if (ua.contains('iphone') || ua.contains('ipad') || ua.contains('ipod')) {
      return true;
    }
    final platform = _teksJs(nav, 'platform') ?? '';
    final sentuh = _angkaJs(nav, 'maxTouchPoints') ?? 0;
    return platform == 'MacIntel' && sentuh > 1;
  }

  static Uri get originHalaman {
    final win = _jsWindow;
    final loc = win?['location'];
    if (loc != null && !loc.isUndefinedOrNull) {
      final origin = _teksJs(loc as JSObject, 'origin');
      if (origin != null && origin.isNotEmpty) {
        final parsed = Uri.tryParse(origin);
        if (parsed != null) return parsed;
      }
    }
    return Uri.base;
  }

  static String? ambilTiketGoogleDariUrl() {
    final win = _jsWindow;
    final loc = win?['location'];
    if (win == null || loc == null || loc.isUndefinedOrNull) return null;
    final href = _teksJs(loc as JSObject, 'href');
    if (href == null || href.isEmpty) return null;
    final uri = Uri.tryParse(href);
    if (uri == null) return null;

    String? tiket = uri.queryParameters['google_tiket'];
    String? galat = uri.queryParameters['google_galat'];

    if ((tiket == null || tiket.isEmpty) && uri.fragment.isNotEmpty) {
      final fragParams = Uri.splitQueryString(
        uri.fragment.startsWith('?') ? uri.fragment.substring(1) : uri.fragment,
      );
      tiket = fragParams['google_tiket'];
      galat ??= fragParams['google_galat'];
    }

    if ((tiket != null && tiket.isNotEmpty) ||
        (galat != null && galat.isNotEmpty)) {
      final bersihQuery = Map<String, String>.of(uri.queryParameters)
        ..remove('google_tiket')
        ..remove('google_galat');
      final bersihUrl = Uri(
        path: uri.path.isEmpty ? '/' : uri.path,
        queryParameters: bersihQuery.isEmpty ? null : bersihQuery,
      ).toString();
      try {
        final history = win['history'];
        if (history != null && !history.isUndefinedOrNull) {
          (history as JSObject).callMethodVarArgs<JSAny?>(
            'replaceState'.toJS,
            [null, ''.toJS, bersihUrl.toJS],
          );
        }
      } catch (_) {}
    }

    if (galat != null && galat.isNotEmpty) {
      return 'GALAT:$galat';
    }
    return (tiket != null && tiket.isNotEmpty) ? tiket : null;
  }

  static void mulaiOAuthGoogleSopir(Uri alamatServer) {
    final win = _jsWindow;
    final loc = win?['location'];
    if (loc == null || loc.isUndefinedOrNull) return;
    final pathKini = _teksJs(loc as JSObject, 'pathname') ?? '/go/';
    final tujuan = alamatServer.resolve(
      '/auth/google/sopir/?kembali=${Uri.encodeQueryComponent(pathKini)}',
    );
    loc.callMethodVarArgs<JSAny?>('assign'.toJS, [tujuan.toString().toJS]);
  }
}

class WebLayananPerangkat implements LayananPerangkat {
  WebLayananPerangkat({SharedPreferencesAsync? preferensi})
    : _preferensi = preferensi ?? SharedPreferencesAsync();

  static const _kunciIzinWeb = 'tracker_go_web_izin_lokasi_ok';
  final SharedPreferencesAsync _preferensi;

  @override
  bool get pemeriksaanAsli => true;

  Future<String?> _statusPermissionGeolocation() async {
    final nav = _jsNavigator;
    final perms = nav?['permissions'];
    if (perms == null || perms.isUndefinedOrNull) return null;
    try {
      final janji = (perms as JSObject).callMethodVarArgs<JSPromise<JSObject>>(
        'query'.toJS,
        [
          <String, Object>{'name': 'geolocation'}.jsify(),
        ],
      );
      final statusObj = await janji.toDart;
      return _teksJs(statusObj, 'state');
    } catch (_) {
      return null;
    }
  }

  @override
  Future<Map<PengaturanHp, bool>> statusKesiapan() async {
    final nav = _jsNavigator;
    final adaGeo =
        nav != null &&
        nav['geolocation'] != null &&
        !nav['geolocation'].isUndefinedOrNull;
    final statePerm = await _statusPermissionGeolocation();
    final pernahSukses = await _preferensi.getBool(_kunciIzinWeb) == true;
    final lokasiOk =
        adaGeo &&
        statePerm != 'denied' &&
        (statePerm == 'granted' || pernahSukses);

    return {
      PengaturanHp.izinLokasi: lokasiOk,
      PengaturanHp.gps: lokasiOk,
      PengaturanHp.notifikasi: true,
      PengaturanHp.optimasiBaterai: true,
      PengaturanHp.mulaiOtomatis: true,
    };
  }

  @override
  Future<StatusPerangkatLengkap> statusLengkap() async => (
    kesiapan: await statusKesiapan(),
    opsiPengembang: false,
  );

  @override
  Future<Map<PengaturanHp, bool>> aturKesiapan(PengaturanHp pengaturan) async {
    if (pengaturan == PengaturanHp.izinLokasi ||
        pengaturan == PengaturanHp.gps) {
      try {
        await _ambilPosisiSekali(batasWaktu: const Duration(seconds: 12));
        await _preferensi.setBool(_kunciIzinWeb, true);
      } catch (_) {
        await _preferensi.setBool(_kunciIzinWeb, false);
      }
    } else if (pengaturan == PengaturanHp.notifikasi) {
      final win = _jsWindow;
      final notif = win?['Notification'];
      if (notif != null && !notif.isUndefinedOrNull) {
        try {
          final nObj = notif as JSObject;
          if (_teksJs(nObj, 'permission') == 'default' &&
              nObj.has('requestPermission')) {
            await nObj
                .callMethod<JSPromise<JSAny?>>('requestPermission'.toJS)
                .toDart;
          }
        } catch (_) {}
      }
    }
    return statusKesiapan();
  }

  @override
  Future<StatusPerangkatLengkap> bukaOpsiPengembang() async => statusLengkap();

  @override
  Future<bool> bukaUrlUnduhan(String url) async {
    final win = _jsWindow;
    if (win == null) return false;
    try {
      win.callMethodVarArgs<JSAny?>('open'.toJS, [
        url.toJS,
        '_blank'.toJS,
        'noopener'.toJS,
      ]);
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<({double lat, double lon})?> lokasiCuaca() async {
    final kesiapan = await statusKesiapan();
    if (kesiapan[PengaturanHp.izinLokasi] != true) return null;
    try {
      final pos = await _ambilPosisiSekali(
        batasWaktu: const Duration(seconds: 6),
      );
      return (lat: pos.lat, lon: pos.lon);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<Map<PengaturanHp, bool>> resetKesiapan() async {
    await _preferensi.remove(_kunciIzinWeb);
    return statusKesiapan();
  }
}

class _AntreanSesiWeb {
  _AntreanSesiWeb({
    required this.sessionId,
    required this.trukId,
    required this.nomorTruk,
    required this.mulaiPada,
  });

  final String sessionId;
  final int trukId;
  final String nomorTruk;
  final DateTime mulaiPada;
  final List<TitikGps> pending = [];
  final List<Map<String, Object?>> events = [];
  ({DateTime waktu, bool otomatis})? selesaiPending;
  DateTime? waktuAck;
  StatusPerjalanan? statusServer;
  int ritaseServer = 0;
  int ackCount = 0;
  bool perluDicekServer = false;

  Map<String, Object?> keJson() => {
    'sessionId': sessionId,
    'trukId': trukId,
    'nomorTruk': nomorTruk,
    'mulaiPada': mulaiPada.toUtc().toIso8601String(),
    'pending': [
      for (final t in pending)
        {
          'lat': t.lat,
          'lon': t.lon,
          'acc': t.akurasi,
          'spd': t.kecepatan,
          'brg': t.arah,
          't': t.waktu.toUtc().toIso8601String(),
          'seq': t.seq,
        },
    ],
    'events': events,
    'selesaiPending': selesaiPending == null
        ? null
        : {
            'waktu': selesaiPending!.waktu.toUtc().toIso8601String(),
            'otomatis': selesaiPending!.otomatis,
          },
    'waktuAck': waktuAck?.toUtc().toIso8601String(),
    'statusServer': statusServer?.name,
    'ritaseServer': ritaseServer,
    'ackCount': ackCount,
    'perluDicekServer': perluDicekServer,
  };

  static _AntreanSesiWeb? dariJson(Object? mentah) {
    if (mentah is! Map) return null;
    final sessionId = mentah['sessionId'] as String?;
    final trukId = (mentah['trukId'] as num?)?.toInt();
    final nomorTruk = mentah['nomorTruk'] as String?;
    final mulaiTeks = mentah['mulaiPada'] as String?;
    if (sessionId == null ||
        sessionId.isEmpty ||
        trukId == null ||
        nomorTruk == null ||
        mulaiTeks == null) {
      return null;
    }
    final mulaiPada = DateTime.tryParse(mulaiTeks)?.toLocal();
    if (mulaiPada == null) return null;
    final q = _AntreanSesiWeb(
      sessionId: sessionId,
      trukId: trukId,
      nomorTruk: nomorTruk,
      mulaiPada: mulaiPada,
    );
    if (mentah['pending'] case final List daftar) {
      for (final p in daftar) {
        if (p is! Map) continue;
        final lat = (p['lat'] as num?)?.toDouble();
        final lon = (p['lon'] as num?)?.toDouble();
        final waktu = DateTime.tryParse((p['t'] as String?) ?? '')?.toLocal();
        final seq = (p['seq'] as num?)?.toInt();
        if (lat == null || lon == null || waktu == null || seq == null) {
          continue;
        }
        q.pending.add(
          TitikGps(
            lat: lat,
            lon: lon,
            akurasi: (p['acc'] as num?)?.toDouble() ?? 15.0,
            kecepatan: (p['spd'] as num?)?.toDouble() ?? 0.0,
            arah: (p['brg'] as num?)?.toDouble() ?? 0.0,
            waktu: waktu,
            seq: seq,
            sessionId: sessionId,
          ),
        );
      }
    }
    if (mentah['events'] case final List daftarEv) {
      for (final ev in daftarEv) {
        if (ev is Map) {
          q.events.add({
            for (final e in ev.entries) e.key.toString(): e.value,
          });
        }
      }
    }
    if (mentah['selesaiPending'] case final Map sp) {
      final w = DateTime.tryParse((sp['waktu'] as String?) ?? '')?.toLocal();
      if (w != null) {
        q.selesaiPending = (waktu: w, otomatis: sp['otomatis'] == true);
      }
    }
    if (mentah['waktuAck'] case final String wa) {
      q.waktuAck = DateTime.tryParse(wa)?.toLocal();
    }
    if (mentah['statusServer'] case final String st) {
      q.statusServer = StatusPerjalanan.values
          .where((v) => v.name == st)
          .firstOrNull;
    }
    q.ritaseServer = (mentah['ritaseServer'] as num?)?.toInt() ?? 0;
    q.ackCount = (mentah['ackCount'] as num?)?.toInt() ?? 0;
    q.perluDicekServer = mentah['perluDicekServer'] == true;
    return q;
  }
}

/// Pelacakan GPS operasional berbasis Browser / iOS PWA menggunakan
/// `navigator.geolocation.watchPosition`, `Screen Wake Lock API`, `MesinRitase`,
/// dan penyimpanan antrean offline tahan-reload.
class WebTrackingService implements TrackingService {
  WebTrackingService({
    required this.api,
    SharedPreferencesAsync? preferensi,
    AreaKerja? areaMuat,
    AreaKerja? areaBongkar,
  }) : _preferensi = preferensi ?? SharedPreferencesAsync(),
       _areaMuatBawaan = areaMuat ?? DummyData.areaMuat,
       _areaBongkarBawaan = areaBongkar ?? DummyData.areaBongkar {
    _mesin = _buatMesin();
    _pasangListenerBrowser();
  }

  static const int _maksTitikPerPaket = 300;
  static const int _ambangIdleDetik = 120;
  static const Duration _batasDurasiSesi = Duration(hours: 16);
  static const Duration _pengingatDurasiSesi = Duration(hours: 12);

  final AkunSopirApi api;
  final SharedPreferencesAsync _preferensi;
  final AreaKerja _areaMuatBawaan;
  final AreaKerja _areaBongkarBawaan;

  List<AreaKerja>? _areaOperasiServer;
  late MesinRitase _mesin;

  final _pengendali = StreamController<SnapshotSesi>.broadcast(sync: true);
  final Map<String, _AntreanSesiWeb> _antreanSesi = {};
  final Map<String, SnapshotSesi> _arsip = {};
  final List<TitikGps> _jejak = [];

  int? _pengemudiIdAktif;
  int? _watchId;
  JSObject? _wakeLockSentinel;
  JSFunction? _fnVisibility;
  JSFunction? _fnOnline;
  Timer? _timerDetik;
  Timer? _timerSimpan;
  Future<void>? _pengiriman;

  int _rekamBergerakDetik = 15;
  int _rekamDiamDetik = 120;
  int _uploadDetik = 15;

  bool _aktif = false;
  bool _dibuang = false;
  bool _gpsAktif = true;
  bool _izinLokasi = true;
  bool _gagalKirim = false;
  bool _penahanLayarAktif = false;
  bool _otomatis = false;
  bool _pengingat12Jam = false;
  bool _p2hBerikutnya = false;
  bool _bateraiRendahTercatat = false;

  int _baterai = 100;
  bool _charging = true;
  int _seq = 0;
  int _generasi = 0;
  int _detikSejakUpload = 0;

  String _sessionId = '';
  String _nomorTruk = '';
  int _trukId = 0;
  String? _kendalaAktif;
  DateTime _mulaiPada = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime? _waktuRekamTerakhir;
  DateTime? _waktuGerakTerakhir;
  TitikGps? _posisi;
  _BacaanGpsBrowser? _bacaanMentahTerakhir;
  double _arahTerakhir = 0;

  List<AreaKerja> get areaOperasiAktif =>
      _areaOperasiServer ?? [_areaMuatBawaan, _areaBongkarBawaan];

  AreaKerja get areaMuatAktif =>
      areaOperasiAktif.where((a) => a.jenis == JenisArea.muat).firstOrNull ??
      _areaMuatBawaan;

  AreaKerja get areaBongkarAktif =>
      areaOperasiAktif.where((a) => a.jenis == JenisArea.bongkar).firstOrNull ??
      _areaBongkarBawaan;

  bool get penahanLayarAktif => _penahanLayarAktif;

  @override
  bool get pelacakanTersedia => true;

  @override
  Stream<SnapshotSesi> get perubahan => _pengendali.stream;

  @override
  SnapshotSesi? get terkini => _sessionId.isEmpty ? null : _bangunSnapshot();

  @override
  List<SnapshotSesi> get riwayat => [
    for (final s in _arsip.values) _salinArsip(s),
    if (_sessionId.isNotEmpty && !_aktif) _bangunSnapshot(),
  ];

  void siapkanP2hBerikutnya(bool nilai) {
    _p2hBerikutnya = nilai;
  }

  String? get _kunciPenyimpanan {
    final id = _pengemudiIdAktif;
    if (id == null || id <= 0) return null;
    return 'tracker_go_web_sesi_v1:${api.alamat.origin}:$id';
  }

  MesinRitase _buatMesin() => MesinRitase(
    areaMuat: areaMuatAktif,
    areaBongkar: areaBongkarAktif,
    jedaMaksimum: Duration(
      seconds: math.max(_rekamBergerakDetik, _rekamDiamDetik) * 2 + 30,
    ),
  );

  void _pasangListenerBrowser() {
    final doc = _jsDocument;
    final win = _jsWindow;
    if (doc != null) {
      _fnVisibility = ((JSAny? _) {
        final state = _teksJs(doc, 'visibilityState');
        if (state == 'visible' && !_dibuang) {
          if (_aktif) {
            unawaited(_aktifkanWakeLock());
            unawaited(_segarkanPosisiSaatKembali());
          }
          if (_adaPekerjaanSinkronisasi()) {
            unawaited(kirimSekarang());
          }
        }
      }).toJS;
      doc.callMethodVarArgs<JSAny?>('addEventListener'.toJS, [
        'visibilitychange'.toJS,
        _fnVisibility,
      ]);
    }
    if (win != null) {
      _fnOnline = ((JSAny? _) {
        if (!_dibuang && _adaPekerjaanSinkronisasi()) {
          unawaited(kirimSekarang());
        }
      }).toJS;
      win.callMethodVarArgs<JSAny?>('addEventListener'.toJS, [
        'online'.toJS,
        _fnOnline,
      ]);
    }
    unawaited(_bacaBateraiBrowser());
  }

  void _lepasListenerBrowser() {
    final doc = _jsDocument;
    final win = _jsWindow;
    if (doc != null && _fnVisibility != null) {
      try {
        doc.callMethodVarArgs<JSAny?>('removeEventListener'.toJS, [
          'visibilitychange'.toJS,
          _fnVisibility,
        ]);
      } catch (_) {}
    }
    if (win != null && _fnOnline != null) {
      try {
        win.callMethodVarArgs<JSAny?>('removeEventListener'.toJS, [
          'online'.toJS,
          _fnOnline,
        ]);
      } catch (_) {}
    }
  }

  Future<void> _bacaBateraiBrowser() async {
    final nav = _jsNavigator;
    if (nav == null || !nav.has('getBattery')) return;
    try {
      final bat = await nav
          .callMethod<JSPromise<JSObject>>('getBattery'.toJS)
          .toDart;
      void perbarui() {
        if (_dibuang) return;
        final lvl = _angkaJs(bat, 'level');
        final chg = _boolJs(bat, 'charging');
        if (lvl != null) _baterai = (lvl * 100).round().clamp(0, 100);
        if (chg != null) _charging = chg;
        _periksaBateraiRendah();
      }

      perbarui();
      final fn = ((JSAny? _) => perbarui()).toJS;
      bat.callMethodVarArgs<JSAny?>('addEventListener'.toJS, [
        'levelchange'.toJS,
        fn,
      ]);
      bat.callMethodVarArgs<JSAny?>('addEventListener'.toJS, [
        'chargingchange'.toJS,
        fn,
      ]);
    } catch (_) {}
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

  Future<void> _aktifkanWakeLock() async {
    if (!_aktif || _dibuang) return;
    final nav = _jsNavigator;
    final wl = nav?['wakeLock'];
    if (wl == null || wl.isUndefinedOrNull) return;
    if (_wakeLockSentinel != null &&
        _boolJs(_wakeLockSentinel!, 'released') == false) {
      _penahanLayarAktif = true;
      return;
    }
    try {
      final sentinel = await (wl as JSObject)
          .callMethodVarArgs<JSPromise<JSObject>>('request'.toJS, [
            'screen'.toJS,
          ])
          .toDart;
      if (!_aktif || _dibuang) {
        try {
          sentinel.callMethod<JSAny?>('release'.toJS);
        } catch (_) {}
        return;
      }
      _wakeLockSentinel = sentinel;
      _penahanLayarAktif = true;
      sentinel.callMethodVarArgs<JSAny?>('addEventListener'.toJS, [
        'release'.toJS,
        ((JSAny? _) {
          _penahanLayarAktif = false;
          if (!_dibuang) _pancarkan();
        }).toJS,
      ]);
      _pancarkan();
    } catch (_) {
      _penahanLayarAktif = false;
    }
  }

  Future<void> _lepasWakeLock() async {
    final s = _wakeLockSentinel;
    _wakeLockSentinel = null;
    _penahanLayarAktif = false;
    if (s == null) return;
    try {
      await s.callMethod<JSPromise<JSAny?>>('release'.toJS).toDart;
    } catch (_) {}
  }

  void _mulaiPantauGps() {
    _hentiPantauGps();
    final nav = _jsNavigator;
    final geo = nav?['geolocation'];
    if (geo == null || geo.isUndefinedOrNull) {
      _gpsAktif = false;
      _pancarkan();
      return;
    }

    final sukses = ((JSObject pos) {
      if (!_aktif || _dibuang) return;
      final bacaan = _uraiPosisiJs(pos);
      if (bacaan != null) {
        _terimaBacaanGps(bacaan);
      }
    }).toJS;

    final gagal = ((JSObject err) {
      if (!_aktif || _dibuang) return;
      final kode = _angkaJs(err, 'code')?.round() ?? 0;
      if (kode == 1) {
        if (_izinLokasi) {
          _izinLokasi = false;
          _catatKejadian('permission_revoked');
          _mesin.dataHilang();
          _pancarkan();
        }
      } else if (kode == 2) {
        if (_gpsAktif) {
          _gpsAktif = false;
          _catatKejadian('gps_off');
          _mesin.dataHilang();
          _pancarkan();
        }
      }
    }).toJS;

    final opsi = <String, Object>{
      'enableHighAccuracy': true,
      'maximumAge': 0,
      'timeout': 15000,
    }.jsify();

    final id = (geo as JSObject).callMethodVarArgs<JSNumber?>(
      'watchPosition'.toJS,
      [sukses, gagal, opsi],
    );
    _watchId = id?.toDartInt;
  }

  void _hentiPantauGps() {
    final id = _watchId;
    _watchId = null;
    if (id == null) return;
    final nav = _jsNavigator;
    final geo = nav?['geolocation'];
    if (geo == null || geo.isUndefinedOrNull) return;
    try {
      (geo as JSObject).callMethodVarArgs<JSAny?>('clearWatch'.toJS, [id.toJS]);
    } catch (_) {}
  }

  Future<void> _segarkanPosisiSaatKembali() async {
    if (!_aktif || _dibuang) return;
    try {
      final bacaan = await _ambilPosisiSekali(
        batasWaktu: const Duration(seconds: 8),
      );
      if (_aktif && !_dibuang) {
        _terimaBacaanGps(bacaan, paksaRekam: true);
      }
    } catch (_) {}
  }

  void _terimaBacaanGps(_BacaanGpsBrowser bacaan, {bool paksaRekam = false}) {
    if (!_gpsAktif) {
      _gpsAktif = true;
      _catatKejadian('gps_on');
    }
    if (!_izinLokasi) {
      _izinLokasi = true;
    }

    final sekarang = DateTime.now();
    final titikKini = LatLng(bacaan.lat, bacaan.lon);
    var kecepatan = bacaan.kecepatan ?? 0.0;
    var arah = bacaan.arah ?? _arahTerakhir;

    if (_bacaanMentahTerakhir case final prev?) {
      final titikPrev = LatLng(prev.lat, prev.lon);
      final jarak = jarakMeter(titikPrev, titikKini);
      final dt =
          bacaan.waktu.difference(prev.waktu).inMilliseconds / 1000.0;
      if (bacaan.kecepatan == null && dt >= 0.8 && bacaan.akurasi <= 45) {
        kecepatan = jarak < 1.5 ? 0.0 : (jarak / dt).clamp(0.0, 42.0);
      }
      if (bacaan.arah == null && jarak >= 3.0 && bacaan.akurasi <= 45) {
        arah = arahDerajat(titikPrev, titikKini);
      }
    }
    _bacaanMentahTerakhir = bacaan;
    _arahTerakhir = arah;

    if (kecepatan >= 1.1) {
      _waktuGerakTerakhir = sekarang;
    }

    final diamLama =
        _waktuGerakTerakhir == null ||
        sekarang.difference(_waktuGerakTerakhir!).inSeconds >= _ambangIdleDetik;
    final intervalRekam = diamLama ? _rekamDiamDetik : _rekamBergerakDetik;

    final perluRekam =
        paksaRekam ||
        _waktuRekamTerakhir == null ||
        sekarang.difference(_waktuRekamTerakhir!).inSeconds >= intervalRekam;

    // Tetap perbarui posisi visual truk pada peta secara responsif.
    final titikVisual = TitikGps(
      lat: bacaan.lat,
      lon: bacaan.lon,
      akurasi: bacaan.akurasi,
      kecepatan: kecepatan,
      arah: arah,
      waktu: sekarang,
      seq: _posisi?.seq ?? 0,
      sessionId: _sessionId,
    );

    if (!perluRekam) {
      _posisi = titikVisual;
      _pancarkan();
      return;
    }

    _waktuRekamTerakhir = sekarang;
    final titikRekam = TitikGps(
      lat: bacaan.lat,
      lon: bacaan.lon,
      akurasi: bacaan.akurasi,
      kecepatan: kecepatan,
      arah: arah,
      waktu: sekarang,
      seq: _seq++,
      sessionId: _sessionId,
    );
    _posisi = titikRekam;
    _antreanSesi[_sessionId]?.pending.add(titikRekam);
    _jejak.add(titikRekam);
    if (_jejak.length > SnapshotSesi.maksJejak) _jejak.removeAt(0);
    _mesin.proses(
      titikRekam.posisi,
      titikRekam.waktu,
      akurasi: titikRekam.akurasi,
      kecepatan: titikRekam.kecepatan,
    );
    _jadwalkanSimpan();
    _pancarkan();
  }

  SnapshotSesi _salinArsip(SnapshotSesi s) {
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
      belumTerkirim: q?.pending.length ?? 0,
      titikTerkirim: q?.ackCount ?? s.titikTerkirim,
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

  SnapshotSesi _bangunSnapshot() {
    final sekarang = DateTime.now();
    final durasi = _aktif
        ? sekarang.difference(_mulaiPada)
        : (_antreanSesi[_sessionId]?.selesaiPending?.waktu ?? sekarang)
              .difference(_mulaiPada);
    final durasiAman = durasi.isNegative ? Duration.zero : durasi;
    final q = _antreanSesi[_sessionId];
    final semuaTerkirim =
        (q?.pending.isEmpty ?? true) && q?.statusServer != null;
    return SnapshotSesi(
      sessionId: _sessionId,
      nomorTruk: _nomorTruk,
      aktif: _aktif,
      waktu: _aktif
          ? sekarang
          : (q?.selesaiPending?.waktu ?? _posisi?.waktu ?? sekarang),
      durasi: durasiAman,
      posisi: _posisi,
      jejak: List.unmodifiable(_jejak),
      status: semuaTerkirim ? q!.statusServer! : _mesin.status,
      ritase: math.max(_mesin.ritase, q?.ritaseServer ?? 0),
      belumTerkirim: q?.pending.length ?? 0,
      titikTerkirim: q?.ackCount ?? 0,
      kirimTerakhir: q?.waktuAck,
      gpsAktif: _gpsAktif,
      izinLokasi: _izinLokasi,
      baterai: _baterai,
      sedangDicas: _charging,
      sedangKirim: _pengiriman != null,
      gagalKirim: _gagalKirim,
      pengingat12Jam: _pengingat12Jam,
      otomatis: _otomatis,
      perluDicek: _mesin.perluDicek || (q?.perluDicekServer ?? false),
      selesaiTerkonfirmasi: _aktif || q?.selesaiPending == null,
      kendalaAktif: _aktif ? _kendalaAktif : null,
    );
  }

  void _pancarkan() {
    if (!_dibuang && _sessionId.isNotEmpty) {
      _pengendali.add(_bangunSnapshot());
    }
  }

  void _catatKejadian(String jenis) {
    if (!_aktif || _sessionId.isEmpty) return;
    final q = _antreanSesi[_sessionId];
    if (q == null) return;
    q.events.add({
      't': DateTime.now().toUtc().toIso8601String(),
      'type': jenis,
    });
    _jadwalkanSimpan();
  }

  void _terapkanKonfigurasi(KonfigurasiTelemetri k) {
    _rekamBergerakDetik = k.rekamBergerakDetik;
    _rekamDiamDetik = k.rekamDiamDetik;
    _uploadDetik = k.uploadDetik;
  }

  void _pasangTimerDetik() {
    _timerDetik?.cancel();
    _timerDetik = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_aktif || _dibuang) return;
      final durasi = DateTime.now().difference(_mulaiPada);
      if (durasi >= _batasDurasiSesi) {
        _otomatis = true;
        unawaited(selesai());
        return;
      }
      if (durasi >= _pengingatDurasiSesi) {
        _pengingat12Jam = true;
      }
      _detikSejakUpload++;
      if (_detikSejakUpload >= _uploadDetik) {
        _detikSejakUpload = 0;
        if (_adaPekerjaanSinkronisasi()) {
          unawaited(kirimSekarang());
        }
      }
      _pancarkan();
    });
  }

  Future<void> aturKonteksAkun({required int? pengemudiId}) async {
    if (_dibuang) return;
    if (pengemudiId == null || pengemudiId <= 0) {
      await bersihkanKonteksAkun(hapusToken: false);
      return;
    }
    if (_pengemudiIdAktif == pengemudiId && _sessionId.isNotEmpty) return;
    _pengemudiIdAktif = pengemudiId;
    await _pulihkanDariPenyimpanan();
  }

  Future<void> bersihkanKonteksAkun({bool hapusToken = false}) async {
    _timerDetik?.cancel();
    _timerDetik = null;
    _timerSimpan?.cancel();
    _timerSimpan = null;
    _hentiPantauGps();
    await _lepasWakeLock();
    if (hapusToken) {
      final kunci = _kunciPenyimpanan;
      if (kunci != null) await _preferensi.remove(kunci);
    }
    _pengemudiIdAktif = null;
    _aktif = false;
    _sessionId = '';
    _nomorTruk = '';
    _trukId = 0;
    _posisi = null;
    _jejak.clear();
    _antreanSesi.clear();
    _arsip.clear();
    _areaOperasiServer = null;
  }

  void _jadwalkanSimpan() {
    if (_dibuang || _kunciPenyimpanan == null) return;
    _timerSimpan ??= Timer(const Duration(milliseconds: 600), () {
      _timerSimpan = null;
      unawaited(_simpanKePenyimpanan());
    });
  }

  Future<void> _simpanKePenyimpanan() async {
    final kunci = _kunciPenyimpanan;
    if (kunci == null || _dibuang) return;
    try {
      final data = {
        'aktif': _aktif,
        'sessionId': _sessionId,
        'nomorTruk': _nomorTruk,
        'trukId': _trukId,
        'mulaiPada': _mulaiPada.toUtc().toIso8601String(),
        'seq': _seq,
        'kendalaAktif': _kendalaAktif,
        'otomatis': _otomatis,
        'pengingat12Jam': _pengingat12Jam,
        'rekamBergerakDetik': _rekamBergerakDetik,
        'rekamDiamDetik': _rekamDiamDetik,
        'uploadDetik': _uploadDetik,
        'jejak': [
          for (final t in _jejak)
            {
              'lat': t.lat,
              'lon': t.lon,
              'acc': t.akurasi,
              'spd': t.kecepatan,
              'brg': t.arah,
              't': t.waktu.toUtc().toIso8601String(),
              'seq': t.seq,
            },
        ],
        'antrean': [for (final q in _antreanSesi.values) q.keJson()],
        'arsip': [
          for (final s in _arsip.values)
            {
              'sessionId': s.sessionId,
              'nomorTruk': s.nomorTruk,
              'waktu': s.waktu.toUtc().toIso8601String(),
              'durasiDetik': s.durasi.inSeconds,
              'status': s.status.name,
              'ritase': s.ritase,
              'titikTerkirim': s.titikTerkirim,
              'otomatis': s.otomatis,
              'perluDicek': s.perluDicek,
            },
        ],
      };
      await _preferensi.setString(kunci, jsonEncode(data));
    } catch (_) {}
  }

  Future<void> _pulihkanDariPenyimpanan() async {
    final kunci = _kunciPenyimpanan;
    if (kunci == null || _dibuang) return;
    try {
      final mentah = await _preferensi.getString(kunci);
      if (mentah == null || mentah.isEmpty) return;
      final obj = jsonDecode(mentah);
      if (obj is! Map<String, dynamic>) return;

      _antreanSesi.clear();
      if (obj['antrean'] case final List daftarQ) {
        for (final item in daftarQ) {
          final q = _AntreanSesiWeb.dariJson(item);
          if (q != null) _antreanSesi[q.sessionId] = q;
        }
      }

      _arsip.clear();
      if (obj['arsip'] case final List daftarArsip) {
        for (final a in daftarArsip) {
          if (a is! Map) continue;
          final sid = a['sessionId'] as String?;
          final nTruk = a['nomorTruk'] as String?;
          final w = DateTime.tryParse((a['waktu'] as String?) ?? '')?.toLocal();
          if (sid == null || nTruk == null || w == null) continue;
          final st =
              StatusPerjalanan.values
                  .where((v) => v.name == a['status'])
                  .firstOrNull ??
              StatusPerjalanan.kosong;
          _arsip[sid] = SnapshotSesi(
            sessionId: sid,
            nomorTruk: nTruk,
            waktu: w,
            durasi: Duration(
              seconds: (a['durasiDetik'] as num?)?.toInt() ?? 0,
            ),
            posisi: null,
            jejak: const [],
            status: st,
            ritase: (a['ritase'] as num?)?.toInt() ?? 0,
            belumTerkirim: _antreanSesi[sid]?.pending.length ?? 0,
            titikTerkirim: (a['titikTerkirim'] as num?)?.toInt() ?? 0,
            kirimTerakhir: _antreanSesi[sid]?.waktuAck,
            gpsAktif: true,
            baterai: _baterai,
            sedangDicas: _charging,
            otomatis: a['otomatis'] == true,
            perluDicek: a['perluDicek'] == true,
            selesaiTerkonfirmasi: _antreanSesi[sid]?.selesaiPending == null,
          );
        }
      }

      _sessionId = (obj['sessionId'] as String?) ?? '';
      _nomorTruk = (obj['nomorTruk'] as String?) ?? '';
      _trukId = (obj['trukId'] as num?)?.toInt() ?? 0;
      _mulaiPada =
          DateTime.tryParse((obj['mulaiPada'] as String?) ?? '')?.toLocal() ??
          DateTime.now();
      _seq = (obj['seq'] as num?)?.toInt() ?? 0;
      _kendalaAktif = obj['kendalaAktif'] as String?;
      _otomatis = obj['otomatis'] == true;
      _pengingat12Jam = obj['pengingat12Jam'] == true;
      _rekamBergerakDetik =
          (obj['rekamBergerakDetik'] as num?)?.toInt() ?? _rekamBergerakDetik;
      _rekamDiamDetik =
          (obj['rekamDiamDetik'] as num?)?.toInt() ?? _rekamDiamDetik;
      _uploadDetik = (obj['uploadDetik'] as num?)?.toInt() ?? _uploadDetik;
      _mesin = _buatMesin();

      _jejak.clear();
      if (obj['jejak'] case final List daftarJejak) {
        for (final p in daftarJejak) {
          if (p is! Map) continue;
          final lat = (p['lat'] as num?)?.toDouble();
          final lon = (p['lon'] as num?)?.toDouble();
          final w = DateTime.tryParse((p['t'] as String?) ?? '')?.toLocal();
          final seq = (p['seq'] as num?)?.toInt();
          if (lat == null || lon == null || w == null || seq == null) continue;
          final titik = TitikGps(
            lat: lat,
            lon: lon,
            akurasi: (p['acc'] as num?)?.toDouble() ?? 15.0,
            kecepatan: (p['spd'] as num?)?.toDouble() ?? 0.0,
            arah: (p['brg'] as num?)?.toDouble() ?? 0.0,
            waktu: w,
            seq: seq,
            sessionId: _sessionId,
          );
          _jejak.add(titik);
          _mesin.proses(
            titik.posisi,
            titik.waktu,
            akurasi: titik.akurasi,
            kecepatan: titik.kecepatan,
          );
        }
      }
      _posisi = _jejak.isNotEmpty ? _jejak.last : null;
      _aktif = obj['aktif'] == true && _sessionId.isNotEmpty;

      if (_aktif) {
        final umur = DateTime.now().difference(_mulaiPada);
        if (umur >= _batasDurasiSesi) {
          _aktif = false;
          _otomatis = true;
          _antreanSesi[_sessionId]?.selesaiPending = (
            waktu: _mulaiPada.add(_batasDurasiSesi),
            otomatis: true,
          );
          await _simpanKePenyimpanan();
        } else {
          _mulaiPantauGps();
          unawaited(_aktifkanWakeLock());
          _pasangTimerDetik();
        }
      }
      _pancarkan();
      if (_adaPekerjaanSinkronisasi()) {
        unawaited(kirimSekarang());
      }
    } catch (_) {}
  }

  @override
  Future<void> mulai({required String nomorTruk, int? trukId}) async {
    if (_dibuang) throw StateError('Layanan sudah ditutup');
    if (_aktif) return;
    if (trukId == null) {
      throw const KesalahanAkun('Nomor lambung tidak tersedia.');
    }

    // Kunci sinyal GPS pertama sebelum membuka shift di server.
    final bacaanAwal = await _ambilPosisiSekali(
      batasWaktu: const Duration(seconds: 14),
    );
    await _preferensi.setBool(WebLayananPerangkat._kunciIzinWeb, true);

    final generasi = _generasi;
    final info = await api.mulaiShift(
      trukId: trukId,
      mulai: DateTime.now(),
      simulasi: false,
    );
    if (_dibuang || generasi != _generasi) return;

    if (_sessionId.isNotEmpty) {
      _arsip[_sessionId] = _bangunSnapshot();
    }
    if (info.areaOperasi != null && info.areaOperasi!.isNotEmpty) {
      _areaOperasiServer = info.areaOperasi;
    }
    _terapkanKonfigurasi(info.konfigurasi);
    _mesin = _buatMesin();

    _sessionId = info.sessionId;
    _nomorTruk = nomorTruk;
    _trukId = info.trukId;
    _mulaiPada = info.mulai.toLocal();
    _seq = 0;
    _detikSejakUpload = 0;
    _waktuRekamTerakhir = null;
    _waktuGerakTerakhir = null;
    _bacaanMentahTerakhir = null;
    _jejak.clear();
    _posisi = null;
    _gpsAktif = true;
    _izinLokasi = true;
    _otomatis = false;
    _pengingat12Jam = false;
    _bateraiRendahTercatat = false;
    _kendalaAktif = null;

    _antreanSesi.putIfAbsent(
      _sessionId,
      () => _AntreanSesiWeb(
        sessionId: _sessionId,
        trukId: info.trukId,
        nomorTruk: nomorTruk,
        mulaiPada: _mulaiPada,
      ),
    );
    _aktif = true;
    if (_p2hBerikutnya) {
      _p2hBerikutnya = false;
      _catatKejadian('pre_trip_ok');
    }
    _terimaBacaanGps(bacaanAwal, paksaRekam: true);
    _periksaBateraiRendah();
    _mulaiPantauGps();
    unawaited(_aktifkanWakeLock());
    _pasangTimerDetik();
    await _simpanKePenyimpanan();
    _pancarkan();
    unawaited(kirimSekarang());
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
        final daftarSesi = _antreanSesi.values.toList();
        var adaGagal = false;
        for (final q in daftarSesi) {
          try {
            while (q.pending.isNotEmpty || q.events.isNotEmpty) {
              final paketTitik = q.pending.take(_maksTitikPerPaket).toList();
              final paketEvent = q.events.take(100).toList();
              final waktuKirim = DateTime.now();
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
                if (diakui) terhapus++;
                return diakui;
              });
              q.ackCount += terhapus;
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
        if (!_dibuang && generasi == _generasi) {
          _gagalKirim = adaGagal;
          await _simpanKePenyimpanan();
        }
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
    _jadwalkanSimpan();
    _pancarkan();
    unawaited(kirimSekarang());
  }

  @override
  Future<void> selesai() async {
    if (!_aktif || _dibuang) return;
    final generasi = _generasi;
    final id = _sessionId;
    final waktuSelesai = DateTime.now();
    _aktif = false;
    _kendalaAktif = null;
    _timerDetik?.cancel();
    _timerDetik = null;
    _hentiPantauGps();
    await _lepasWakeLock();
    _antreanSesi[id]?.selesaiPending = (
      waktu: waktuSelesai,
      otomatis: _otomatis,
    );
    await _simpanKePenyimpanan();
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
    _timerDetik?.cancel();
    _timerDetik = null;
    _timerSimpan?.cancel();
    _timerSimpan = null;
    _hentiPantauGps();
    await _lepasWakeLock();
    final kunci = _kunciPenyimpanan;
    if (kunci != null) await _preferensi.remove(kunci);
    _aktif = false;
    _pengiriman = null;
    _antreanSesi.clear();
    _arsip.clear();
    _jejak.clear();
    _sessionId = '';
    _nomorTruk = '';
    _trukId = 0;
    _posisi = null;
    _seq = 0;
    _gpsAktif = true;
    _izinLokasi = true;
    _gagalKirim = false;
    _otomatis = false;
    _pengingat12Jam = false;
    _kendalaAktif = null;
    _mesin.reset();
  }

  @override
  void dispose() {
    if (_dibuang) return;
    _dibuang = true;
    _generasi++;
    _aktif = false;
    _timerDetik?.cancel();
    _timerSimpan?.cancel();
    _hentiPantauGps();
    _lepasListenerBrowser();
    unawaited(_lepasWakeLock());
    _pengendali.close();
  }
}
