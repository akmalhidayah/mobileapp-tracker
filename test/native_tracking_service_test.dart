import 'dart:convert';

import 'package:aplikasi_supir/app/nama_rute.dart';
import 'package:aplikasi_supir/data/models/pengaturan_hp.dart';
import 'package:aplikasi_supir/data/models/snapshot_sesi.dart';
import 'package:aplikasi_supir/data/models/status_perjalanan.dart';
import 'package:aplikasi_supir/data/services/akun_sopir_api.dart';
import 'package:aplikasi_supir/data/services/layanan_perangkat.dart';
import 'package:aplikasi_supir/data/services/native_tracking_service.dart';
import 'package:aplikasi_supir/state/app_state.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const kanalPelacakan = MethodChannel('com.tonasa.tracker/pelacakan');
  const kanalPerangkat = MethodChannel('com.tonasa.tracker/perangkat');

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(kanalPelacakan, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(kanalPerangkat, null);
  });

  test('NativeTrackingService + AndroidLayananPerangkat: izin asli, mulai/selesai shift, rollback gagal GPS, dan pemulihan sesi latar', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final awal = DateTime.utc(2026, 11, 26, 1, 0, 0);
    var paksaGagalGps = false;
    var stopServerDipanggil = 0;

    final kesiapanOs = <String, bool>{
      for (final p in PengaturanHp.values) p.name: false,
      'gps': true,
    };
    Map<String, Object?>? sesiNativeTerkini;
    final riwayatNative = <Map<String, Object?>>[];
    Map<String, Object?>? argumenMulaiTerakhir;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(kanalPerangkat, (call) async {
          switch (call.method) {
            case 'statusKesiapan':
              return Map<String, Object?>.of(kesiapanOs);
            case 'aturKesiapan':
              final arg = call.arguments as Map<Object?, Object?>;
              final jenis = arg['jenis'] as String;
              kesiapanOs[jenis] = true;
              return Map<String, Object?>.of(kesiapanOs);
            case 'resetKesiapan':
              kesiapanOs['mulaiOtomatis'] = false;
              return Map<String, Object?>.of(kesiapanOs);
            default:
              return null;
          }
        });

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(kanalPelacakan, (call) async {
          switch (call.method) {
            case 'perbaruiKredensial':
              return null;
            case 'ambilStatus':
              return {'terkini': sesiNativeTerkini, 'riwayat': riwayatNative};
            case 'mulaiShift':
              if (paksaGagalGps) {
                throw PlatformException(
                  code: 'LOKASI_BELUM_SIAP',
                  message: 'Izin lokasi atau GPS belum aktif.',
                );
              }
              final arg = Map<String, Object?>.from(call.arguments as Map);
              argumenMulaiTerakhir = arg;
              sesiNativeTerkini = {
                'sessionId': arg['sessionId'],
                'nomorTruk': arg['nomorTruk'],
                'aktif': true,
                'waktuMs': awal.millisecondsSinceEpoch + 30000,
                'durasiDetik': 30,
                'posisi': {
                  'sessionId': arg['sessionId'],
                  'seq': 0,
                  'waktuMs': awal.millisecondsSinceEpoch,
                  'lat': -4.7835,
                  'lon': 119.6201,
                  'akurasi': 5.5,
                  'kecepatan': 0.0,
                  'arah': 180.0,
                },
                'jejak': [
                  {
                    'sessionId': arg['sessionId'],
                    'seq': 0,
                    'waktuMs': awal.millisecondsSinceEpoch,
                    'lat': -4.7835,
                    'lon': 119.6201,
                    'akurasi': 5.5,
                    'kecepatan': 0.0,
                    'arah': 180.0,
                  },
                ],
                'status': 'bermuatan',
                'ritase': 2,
                'belumTerkirim': 1,
                'titikTerkirim': 4,
                'kirimTerakhirMs': awal.millisecondsSinceEpoch + 30000,
                'gpsAktif': true,
                'izinLokasi': true,
                'baterai': 88,
                'sedangDicas': true,
                'sedangKirim': false,
                'gagalKirim': false,
                'pengingat12Jam': false,
                'otomatis': false,
                'perluDicek': false,
              };
              return {'terkini': sesiNativeTerkini, 'riwayat': riwayatNative};
            case 'kirimSekarang':
              sesiNativeTerkini = {
                ...?sesiNativeTerkini,
                'belumTerkirim': 0,
                'titikTerkirim': 5,
              };
              return {'terkini': sesiNativeTerkini, 'riwayat': riwayatNative};
            case 'selesaiShift':
              final selesai = {
                ...?sesiNativeTerkini,
                'aktif': false,
                'selesaiTerkonfirmasi': true,
              };
              sesiNativeTerkini = selesai;
              riwayatNative.add(selesai);
              return {'terkini': sesiNativeTerkini, 'riwayat': riwayatNative};
            case 'bersihkanKonteksAkun':
              return null;
            case 'reset':
              sesiNativeTerkini = null;
              riwayatNative.clear();
              return {'terkini': null, 'riwayat': const []};
            default:
              return null;
          }
        });

    Map<String, Object?> profil() => {
      'pengemudi': {'id': 11, 'nama': 'Rahmat', 'nomor_hp': '+6281234567890'},
      'ekspeditur': {
        'id': 1,
        'nama': 'PT. Topabiring Trans Logistik',
        'nama_singkat': 'Topabiring',
      },
      'versi_persetujuan': versiPersetujuanSopir,
      'sudah_setuju': true,
      'truk_terpilih_id': 7,
      'truk': [
        {'id': 7, 'nomor_lambung': 'DT-07', 'kapasitas_ton': '30'},
      ],
    };

    AkunSopirApi buatApi() => AkunSopirApi(
      alamat: Uri.parse('https://tracker.example'),
      instalasi: () async => 'instalasi-android',
      penyimpanan: const FlutterSecureStorage(),
      klien: MockClient((request) async {
        final path = request.url.path;
        if (path == '/api/v1/driver/login/') {
          return http.Response(
            jsonEncode({'token': 'token-native-43', ...profil()}),
            200,
          );
        }
        if (path == '/api/v1/driver/session/') {
          return http.Response(jsonEncode(profil()), 200);
        }
        if (path == '/api/v1/driver/shifts/start/') {
          return http.Response(
            jsonEncode({
              'session_id': 'shf_native_1',
              'truck_id': 7,
              'nomor_lambung': 'DT-07',
              'mulai': awal.toIso8601String(),
              'config': {
                'record_moving_s': 30,
                'record_idle_s': 120,
                'upload_s': 180,
              },
            }),
            201,
          );
        }
        if (path == '/api/v1/driver/shifts/stop/') {
          stopServerDipanggil++;
          return http.Response('', 200);
        }
        if (path == '/api/v1/driver/app-version/') {
          return http.Response('{"tersedia":false}', 200);
        }
        fail('Path tak terduga: $path');
      }),
    );

    final api1 = buatApi();
    final native1 = NativeTrackingService(api: api1, dengarkanAliran: false);
    final state1 = AppState(
      layanan: native1,
      apiAkun: api1,
      layananPerangkat: const AndroidLayananPerangkat(),
    );
    addTearDown(state1.dispose);

    expect(state1.kesiapanAsli, isTrue);
    expect(await state1.masuk(noHp: '081234567890', pin: '123456'), isTrue);
    expect(state1.jumlahSiap, 1); // hanya GPS yang awalnya true di OS mock
    expect(await state1.mulaiSesi(), isFalse);

    for (final p in PengaturanHp.values) {
      await state1.tandaiSiap(p);
    }
    expect(state1.semuaSiap, isTrue);

    // Jika service native gagal start karena GPS dimatikan mendadak, batalkan shift di server.
    paksaGagalGps = true;
    expect(await state1.mulaiSesi(), isFalse);
    expect(stopServerDipanggil, 1);
    expect(state1.pesanAkun, contains('GPS'));

    // Mulai shift berhasil dan meneruskan kredensial serta poligon ke Kotlin.
    paksaGagalGps = false;
    expect(await state1.mulaiSesi(), isTrue);
    expect(argumenMulaiTerakhir!['sessionId'], 'shf_native_1');
    expect(argumenMulaiTerakhir!['authToken'], 'token-native-43');
    expect(argumenMulaiTerakhir!['uploadDetik'], 180);
    expect((argumenMulaiTerakhir!['poligonMuat'] as List), hasLength(4));
    expect(state1.sesi!.status, StatusPerjalanan.bermuatan);
    expect(state1.sesi!.ritase, 2);

    // Simulasi aplikasi ditutup lalu dibuka ulang saat ForegroundService masih berjalan di latar.
    final api2 = buatApi();
    final native2 = NativeTrackingService(api: api2, dengarkanAliran: false);
    final statePulih = AppState(
      layanan: native2,
      apiAkun: api2,
      layananPerangkat: const AndroidLayananPerangkat(),
    );
    addTearDown(statePulih.dispose);

    expect(await statePulih.pulihkanLogin(), isTrue);
    expect(statePulih.sesiAktif, isTrue);
    expect(statePulih.ruteSemestinya, NamaRute.sesi);
    expect(statePulih.sesi!.sessionId, 'shf_native_1');
    expect(statePulih.sesi!.belumTerkirim, 1);

    await statePulih.kirimSekarang();
    expect(statePulih.sesi!.belumTerkirim, 0);
    expect(statePulih.sesi!.titikTerkirim, 5);

    await statePulih.selesaiSesi();
    expect(statePulih.sesiAktif, isFalse);
    expect(statePulih.ringkasanTerakhir!.ritase, 2);
    expect(statePulih.ringkasanTerakhir!.truk.nomor, 'DT-07');
  });

  test('pergantian akun di HP yang sama mengisolasi sesi, riwayat, token, dan baris SQLite lama tanpa pemilik', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final awal = DateTime.utc(2026, 11, 26, 2, 0, 0);
    final kesiapanPenuh = <String, bool>{
      for (final p in PengaturanHp.values) p.name: true,
    };

    final tokenTersimpanAman = <String, String>{};
    final databaseSesi = <Map<String, Object?>>[
      // Baris SQLite lama tanpa pengemudiId: harus tetap tersimpan tetapi tidak pernah ditampilkan/dikirim akun baru.
      {
        'sessionId': 'shf_lama_tanpa_pemilik',
        'pengemudiId': null,
        'apiOrigin': 'https://tracker.example',
        'nomorTruk': 'DT-99',
        'aktif': false,
        'waktuMs': awal.millisecondsSinceEpoch - 60000,
        'durasiDetik': 1200,
        'status': 'kosong',
        'ritase': 3,
        'belumTerkirim': 2,
        'titikTerkirim': 10,
        'selesaiTerkonfirmasi': true,
      },
      // Riwayat milik Sopir 11 (Rahmat).
      {
        'sessionId': 'shf_sopir_11',
        'pengemudiId': 11,
        'apiOrigin': 'https://tracker.example',
        'nomorTruk': 'DT-07',
        'aktif': false,
        'waktuMs': awal.millisecondsSinceEpoch,
        'durasiDetik': 3600,
        'status': 'kosong',
        'ritase': 2,
        'belumTerkirim': 0,
        'titikTerkirim': 40,
        'selesaiTerkonfirmasi': true,
      },
      // Riwayat milik Sopir 22 (Rizal).
      {
        'sessionId': 'shf_sopir_22',
        'pengemudiId': 22,
        'apiOrigin': 'https://tracker.example',
        'nomorTruk': 'DT-08',
        'aktif': false,
        'waktuMs': awal.millisecondsSinceEpoch + 30000,
        'durasiDetik': 1800,
        'status': 'kosong',
        'ritase': 1,
        'belumTerkirim': 0,
        'titikTerkirim': 20,
        'selesaiTerkonfirmasi': true,
      },
    ];

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          kanalPerangkat,
          (call) async => kesiapanPenuh,
        );

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(kanalPelacakan, (call) async {
          final arg = call.arguments is Map
              ? Map<String, Object?>.from(call.arguments as Map)
              : const <String, Object?>{};
          final pid = (arg['pengemudiId'] as num?)?.toInt();
          final origin = Uri.parse(
            (arg['apiUrl'] as String?) ?? 'https://tracker.example',
          ).origin;

          switch (call.method) {
            case 'perbaruiKredensial':
              if (pid != null && pid > 0) {
                tokenTersimpanAman['$origin|$pid'] = arg['authToken'] as String;
              }
              return null;
            case 'bersihkanKonteksAkun':
              if (arg['hapusToken'] == true && pid != null) {
                tokenTersimpanAman.remove('$origin|$pid');
              }
              return null;
            case 'ambilStatus':
              if (pid == null || pid <= 0) {
                return {'terkini': null, 'riwayat': const []};
              }
              final milikAkun = databaseSesi
                  .where(
                    (s) => s['pengemudiId'] == pid && s['apiOrigin'] == origin,
                  )
                  .toList();
              return {
                'pengemudiId': pid,
                'apiOrigin': origin,
                'terkini': milikAkun.lastOrNull,
                'riwayat': milikAkun.where((s) => s['aktif'] != true).toList(),
              };
            default:
              return null;
          }
        });

    Map<String, Object?> profilSopir(
      int id,
      String nama,
      String hp,
      int trukId,
      String nomorTruk,
    ) => {
      'pengemudi': {'id': id, 'nama': nama, 'nomor_hp': hp},
      'ekspeditur': {
        'id': 1,
        'nama': 'PT. Topabiring',
        'nama_singkat': 'Topabiring',
      },
      'versi_persetujuan': versiPersetujuanSopir,
      'sudah_setuju': true,
      'truk_terpilih_id': trukId,
      'truk': [
        {'id': trukId, 'nomor_lambung': nomorTruk, 'kapasitas_ton': '30'},
      ],
    };

    var profilAktif = profilSopir(11, 'Rahmat', '+6281234567890', 7, 'DT-07');
    final api = AkunSopirApi(
      alamat: Uri.parse('https://tracker.example'),
      instalasi: () async => 'instalasi-multi-akun',
      penyimpanan: const FlutterSecureStorage(),
      klien: MockClient((request) async {
        final path = request.url.path;
        if (path == '/api/v1/driver/login/') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final noHp = body['nomor_hp'] as String;
          if (noHp.endsWith('7890')) {
            profilAktif = profilSopir(
              11,
              'Rahmat',
              '+6281234567890',
              7,
              'DT-07',
            );
            return http.Response(
              jsonEncode({'token': 'tok-sopir-11', ...profilAktif}),
              200,
            );
          }
          profilAktif = profilSopir(22, 'Rizal', '+6281234567899', 8, 'DT-08');
          return http.Response(
            jsonEncode({'token': 'tok-sopir-22', ...profilAktif}),
            200,
          );
        }
        if (path == '/api/v1/driver/session/') {
          return http.Response(jsonEncode(profilAktif), 200);
        }
        if (path == '/api/v1/driver/logout/') {
          return http.Response('', 204);
        }
        if (path == '/api/v1/driver/app-version/') {
          return http.Response('{"tersedia":false}', 200);
        }
        fail('Endpoint tak terduga: $path');
      }),
    );

    final layanan = NativeTrackingService(api: api, dengarkanAliran: false);
    final state = AppState(
      layanan: layanan,
      apiAkun: api,
      layananPerangkat: const AndroidLayananPerangkat(),
    );
    addTearDown(state.dispose);

    // Sopir 11 masuk: hanya riwayat miliknya (DT-07) yang muncul; baris SQLite lama tetap utuh tapi tersembunyi.
    expect(await state.masuk(noHp: '081234567890', pin: '123456'), isTrue);
    expect(state.riwayat.map((r) => r.sessionId), ['shf_sopir_11']);
    expect(state.riwayat.single.truk.nomor, 'DT-07');
    expect(tokenTersimpanAman, {'https://tracker.example|11': 'tok-sopir-11'});

    // Keluar lalu Sopir 22 masuk di HP yang sama: riwayat Sopir 11 hilang dari tampilan, hanya DT-08 yang muncul.
    expect(await state.keluar(), isTrue);
    expect(
      tokenTersimpanAman.containsKey('https://tracker.example|11'),
      isFalse,
    );

    expect(await state.masuk(noHp: '081234567899', pin: '123456'), isTrue);
    expect(state.riwayat.map((r) => r.sessionId), ['shf_sopir_22']);
    expect(state.riwayat.single.truk.nomor, 'DT-08');
    expect(tokenTersimpanAman, {'https://tracker.example|22': 'tok-sopir-22'});
    // Pastikan baris lama di SQLite tidak terhapus namun tidak terikat ke akun baru.
    expect(
      databaseSesi.any(
        (s) =>
            s['sessionId'] == 'shf_lama_tanpa_pemilik' &&
            s['pengemudiId'] == null,
      ),
      isTrue,
    );
  });

  test('selesai sesi saat offline menahan logout & shift baru hingga sinkronisasi server tuntas setelah aplikasi dibuka ulang', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final awal = DateTime.utc(2026, 11, 26, 3, 0, 0);
    var jaringanOnline = false;
    var nomorShift = 0;
    final kesiapanPenuh = <String, bool>{
      for (final p in PengaturanHp.values) p.name: true,
    };

    Map<String, Object?>? sesiTerkini;
    final riwayatNative = <Map<String, Object?>>[];

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          kanalPerangkat,
          (call) async => kesiapanPenuh,
        );

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(kanalPelacakan, (call) async {
          switch (call.method) {
            case 'perbaruiKredensial':
            case 'bersihkanKonteksAkun':
              return null;
            case 'ambilStatus':
              return {
                'pengemudiId': 11,
                'apiOrigin': 'https://tracker.example',
                'terkini': sesiTerkini,
                'riwayat': riwayatNative,
              };
            case 'mulaiShift':
              final arg = Map<String, Object?>.from(call.arguments as Map);
              sesiTerkini = {
                'sessionId': arg['sessionId'],
                'pengemudiId': 11,
                'nomorTruk': arg['nomorTruk'],
                'aktif': true,
                'waktuMs': awal.millisecondsSinceEpoch + 60000,
                'durasiDetik': 60,
                'status': 'bermuatan',
                'ritase': 1,
                'belumTerkirim': 3,
                'titikTerkirim': 2,
                'selesaiTerkonfirmasi': true,
              };
              return {
                'pengemudiId': 11,
                'apiOrigin': 'https://tracker.example',
                'terkini': sesiTerkini,
                'riwayat': riwayatNative,
              };
            case 'selesaiShift':
              final selesai = {
                ...?sesiTerkini,
                'aktif': false,
                'belumTerkirim': jaringanOnline ? 0 : 3,
                'titikTerkirim': jaringanOnline ? 5 : 2,
                'selesaiTerkonfirmasi': jaringanOnline,
                'gagalKirim': !jaringanOnline,
              };
              sesiTerkini = selesai;
              riwayatNative
                ..removeWhere((s) => s['sessionId'] == selesai['sessionId'])
                ..add(selesai);
              return {
                'pengemudiId': 11,
                'apiOrigin': 'https://tracker.example',
                'terkini': sesiTerkini,
                'riwayat': riwayatNative,
              };
            case 'kirimSekarang':
              if (jaringanOnline && sesiTerkini != null) {
                final tersinkron = {
                  ...sesiTerkini!,
                  'belumTerkirim': 0,
                  'titikTerkirim': 5,
                  'selesaiTerkonfirmasi': true,
                  'gagalKirim': false,
                };
                sesiTerkini = tersinkron;
                final idx = riwayatNative.indexWhere(
                  (s) => s['sessionId'] == tersinkron['sessionId'],
                );
                if (idx >= 0) riwayatNative[idx] = tersinkron;
              }
              return {
                'pengemudiId': 11,
                'apiOrigin': 'https://tracker.example',
                'terkini': sesiTerkini,
                'riwayat': riwayatNative,
              };
            default:
              return null;
          }
        });

    Map<String, Object?> profil() => {
      'pengemudi': {'id': 11, 'nama': 'Rahmat', 'nomor_hp': '+6281234567890'},
      'ekspeditur': {
        'id': 1,
        'nama': 'PT. Topabiring',
        'nama_singkat': 'Topabiring',
      },
      'versi_persetujuan': versiPersetujuanSopir,
      'sudah_setuju': true,
      'truk_terpilih_id': 7,
      'truk': [
        {'id': 7, 'nomor_lambung': 'DT-07', 'kapasitas_ton': '30'},
      ],
    };

    AkunSopirApi buatApi() => AkunSopirApi(
      alamat: Uri.parse('https://tracker.example'),
      instalasi: () async => 'instalasi-offline',
      penyimpanan: const FlutterSecureStorage(),
      klien: MockClient((request) async {
        final path = request.url.path;
        if (path == '/api/v1/driver/login/') {
          return http.Response(
            jsonEncode({'token': 'tok-offline-11', ...profil()}),
            200,
          );
        }
        if (path == '/api/v1/driver/session/') {
          return http.Response(jsonEncode(profil()), 200);
        }
        if (path == '/api/v1/driver/shifts/start/') {
          return http.Response(
            jsonEncode({
              'session_id': 'shf_offline_${++nomorShift}',
              'truck_id': 7,
              'nomor_lambung': 'DT-07',
              'mulai': awal.toIso8601String(),
              'config': {
                'record_moving_s': 30,
                'record_idle_s': 120,
                'upload_s': 30,
              },
            }),
            201,
          );
        }
        if (path == '/api/v1/driver/logout/') {
          return http.Response('', 204);
        }
        if (path == '/api/v1/driver/app-version/') {
          return http.Response('{"tersedia":false}', 200);
        }
        fail('Endpoint tak terduga: $path');
      }),
    );

    final api1 = buatApi();
    final state1 = AppState(
      layanan: NativeTrackingService(api: api1, dengarkanAliran: false),
      apiAkun: api1,
      layananPerangkat: const AndroidLayananPerangkat(),
    );
    addTearDown(state1.dispose);

    expect(await state1.masuk(noHp: '081234567890', pin: '123456'), isTrue);
    expect(await state1.mulaiSesi(), isTrue);

    // Akhiri sesi saat jaringan putus: perekaman berhenti langsung, status sinkron menunggu jaringan.
    jaringanOnline = false;
    await state1.selesaiSesi();
    expect(state1.sesiAktif, isFalse);
    expect(state1.ringkasanTerakhir!.pending, 3);
    expect(state1.ringkasanTerakhir!.selesaiTerkonfirmasi, isFalse);
    expect(state1.ringkasanTerakhir!.menungguSinkron, isTrue);

    // Selama penutupan belum dikonfirmasi Django, sopir tidak bisa logout atau mulai shift baru.
    expect(state1.bolehMulai, isFalse);
    expect(await state1.mulaiSesi(), isFalse);
    expect(state1.pesanAkun, contains('menunggu sinkronisasi'));
    expect(await state1.keluar(), isFalse);
    expect(state1.sudahMasuk, isTrue);

    // Aplikasi ditutup lalu dibuka ulang, kemudian jaringan kembali dan tersinkron.
    final api2 = buatApi();
    final state2 = AppState(
      layanan: NativeTrackingService(api: api2, dengarkanAliran: false),
      apiAkun: api2,
      layananPerangkat: const AndroidLayananPerangkat(),
    );
    addTearDown(state2.dispose);

    expect(await state2.pulihkanLogin(), isTrue);
    expect(state2.adaPenutupanBelumTerkonfirmasi, isTrue);

    jaringanOnline = true;
    await state2.cobaSinkronisasiLatar();
    expect(state2.adaPenutupanBelumTerkonfirmasi, isFalse);
    expect(state2.ringkasanTerakhir!.menungguSinkron, isFalse);
    expect(state2.bolehMulai, isTrue);

    // Setelah server mengonfirmasi penutupan, sopir bisa memulai shift berikutnya atau keluar.
    expect(await state2.mulaiSesi(), isTrue);
    await state2.selesaiSesi();
    expect(await state2.keluar(), isTrue);
    expect(state2.sudahMasuk, isFalse);
  });

  test('deteksi Opsi Pengembang dan lokasi palsu dari kanal Android', () async {
    FlutterSecureStorage.setMockInitialValues({});
    var opsiPengembang = true;
    var bukaPengaturanDipanggil = 0;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(kanalPerangkat, (call) async {
          if (call.method == 'aturKesiapan') {
            final arg = call.arguments as Map<Object?, Object?>;
            if (arg['jenis'] == 'opsiPengembang') {
              bukaPengaturanDipanggil += 1;
              opsiPengembang = false;
            }
          }
          return {
            for (final p in PengaturanHp.values) p.name: true,
            'opsiPengembang': opsiPengembang,
          };
        });

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(kanalPelacakan, (call) async {
          if (call.method == 'ambilStatus') {
            return {
              'pengemudiId': 11,
              'apiOrigin': 'https://tracker.dept-pmms.com',
              'terkini': {
                'sessionId': 'shf_mock_1',
                'pengemudiId': 11,
                'nomorTruk': 'DT-31',
                'aktif': true,
                'waktuMs': 1764118800000,
                'durasiDetik': 45,
                'posisi': null,
                'jejak': const <Object?>[],
                'status': 'kosong',
                'ritase': 0,
                'belumTerkirim': 0,
                'titikTerkirim': 0,
                'gpsAktif': true,
                'izinLokasi': true,
                'baterai': 88,
                'sedangDicas': false,
                'sedangKirim': false,
                'gagalKirim': false,
                'pengingat12Jam': false,
                'otomatis': false,
                'perluDicek': true,
                'selesaiTerkonfirmasi': true,
                'opsiPengembangAktif': opsiPengembang,
                'lokasiPalsu': true,
              },
              'riwayat': const <Object?>[],
            };
          }
          return null;
        });

    final api = AkunSopirApi(
      alamat: Uri.parse('https://tracker.dept-pmms.com'),
      instalasi: () async => 'instalasi-android',
      penyimpanan: const FlutterSecureStorage(),
      klien: MockClient((req) async {
        if (req.url.path == '/api/v1/driver/login/') {
          return http.Response(
            jsonEncode({
              'token': 't' * 43,
              'pengemudi': {
                'id': 11,
                'nama': 'Akmal',
                'nomor_hp': '081234567890',
                'email': 'akmal@example.com',
              },
              'ekspeditur': {
                'id': 1,
                'nama': 'PT. Fajar Trans Sejahtera',
                'nama_singkat': 'Fajar',
              },
              'truk': [
                {'id': 31, 'nomor_lambung': 'DT-31', 'kapasitas_ton': '30'},
              ],
              'truk_terpilih_id': 31,
              'versi_persetujuan': 1,
              'sudah_setuju': true,
            }),
            200,
          );
        }
        if (req.url.path == '/api/v1/driver/app-version/') {
          return http.Response('{"tersedia":false}', 200);
        }
        fail('Endpoint tak terduga: ${req.url.path}');
      }),
    );

    final state = AppState(
      layanan: NativeTrackingService(api: api, dengarkanAliran: false),
      apiAkun: api,
      layananPerangkat: const AndroidLayananPerangkat(),
    );
    addTearDown(state.dispose);

    expect(await state.masuk(noHp: '081234567890', pin: '123456'), isTrue);
    expect(state.opsiPengembangAktif, isTrue);
    expect(state.sesi!.lokasiPalsu, isTrue);
    expect(state.sesi!.lokasiTersedia, isFalse);

    await state.bukaPengaturanOpsiPengembang();
    expect(bukaPengaturanDipanggil, 1);
    expect(state.opsiPengembangAktif, isFalse);
  });

  test('mulaiShift menyinkronkan poligon dan durasi Area Operasi dari server ke native', () async {
    FlutterSecureStorage.setMockInitialValues({});
    Map<String, Object?>? argMulai;
    Map<String, Object?>? sesiTersimpan;
    String? areaOperasiJson;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          kanalPerangkat,
          (_) async => {
            for (final p in PengaturanHp.values) p.name: true,
            'opsiPengembang': false,
          },
        );

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(kanalPelacakan, (call) async {
          if (call.method == 'mulaiShift') {
            argMulai = Map<String, Object?>.from(call.arguments as Map);
            sesiTersimpan = {
              'sessionId': argMulai!['sessionId'],
              'pengemudiId': 11,
              'nomorTruk': 'DT-31',
              'aktif': true,
              'waktuMs': 1764118800000,
              'durasiDetik': 5,
              'posisi': null,
              'jejak': const <Object?>[],
              'status': 'kosong',
              'ritase': 0,
              'belumTerkirim': 0,
              'titikTerkirim': 0,
              'gpsAktif': true,
              'izinLokasi': true,
              'baterai': 95,
              'sedangDicas': true,
              'sedangKirim': false,
              'gagalKirim': false,
              'pengingat12Jam': false,
              'otomatis': false,
              'perluDicek': false,
              'selesaiTerkonfirmasi': true,
            };
            return {
              'pengemudiId': 11,
              'apiOrigin': 'https://tracker.dept-pmms.com',
              'terkini': sesiTersimpan,
              'riwayat': const <Object?>[],
            };
          }
          if (call.method == 'ambilStatus') {
            return {
              'pengemudiId': 11,
              'apiOrigin': 'https://tracker.dept-pmms.com',
              'terkini': sesiTersimpan,
              'areaOperasiJson': areaOperasiJson,
              'riwayat': const <Object?>[],
            };
          }
          return null;
        });

    final profil = {
      'pengemudi': {'id': 11, 'nama': 'Akmal', 'nomor_hp': '081234567890'},
      'ekspeditur': {
        'id': 1,
        'nama': 'PT. Fajar Trans Sejahtera',
        'nama_singkat': 'Fajar',
      },
      'truk': [
        {'id': 31, 'nomor_lambung': 'DT-31', 'kapasitas_ton': '30'},
      ],
      'truk_terpilih_id': 31,
      'versi_persetujuan': 1,
      'sudah_setuju': true,
    };

    final api = AkunSopirApi(
      alamat: Uri.parse('https://tracker.dept-pmms.com'),
      instalasi: () async => 'instalasi-area',
      penyimpanan: const FlutterSecureStorage(),
      klien: MockClient((req) async {
        final path = req.url.path;
        if (path == '/api/v1/driver/login/') {
          return http.Response(jsonEncode({'token': 'x' * 43, ...profil}), 200);
        }
        if (path == '/api/v1/driver/session/') {
          return http.Response(jsonEncode(profil), 200);
        }
        if (path == '/api/v1/driver/shifts/start/') {
          return http.Response(
            jsonEncode({
              'session_id': 'shf_area_server',
              'truck_id': 31,
              'nomor_lambung': 'DT-31',
              'mulai': '2026-12-03T02:00:00Z',
              'config': {
                'record_moving_s': 15,
                'record_idle_s': 120,
                'upload_s': 30,
              },
              'areas': [
                {
                  'jenis': 'muat',
                  'nama': 'Crusher Server',
                  'durasi_minimum_detik': 150,
                  'poligon': [
                    [-4.786, 119.618],
                    [-4.786, 119.620],
                    [-4.784, 119.619],
                  ],
                },
                {
                  'jenis': 'bongkar',
                  'nama': 'Dermaga Server',
                  'durasi_minimum_detik': 90,
                  'poligon': [
                    [-4.818, 119.481],
                    [-4.818, 119.485],
                    [-4.817, 119.483],
                  ],
                },
                {
                  'jenis': 'muat',
                  'nama': 'Lokasi Muat Tambahan',
                  'durasi_minimum_detik': 210,
                  'poligon': [
                    [-4.777, 119.611],
                    [-4.777, 119.613],
                    [-4.776, 119.612],
                  ],
                },
              ],
            }),
            201,
          );
        }
        if (path == '/api/v1/driver/app-version/') {
          return http.Response('{"tersedia":false}', 200);
        }
        fail('Endpoint tak terduga: $path');
      }),
    );

    final state = AppState(
      layanan: NativeTrackingService(api: api, dengarkanAliran: false),
      apiAkun: api,
      layananPerangkat: const AndroidLayananPerangkat(),
    );
    addTearDown(state.dispose);

    expect(await state.masuk(noHp: '081234567890', pin: '123456'), isTrue);
    expect(await state.mulaiSesi(), isTrue);
    expect(argMulai!['durasiMuatDetik'], 150);
    expect(argMulai!['durasiBongkarDetik'], 90);
    expect((argMulai!['poligonMuat'] as List), hasLength(3));
    expect((argMulai!['poligonBongkar'] as List), hasLength(3));
    final areaNative =
        jsonDecode(argMulai!['areaOperasiJson'] as String) as List;
    expect(areaNative, hasLength(3));
    expect(areaNative.last['durasi_minimum_detik'], 210);
    expect(areaNative.last['poligon'], hasLength(3));
    expect(state.areaMuat.nama, 'Crusher Server');
    expect(state.areaBongkar.nama, 'Dermaga Server');

    areaOperasiJson = argMulai!['areaOperasiJson'] as String;
    final layananPulih = NativeTrackingService(
      api: api,
      dengarkanAliran: false,
    );
    addTearDown(layananPulih.dispose);
    await layananPulih.aturKonteksAkun(pengemudiId: 11);
    expect(layananPulih.areaMuatAktif.nama, 'Crusher Server');
    expect(layananPulih.areaBongkarAktif.nama, 'Dermaga Server');
    expect(layananPulih.areaOperasiAktif, hasLength(3));

    areaOperasiJson = '[]';
    await layananPulih.muatStatusAwal();
    expect(layananPulih.areaOperasiAktif, isEmpty);
  });

  test('pembaruan APK otomatis menolak lintas-origin dan laporKendala memperbarui status sesi', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final awal = DateTime.utc(2026, 12, 4, 2, 0, 0);
    final kesiapanPenuh = <String, bool>{
      for (final p in PengaturanHp.values) p.name: true,
    };
    String? urlDibuka;
    String? kendalaNative;
    bool? p2hDiterima;
    Map<String, Object?>? sesiNative;
    final riwayatNative = <Map<String, Object?>>[];

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(kanalPerangkat, (call) async {
          if (call.method == 'statusKesiapan') return kesiapanPenuh;
          if (call.method == 'bukaUrlUnduhan') {
            final arg = call.arguments as Map<Object?, Object?>;
            urlDibuka = arg['url'] as String?;
            return true;
          }
          if (call.method == 'lokasiCuaca') {
            return {'lat': -4.80, 'lon': 119.51};
          }
          return null;
        });

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(kanalPelacakan, (call) async {
          switch (call.method) {
            case 'perbaruiKredensial':
            case 'bersihkanKonteksAkun':
              return null;
            case 'ambilStatus':
              return {'terkini': sesiNative, 'riwayat': riwayatNative};
            case 'mulaiShift':
              final arg = Map<String, Object?>.from(call.arguments as Map);
              kendalaNative = null;
              p2hDiterima = arg['p2hLayak'] as bool?;
              sesiNative = {
                'sessionId': arg['sessionId'],
                'pengemudiId': arg['pengemudiId'],
                'nomorTruk': arg['nomorTruk'],
                'aktif': true,
                'waktuMs': awal.millisecondsSinceEpoch,
                'durasiDetik': 5400,
                'status': 'kosong',
                'ritase': 3,
                'belumTerkirim': 0,
                'titikTerkirim': 12,
                'gpsAktif': true,
                'izinLokasi': true,
                'baterai': 90,
                'sedangDicas': false,
                'kendalaAktif': kendalaNative,
              };
              return {'terkini': sesiNative, 'riwayat': riwayatNative};
            case 'selesaiShift':
              final selesai = {
                ...?sesiNative,
                'aktif': false,
                'selesaiTerkonfirmasi': true,
              };
              sesiNative = selesai;
              riwayatNative.add(selesai);
              return {'terkini': sesiNative, 'riwayat': riwayatNative};
            case 'laporKendala':
              final arg = Map<String, Object?>.from(call.arguments as Map);
              final jenis = arg['jenis'] as String;
              kendalaNative = jenis == 'issue_resolved' ? null : jenis;
              sesiNative = {...?sesiNative, 'kendalaAktif': kendalaNative};
              return {'terkini': sesiNative, 'riwayat': riwayatNative};
            default:
              return null;
          }
        });

    var payloadVersi = <String, Object?>{
      'tersedia': true,
      'versi': '1.0.6',
      'build': buildAplikasiSaatIni + 1,
      'ukuran': '24,8 MB',
      'url_unduh': 'https://evil.example/Tracker.apk',
    };

    final api = AkunSopirApi(
      alamat: Uri.parse('https://tracker.dept-pmms.com'),
      instalasi: () async => 'instalasi-fitur-baru',
      penyimpanan: const FlutterSecureStorage(),
      klien: MockClient((req) async {
        if (req.url.path == '/api/v1/driver/app-version/') {
          return http.Response(jsonEncode(payloadVersi), 200);
        }
        if (req.url.path == '/api/v1/driver/weather/') {
          expect(req.url.queryParameters['lat'], '-4.80');
          expect(req.url.queryParameters['lon'], '119.51');
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'tersedia': true,
                'diperbarui': '16:05 WITA',
                'tingkat': 'waspada',
                'pesan_k3':
                    'Jalur hauling basah · Pastikan terpal clinker rapat.',
                'lokasi_anda': {
                  'nama': 'Di Dermaga Biringkassi',
                  'suhu_c': 30,
                  'kondisi': 'Berawan',
                  'kategori': 'berawan',
                  'peluang_hujan': 40,
                  'angin_kmh': 18,
                  'siang': true,
                },
                'muat': {
                  'nama': 'Tambang Tonasa',
                  'suhu_c': 28,
                  'kondisi': 'Gerimis',
                  'kategori': 'gerimis',
                  'peluang_hujan': 70,
                  'angin_kmh': 12,
                  'siang': true,
                },
                'bongkar': {
                  'nama': 'Dermaga Biringkassi',
                  'suhu_c': 30,
                  'kondisi': 'Berawan',
                  'kategori': 'berawan',
                  'peluang_hujan': 40,
                  'angin_kmh': 18,
                  'siang': true,
                },
              }),
            ),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }
        if (req.url.path == '/api/v1/driver/login/') {
          return http.Response(
            jsonEncode({
              'token': 'k' * 43,
              'pengemudi': {
                'id': 11,
                'nama': 'Rahmat',
                'nomor_hp': '+6281234567890',
              },
              'ekspeditur': {
                'id': 1,
                'nama': 'PT. Topabiring Trans Logistik',
                'nama_singkat': 'Topabiring',
              },
              'versi_persetujuan': versiPersetujuanSopir,
              'sudah_setuju': true,
              'truk_terpilih_id': 7,
              'truk': [
                {'id': 7, 'nomor_lambung': 'DT-07', 'kapasitas_ton': '30'},
              ],
            }),
            200,
          );
        }
        if (req.url.path == '/api/v1/driver/session/') {
          return http.Response(
            jsonEncode({
              'pengemudi': {
                'id': 11,
                'nama': 'Rahmat',
                'nomor_hp': '+6281234567890',
              },
              'ekspeditur': {
                'id': 1,
                'nama': 'PT. Topabiring Trans Logistik',
                'nama_singkat': 'Topabiring',
              },
              'versi_persetujuan': versiPersetujuanSopir,
              'sudah_setuju': true,
              'truk_terpilih_id': 7,
              'truk': [
                {'id': 7, 'nomor_lambung': 'DT-07', 'kapasitas_ton': '30'},
              ],
            }),
            200,
          );
        }
        if (req.url.path == '/api/v1/driver/shifts/start/') {
          return http.Response(
            jsonEncode({
              'session_id': 'shf_kendala_1',
              'truck_id': 7,
              'nomor_lambung': 'DT-07',
              'mulai': awal.toIso8601String(),
              'config': {
                'record_moving_s': 30,
                'record_idle_s': 120,
                'upload_s': 30,
              },
            }),
            201,
          );
        }
        fail('Endpoint tak terduga: ${req.url.path}');
      }),
    );

    final state = AppState(
      layanan: NativeTrackingService(api: api, dengarkanAliran: false),
      apiAkun: api,
      layananPerangkat: const AndroidLayananPerangkat(),
    );
    addTearDown(state.dispose);

    // 1. URL lintas-origin (evil.example) wajib ditolak demi keamanan.
    await state.periksaPembaruanAplikasi();
    expect(state.pembaruanAplikasi, isNull);

    // 2. Origin resmi (termasuk jika proxy mengembalikan http:// untuk host yang sama) diterima & dinormalisasi ke https://.
    payloadVersi = {
      'tersedia': true,
      'versi': '1.0.9',
      'build': buildAplikasiSaatIni + 1,
      'ukuran': '24,8 MB',
      'url_unduh': 'http://tracker.dept-pmms.com/unduh/apk-sopir/',
    };
    await state.periksaPembaruanAplikasi();
    expect(state.pembaruanAplikasi, isNotNull);
    expect(state.pembaruanAplikasi!.versi, '1.0.9');
    expect(await state.unduhPembaruanAplikasi(), isTrue);
    expect(urlDibuka, 'https://tracker.dept-pmms.com/unduh/apk-sopir/');

    // 3. Lapor kendala lapangan + P2H + cuaca koridor + rekap capaian harian WITA.
    expect(await state.masuk(noHp: '081234567890', pin: '123456'), isTrue);
    await state.segarkanCuacaRute();
    expect(state.cuacaRute, isNotNull);
    expect(state.cuacaRute!.lokasiAnda.nama, 'Di Dermaga Biringkassi');
    expect(state.cuacaRute!.lokasiAnda.suhuC, 30);
    expect(state.cuacaRute!.muat.suhuC, 28);
    expect(state.cuacaRute!.bongkar.suhuC, 30);
    expect(state.cuacaRute!.tingkat, 'waspada');
    expect(await state.mulaiSesi(p2hLayak: true), isTrue);
    expect(p2hDiterima, isTrue);
    expect(await state.laporKendala('kode_ilegal'), isFalse);
    expect(state.sesi!.kendalaAktif, isNull);

    expect(await state.laporKendala('issue_mechanical'), isTrue);
    expect(state.sesi!.kendalaAktif, 'issue_mechanical');
    expect(SnapshotSesi.labelKendala(state.sesi!.kendalaAktif), 'Kendala ban / mesin');

    expect(await state.laporKendala('issue_resolved'), isTrue);
    expect(state.sesi!.kendalaAktif, isNull);

    await state.selesaiSesi();
    final rekapHariIni = state.rekapHariIni(sekarang: awal);
    expect(rekapHariIni.jumlahSesi, 1);
    expect(rekapHariIni.totalRitase, 3);
    expect(rekapHariIni.estimasiTon, 90);
    expect(rekapHariIni.totalDurasi, const Duration(minutes: 90));

    final rekapBesok = state.rekapHariIni(
      sekarang: awal.add(const Duration(days: 1)),
    );
    expect(rekapBesok.totalRitase, 0);
  });
}
