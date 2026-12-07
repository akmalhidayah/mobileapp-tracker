import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/nama_rute.dart';
import '../core/utils/format.dart';
import '../data/dummy/dummy_data.dart';
import '../data/models/pengaturan_hp.dart';
import '../data/models/area_kerja.dart';
import '../data/models/rute.dart';
import '../data/models/ringkasan_sesi.dart';
import '../data/models/snapshot_sesi.dart';
import '../data/models/supir.dart';
import '../data/models/truk.dart';
import '../data/services/akun_sopir_api.dart';
import '../data/services/api_tracking_service.dart';
import '../data/services/layanan_perangkat.dart';
import '../data/services/login_google.dart';
import '../data/services/native_tracking_service.dart';
import '../data/services/tracking_service.dart';
import '../data/services/web_pelacakan.dart';

typedef RekapHarianSopir = ({
  int jumlahSesi,
  int totalRitase,
  num estimasiTon,
  Duration totalDurasi,
});

class AppState extends ChangeNotifier {
  AppState({
    required this._layanan,
    AkunSopirApi? apiAkun,
    LayananPerangkat? layananPerangkat,
    this._preferensi,
    this.loginDemo = false,
  }) : _api = apiAkun,
       _perangkat = layananPerangkat {
    _langganan = _layanan.perubahan.listen((s) {
      _sesi = s;
      if (_perangkat != null && s.aktif) {
        _opsiPengembangPerangkat = s.opsiPengembangAktif;
      }
      _ikatSesiKeSupirAktif(s);
      _periksaPembaruanCuacaSesi(s);
      _beriTahu();
    });
  }
  final TrackingService _layanan;
  final AkunSopirApi? _api;
  final LayananPerangkat? _perangkat;
  final SharedPreferencesAsync? _preferensi;
  static const _kunciKesiapan = 'tracker_tonasa_kesiapan_simulasi';
  late final StreamSubscription<SnapshotSesi> _langganan;
  Supir? _supir;
  bool _setuju = false, _mulai = false, _selesai = false, _dibuang = false;
  bool _opsiPengembangPerangkat = false;
  InfoPembaruanAplikasi? _pembaruanAplikasi;
  InfoCuacaRute? _cuacaRute;
  DateTime? _waktuMuatCuaca;
  double? _latCuacaTerakhir;
  double? _lonCuacaTerakhir;
  bool _sedangMuatCuaca = false;
  final _kesiapan = Map<PengaturanHp, bool>.of(DummyData.kesiapanAwal);
  Truk? _truk;
  SnapshotSesi? _sesi;
  final _identitasSesi = <String, ({String hp, Truk truk})>{};
  bool _akunSibuk = false;
  String? pesanAkun;
  bool get akunSibuk => _akunSibuk;
  final bool loginDemo;
  bool get loginTersedia => _api != null || loginDemo;
  bool get tampilkanMasukGoogle => loginTersedia;
  bool get loginGoogleTersedia =>
      _api != null && !loginDemo && (LoginGoogle.platformDidukung || kIsWeb);
  bool get modeWebPwa => kIsWeb && InfoPlatformWeb.aktif;
  bool get pwaSudahDiHomeScreen => InfoPlatformWeb.pwaTerpasang;
  bool get webPerangkatIos => InfoPlatformWeb.perangkatIos;
  bool get penahanLayarWebAktif => switch (_layanan) {
    final WebTrackingService web => web.penahanLayarAktif,
    _ => false,
  };
  bool get profilDapatDiedit => _api != null && sudahMasuk && !sesiAktif;
  bool get pelacakanTersedia => _layanan.pelacakanTersedia;
  bool get kesiapanAsli => _perangkat?.pemeriksaanAsli ?? false;
  bool _tileGagal = false;
  String _modePeta = 'ringkas';
  void _beriTahu() {
    if (!_dibuang) notifyListeners();
  }

  bool get sudahMasuk => _supir != null;
  bool get perluPulihkanLogin => _api != null && !sudahMasuk;
  Supir? get supir => _supir;

  String? get _kunciAkunAktif {
    final s = _supir;
    if (s == null) return null;
    final origin = _api?.alamat.origin ?? 'demo';
    final identitas = s.id != null ? 'id:${s.id}' : 'hp:${_kunciHp(s.noHp)}';
    return '$origin|$identitas';
  }

