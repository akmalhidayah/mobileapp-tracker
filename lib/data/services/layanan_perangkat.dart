import 'package:flutter/services.dart';

import '../models/pengaturan_hp.dart';

abstract interface class LayananPerangkat {
  bool get pemeriksaanAsli;
  Future<Map<PengaturanHp, bool>> statusKesiapan();
  Future<Map<PengaturanHp, bool>> aturKesiapan(PengaturanHp pengaturan);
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
  Future<Map<PengaturanHp, bool>> aturKesiapan(PengaturanHp pengaturan) async {
    final mentah = await _kanal.invokeMapMethod<String, Object?>(
      'aturKesiapan',
      {'jenis': pengaturan.name},
    );
    return _urai(mentah);
  }

  @override
  Future<Map<PengaturanHp, bool>> resetKesiapan() async {
    final mentah = await _kanal.invokeMapMethod<String, Object?>(
      'resetKesiapan',
    );
    return _urai(mentah);
  }

  static Map<PengaturanHp, bool> _urai(Map<String, Object?>? data) {
    final map = data ?? const <String, Object?>{};
    return {
      for (final item in PengaturanHp.values) item: map[item.name] == true,
    };
  }
}
