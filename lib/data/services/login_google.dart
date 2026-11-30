import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'akun_sopir_api.dart';

abstract final class LoginGoogle {
  static const clientIdBawaan = String.fromEnvironment('GOOGLE_CLIENT_ID');
  static Future<void>? _inisialisasi;
  static String? _clientIdAktif;

  static bool get platformDidukung =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static bool get tersedia => platformDidukung && clientIdBawaan.isNotEmpty;

  static Future<String?> pilihAkun({String? clientId}) async {
    if (!platformDidukung) {
      throw const KesalahanAkun(
        'Login Google aplikasi sopir hanya tersedia di perangkat Android.',
      );
    }
    final targetId = (clientId != null && clientId.trim().isNotEmpty)
        ? clientId.trim()
        : clientIdBawaan.trim();
    if (targetId.isEmpty) {
      throw const KesalahanAkun(
        'Login Google belum dikonfigurasi pada server. Masuk dengan nomor HP dan PIN.',
      );
    }
    final google = GoogleSignIn.instance;
    if (_clientIdAktif != targetId) {
      _inisialisasi = null;
      _clientIdAktif = targetId;
    }
    try {
      await (_inisialisasi ??= google.initialize(serverClientId: targetId));
    } on GoogleSignInException {
      _inisialisasi = null;
      throw const KesalahanAkun('Login Google belum dapat disiapkan.');
    }
    try {
      final akun = await google.authenticate();
      final token = akun.authentication.idToken;
      if (token == null || token.isEmpty) {
        throw const KesalahanAkun('Google tidak mengirim identitas akun.');
      }
      return token;
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) return null;
      if (error.code == GoogleSignInExceptionCode.clientConfigurationError ||
          error.code == GoogleSignInExceptionCode.providerConfigurationError) {
        throw const KesalahanAkun(
          'Konfigurasi login Google belum sesuai. Hubungi admin.',
        );
      }
      throw const KesalahanAkun('Gagal masuk dengan Google. Coba lagi.');
    }
  }
}