  String _kunciSesiAkun(String kunciAkun, String sessionId) =>
      '$kunciAkun|$sessionId';
  static String normalisasiHp(String nilai) =>
      nilai.replaceAll(RegExp(r'[\s+().-]'), '');
  static bool hpValid(String nilai) =>
      RegExp(r'^\d{10,15}$').hasMatch(normalisasiHp(nilai));
  static bool pinValid(String nilai) => RegExp(r'^\d{6}$').hasMatch(nilai);

  /// Kunci pencocokan nomor HP: awalan 62 disamakan dengan 0.
  static String _kunciHp(String nilai) {
    final n = normalisasiHp(nilai);
    return n.startsWith('62') ? '0${n.substring(2)}' : n;
  }

  /// Akun supir untuk nomor [noHp], atau null jika belum terdaftar.
  static Supir? cariAkun(String noHp) {
    final kunci = _kunciHp(noHp);
    for (final akun in DummyData.akunSupir) {
      if (_kunciHp(akun.noHp) == kunci) return akun;
    }
    return null;
  }

  Future<bool> pulihkanLogin() => _ubahAkun(() async {
    if (_perangkat != null) {
      await segarkanKesiapanPerangkat();
    } else {
      final kesiapan = await _preferensi?.getStringList(_kunciKesiapan);
      if (kesiapan != null) {
        for (final pengaturan in PengaturanHp.values) {
          _kesiapan[pengaturan] = kesiapan.contains(pengaturan.name);
        }
      }
    }
    final api = _api;
    if (kIsWeb && api != null) {
      final tiketAtauGalat = InfoPlatformWeb.ambilTiketGoogleDariUrl();
      if (tiketAtauGalat != null) {
        if (tiketAtauGalat.startsWith('GALAT:')) {
          throw KesalahanAkun(tiketAtauGalat.substring(6));
        }
        final profilTiket = await api.tukarTiketGoogleWeb(tiketAtauGalat);
        _terapkanProfil(profilTiket);
        await _pulihkanSesiNative();
        return;
      }
    }
    final profil = await api?.pulihkan();
    if (profil != null) {
      _terapkanProfil(profil);
      await _pulihkanSesiNative();
    }
    unawaited(periksaPembaruanAplikasi());
  });

  Future<void> segarkanKesiapanPerangkat() async {
    final perangkat = _perangkat;
    if (perangkat == null || _dibuang) return;
    final terbaru = await perangkat.statusLengkap();
    if (_dibuang) return;
    _kesiapan
      ..clear()
      ..addAll(terbaru.kesiapan);
    _opsiPengembangPerangkat = terbaru.opsiPengembang;
    _beriTahu();
  }

  bool get opsiPengembangAktif => _opsiPengembangPerangkat;
  InfoPembaruanAplikasi? get pembaruanAplikasi => _pembaruanAplikasi;
  InfoCuacaRute? get cuacaRute => _cuacaRute;
  bool get sedangMuatCuaca => _sedangMuatCuaca;

  static const InfoCuacaRute _cuacaDemo = (
    diperbarui: '16:30 WITA',
    tingkat: 'waspada',
    pesanK3:
        'Jalur hauling basah · Jaga jarak pengereman aman & pastikan terpal bak clinker tertutup rapat.',
    lokasiAnda: (
      nama: 'Bungoro, Kab. Pangkep',
      suhuC: 28,
      kondisi: 'Hujan sedang',
      kategori: 'hujan',
      peluangHujan: 80,
      anginKmh: 14,
      siang: true,
    ),
    muat: (
      nama: 'Tambang Tonasa',
      suhuC: 28,
      kondisi: 'Hujan sedang',
      kategori: 'hujan',
      peluangHujan: 80,
      anginKmh: 14,
      siang: true,
    ),
    bongkar: (
      nama: 'Dermaga Biringkassi',
      suhuC: 30,
      kondisi: 'Berawan',
      kategori: 'berawan',
      peluangHujan: 45,
      anginKmh: 18,
      siang: true,
    ),
  );

