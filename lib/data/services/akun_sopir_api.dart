import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/area_kerja.dart';
import '../models/supir.dart';
import '../models/truk.dart';
import '../models/vendor.dart';

typedef ProfilSopir = ({Supir supir, int? trukTerpilihId, bool sudahSetuju});

typedef KonfigurasiTelemetri = ({
  int rekamBergerakDetik,
  int rekamDiamDetik,
  int uploadDetik,
});

typedef InfoMulaiShift = ({
  String sessionId,
  int trukId,
  DateTime mulai,
  KonfigurasiTelemetri konfigurasi,
  List<AreaKerja>? areaOperasi,
});

typedef HasilKirimTitik = ({
  int ackSeq,
  String status,
  int ritase,
  bool perluDicek,
  KonfigurasiTelemetri konfigurasi,
});

// Naikkan bersama versi kebijakan Django saat teks persetujuan berubah.
const versiPersetujuanSopir = 1;
const versiAplikasiSaatIni = '1.0.14';
const buildAplikasiSaatIni = 16;

typedef InfoPembaruanAplikasi = ({
  String versi,
  int build,
  String ukuran,
  Uri urlUnduh,
});

typedef TitikCuaca = ({
  String nama,
  int suhuC,
  String kondisi,
  String kategori,
  int peluangHujan,
  int anginKmh,
  bool siang,
});

typedef InfoCuacaRute = ({
  String diperbarui,
  String tingkat,
  String pesanK3,
  TitikCuaca lokasiAnda,
  TitikCuaca muat,
  TitikCuaca bongkar,
});

class KesalahanAkun implements Exception {
  const KesalahanAkun(this.pesan, {this.sesiHabis = false});

  final String pesan;
  final bool sesiHabis;
}

class AkunSopirApi {
  AkunSopirApi({
    required this.alamat,
    http.Client? klien,
    Future<String> Function()? instalasi,
    this._penyimpanan,
    this.simpanTokenWeb = false,
  }) : _klien = klien ?? http.Client(),
       _instalasi = instalasi ?? _idInstalasi;

  final Uri alamat;
  final http.Client _klien;
  final Future<String> Function() _instalasi;
  final FlutterSecureStorage? _penyimpanan;
  final bool simpanTokenWeb;
  String get _kunciToken => 'tracker_tonasa_login:${alamat.origin}';
  String? _token;
  int? _pengemudiId;
  String? _googleClientId;
  String? get token => _token;
  int? get pengemudiId => _pengemudiId;
  String? get googleClientId => _googleClientId;

