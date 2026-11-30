import 'dart:typed_data';

import 'vendor.dart';

class Supir {
  const Supir({
    this.id,
    required this.nama,
    required this.noHp,
    required this.vendor,
    this.email = '',
    this.fotoProfil,
    this.googleTerhubung = false,
  });

  final int? id;
  final String nama;
  final String noHp;
  final String email;
  final Uint8List? fotoProfil;
  final bool googleTerhubung;

  /// Vendor tempat supir terdaftar; menentukan daftar truk yang muncul.
  final Vendor vendor;
}