  void _periksaPembaruanCuacaSesi(SnapshotSesi s) {
    if (_dibuang ||
        _sedangMuatCuaca ||
        loginDemo ||
        !s.aktif ||
        s.posisi == null ||
        _api == null ||
        _perangkat == null ||
        !sudahMasuk) {
      return;
    }
    final waktuTerakhir = _waktuMuatCuaca;
    if (waktuTerakhir == null) return;
    final selisih = DateTime.now().difference(waktuTerakhir);
    final berpindahJauh =
        _latCuacaTerakhir != null &&
        _lonCuacaTerakhir != null &&
        ((s.posisi!.lat - _latCuacaTerakhir!).abs() >= 0.03 ||
            (s.posisi!.lon - _lonCuacaTerakhir!).abs() >= 0.03);
    if (selisih >= const Duration(minutes: 10) ||
        (berpindahJauh && selisih >= const Duration(minutes: 4))) {
      unawaited(segarkanCuacaRute(paksa: true));
    }
  }

  Future<void> segarkanCuacaRute({bool paksa = false}) async {
    if (_dibuang || _sedangMuatCuaca) return;
    if (loginDemo) {
      if (_cuacaRute != _cuacaDemo) {
        _cuacaRute = _cuacaDemo;
        _beriTahu();
      }
      return;
    }
    final api = _api;
    if (api == null || !sudahMasuk) return;
    final kini = DateTime.now();
    if (!paksa &&
        _cuacaRute != null &&
        _waktuMuatCuaca != null &&
        kini.difference(_waktuMuatCuaca!) < const Duration(minutes: 10)) {
      return;
    }
    _sedangMuatCuaca = true;
    _beriTahu();
    try {
      final posSesi = _sesi?.aktif == true ? _sesi?.posisi : null;
      final koordinat = posSesi != null
          ? (lat: posSesi.lat, lon: posSesi.lon)
          : await _perangkat?.lokasiCuaca();
      if (_dibuang) return;
      final hasil = await api.ambilCuacaRute(
        lat: koordinat?.lat,
        lon: koordinat?.lon,
      );
      if (_dibuang) return;
      if (hasil != null) {
        _cuacaRute = hasil;
        _waktuMuatCuaca = DateTime.now();
        _latCuacaTerakhir = koordinat?.lat;
        _lonCuacaTerakhir = koordinat?.lon;
      }
    } finally {
      if (!_dibuang) {
        _sedangMuatCuaca = false;
        _beriTahu();
      }
    }
  }