  static Uri? alamatServer(String nilai) {
    if (nilai.trim().isEmpty && kIsWeb) {
      final dasar = Uri.base;
      if (dasar.scheme == 'https' && dasar.host.isNotEmpty) {
        return Uri.parse(dasar.origin);
      }
      if (kDebugMode &&
          dasar.scheme == 'http' &&
          const {'127.0.0.1', 'localhost'}.contains(dasar.host)) {
        return Uri.parse(dasar.origin);
      }
    }
    if (nilai.isEmpty && kDebugMode) {
      final android =
          !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
      return Uri.parse(
        android ? 'http://10.0.2.2:8000' : 'http://127.0.0.1:8000',
      );
    }
    final uri = Uri.tryParse(nilai.trim());
    if (uri == null ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        (uri.path.isNotEmpty && uri.path != '/')) {
      return null;
    }
    if (uri.scheme == 'https') return uri;
    if (!kDebugMode || uri.scheme != 'http') return null;
    const loopback = {'127.0.0.1', 'localhost', '::1', '10.0.2.2'};
    final mobile =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.android);
    return loopback.contains(uri.host) || (mobile && _ipPrivat(uri.host))
        ? uri
        : null;
  }

  static bool _ipPrivat(String host) {
    final bagian = host.split('.').map(int.tryParse).toList();
    if (bagian.length != 4 ||
        bagian.any((n) => n == null || n < 0 || n > 255)) {
      return false;
    }
    final awal = bagian[0]!, kedua = bagian[1]!;
    return awal == 10 ||
        (awal == 172 && kedua >= 16 && kedua <= 31) ||
        (awal == 192 && kedua == 168);
  }

  static Future<String> _idInstalasi() async {
    const kunci = 'tracker_tonasa_instalasi';
    final preferensi = SharedPreferencesAsync();
    final ada = await preferensi.getString(kunci);
    if (ada != null) return ada;
    final baru = const Uuid().v4();
    await preferensi.setString(kunci, baru);
    return baru;
  }

  Future<ProfilSopir> masuk({required String noHp, required String pin}) async {
    final respons = await _kirim(
      'login',
      data: {'nomor_hp': noHp, 'pin': pin, 'instalasi': await _instalasi()},
    );
    if (respons.statusCode == 401 || respons.statusCode == 400) {
      throw const KesalahanAkun('Periksa kembali nomor HP dan PIN Anda.');
    }
    if (respons.statusCode == 429) {
      throw const KesalahanAkun(
        'Terlalu banyak percobaan. Tunggu dan coba lagi.',
      );
    }
    return _simpanLogin(respons);
  }

  Future<String?> ambilClientIdGoogle() async {
    if (_googleClientId case final ada? when ada.isNotEmpty) return ada;
    final respons = await _kirim('google/config');
    if (respons.statusCode != 200) return null;
    final id = (_dekodeObjek(respons)['client_id'] as String?)?.trim();
    if (id != null && id.isNotEmpty) _googleClientId = id;
    return _googleClientId;
  }

  Future<ProfilSopir> masukGoogle(String idToken) async {
    final respons = await _kirim(
      'google/login',
      data: {'id_token': idToken, 'instalasi': await _instalasi()},
    );
    if (respons.statusCode != 200) {
      throw KesalahanAkun(
        _pesanDetail(respons) ?? 'Belum bisa masuk dengan Google. Coba lagi.',
      );
    }
    return _simpanLogin(respons);
  }

  Future<ProfilSopir> hubungkanGoogle(String idToken, String pin) async {
    final respons = await _terautentikasi(
      'google/link',
      data: {'id_token': idToken, 'pin_lama': pin},
      token: _token,
    );
    if (respons.statusCode != 200) {
      throw KesalahanAkun(
        _pesanDetail(respons) ?? 'Akun Google belum bisa dihubungkan.',
      );
    }
    return _profil(_json(respons));
  }

  Future<ProfilSopir> tukarTiketGoogleWeb(String tiket) async {
    final respons = await _kirim(
      'google/pwa-exchange',
      data: {'tiket': tiket, 'instalasi': await _instalasi()},
    );
    if (respons.statusCode != 200) {
      throw KesalahanAkun(
        _pesanDetail(respons) ?? 'Belum bisa masuk dengan Google. Coba lagi.',
      );
    }
    return _simpanLogin(respons);
  }

  Future<ProfilSopir> _simpanLogin(http.Response respons) async {
    final data = _json(respons);
    final profil = _profil(data);
    final token = data['token'] as String;
    await _penyimpanan?.write(key: _kunciToken, value: token);
    if (simpanTokenWeb) {
      await SharedPreferencesAsync().setString(_kunciToken, token);
    }
    _token = token;
    _pengemudiId = profil.supir.id;
    return profil;
  }

  Future<ProfilSopir?> pulihkan() async {
    var token = await _penyimpanan?.read(key: _kunciToken);
    if ((token == null || token.isEmpty) && simpanTokenWeb) {
      token = await SharedPreferencesAsync().getString(_kunciToken);
    }
    if (token == null || token.isEmpty) return null;
    try {
      final profil = await _periksa(token);
      _token = token;
      _pengemudiId = profil.supir.id;
      return profil;
    } on KesalahanAkun catch (error) {
      if (error.sesiHabis) return null;
      rethrow;
    }
  }

  Future<ProfilSopir> periksaSesi() async {
    final profil = await _periksa(_token);
    _pengemudiId = profil.supir.id;
    return profil;
  }

  Future<ProfilSopir> _periksa(String? token) async {
    final respons = await _terautentikasi(
      'session',
      data: const {},
      token: token,
    );
    return _profil(_json(respons));
  }

  ProfilSopir _profil(Map<String, dynamic> data) {
    if (data['versi_persetujuan'] != versiPersetujuanSopir) {
      throw const KesalahanAkun(
        'Versi persetujuan berbeda dengan server. Hubungi admin untuk pembaruan aplikasi.',
      );
    }
    if ((data['google_client_id'] as String?)?.trim() case final id?
        when id.isNotEmpty) {
      _googleClientId = id;
    }
    final profil = data['pengemudi'] as Map<String, dynamic>;
    final perusahaan = data['ekspeditur'] as Map<String, dynamic>;
    final foto = profil['foto_profil'] as String?;
    final id = perusahaan['id'].toString();
    final truk = data['truk'] as List;
    return (
      supir: Supir(
        id: (profil['id'] as num?)?.toInt(),
        nama: profil['nama'] as String,
        noHp: profil['nomor_hp'] as String,
        email: (profil['email'] as String?) ?? '',
        googleTerhubung: profil['google_terhubung'] == true,
        fotoProfil: foto == null || foto.isEmpty ? null : base64Decode(foto),
        vendor: Vendor(
          id: id,
          nama: perusahaan['nama'] as String,
          namaSingkat: perusahaan['nama_singkat'] as String,
          daftarTruk: List.unmodifiable([
            for (final item in truk)
              Truk(
                id: item['id'] as int,
                nomor: item['nomor_lambung'] as String,
                vendorId: id,
                jenis: 'Dump truck',
                kapasitasTon: num.tryParse(
                  item['kapasitas_ton']?.toString() ?? '',
                ),
              ),
          ]),
        ),
      ),
      trukTerpilihId: data['truk_terpilih_id'] as int?,
      sudahSetuju: data['sudah_setuju'] == true,
    );
  }

  Future<ProfilSopir> simpanProfil({
    required String nama,
    required String email,
    required String noHp,
    String? pinLama,
    Uint8List? foto,
  }) async {
    final respons = await _terautentikasi(
      'profile',
      data: {
        'nama': nama,
        'email': email,
        'nomor_hp': noHp,
        'pin_lama': ?pinLama,
        if (foto != null) 'foto_profil': base64Encode(foto),
      },
      token: _token,
    );
    if (respons.statusCode != 200) {
      throw KesalahanAkun(
        _pesanPerubahanProfil(respons) ?? 'Profil gagal disimpan. Coba lagi.',
      );
    }
    return _profil(_json(respons));
  }

  Future<void> ubahPin({
    required String pinLama,
    required String pinBaru,
  }) async {
    final respons = await _terautentikasi(
      'change-pin',
      data: {'pin_lama': pinLama, 'pin_baru': pinBaru},
      token: _token,
    );
    if (respons.statusCode != 204) {
      throw KesalahanAkun(
        _pesanPerubahanProfil(respons) ?? 'PIN gagal diubah. Coba lagi.',
      );
    }
  }

  static String? _pesanPerubahanProfil(http.Response respons) {
    final detail = _pesanDetail(respons);
    if (detail != null) return detail;
    if (respons.statusCode != 400) return null;
    final data = _dekodeObjek(respons);
    for (final (kunci, pesan) in [
      ('nama', 'Masukkan nama dengan panjang maksimal 120 karakter.'),
      ('email', 'Masukkan alamat email yang valid.'),
      ('nomor_hp', 'Masukkan nomor HP Indonesia yang valid (08 atau +62).'),
      ('foto_profil', 'Pilih foto JPEG, PNG, atau WebP maksimal 1 MB.'),
      ('pin_lama', 'PIN harus tepat 6 digit angka.'),
      ('pin_baru', 'PIN harus tepat 6 digit angka.'),
    ]) {
      if (data.containsKey(kunci)) return pesan;
    }
    return null;
  }

  Future<void> setuju() async {
    final respons = await _terautentikasi(
      'consent',
      data: {'versi': versiPersetujuanSopir},
      token: _token,
    );
    if (respons.statusCode != 204) {
      throw KesalahanAkun(
        respons.statusCode == 409
            ? 'Versi persetujuan berubah. Hubungi admin untuk pembaruan aplikasi.'
            : 'Persetujuan belum tersimpan. Coba lagi.',
      );
    }
  }

  Future<void> pilihTruk(int id) async {
    final respons = await _terautentikasi(
      'selected-truck',
      data: {'truk_id': id},
      token: _token,
    );
    if (respons.statusCode != 204) {
      throw KesalahanAkun(
        respons.statusCode == 409
            ? 'Truk ini tidak lagi ditugaskan kepada Anda. Muat ulang penugasan.'
            : 'Pilihan truk belum tersimpan. Coba lagi.',
      );
    }
  }

  Future<void> keluar() async {
    if (_token == null) return;
    final respons = await _kirim('logout', data: const {}, token: _token);
    if (respons.statusCode != 204 && respons.statusCode != 401) {
      throw KesalahanAkun(
        _pesanDetail(respons) ?? 'Belum bisa keluar. Coba lagi.',
      );
    }
    await _hapusToken();
  }

  Future<InfoMulaiShift> mulaiShift({
    required int trukId,
    DateTime? mulai,
    bool simulasi = false,
  }) async {
    final respons = await _terautentikasi(
      '/api/v1/driver/shifts/start/',
      data: {
        'truk_id': trukId,
        if (mulai != null) 'mulai': mulai.toUtc().toIso8601String(),
        if (simulasi) 'simulasi': true,
      },
      token: _token,
    );
    if (respons.statusCode != 200 && respons.statusCode != 201) {
      throw KesalahanAkun(
        _pesanDetail(respons) ??
            'Sesi shift belum bisa dimulai. Periksa penugasan truk Anda.',
      );
    }
    final data = _dekodeObjek(respons);
    return (
      sessionId: data['session_id'] as String,
      trukId: data['truck_id'] as int,
      mulai: DateTime.parse(data['mulai'] as String),
      konfigurasi: _bacaKonfigurasi(data['config']),
      areaOperasi: bacaAreaOperasi(data['areas']),
    );
  }

  static List<AreaKerja>? bacaAreaOperasi(Object? mentah) {
    if (mentah is! List) return null;
    final area = <AreaKerja>[];
    for (final item in mentah) {
      if (item is! Map) continue;
      final jenis = switch (item['jenis']) {
        'muat' => JenisArea.muat,
        'bongkar' => JenisArea.bongkar,
        _ => null,
      };
      final poligonMentah = item['poligon'];
      if (jenis == null || poligonMentah is! List) continue;
      final titik = <LatLng>[];
      for (final p in poligonMentah) {
        if (p is List && p.length >= 2 && p[0] is num && p[1] is num) {
          final lat = (p[0] as num).toDouble();
          final lon = (p[1] as num).toDouble();
          if (lat >= -90 && lat <= 90 && lon >= -180 && lon <= 180) {
            titik.add(LatLng(lat, lon));
          }
        }
      }
      if (titik.length < 3 || titik.length != poligonMentah.length) continue;
      final nama = item['nama'];
      final durasi = item['durasi_minimum_detik'];
      area.add(
        AreaKerja(
          nama: nama is String && nama.isNotEmpty
              ? nama
              : (jenis == JenisArea.muat ? 'Area Muat' : 'Area Bongkar'),
          jenis: jenis,
          poligon: List.unmodifiable(titik),
          durasiMinimum: Duration(
            seconds: durasi is int && durasi >= 0 ? durasi : 4,
          ),
        ),
      );
    }
    return List.unmodifiable(area);
  }

  Future<void> selesaiShift({
    required String sessionId,
    DateTime? selesai,
    bool otomatis = false,
  }) async {
    final respons = await _terautentikasi(
      '/api/v1/driver/shifts/stop/',
      data: {
        'session_id': sessionId,
        if (selesai != null) 'selesai': selesai.toUtc().toIso8601String(),
        'otomatis': otomatis,
      },
      token: _token,
    );
    if (respons.statusCode != 200 &&
        respons.statusCode != 204 &&
        respons.statusCode != 404) {
      throw KesalahanAkun(
        _pesanDetail(respons) ?? 'Sesi shift belum tercatat selesai di server.',
      );
    }
  }

  Future<HasilKirimTitik> kirimTitik({
    required String sessionId,
    int? trukId,
    required List<Map<String, Object?>> points,
    List<Map<String, Object?>> events = const [],
  }) async {
    final respons = await _terautentikasi(
      '/api/v1/tracks/',
      data: {
        'session_id': sessionId,
        'truck_id': ?trukId,
        'app_version': versiAplikasiSaatIni,
        'points': points,
        if (events.isNotEmpty) 'events': events,
      },
      token: _token,
    );
    if (respons.statusCode != 200) {
      throw KesalahanAkun(
        _pesanDetail(respons) ?? 'Pengiriman lokasi belum berhasil.',
      );
    }
    final data = _dekodeObjek(respons);
    return (
      ackSeq: (data['ack_seq'] as num).toInt(),
      status: (data['status'] as String?) ?? 'kosong',
      ritase: (data['ritase'] as num?)?.toInt() ?? 0,
      perluDicek: data['perlu_dicek'] == true,
      konfigurasi: _bacaKonfigurasi(data['config']),
    );
  }

  Future<InfoPembaruanAplikasi?> periksaPembaruan({
    int buildLokal = buildAplikasiSaatIni,
    String versiLokal = versiAplikasiSaatIni,
  }) async {
    try {
      final request =
          http.Request('GET', alamat.resolve('/api/v1/driver/app-version/'))
            ..followRedirects = false
            ..headers['Accept'] = 'application/json';
      final respons = await _klien
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 6));
      if (respons.statusCode != 200) return null;
      final objek = jsonDecode(utf8.decode(respons.bodyBytes));
      if (objek is! Map<String, dynamic>) return null;
      if (objek['tersedia'] != true) return null;

      final versiServer = (objek['versi'] as String?)?.trim() ?? '';
      final buildServer = (objek['build'] as num?)?.toInt() ?? 0;
      final ukuran = (objek['ukuran'] as String?)?.trim() ?? '';
      final urlMentah = (objek['url_unduh'] as String?)?.trim() ?? '';
      if (versiServer.isEmpty || urlMentah.isEmpty) return null;

      final uriMentah = Uri.tryParse(urlMentah);
      if (uriMentah == null) return null;
      var uriUnduh = uriMentah.hasAuthority
          ? uriMentah
          : alamat.resolveUri(uriMentah);
      if (uriUnduh.scheme == 'http' &&
          alamat.scheme == 'https' &&
          uriUnduh.host.toLowerCase() == alamat.host.toLowerCase() &&
          (!uriUnduh.hasPort || uriUnduh.port == 80)) {
        uriUnduh = Uri(
          scheme: 'https',
          host: alamat.host,
          port: alamat.hasPort ? alamat.port : null,
          path: uriUnduh.path,
          query: uriUnduh.hasQuery ? uriUnduh.query : null,
        );
      }
      // Keamanan: hanya terima URL unduhan dari origin resmi server API yang sama.
      if (uriUnduh.origin != alamat.origin) return null;
      if (!kDebugMode && uriUnduh.scheme != 'https') return null;

      final lebihBaru = buildServer > buildLokal ||
          (buildServer == buildLokal && _versiLebihBaru(versiServer, versiLokal));
      if (!lebihBaru) return null;

      return (
        versi: versiServer,
        build: buildServer,
        ukuran: ukuran,
        urlUnduh: uriUnduh,
      );
    } catch (_) {
      return null;
    }
  }

  Future<InfoCuacaRute?> ambilCuacaRute({double? lat, double? lon}) async {
    if (_token == null) return null;
    try {
      final tujuan = (lat != null && lon != null && lat.isFinite && lon.isFinite)
          ? '/api/v1/driver/weather/?lat=${lat.toStringAsFixed(2)}&lon=${lon.toStringAsFixed(2)}'
          : 'weather';
      final respons = await _kirim(tujuan, token: _token);
      if (respons.statusCode != 200) return null;
      final objek = jsonDecode(utf8.decode(respons.bodyBytes));
      if (objek is! Map<String, dynamic> || objek['tersedia'] != true) {
        return null;
      }
      final muat = _uraiTitikCuaca(objek['muat']);
      final bongkar = _uraiTitikCuaca(objek['bongkar']);
      if (muat == null || bongkar == null) return null;
      final lokasiAnda = _uraiTitikCuaca(objek['lokasi_anda']) ?? muat;
      return (
        diperbarui: (objek['diperbarui'] as String?)?.trim() ?? '',
        tingkat: (objek['tingkat'] as String?)?.trim() ?? 'normal',
        pesanK3: (objek['pesan_k3'] as String?)?.trim() ?? '',
        lokasiAnda: lokasiAnda,
        muat: muat,
        bongkar: bongkar,
      );
    } catch (_) {
      return null;
    }
  }

  static TitikCuaca? _uraiTitikCuaca(Object? mentah) {
    if (mentah is! Map<String, dynamic>) return null;
    final nama = (mentah['nama'] as String?)?.trim() ?? '';
    final suhu = (mentah['suhu_c'] as num?)?.round();
    final kondisi = (mentah['kondisi'] as String?)?.trim() ?? '';
    if (nama.isEmpty || suhu == null || kondisi.isEmpty) return null;
    return (
      nama: nama,
      suhuC: suhu,
      kondisi: kondisi,
      kategori: (mentah['kategori'] as String?)?.trim() ?? 'berawan',
      peluangHujan: ((mentah['peluang_hujan'] as num?)?.round() ?? 0).clamp(
        0,
        100,
      ),
      anginKmh: ((mentah['angin_kmh'] as num?)?.round() ?? 0).clamp(0, 250),
      siang: mentah['siang'] != false,
    );
  }

  static bool _versiLebihBaru(String server, String lokal) {
    List<int> pecah(String teks) => teks
        .split('.')
        .map((bagian) => int.tryParse(bagian.trim()) ?? 0)
        .toList();
    final a = pecah(server);
    final b = pecah(lokal);
    final panjang = a.length > b.length ? a.length : b.length;
    for (var i = 0; i < panjang; i++) {
      final na = i < a.length ? a[i] : 0;
      final nb = i < b.length ? b[i] : 0;
      if (na != nb) return na > nb;
    }
    return false;
  }

  static KonfigurasiTelemetri _bacaKonfigurasi(Object? mentah) {
    final map = mentah is Map<String, dynamic>
        ? mentah
        : const <String, dynamic>{};
    int angka(String kunci, int bawaan, int min) {
      final nilai = (map[kunci] as num?)?.toInt() ?? bawaan;
      return nilai < min ? min : nilai;
    }

    return (
      rekamBergerakDetik: angka('record_moving_s', 30, 1),
      rekamDiamDetik: angka('record_idle_s', 120, 5),
      uploadDetik: angka('upload_s', 30, 5),
    );
  }

  static String? _pesanDetail(http.Response respons) {
    try {
      final data = jsonDecode(utf8.decode(respons.bodyBytes));
      if (data is Map<String, dynamic> && data['detail'] is String) {
        return data['detail'] as String;
      }
    } catch (_) {}
    return null;
  }

  static Map<String, dynamic> _dekodeObjek(http.Response respons) =>
      jsonDecode(utf8.decode(respons.bodyBytes)) as Map<String, dynamic>;

  Future<void> _hapusToken() async {
    await _penyimpanan?.delete(key: _kunciToken);
    if (simpanTokenWeb) {
      await SharedPreferencesAsync().remove(_kunciToken);
    }
    _token = null;
    _pengemudiId = null;
  }

  Future<http.Response> _terautentikasi(
    String tujuan, {
    required Map<String, Object> data,
    required String? token,
  }) async {
    if (token != null) {
      final respons = await _kirim(tujuan, data: data, token: token);
      if (respons.statusCode != 401) return respons;
    }
    await _hapusToken();
    throw const KesalahanAkun(
      'Sesi login sudah habis. Masuk kembali.',
      sesiHabis: true,
    );
  }

  Future<http.Response> _kirim(
    String tujuan, {
    Map<String, Object>? data,
    String? token,
  }) async {
    final path = tujuan.startsWith('/') ? tujuan : '/api/v1/driver/$tujuan/';
    final uri = alamat.resolve(path);
    final header = {
      'Accept': 'application/json',
      if (data != null) 'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
    final request = http.Request(data == null ? 'GET' : 'POST', uri)
      ..followRedirects = false
      ..headers.addAll(header);
    if (data != null) request.body = jsonEncode(data);
    try {
      return await _klien
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 12));
    } on http.ClientException {
      throw const KesalahanAkun(
        'Server belum bisa dihubungi. Periksa koneksi Anda.',
      );
    } on TimeoutException {
      throw const KesalahanAkun(
        'Server belum bisa dihubungi. Periksa koneksi Anda.',
      );
    }
  }

  Map<String, dynamic> _json(http.Response respons) {
    if (respons.statusCode != 200) {
      throw const KesalahanAkun(
        'Server belum bisa memproses permintaan. Coba lagi.',
      );
    }
    return jsonDecode(utf8.decode(respons.bodyBytes)) as Map<String, dynamic>;
  }

  void dispose() => _klien.close();
}
