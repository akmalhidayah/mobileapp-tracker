import 'package:flutter/services.dart';

import '../models/pengaturan_hp.dart';

typedef StatusPerangkatLengkap = ({
  Map<PengaturanHp, bool> kesiapan,
  bool opsiPengembang,
});

abstract interface class LayananPerangkat {
  bool get pemeriksaanAsli;
  Future<Map<PengaturanHp, bool>> statusKesiapan();
  Future<StatusPerangkatLengkap> statusLengkap();
  Future<Map<PengaturanHp, bool>> aturKesiapan(PengaturanHp pengaturan);
  Future<StatusPerangkatLengkap> bukaOpsiPengembang();
  Future<bool> bukaUrlUnduhan(String url);
  Future<({double lat, double lon})?> lokasiCuaca();
  Future<Map<PengaturanHp, bool>> resetKesiapan();
}

class AndroidLayananPerangkat implements LayananPerangkat {
  const AndroidLayananPerangkat({
    this._kanal = const MethodChannel('com.tonasa.tracker/perangkat'),
  });

  final MethodChannel _kanal;

  @override
  bool get pemeriksaanAsli => true;

  @override
  Future<Map<PengaturanHp, bool>> statusKesiapan() async {
    final mentah = await _kanal.invokeMapMethod<String, Object?>(
      'statusKesiapan',
    );
    return _urai(mentah);
  }

  @override
  Future<StatusPerangkatLengkap> statusLengkap() async {
    final mentah = await _kanal.invokeMapMethod<String, Object?>(
      'statusKesiapan',
    );
    return _uraiLengkap(mentah);
  }

  @override
  Future<Map<PengaturanHp, bool>> aturKesiapan(PengaturanHp pengaturan) async {
    final mentah = await _kanal.invokeMapMethod<String, Object?>(
      'aturKesiapan',
      {'jenis': pengaturan.name},
    );
    return _urai(mentah);
  }

  @override
  Future<StatusPerangkatLengkap> bukaOpsiPengembang() async {
    final mentah = await _kanal.invokeMapMethod<String, Object?>(
      'aturKesiapan',
      const {'jenis': 'opsiPengembang'},
    );
    return _uraiLengkap(mentah);
  }

  @override
  Future<bool> bukaUrlUnduhan(String url) async {
    try {
      final hasil = await _kanal.invokeMethod<bool>(
        'bukaUrlUnduhan',
        {'url': url},
      );
      return hasil == true;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<({double lat, double lon})?> lokasiCuaca() async {
    try {
      final mentah = await _kanal.invokeMapMethod<String, Object?>(
        'lokasiCuaca',
      );
      final lat = (mentah?['lat'] as num?)?.toDouble();
      final lon = (mentah?['lon'] as num?)?.toDouble();
      if (lat == null || lon == null || !lat.isFinite || !lon.isFinite) {
        return null;
      }
      return (lat: lat, lon: lon);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<Map<PengaturanHp, bool>> resetKesiapan() async {
    final mentah = await _kanal.invokeMapMethod<String, Object?>(
      'resetKesiapan',
    );
    return _urai(mentah);
  }

  static StatusPerangkatLengkap _uraiLengkap(Map<String, Object?>? data) {
    final map = data ?? const <String, Object?>{};
    return (
      kesiapan: _urai(map),
      opsiPengembang: map['opsiPengembang'] == true,
    );
  }

  static Map<PengaturanHp, bool> _urai(Map<String, Object?>? data) {
    final map = data ?? const <String, Object?>{};
    return {
      for (final item in PengaturanHp.values) item: map[item.name] == true,
    };
  }
}