  Future<void> periksaPembaruanAplikasi() async {
    final api = _api;
    if (api == null ||
        _perangkat == null ||
        loginDemo ||
        _dibuang ||
        defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    final info = await api.periksaPembaruan();
    if (_dibuang) return;
    if (_pembaruanAplikasi != info) {
      _pembaruanAplikasi = info;
      _beriTahu();
    }
  }

  Future<bool> unduhPembaruanAplikasi() async {
    final info = _pembaruanAplikasi;
    final perangkat = _perangkat;
    if (info == null || perangkat == null || _dibuang) return false;
    return perangkat.bukaUrlUnduhan(info.urlUnduh.toString());
  }

  Future<void> bukaPengaturanOpsiPengembang() async {
    final perangkat = _perangkat;
    if (perangkat == null || _dibuang) return;
    final terbaru = await perangkat.bukaOpsiPengembang();
    if (_dibuang) return;
    _kesiapan
      ..clear()
      ..addAll(terbaru.kesiapan);
    _opsiPengembangPerangkat = terbaru.opsiPengembang;
    _beriTahu();
  }

  Future<void> _pulihkanSesiNative() async {
    final idPengemudi = _supir?.id;
    if (_layanan case final NativeTrackingService native) {
      await native.aturKonteksAkun(pengemudiId: idPengemudi);
      _sesi = native.terkini;
      if (idPengemudi != null) {
        if (_sesi case final aktif?) _ikatSesiKeSupirAktif(aktif);
        for (final item in native.riwayat) {
          _ikatSesiKeSupirAktif(item);
        }
      }
    } else if (_layanan case final WebTrackingService web) {
      await web.aturKonteksAkun(pengemudiId: idPengemudi);
      _sesi = web.terkini;
      if (idPengemudi != null) {
        if (_sesi case final aktif?) _ikatSesiKeSupirAktif(aktif);
        for (final item in web.riwayat) {
          _ikatSesiKeSupirAktif(item);
        }
      }
    }
  }

  void _ikatSesiKeSupirAktif(SnapshotSesi s) {
    final supirAktif = _supir;
    final kunciAkun = _kunciAkunAktif;
    final butuhIdServer =
        _layanan is NativeTrackingService || _layanan is WebTrackingService;
    if (supirAktif == null ||
        kunciAkun == null ||
        s.sessionId.isEmpty ||
        (butuhIdServer && supirAktif.id == null)) {
      return;
    }
    final kunciSesi = _kunciSesiAkun(kunciAkun, s.sessionId);
    if (_identitasSesi.containsKey(kunciSesi)) return;
    final cocok =
        daftarTruk.where((t) => t.nomor == s.nomorTruk).firstOrNull ??
        _truk ??
        Truk(
          nomor: s.nomorTruk,
          jenis: 'Dump truck',
          vendorId: supirAktif.vendor.id,
          kapasitasTon: 30,
        );
    _identitasSesi[kunciSesi] = (hp: kunciAkun, truk: cocok);
  }

  void _terapkanProfil(ProfilSopir profil) {
    _supir = profil.supir;
    _setuju = profil.sudahSetuju;
    _truk = daftarTruk
        .where((truk) => truk.id == profil.trukTerpilihId)
        .firstOrNull;
  }

  Future<bool> masuk({required String noHp, required String pin}) async {
    if (sudahMasuk ||
        sesiAktif ||
        sibuk ||
        _akunSibuk ||
        !hpValid(noHp) ||
        !pinValid(pin)) {
      return false;
    }
    return _ubahAkun(() async {
      final api = _api;
      if (api != null) {
        await _siapkanLoginServer(await api.masuk(noHp: noHp, pin: pin));
      } else if (loginDemo) {
        final akun = cariAkun(noHp);
        if (akun == null || pin != '123456') {
          throw const KesalahanAkun('Periksa kembali nomor HP dan PIN Anda.');
        }
        _supir = Supir(
          nama: akun.nama,
          noHp: normalisasiHp(noHp),
          vendor: akun.vendor,
        );
        _sesi = null;
      } else {
        throw const KesalahanAkun(
          'Server login belum dikonfigurasi. Hubungi admin.',
        );
      }
    });
  }

  Future<void> _siapkanLoginServer(ProfilSopir profil) async {
    _terapkanProfil(profil);
    if (_perangkat != null) await segarkanKesiapanPerangkat();
    await _pulihkanSesiNative();
    if (_layanan is! NativeTrackingService && _layanan is! WebTrackingService) {
      _sesi = null;
    }
    unawaited(periksaPembaruanAplikasi());
  }

  Future<bool> masukGoogle() async {
    if (sudahMasuk || sesiAktif || sibuk || _akunSibuk) return false;
    final api = _api;
    if (loginDemo || api == null) {
      pesanAkun = loginDemo
          ? 'Mode demo memakai nomor HP dan PIN contoh di bawah.'
          : 'Server login belum dikonfigurasi. Hubungi admin.';
      _beriTahu();
      return false;
    }
    if (kIsWeb && InfoPlatformWeb.aktif) {
      InfoPlatformWeb.mulaiOAuthGoogleSopir(api.alamat);
      return false;
    }
    if (!LoginGoogle.platformDidukung) {
      pesanAkun = 'Login Google aplikasi sopir tersedia di Android dan versi Web PWA. Gunakan nomor HP dan PIN pada perangkat ini.';
      _beriTahu();
      return false;
    }
    final berhasil = await _ubahAkun(() async {
      final clientId = LoginGoogle.clientIdBawaan.isNotEmpty
          ? LoginGoogle.clientIdBawaan
          : await api.ambilClientIdGoogle();
      final token = await LoginGoogle.pilihAkun(clientId: clientId);
      if (token != null) {
        await _siapkanLoginServer(await api.masukGoogle(token));
      }
    });
    return berhasil && sudahMasuk;
  }

  Future<bool> hubungkanGoogle(String pin) async {
    final api = _api;
    if (api == null ||
        !LoginGoogle.platformDidukung ||
        !profilDapatDiedit ||
        sibuk ||
        _akunSibuk ||
        !pinValid(pin)) {
      if (kIsWeb) {
        pesanAkun =
            'Pastikan alamat email Google Anda sudah tercatat di Data Pribadi agar dapat langsung dipakai masuk lewat Google.';
        _beriTahu();
      }
      return false;
    }
    final berhasil = await _ubahAkun(() async {
      final clientId = LoginGoogle.clientIdBawaan.isNotEmpty
          ? LoginGoogle.clientIdBawaan
          : await api.ambilClientIdGoogle();
      final token = await LoginGoogle.pilihAkun(clientId: clientId);
      if (token != null) {
        _terapkanProfil(await api.hubungkanGoogle(token, pin));
      }
    });
    return berhasil && _supir?.googleTerhubung == true;
  }

  Future<bool> keluar() async {
    if (sesiAktif || sibuk || _akunSibuk) return false;
    if (adaPenutupanBelumTerkonfirmasi) {
      await kirimSekarang();
      if (adaPenutupanBelumTerkonfirmasi) {
        pesanAkun = 'Sesi sebelumnya belum terkonfirmasi selesai di server. Hubungkan internet lalu sinkronkan dahulu.';
        _beriTahu();
        return false;
      }
    }
    return _ubahAkun(() async {
      await _api?.keluar();
      if (_layanan case final NativeTrackingService native) {
        await native.bersihkanKonteksAkun(hapusToken: true);
      } else if (_layanan case final WebTrackingService web) {
        await web.bersihkanKonteksAkun(hapusToken: true);
      }
      _hapusAkun();
    });
  }

  Future<bool> muatPenugasan() async {
    final api = _api;
    if (api == null || !sudahMasuk || sesiAktif || sibuk || _akunSibuk) {
      return false;
    }
    return _ubahAkun(() async {
      _terapkanProfil(await api.periksaSesi());
    });
  }

  bool nomorHpBerubah(String nilai) {
    final supir = _supir;
    return supir != null && _kunciHp(nilai) != _kunciHp(supir.noHp);
  }

  Future<bool> simpanProfil({
    required String nama,
    required String email,
    required String noHp,
    String? pinLama,
    Uint8List? foto,
  }) async {
    final api = _api;
    if (api == null || !profilDapatDiedit || sibuk || _akunSibuk) return false;
    return _ubahAkun(() async {
      _terapkanProfil(
        await api.simpanProfil(
          nama: nama,
          email: email,
          noHp: noHp,
          pinLama: pinLama,
          foto: foto,
        ),
      );
    });
  }

  Future<bool> ubahPin({
    required String pinLama,
    required String pinBaru,
  }) async {
    final api = _api;
    if (api == null || !profilDapatDiedit || sibuk || _akunSibuk) return false;
    return _ubahAkun(() => api.ubahPin(pinLama: pinLama, pinBaru: pinBaru));
  }

  Future<bool> _ubahAkun(Future<void> Function() proses) async {
    _akunSibuk = true;
    pesanAkun = null;
    _beriTahu();
    try {
      await proses();
      return true;
    } on KesalahanAkun catch (error) {
      if (error.sesiHabis) _hapusAkun();
      pesanAkun = error.pesan;
      return false;
    } catch (_) {
      pesanAkun = 'Terjadi gangguan. Coba lagi.';
      return false;
    } finally {
      _akunSibuk = false;
      _beriTahu();
    }
  }

  void _hapusAkun() {
    if (_layanan case final NativeTrackingService native) {
      unawaited(native.bersihkanKonteksAkun(hapusToken: false));
    } else if (_layanan case final WebTrackingService web) {
      unawaited(web.bersihkanKonteksAkun(hapusToken: false));
    }
    _supir = null;
    _setuju = false;
    _truk = null;
    _sesi = null;
  }

  bool get sudahSetuju => _setuju;
  Future<bool> setuju() async {
    if (!sudahMasuk || sesiAktif || _akunSibuk) return false;
    return _ubahAkun(() async {
      await _api?.setuju();
      _setuju = true;
    });
  }

  bool siap(PengaturanHp p) {
    if (p == PengaturanHp.gps && simulasiGpsMati) return false;
    if (p == PengaturanHp.izinLokasi && izinDicabut) return false;
    return _kesiapan[p] ?? false;
  }

  int get jumlahPengaturan => PengaturanHp.values.length;
  int get jumlahSiap => PengaturanHp.values.where(siap).length;
  bool get semuaSiap => jumlahSiap == jumlahPengaturan;
  Future<void> tandaiSiap(PengaturanHp p) async {
    if (_perangkat case final perangkat?) {
      final terbaru = await perangkat.aturKesiapan(p);
      if (_dibuang) return;
      _kesiapan
        ..clear()
        ..addAll(terbaru);
      _beriTahu();
      return;
    }
    _kesiapan[p] = true;
    if (p == PengaturanHp.gps) _kendali?.simulasiGpsMati = false;
    if (p == PengaturanHp.izinLokasi) _kendali?.izinDicabut = false;
    _beriTahu();
    await _preferensi?.setStringList(_kunciKesiapan, [
      for (final entri in _kesiapan.entries)
        if (entri.value) entri.key.name,
    ]);
  }

  /// Daftar penugasan dari akun sopir.
  List<Truk> get daftarTruk {
    final vendor = _supir?.vendor;
    if (vendor == null) return const [];
    return [
      for (final truk in vendor.daftarTruk)
        if (truk.vendorId == vendor.id) truk,
    ];
  }

  AreaKerja get areaMuat => switch (_layanan) {
    final NativeTrackingService native => native.areaMuatAktif,
    final WebTrackingService web => web.areaMuatAktif,
    _ => DummyData.areaMuat,
  };
  AreaKerja get areaBongkar => switch (_layanan) {
    final NativeTrackingService native => native.areaBongkarAktif,
    final WebTrackingService web => web.areaBongkarAktif,
    _ => DummyData.areaBongkar,
  };
  List<AreaKerja> get areaOperasi => switch (_layanan) {
    final NativeTrackingService native => native.areaOperasiAktif,
    final WebTrackingService web => web.areaOperasiAktif,
    _ => [DummyData.areaMuat, DummyData.areaBongkar],
  };

  Rute get ruteHauling => DummyData.ruteHauling;
  Truk? get truk => _truk;
  Future<bool> pilihTruk(Truk truk) async {
    if (!sudahMasuk ||
        !_setuju ||
        sesiAktif ||
        sibuk ||
        _akunSibuk ||
        truk.vendorId != _supir!.vendor.id ||
        !daftarTruk.contains(truk)) {
      return false;
    }
    return _ubahAkun(() async {
      if (_api case final api?) {
        final id = truk.id;
        if (id == null) {
          throw const KesalahanAkun('Nomor lambung tidak tersedia.');
        }
        await api.pilihTruk(id);
      }
      _truk = truk;
    });
  }

  bool get sesiAktif => _layanan.terkini?.aktif ?? false;
  SnapshotSesi? get sesi => _sesi ?? _layanan.terkini;
  bool get sibuk => _mulai || _selesai;
  bool get adaPenutupanBelumTerkonfirmasi =>
      riwayat.any((s) => !s.selesaiTerkonfirmasi);
  bool get perluSinkronisasiLatar =>
      sudahMasuk && (pendingLama > 0 || adaPenutupanBelumTerkonfirmasi);
  bool get sedangSinkronisasi =>
      (_sesi?.sedangKirim ?? false) ||
      _layanan.riwayat.any((s) => s.sedangKirim);
  bool get bolehMulai =>
      pelacakanTersedia &&
      sudahMasuk &&
      _setuju &&
      semuaSiap &&
      _truk != null &&
      !sesiAktif &&
      !adaPenutupanBelumTerkonfirmasi &&
      !sibuk &&
      !_akunSibuk;
  Future<bool> mulaiSesi({bool p2hLayak = false}) async {
    if (!pelacakanTersedia) {
      pesanAkun =
          'Pelacakan lokasi operasional hanya tersedia pada aplikasi Android.';
      _beriTahu();
      return false;
    }
    if (adaPenutupanBelumTerkonfirmasi) {
      await kirimSekarang();
      if (adaPenutupanBelumTerkonfirmasi) {
        pesanAkun =
            'Penutupan sesi sebelumnya masih menunggu sinkronisasi ke server.';
        _beriTahu();
        return false;
      }
    }
    if (!bolehMulai) return false;
    _mulai = true;
    _beriTahu();
    try {
      if (_api case final api?) {
        final trukSebelumnya = _truk!.id;
        final terverifikasi = await _ubahAkun(() async {
          _terapkanProfil(await api.periksaSesi());
          if (_truk?.id != trukSebelumnya) {
            _truk = null;
            throw const KesalahanAkun(
              'Penugasan berubah. Pilih kembali nomor lambung Anda.',
            );
          }
        });
        if (!terverifikasi || !_setuju || _dibuang) return false;
      }
      final truk = _truk!;
      if (_layanan case final NativeTrackingService native) {
        native.siapkanP2hBerikutnya(p2hLayak);
      } else if (_layanan case final WebTrackingService web) {
        web.siapkanP2hBerikutnya(p2hLayak);
      } else if (_layanan case final ApiTrackingService apiTrack) {
        apiTrack.siapkanP2hBerikutnya(p2hLayak);
      }
      await _layanan.mulai(nomorTruk: truk.nomor, trukId: truk.id);
      final dibuat = _layanan.terkini;
      final kunciAkun = _kunciAkunAktif;
      if (dibuat != null && kunciAkun != null) {
        _identitasSesi[_kunciSesiAkun(kunciAkun, dibuat.sessionId)] = (
          hp: kunciAkun,
          truk: truk,
        );
      }
      return sesiAktif;
    } on KesalahanAkun catch (error) {
      if (error.sesiHabis) _hapusAkun();
      pesanAkun = error.pesan;
      return false;
    } catch (_) {
      return false;
    } finally {
      _mulai = false;
      _beriTahu();
    }
  }

  Future<void> kirimSekarang() => _layanan.kirimSekarang();
  Future<bool> laporKendala(String jenis) async {
    if (!sesiAktif || sibuk) return false;
    if (!SnapshotSesi.jenisKendalaDiizinkan.contains(jenis)) return false;
    try {
      await _layanan.laporKendala(jenis);
      return true;
    } catch (_) {
      return false;
    }
  }
  Future<void> cobaSinkronisasiLatar() async {
    if (perluSinkronisasiLatar) await kirimSekarang();
  }

  Future<void> selesaiSesi() async {
    if (!sesiAktif || _selesai) return;
    _selesai = true;
    _beriTahu();
    try {
      await _layanan.selesai();
    } finally {
      _selesai = false;
      _beriTahu();
    }
  }

  List<RingkasanSesi> get riwayat {
    final kunciAkun = _kunciAkunAktif;
    if (kunciAkun == null) return const [];
    return [
      for (final s in _layanan.riwayat)
        if (_identitasSesi[_kunciSesiAkun(kunciAkun, s.sessionId)]
            case final info?)
          RingkasanSesi(
            sessionId: s.sessionId,
            truk: info.truk,
            durasi: s.durasi,
            ritase: s.ritase,
            titikTerkirim: s.titikTerkirim,
            pending: s.belumTerkirim,
            mulai: s.mulai,
            selesai: s.waktu,
            otomatis: s.otomatis,
            selesaiTerkonfirmasi: s.selesaiTerkonfirmasi,
          ),
    ];
  }

  RingkasanSesi? get ringkasanTerakhir => riwayat.lastOrNull;
  int get pendingLama => riwayat.fold(0, (n, s) => n + s.pending);

  RekapHarianSopir rekapHariIni({DateTime? sekarang}) {
    final acuanWita = waktuWita(sekarang ?? DateTime.now());
    var jumlahSesi = 0;
    var totalRitase = 0;
    num estimasiTon = 0;
    var totalDetik = 0;
    for (final s in riwayat) {
      final mulaiWita = waktuWita(s.mulai);
      if (mulaiWita.year == acuanWita.year &&
          mulaiWita.month == acuanWita.month &&
          mulaiWita.day == acuanWita.day) {
        jumlahSesi += 1;
        totalRitase += s.ritase;
        estimasiTon += s.ritase * (s.truk.kapasitasTon ?? 30);
        totalDetik += s.durasi.inSeconds;
      }
    }
    return (
      jumlahSesi: jumlahSesi,
      totalRitase: totalRitase,
      estimasiTon: estimasiTon,
      totalDurasi: Duration(seconds: totalDetik),
    );
  }
  String get ruteSemestinya {
    if (!sudahMasuk) return NamaRute.masuk;
    if (sesiAktif) return NamaRute.sesi;
    if (!_setuju) return NamaRute.persetujuan;
    if (pelacakanTersedia && !semuaSiap && _truk == null) {
      return NamaRute.kesiapan;
    }
    if (_truk == null) return NamaRute.pilihTruk;
    return NamaRute.beranda;
  }

  bool sedangAnimasiMasuk = false;
  bool sedangAnimasiMulaiSesi = false;
  bool sambutanSesiBaru = false;

  String lindungiRute(String nama) {
    if (kDebugMode && (nama == NamaRute.debug || nama == NamaRute.galeri)) {
      return nama;
    }
    if (sedangAnimasiMasuk &&
        (nama == NamaRute.awal || nama == NamaRute.masuk)) {
      return nama;
    }
    if (sedangAnimasiMulaiSesi && nama == NamaRute.beranda) {
      return nama;
    }
    if (!sudahMasuk) {
      return nama == NamaRute.awal ? NamaRute.awal : NamaRute.masuk;
    }
    if (sesiAktif) return nama == NamaRute.peta ? nama : NamaRute.sesi;
    if (!_setuju) return NamaRute.persetujuan;
    if ((nama == NamaRute.ringkasan ||
            nama == NamaRute.sesi ||
            nama == NamaRute.peta) &&
        ringkasanTerakhir != null) {
      return NamaRute.ringkasan;
    }
    if (pelacakanTersedia && nama == NamaRute.kesiapan) return nama;
    if (pelacakanTersedia && !semuaSiap && _truk == null) {
      return NamaRute.kesiapan;
    }
    if (_truk == null || nama == NamaRute.pilihTruk) return NamaRute.pilihTruk;
    if (nama == NamaRute.riwayat || nama == NamaRute.profil) return nama;
    return NamaRute.beranda;
  }

  KendaliSimulasi? get _kendali =>
      _layanan is KendaliSimulasi ? _layanan as KendaliSimulasi : null;
  bool get adaKendaliSimulasi => kDebugMode && _kendali != null;
  bool get simulasiGpsMati => _kendali?.simulasiGpsMati ?? false;
  set simulasiGpsMati(bool v) {
    _kendali?.simulasiGpsMati = v;
    _beriTahu();
  }

  bool get izinDicabut => _kendali?.izinDicabut ?? false;
  set izinDicabut(bool v) {
    _kendali?.izinDicabut = v;
    _beriTahu();
  }

  bool get uploadOffline => _kendali?.uploadOffline ?? false;
  set uploadOffline(bool v) {
    _kendali?.uploadOffline = v;
    _beriTahu();
  }

  bool get gagalUpload => _kendali?.gagalUpload ?? false;
  set gagalUpload(bool v) {
    _kendali?.gagalUpload = v;
    _beriTahu();
  }

  int get baterai => _kendali?.baterai ?? 72;
  set baterai(int v) {
    _kendali?.baterai = v;
    _beriTahu();
  }

  bool get charging => _kendali?.charging ?? true;
  set charging(bool v) {
    _kendali?.charging = v;
    _beriTahu();
  }

  int get percepatan => _kendali?.percepatan ?? 1;
  set percepatan(int v) {
    _kendali?.percepatan = v;
    _beriTahu();
  }

  bool get tileGagal => _tileGagal;
  set tileGagal(bool v) {
    _tileGagal = v;
    _beriTahu();
  }

  String get modePeta => _modePeta;
  set modePeta(String v) {
    if (_modePeta == v) return;
    _modePeta = v;
    _beriTahu();
  }

  void lompatKe(Duration durasi) => _kendali?.lompatKe(durasi);
  Future<void> resetSemua() async {
    await _layanan.reset();
    if (sudahMasuk) await keluar();
    _identitasSesi.clear();
    _tileGagal = false;
    _modePeta = 'ringkas';
    _mulai = false;
    _selesai = false;
    _opsiPengembangPerangkat = false;
    _pembaruanAplikasi = null;
    _kesiapan
      ..clear()
      ..addAll(DummyData.kesiapanAwal);
    if (_perangkat case final perangkat?) {
      await perangkat.resetKesiapan();
      final lengkap = await perangkat.statusLengkap();
      _kesiapan
        ..clear()
        ..addAll(lengkap.kesiapan);
      _opsiPengembangPerangkat = lengkap.opsiPengembang;
    }
    await _preferensi?.remove(_kunciKesiapan);
    _beriTahu();
  }

  @override
  void dispose() {
    _dibuang = true;
    _langganan.cancel();
    _layanan.dispose();
    _api?.dispose();
    super.dispose();
  }
}
