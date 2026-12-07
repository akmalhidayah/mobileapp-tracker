import 'dart:ui';

/// Token warna aplikasi. Layar dan komponen tidak boleh menulis warna
/// langsung; semua lewat kelas ini.
abstract final class AppColors {
  // Aksen
  static const Color aksen = Color(0xFFF29A00);
  static const Color aksenLembut = Color(0xFFFFF3DF);
  static const Color aksenTeks = Color(0xFF854500);
  static const Color aksenGaris = Color(0xFFB86B00);
  static const Color oranyeMasuk = Color(0xFFF29A00);
  static const Color oranyeMasukLembut = Color(0xFFFFF3DF);
  static const Color oranyeMasukTeks = Color(0xFF854500);
  static const Color oranyeHeroTerang = Color(0xFFFFAF24);
  static const Color oranyeHeroDalam = Color(0xFFE38B00);
  static const Color oranyeSubteks = Color(0xFF3B2000);
  static const Color oranyePodCuaca = Color(0xFFFFFBF4);
  static const Color oranyeGarisPod = Color(0xFFF3D299);
  static const Color oranyeAwalTerang = Color(0xFFD96B00);
  static const Color oranyeAwalInti = Color(0xFFB85000);
  static const Color oranyeAwalTua = Color(0xFF6B2B00);
  static const Color oranyeAwalKapsul = Color(0xFFEA7B08);
  static const Color oranyeTombolMasuk = Color(0xFFC65100);
  static const Color oranyeJudulMasuk = Color(0xFF8A3900);
  static const Color teksTerbalikOranye = Color(0xFFFFEBD6);
  static const Color awalGelapBawah = Color(0xFF14100E);
  static const Color awalHitamPekat = Color(0xFF000000);
  static const Color awalTeksSekunder = Color(0xB3FFFFFF);
  static const Color awalTeksVersi = Color(0x8AFFFFFF);
  static const Color oranyeMulaiTua = Color(0xFFD84315);
  static const Color oranyeTombolAnimasi = Color(0xFFE65100);
  static const Color cokelatJudulLogin = Color(0xFF7A2E0E);
  static const Color abuSubjudulLogin = Color(0xFF4A4A4A);
  static const Color abuGarisInputLogin = Color(0xFFD0D0D0);
  static const Color cokelatTautanAdmin = Color(0xFFB85A19);
  static const Color abuVersiLogin = Color(0xFF8E8E93);
  static const Color hijauAktifRadar = Color(0xFF22C55E);
  static const Color kremLencanaSesi = Color(0xFFFFF3E6);
  static const Color garisWelcomeSesi = Color(0xFFF0E6DC);
  static const Color hitamJudulWelcome = Color(0xFF1A1A1A);
  static const Color abuSubWelcome = Color(0xFF555555);
  static const Color latarBeranda = Color(0xFFF9F5F0);
  static const Color pendarBerandaInti = Color(0xFFFBE9D7);
  static const Color pendarBerandaTepi = Color(0xFFFCF2E8);
  static const Color jalurDekorTruk = Color(0xFFF5EFE8);
  static const Color avatarLatarAtas = Color(0xFFFAD7B4);
  static const Color avatarLatarBawah = Color(0xFFF0AD72);
  static const Color avatarSiluet = Color(0xFF7A3B10);
  static const Color p2hKartuAktif = Color(0xFFFFF4E8);
  static const Color p2hGarisAktif = Color(0xFFEDD4BC);
  static const Color sesiKapsulAtas = Color(0xDB1C2228);
  static const Color sesiKapsulTelemetri = Color(0xDB182026);
  static const Color sesiGarisKapsul = Color(0x38FFFFFF);
  static const Color sesiKacaTerang = Color(0xECFFFFFF);
  static const Color sesiGarisKacaTerang = Color(0xDCE2E6EC);
  static const Color sesiTahapNonaktif = Color(0xFFE3E7ED);
  static const Color merahSelesaiSesi = Color(0xFFAC0B28);

  // Identitas hero & panel masuk (selaras dengan dashboard Tracker Clinker Tonasa)
  static const Color unguBrandTua = Color(0xFF211952);
  static const Color unguBrand = Color(0xFF30256D);
  static const Color unguBrandTerang = Color(0xFF473796);
  static const Color unguBrandAksen = Color(0xFF6C56D9);
  static const Color unguBrandLembut = Color(0xFFF5F3FC);
  static const Color unguPodCuaca = Color(0xFF241B59);
  static const Color heroKaca = Color(0x24FFFFFF);
  static const Color heroGaris = Color(0x3DFFFFFF);
  static const Color cuacaCerah = Color(0xFFFBBF24);
  static const Color cuacaHujan = Color(0xFF7DD3FC);
  static const Color cuacaBahaya = Color(0xFFFCA5A5);

