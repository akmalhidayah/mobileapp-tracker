import 'package:latlong2/latlong.dart';

enum JenisArea { muat, bongkar, pool }

/// Area kerja berbentuk poligon (geofence).
class AreaKerja {
  const AreaKerja({
    required this.nama,
    required this.jenis,
    required this.poligon,
    required this.durasiMinimum,
  });

  final String nama;
  final JenisArea jenis;
  final List<LatLng> poligon;

  /// Lama minimal truk berada di dalam area supaya dihitung sebagai
  /// muat atau bongkar. Melintas lebih singkat dari ini diabaikan.
  final Duration durasiMinimum;

  LatLng get posisi {
    if (poligon.isEmpty) return const LatLng(0, 0);
    var totalLat = 0.0;
    var totalLon = 0.0;
    for (final titik in poligon) {
      totalLat += titik.latitude;
      totalLon += titik.longitude;
    }
    return LatLng(totalLat / poligon.length, totalLon / poligon.length);
  }
}
