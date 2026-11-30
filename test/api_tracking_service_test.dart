import 'dart:convert';

import 'package:aplikasi_supir/data/models/pengaturan_hp.dart';
import 'package:aplikasi_supir/data/models/status_perjalanan.dart';
import 'package:aplikasi_supir/data/services/akun_sopir_api.dart';
import 'package:aplikasi_supir/data/services/api_tracking_service.dart';
import 'package:aplikasi_supir/state/app_state.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('ApiTrackingService menjalankan shift, sinkronisasi batch, offline retry, dan konflik truk', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final awal = DateTime.utc(2026, 11, 25, 16, 0, 0);
    var trukSibuk = false;
    final kirimanTracks = <Map<String, dynamic>>[];
    final kirimanStop = <Map<String, dynamic>>[];
    var seqTertinggi = -1;
    var nomorSesi = 0;

    Map<String, Object?> profil() => {
      'pengemudi': {'nama': 'Rahmat', 'nomor_hp': '+6281234567890'},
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

    final api = AkunSopirApi(
      alamat: Uri.parse('https://tracker.example'),
      instalasi: () async => 'instalasi-uji',
      penyimpanan: const FlutterSecureStorage(),
      klien: MockClient((request) async {
        final path = request.url.path;
        final body = request.body.isEmpty
            ? const <String, dynamic>{}
            : jsonDecode(request.body) as Map<String, dynamic>;

        if (path == '/api/v1/driver/login/') {
          return http.Response(
            jsonEncode({'token': 'token-uji-43', ...profil()}),
            200,
          );
        }
        expect(request.headers['Authorization'], 'Bearer token-uji-43');

        if (path == '/api/v1/driver/session/') {
          return http.Response(jsonEncode(profil()), 200);
        }
        if (path == '/api/v1/driver/selected-truck/') {
          return http.Response('', 204);
        }
        if (path == '/api/v1/driver/shifts/start/') {
          if (trukSibuk) {
            return http.Response(
              jsonEncode({
                'detail':
                    'Nomor lambung ini sedang digunakan pada sesi aktif lain.',
              }),
              409,
            );
          }
          final id = 'shf_uji_${++nomorSesi}';
          seqTertinggi = -1;
          return http.Response(
            jsonEncode({
              'session_id': id,
              'truck_id': body['truk_id'],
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
        if (path == '/api/v1/tracks/') {
          kirimanTracks.add(body);
          final points = (body['points'] as List?) ?? const [];
          for (final item in points) {
            final seq = ((item as Map<String, dynamic>)['seq'] as num).toInt();
            if (seq > seqTertinggi) seqTertinggi = seq;
          }
          return http.Response(
            jsonEncode({
              'session_id': body['session_id'],
              'ack_seq': seqTertinggi,
              'status': seqTertinggi >= 1 ? 'bermuatan' : 'kosong',
              'ritase': seqTertinggi >= 2 ? 1 : 0,
              'perlu_dicek': false,
              'config': {
                'record_moving_s': 30,
                'record_idle_s': 120,
                'upload_s': 30,
              },
            }),
            200,
          );
        }
        if (path == '/api/v1/driver/shifts/stop/') {
          kirimanStop.add(body);
          return http.Response(
            jsonEncode({
              'session_id': body['session_id'],
              'selesai': body['selesai'],
              'cara_selesai': 'manual',
              'ritase': 1,
              'perlu_dicek': false,
            }),
            200,
          );
        }
        fail('Path tak terduga: $path');
      }),
    );

    final layanan = ApiTrackingService(
      api: api,
      jam: () => awal,
      timerAktif: false,
    );
    final state = AppState(layanan: layanan, apiAkun: api);
    addTearDown(state.dispose);

    expect(await state.masuk(noHp: '081234567890', pin: '123456'), isTrue);
    for (final p in PengaturanHp.values) {
      await state.tandaiSiap(p);
    }

    // Konflik 409 saat truk dipakai sopir lain ditolak dengan pesan jelas.
    trukSibuk = true;
    expect(await state.mulaiSesi(), isFalse);
    expect(state.sesiAktif, isFalse);
    expect(state.pesanAkun, contains('sedang digunakan'));

    // Mulai sesi berhasil dan mengirim titik awal seq=0.
    trukSibuk = false;
    expect(await state.mulaiSesi(), isTrue);
    await layanan.kirimSekarang();
    expect(state.sesi!.sessionId, 'shf_uji_1');
    expect(state.sesi!.titikTerkirim, 1);
    expect(state.sesi!.belumTerkirim, 0);

    // Maju 30 detik merekam seq=1 dan menyinkronkan status server.
    for (var i = 0; i < 30; i++) {
      layanan.maju();
    }
    await layanan.kirimSekarang();
    expect(state.sesi!.titikTerkirim, 2);
    expect(state.sesi!.status, StatusPerjalanan.bermuatan);

    // Saat offline + GPS mati + selesai sesi, data tertahan di antrean lalu terkirim saat pulih.
    state.uploadOffline = true;
    state.simulasiGpsMati = true;
    state.simulasiGpsMati = false;
    for (var i = 0; i < 30; i++) {
      layanan.maju();
    }
    await state.selesaiSesi();
    expect(state.sesiAktif, isFalse);
    expect(state.ringkasanTerakhir!.pending, 1);
    expect(kirimanStop, isEmpty);

    state.uploadOffline = false;
    await state.kirimSekarang();
    expect(state.ringkasanTerakhir!.pending, 0);
    expect(state.ringkasanTerakhir!.titikTerkirim, 3);
    expect(state.ringkasanTerakhir!.ritase, 1);
    expect(kirimanStop, hasLength(1));
    expect(kirimanStop.single['session_id'], 'shf_uji_1');
    expect(
      kirimanTracks.expand((p) => (p['events'] as List?) ?? const []).length,
      2,
    );
  });
}
