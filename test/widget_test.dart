import 'dart:convert';

import 'package:aplikasi_supir/data/services/akun_sopir_api.dart';
import 'package:aplikasi_supir/data/services/fake_tracking_service.dart';
import 'package:aplikasi_supir/features/beranda/layar_beranda.dart';
import 'package:aplikasi_supir/main.dart';
import 'package:aplikasi_supir/state/app_state.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('aplikasi menampilkan pintu masuk sopir', (tester) async {
    final state = AppState(layanan: FakeTrackingService(timerAktif: false));
    addTearDown(state.dispose);
    await tester.pumpWidget(AplikasiSupir(state: state));
    expect(find.text('Mulai'), findsOneWidget);
    expect(find.text('Tracker Go'), findsOneWidget);
    expect(find.text('Tonasa'), findsOneWidget);
    expect(find.text('Versi $versiAplikasiSaatIni'), findsOneWidget);
  });

  testWidgets(
    'panel masuk menampilkan pemisah OR, tombol Google, dan toggle PIN',
    (tester) async {
      final state = AppState(
        layanan: FakeTrackingService(timerAktif: false),
        loginDemo: true,
      );
      addTearDown(state.dispose);
      await tester.pumpWidget(AplikasiSupir(state: state));
      await tester.tap(find.text('Mulai'));
      await tester.pumpAndSettle();

      expect(find.text('Halo, Sopir!'), findsOneWidget);
      expect(find.text('ATAU'), findsOneWidget);
      expect(find.text('Masuk dengan Google'), findsOneWidget);
      expect(find.byTooltip('Tampilkan PIN'), findsOneWidget);

      await tester.tap(find.byTooltip('Tampilkan PIN'));
      await tester.pump();
      expect(find.byTooltip('Sembunyikan PIN'), findsOneWidget);
    },
  );

  testWidgets(
    'panel masuk menampilkan pemisah OR, tombol Google, dan toggle PIN',
    (tester) async {
      final state = AppState(
        layanan: FakeTrackingService(timerAktif: false),
        loginDemo: true,
      );
      addTearDown(state.dispose);
      await tester.pumpWidget(AplikasiSupir(state: state));
      await tester.tap(find.text('Mulai'));
      await tester.pumpAndSettle();

      expect(find.text('Halo, Sopir!'), findsOneWidget);
      expect(find.text('ATAU'), findsOneWidget);
      expect(find.text('Masuk dengan Google'), findsOneWidget);
      expect(find.byTooltip('Tampilkan PIN'), findsOneWidget);

      await tester.tap(find.byTooltip('Tampilkan PIN'));
      await tester.pump();
      expect(find.byTooltip('Sembunyikan PIN'), findsOneWidget);
    },
  );

  testWidgets('startup memulihkan akun dan profil dapat diedit dari beranda', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({
      'tracker_tonasa_login:https://tracker.example': 'token-uji',
    });
    var nama = 'Sopir Uji';
    final state = AppState(
      layanan: FakeTrackingService(timerAktif: false),
      apiAkun: AkunSopirApi(
        alamat: Uri.parse('https://tracker.example'),
        penyimpanan: const FlutterSecureStorage(),
        klien: MockClient((request) async {
          expect(request.headers['Authorization'], 'Bearer token-uji');
          if (request.url.path == '/api/v1/driver/profile/') {
            final data = jsonDecode(request.body) as Map<String, dynamic>;
            expect(data, {
              'nama': 'Nama Baru',
              'email': 'sopir@example.com',
              'nomor_hp': '+6281234567890',
            });
            nama = data['nama'] as String;
          } else {
            expect(request.url.path, '/api/v1/driver/session/');
          }
          return http.Response(
            jsonEncode({
              'pengemudi': {
                'nama': nama,
                'nomor_hp': '+6281234567890',
                'email': 'sopir@example.com',
              },
              'ekspeditur': {
                'id': 5,
                'nama': 'Ekspeditur Uji',
                'nama_singkat': 'Uji',
              },
              'versi_persetujuan': versiPersetujuanSopir,
              'sudah_setuju': true,
              'truk_terpilih_id': 51,
              'truk': [
                {'id': 51, 'nomor_lambung': 'UJI-51', 'kapasitas_ton': '28.50'},
              ],
            }),
            200,
          );
        }),
      ),
    );
    addTearDown(state.dispose);
    await tester.pumpWidget(AplikasiSupir(state: state));
    await tester.pumpAndSettle();
    expect(find.textContaining('Sopir Uji'), findsOneWidget);
    expect(find.text('UJI-51'), findsOneWidget);
    expect(find.text('Persetujuan'), findsNothing);
    final profil = find.byTooltip('Profil');
    expect(
      tester.getCenter(profil).dx,
      lessThan(tester.getCenter(find.byType(LayarBeranda)).dx),
    );
    await tester.tap(profil);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Edit foto profil'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);

    await tester.tap(find.text('Penugasan'));
    await tester.pumpAndSettle();
    expect(find.text('Ekspeditur Uji'), findsOneWidget);
    expect(find.text('UJI-51'), findsOneWidget);

    await tester.tap(find.text('Data pribadi'));
    await tester.pumpAndSettle();
    expect(find.byType(TextFormField), findsNWidgets(3));

    await tester.enterText(find.byType(TextFormField).first, 'Nama Baru');
    final simpan = find.text('Simpan profil');
    await tester.scrollUntilVisible(
      simpan,
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(simpan);
    await tester.pumpAndSettle();
    await tester.tap(simpan);
    await tester.pumpAndSettle();
    expect(find.text('Profil berhasil disimpan.'), findsOneWidget);
    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Nama Baru'), findsOneWidget);
  });
}
