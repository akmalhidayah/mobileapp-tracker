/// Lima pengaturan HP yang harus aktif supaya pelacakan tidak terputus.
enum PengaturanHp {
  izinLokasi(
    judul: 'Izin lokasi',
    saatSiap: 'Diizinkan sepanjang waktu',
    saatBelum: 'Belum diizinkan sepanjang waktu',
    langkah:
        'Buka Pengaturan HP > Aplikasi > Tracker Go > Izin > Lokasi, '
        'lalu pilih "Izinkan sepanjang waktu".',
    langkahIos:
        'Buka Pengaturan iPhone > Tracker Go > Lokasi, lalu pilih '
        '"Selalu" (Always) dan aktifkan "Lokasi Tepat" (Precise Location).',
  ),
  notifikasi(
    judul: 'Notifikasi',
    saatSiap: 'Aktif',
    saatBelum: 'Belum aktif',
    langkah:
        'Buka Pengaturan HP > Aplikasi > Tracker Go > Notifikasi, '
        'lalu nyalakan "Izinkan notifikasi".',
    langkahIos:
        'Buka Pengaturan iPhone > Tracker Go > Pemberitahuan, '
        'lalu nyalakan "Izinkan Pemberitahuan".',
  ),
  optimasiBaterai(
    judul: 'Optimasi baterai',
    saatSiap: 'Dikecualikan untuk aplikasi ini',
    saatBelum: 'Masih membatasi aplikasi ini',
    langkah:
        'Buka Pengaturan HP > Baterai > Optimasi baterai, cari Tracker '
        'Go, lalu pilih "Jangan optimalkan" / "Tidak dibatasi".',
    langkahIos:
        'Pastikan Mode Daya Rendah tidak membatasi GPS latar belakang di '
        'Pengaturan iPhone > Baterai selama sesi kerja berlangsung.',
  ),
  mulaiOtomatis(
    judul: 'Mulai otomatis',
    saatSiap: 'Diizinkan',
    saatBelum: 'Belum diizinkan',
    langkah:
        'Buka Pengaturan HP > Aplikasi > Mulai otomatis (Autostart), '
        'lalu nyalakan untuk Tracker Go.',
    langkahIos:
        'Buka Pengaturan iPhone > Tracker Go, lalu pastikan '
        '"Segarkan Aplikasi di Latar" (Background App Refresh) menyala.',
  ),
  gps(
    judul: 'GPS',
    saatSiap: 'Menyala, akurasi tinggi',
    saatBelum: 'Mati',
    langkah:
        'Tarik panel atas HP ke bawah lalu ketuk ikon Lokasi sampai '
        'menyala. Pilih mode "Akurasi tinggi" bila ditanya.',
    langkahIos:
        'Buka Pengaturan iPhone > Privasi & Keamanan > Layanan Lokasi, '
        'lalu pastikan "Layanan Lokasi" dalam keadaan menyala.',
  );

  const PengaturanHp({
    required this.judul,
    required this.saatSiap,
    required this.saatBelum,
    required this.langkah,
    required this.langkahIos,
  });

  final String judul;
  final String saatSiap;
  final String saatBelum;

  /// Penjelasan singkat cara mengaturnya di Pengaturan Android.
  final String langkah;

  /// Penjelasan singkat cara mengaturnya di Pengaturan iOS (iPhone).
  final String langkahIos;

  String langkahUntuk({required bool ios}) => ios ? langkahIos : langkah;
}
