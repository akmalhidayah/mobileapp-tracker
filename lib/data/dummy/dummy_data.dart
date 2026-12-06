import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import '../models/area_kerja.dart';
import '../models/pengaturan_hp.dart';
import '../models/rute.dart';
import '../models/supir.dart';
import '../models/truk.dart';
import '../models/vendor.dart';

/// Semua data contoh aplikasi. Nanti diganti data dari server.
abstract final class DummyData {
  // NOMOR LAMBUNG CONTOH — ganti dengan data armada asli tiap vendor.
  static const Vendor topabiring = Vendor(
    id: 'topabiring',
    nama: 'PT. Topabiring Trans Logistik',
    namaSingkat: 'Topabiring',
    daftarTruk: [
      Truk(
        nomor: 'DT-03',
        jenis: 'Dump truck',
        kapasitasTon: 30,
        vendorId: 'topabiring',
      ),
      Truk(
        nomor: 'DT-07',
        jenis: 'Dump truck',
        kapasitasTon: 30,
        vendorId: 'topabiring',
      ),
    ],
  );

  static const Vendor fajar = Vendor(
    id: 'fajar',
    nama: 'PT. Fajar Trans Sejahtera',
    namaSingkat: 'Fajar',
    daftarTruk: [
      Truk(
        nomor: 'DT-31',
        jenis: 'Dump truck',
        kapasitasTon: 30,
        vendorId: 'fajar',
      ),
      Truk(
        nomor: 'DT-32',
        jenis: 'Dump truck',
        kapasitasTon: 30,
        vendorId: 'fajar',
      ),
    ],
  );

  static const Vendor koperasi = Vendor(
    id: 'koperasi',
    nama: 'Koperasi Produsen Karyawan Semen Tonasa',
    namaSingkat: 'Koperasi',
    daftarTruk: [
      Truk(
        nomor: 'DT-51',
        jenis: 'Dump truck',
        kapasitasTon: 30,
        vendorId: 'koperasi',
      ),
      Truk(
        nomor: 'DT-52',
        jenis: 'Dump truck',
        kapasitasTon: 30,
        vendorId: 'koperasi',
      ),
    ],
  );

  static const Vendor primaKarya = Vendor(
    id: 'prima_karya',
    nama: 'PT. Prima Karya Manunggal',
    namaSingkat: 'Prima Karya',
    daftarTruk: [
      Truk(
        nomor: 'DT-61',
        jenis: 'Dump truck',
        kapasitasTon: 30,
        vendorId: 'prima_karya',
      ),
      Truk(
        nomor: 'DT-63',
        jenis: 'Dump truck',
        kapasitasTon: 30,
        vendorId: 'prima_karya',
      ),
    ],
  );

  static const Vendor tambahan = Vendor(
    id: 'tambahan',
    nama: 'Armada Tambahan',
    namaSingkat: 'Armada Tambahan',
    daftarTruk: [
      Truk(
        nomor: 'DT-91',
        jenis: 'Dump truck',
        kapasitasTon: 30,
        vendorId: 'tambahan',
      ),
      Truk(
        nomor: 'DT-92',
        jenis: 'Dump truck',
        kapasitasTon: 30,
        vendorId: 'tambahan',
      ),
    ],
  );

  static const List<Vendor> daftarVendor = [
    topabiring,
    fajar,
    koperasi,
    primaKarya,
    tambahan,
  ];

  /// Semua truk dari semua vendor.
  static final List<Truk> daftarTruk = [
    for (final v in daftarVendor) ...v.daftarTruk,
  ];

  /// Akun supir contoh. Nomor HP menentukan vendor dan daftar truknya.
  /// Di aplikasi asli data ini datang dari server.
  static const List<Supir> akunSupir = [
    Supir(nama: 'Rahmat', noHp: '081234567890', vendor: topabiring),
    Supir(nama: 'Hasan', noHp: '081234567891', vendor: fajar),
    Supir(nama: 'Yusuf', noHp: '081234567892', vendor: koperasi),
    Supir(nama: 'Andi', noHp: '081234567893', vendor: primaKarya),
    Supir(nama: 'Dedi', noHp: '081234567894', vendor: tambahan),
  ];

  /// Keadaan awal layar Cek kesiapan HP.
  static const Map<PengaturanHp, bool> kesiapanAwal = {
    PengaturanHp.izinLokasi: false,
    PengaturanHp.notifikasi: true,
    PengaturanHp.optimasiBaterai: false,
    PengaturanHp.mulaiOtomatis: false,
    PengaturanHp.gps: true,
  };

  static const _posisiMuat = LatLng(-4.7849554, 119.6192747);
  static const _posisiBongkar = LatLng(-4.817798227401875, 119.48166950161819);

  // Pin hasil mapping yang juga menjadi ujung rute simulasi.
  static const titikMuat = (
    nama: 'Area Pengangkutan Clinker PT. Semen Tonasa',
    posisi: _posisiMuat,
  );
  static const titikBongkar = (
    nama: 'Area Pembongkaran Clinker PT. Semen Tonasa',
    posisi: _posisiBongkar,
  );