  // Palet ilustrasi ikon cuaca bergaya lembut (gradasi matahari, bulan, awan, hujan, petir)
  static const Color cuacaMatahariTerang = Color(0xFFFFE066);
  static const Color cuacaMatahariInti = Color(0xFFFFA900);
  static const Color cuacaBulanTerang = Color(0xFFD6EEFF);
  static const Color cuacaBulanInti = Color(0xFF7CB4FA);
  static const Color cuacaAwanTerang = Color(0xFFFFFFFF);
  static const Color cuacaAwanBayang = Color(0xFFCFE3F8);
  static const Color cuacaAwanMendungTerang = Color(0xFFDCE4EF);
  static const Color cuacaAwanMendungGelap = Color(0xFF8B9EB7);
  static const Color cuacaAwanBelakang = Color(0xFF6E829E);
  static const Color cuacaTetesTerang = Color(0xFFA5D8FF);
  static const Color cuacaTetesInti = Color(0xFF54A4F8);
  static const Color cuacaPetirTerang = Color(0xFFFFDF5D);
  static const Color cuacaPetirInti = Color(0xFFF59E0B);
  static const Color googleTeks = Color(0xFF1F1F1F);
  static const Color googleGaris = Color(0xFFD0D5DD);

  // Teks
  static const Color teks = Color(0xFF15191E);
  static const Color teksSekunder = Color(0xFF5B636D);

  /// Teks di atas latar gelap (header sesi, tombol gelap).
  static const Color teksTerbalik = Color(0xFFFFFFFF);

  /// Keterangan di atas latar gelap. Jangan pakai [teksSekunder] di sana
  /// karena kontrasnya tidak cukup.
  static const Color teksTerbalikSekunder = Color(0xFFC5CAD0);

  // Permukaan
  static const Color latar = Color(0xFFF6F7F9);
  static const Color latarLuar = Color(0xFFE9EBE7);
  static const Color permukaan = Color(0xFFFFFFFF);
  static const Color gelap = Color(0xFF15191E);

  // Garis dan keadaan nonaktif
  static const Color garis = Color(0xFFE4E7EB);
  static const Color garisKuat = Color(0xFFC2C8C1);
  static const Color nonaktif = Color(0xFFE1E4DF);

  /// Teks di atas [nonaktif] (tombol yang belum bisa ditekan).
  static const Color teksNonaktif = Color(0xFF5B636D);

  // Status
  static const Color sukses = Color(0xFF1D7A46);
  static const Color suksesLembut = Color(0xFFE5F3EA);

  /// Hijau terang untuk titik "merekam" di atas latar gelap.
  static const Color suksesTerang = Color(0xFF4ADE80);
  static const Color bahaya = Color(0xFFB42318);
  static const Color bahayaLembut = Color(0xFFFDECEA);
  static const Color infoLembut = Color(0xFFEAF1FF);
  static const Color headerLembut = Color(0xFF293440);
  static const Color info = Color(0xFF1D4ED8);

  // Peta
  static const Color isiAreaMuat = Color(0x40F5B301); // aksen 25%
  static const Color isiAreaBongkar = Color(0x241D4ED8); // info 14%
  static const Color titikBongkar = Color(0xFF6E45A7);
  static const Color isiAkurasi = Color(0x26F5B301); // aksen 15%
  static const Color jejak = Color(0xB315191E); // teks 70%
  static const Color jejakSatelit = Color(0xFF38BDF8);
  static const Color ruteDasar = Color(0xFFFFFFFF);
  static const Color ruteGaris = Color(0xFF24477B);
  static const Color kreditPeta = Color(0xF2FFFFFF);

  // Palet contoh mengikuti warna ekspeditur di dashboard admin.
  static Color warnaTrukPeta(String? vendorId) => switch (vendorId) {
    'fajar' => const Color(0xFF1754B1),
    'koperasi' => const Color(0xFF056C65),
    'topabiring' => const Color(0xFF743AA5),
    'prima_karya' => const Color(0xFF96420D),
    'tambahan' => const Color(0xFF9C3059),
    _ => aksenTeks,
  };

  /// Tirai di belakang dialog dan bottom sheet.
  static const Color tirai = Color(0x8015191E);
  static const Color transparan = Color(0x00000000);
}
