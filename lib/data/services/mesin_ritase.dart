import 'package:latlong2/latlong.dart';

import '../../core/utils/geo.dart';
import '../models/area_kerja.dart';
import '../models/status_perjalanan.dart';

/// Mesin ritase berbasis poligon & durasi berada di area (tanpa syarat kecepatan):
/// - Muat: berada di area >= durasiMinimum lalu keluar 2 titik -> Bermuatan.
/// - Bongkar: berada di area >= durasiMinimum (bawaan 10 detik) -> langsung +1 Ritase & Kosong.
class MesinRitase {
  MesinRitase({
    required this.areaMuat,
    required this.areaBongkar,
    this.jedaMaksimum = const Duration(seconds: 35),
    this.ambangDiam = 1,
    this.akurasiMaksimum = 30,
  });
  final AreaKerja areaMuat, areaBongkar;
  final Duration jedaMaksimum;
  final double ambangDiam, akurasiMaksimum;
  StatusPerjalanan _status = StatusPerjalanan.kosong;
  int _ritase = 0, _diLuar = 0;
  DateTime? _diamSejak, _terakhir;
  bool _valid = false;
  bool _baruSelesaiBongkar = false;
  bool perluDicek = false;
  StatusPerjalanan get status => _status;
  int get ritase => _ritase;

  void reset() {
    _ritase = 0;
    perluDicek = false;
    _terakhir = null;
    _baruSelesaiBongkar = false;
    _batalkan();
  }

  void _batalkan() {
    _status = StatusPerjalanan.kosong;
    _diamSejak = null;
    _valid = false;
    _diLuar = 0;
  }

  void dataHilang() {
    perluDicek = true;
    _baruSelesaiBongkar = false;
    _batalkan();
  }

  void _masuk(StatusPerjalanan status, DateTime waktuMasuk) {
    _status = status;
    _diamSejak = waktuMasuk;
    _valid = false;
    _diLuar = 0;
  }

  void proses(
    LatLng posisi,
    DateTime waktu, {
    double akurasi = 6,
    double kecepatan = 0,
  }) {
    if (_terakhir != null && !waktu.isAfter(_terakhir!)) return;
    if (_terakhir != null && waktu.difference(_terakhir!) > jedaMaksimum) {
      dataHilang();
    }
    _terakhir = waktu;
    if (!akurasi.isFinite ||
        akurasi > akurasiMaksimum ||
        akurasi < 0 ||
        !kecepatan.isFinite) {
      dataHilang();
      return;
    }
    final muat = titikDalamPoligon(posisi, areaMuat.poligon);
    final bongkar = titikDalamPoligon(posisi, areaBongkar.poligon);
    if (!bongkar) {
      _baruSelesaiBongkar = false;
    }
    if (muat &&
        (_status == StatusPerjalanan.bermuatan ||
            _status == StatusPerjalanan.diDumping)) {
      perluDicek = true; // kembali muat: siklus sebelumnya batal
      _baruSelesaiBongkar = false;
      _masuk(StatusPerjalanan.diLoading, waktu);
    }
    if (_status == StatusPerjalanan.kosong) {
      if (muat) {
        _baruSelesaiBongkar = false;
        _masuk(StatusPerjalanan.diLoading, waktu);
      } else if (bongkar && !_baruSelesaiBongkar) {
        perluDicek = true;
      }
    } else if (_status == StatusPerjalanan.bermuatan && bongkar) {
      _masuk(StatusPerjalanan.diDumping, waktu);
    }
    final loading = _status == StatusPerjalanan.diLoading;
    if (!loading && _status != StatusPerjalanan.diDumping) return;
    final area = loading ? areaMuat : areaBongkar;
    if (loading ? muat : bongkar) {
      _diLuar = 0;
      _diamSejak ??= waktu;
      if (waktu.difference(_diamSejak!) >= area.durasiMinimum) {
        if (loading) {
          _valid = true;
        } else {
          _ritase++;
          _status = StatusPerjalanan.kosong;
          _valid = false;
          _diamSejak = null;
          _diLuar = 0;
          _baruSelesaiBongkar = true;
        }
      }
      return;
    }
    // Satu titik melompat melewati batas tidak cukup untuk transisi keluar.
    _diamSejak = null;
    if (++_diLuar < 2) return;
    if (loading) {
      _status = _valid ? StatusPerjalanan.bermuatan : StatusPerjalanan.kosong;
    } else {
      if (_valid) _ritase++;
      _status = _valid ? StatusPerjalanan.kosong : StatusPerjalanan.bermuatan;
    }
    _valid = false;
    _diLuar = 0;
  }
}