  static final areaMuat = AreaKerja(
    nama: titikMuat.nama,
    jenis: JenisArea.muat,
    durasiMinimum: const Duration(seconds: 4),
    poligon: _poligonMuat(_posisiMuat),
  );

  static final areaBongkar = AreaKerja(
    nama: titikBongkar.nama,
    jenis: JenisArea.bongkar,
    durasiMinimum: const Duration(seconds: 10),
    // Ikuti tepi dermaga dengan tambahan sekitar 10 m di sisi selatan.
    poligon: const [
      LatLng(-4.8179988, 119.4814282),
      LatLng(-4.8180807, 119.4815300),
      LatLng(-4.8177703, 119.4852440),
      LatLng(-4.8174011, 119.4854002),
      LatLng(-4.8176876, 119.4814185),
    ],
  );

  // Area muat menjangkau 150 m ke selatan dan 100 m ke tiga arah lainnya.
  static List<LatLng> _poligonMuat(LatLng pusat) {
    final lat = pusat.latitude;
    final lon = pusat.longitude;
    final latSelatan = lat - 150.0 / 110574.0;
    final latUtara = lat + 100.0 / 110574.0;
    final dLon = 100.0 / (111320.0 * math.cos(lat * math.pi / 180.0));
    return List.unmodifiable([
      LatLng(latSelatan, lon - dLon),
      LatLng(latSelatan, lon + dLon),
      LatLng(latUtara, lon + dLon),
      LatLng(latUtara, lon - dLon),
    ]);
  }

  // Rute demo sama dengan dashboard (OSRM/FOSSGIS, data OpenStreetMap).
  // Segmen dari ujung jalan servis ke titik bongkar mengikuti garis dermaga pada peta.
  static const Rute ruteHauling = Rute(
    nama: 'Area Pengangkutan Clinker PT. Semen Tonasa – Area Pembongkaran Clinker PT. Semen Tonasa',
    toleransiMeter: 30,
    versi: 4,
    garis: [
      _posisiMuat,
      LatLng(-4.787019, 119.619387),
      LatLng(-4.787206, 119.618777),
      LatLng(-4.788369, 119.618620),
      LatLng(-4.787516, 119.617588),
      LatLng(-4.787467, 119.615357),
      LatLng(-4.788838, 119.615167),
      LatLng(-4.789808, 119.611832),
      LatLng(-4.799642, 119.607357),
      LatLng(-4.800599, 119.606003),
      LatLng(-4.802312, 119.597268),
      LatLng(-4.800588, 119.587864),
      LatLng(-4.801320, 119.580551),
      LatLng(-4.806854, 119.573131),
      LatLng(-4.809870, 119.557159),
      LatLng(-4.812198, 119.553396),
      LatLng(-4.813123, 119.549421),
      LatLng(-4.814974, 119.545397),
      LatLng(-4.813215, 119.540819),
      LatLng(-4.8146665, 119.5221265),
      LatLng(-4.8161176, 119.5034342),
      LatLng(-4.8162035, 119.5022881),
      LatLng(-4.8168396, 119.4938008),
      LatLng(-4.816887, 119.493670),
      LatLng(-4.817560, 119.485430),
      LatLng(-4.817530, 119.485300),
      _posisiBongkar,
    ],
  );

  /// Dua jalur alternatif dari Area Muat yang bertemu dan menyatu di Jalan Utama.
  static const List<List<LatLng>> cabangRuteHauling = [
    [
      _posisiMuat,
      LatLng(-4.784945, 119.618373),
      LatLng(-4.784640, 119.617800),
      LatLng(-4.783676, 119.616450),
      LatLng(-4.783676, 119.615921),
      LatLng(-4.783692, 119.615330),
      LatLng(-4.783686, 119.614557),
      LatLng(-4.784736, 119.614080),
      LatLng(-4.785914, 119.613563),
      LatLng(-4.787156, 119.612985),
      LatLng(-4.788377, 119.612448),
      LatLng(-4.789234, 119.612056),
      LatLng(-4.789808, 119.611832),
    ],
    [
      LatLng(-4.784945, 119.618373),
      LatLng(-4.785405, 119.616350),
      LatLng(-4.785405, 119.616028),
      LatLng(-4.785539, 119.615835),
      LatLng(-4.785807, 119.615599),
      LatLng(-4.786128, 119.615303),
      LatLng(-4.786450, 119.615030),
      LatLng(-4.786664, 119.614917),
      LatLng(-4.786878, 119.614955),
      LatLng(-4.787139, 119.615062),
      LatLng(-4.787237, 119.614579),
      LatLng(-4.787215, 119.614042),
      LatLng(-4.787274, 119.613505),
      LatLng(-4.787156, 119.612985),
    ],
  ];
}
