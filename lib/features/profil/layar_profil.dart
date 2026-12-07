import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/nama_rute.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_space.dart';
import '../../core/theme/app_text.dart';
import '../../core/theme/app_ukuran.dart';
import '../../core/widgets/komponen.dart';
import '../../core/widgets/tombol_google.dart';
import '../../state/app_state.dart';

class LayarProfil extends StatefulWidget {
  const LayarProfil({super.key});

  @override
  State<LayarProfil> createState() => _LayarProfilState();
}

class _LayarProfilState extends State<LayarProfil> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _nama;
  late final TextEditingController _email;
  late final TextEditingController _hp;
  final _pinLama = TextEditingController();
  Uint8List? _foto;
  bool _memilihFoto = false;
  bool _bukaDataPribadi = false;
  bool _bukaPenugasan = false;
  bool _bukaKeamanan = false;

  @override
  void initState() {
    super.initState();
    final supir = AppScope.baca(context).supir!;
    _nama = TextEditingController(text: supir.nama);
    _email = TextEditingController(text: supir.email);
    _hp = TextEditingController(text: supir.noHp);
  }

  @override
  void dispose() {
    _nama.dispose();
    _email.dispose();
    _hp.dispose();
    _pinLama.dispose();
    super.dispose();
  }

  Future<Uint8List?> _ambilDariGaleri() async {
    final berkas = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1440,
      maxHeight: 1440,
      imageQuality: 90,
      requestFullMetadata: false,
    );
    if (berkas == null) return null;
    return berkas.readAsBytes();
  }

  Future<void> _pilihFoto() async {
    setState(() => _memilihFoto = true);
    try {
      final mentah = await _ambilDariGaleri();
      if (mentah == null || !mounted) return;
      await _bukaEditorFoto(mentah);
    } catch (_) {
      if (mounted) {
        pesan(context, 'Foto tidak bisa dibuka. Coba pilih foto lain.');
      }
    } finally {
      if (mounted) setState(() => _memilihFoto = false);
    }
  }

  Future<void> _aturUlangFotoSaatIni(Uint8List sumber) async {
    if (_memilihFoto) return;
    setState(() => _memilihFoto = true);
    try {
      await _bukaEditorFoto(sumber);
    } finally {
      if (mounted) setState(() => _memilihFoto = false);
    }
  }

  Future<void> _bukaEditorFoto(Uint8List sumberAwal) async {
    final codec = await ui.instantiateImageCodec(sumberAwal);
    final bingkai = await codec.getNextFrame();
    if (!mounted) {
      bingkai.image.dispose();
      return;
    }
    final hasil = await showModalBottomSheet<Uint8List>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.permukaan,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.brLembarBawah),
      builder: (_) => _LembarAturFotoProfil(
        gambarAwal: bingkai.image,
        onPilihLain: _ambilDariGaleri,
      ),
    );
    if (!mounted || hasil == null) return;
    if (hasil.lengthInBytes > 1024 * 1024) {
      pesan(context, 'Ukuran foto melebihi 1 MB. Coba perbesar sedikit lagi.');
      return;
    }
    setState(() => _foto = hasil);
  }

  Future<void> _simpan() async {
    if (_bukaDataPribadi && _form.currentState != null) {
      if (!_form.currentState!.validate()) return;
    } else {
      if (_nama.text.trim().isEmpty || !AppState.hpValid(_hp.text)) {
        setState(() => _bukaDataPribadi = true);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _form.currentState?.validate();
        });
        return;
      }
    }
    FocusScope.of(context).unfocus();
    final state = AppScope.baca(context);
    if (state.nomorHpBerubah(_hp.text) && !AppState.pinValid(_pinLama.text)) {
      setState(() => _bukaDataPribadi = true);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _form.currentState?.validate();
      });
      return;
    }
    final berhasil = await state.simpanProfil(
      nama: _nama.text.trim(),
      email: _email.text.trim(),
      noHp: _hp.text.trim(),
      pinLama: state.nomorHpBerubah(_hp.text) ? _pinLama.text : null,
      foto: _foto,
    );
    if (!mounted) return;
    if (!berhasil) {
      pesan(context, state.pesanAkun ?? 'Profil gagal disimpan. Coba lagi.');
      return;
    }
    final supir = state.supir!;
    _nama.text = supir.nama;
    _email.text = supir.email;
    _hp.text = supir.noHp;
    _pinLama.clear();
    setState(() => _foto = null);
    pesan(context, 'Profil berhasil disimpan.');
  }

  Future<void> _bukaUbahPin() async {
    final berhasil = await showDialog<bool>(
      context: context,
      builder: (_) => const _DialogUbahPin(),
    );
    if (berhasil == true && mounted) pesan(context, 'PIN berhasil diubah.');
  }

  Future<void> _hubungkanGoogle() async {
    final pin = await showDialog<String>(
      context: context,
      builder: (_) => const _DialogPinGoogle(),
    );
    if (!mounted || pin == null) return;
    final state = AppScope.baca(context);
    final berhasil = await state.hubungkanGoogle(pin);
    if (!mounted) return;
    if (berhasil) {
      pesan(context, 'Akun Google berhasil dihubungkan.');
    } else if (state.pesanAkun case final peringatan?) {
      pesan(context, peringatan);
    }
  }

  Future<void> _konfirmasiKeluar() async {
    final state = AppScope.baca(context);
    final ya = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        elevation: 0,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(24)),
          side: BorderSide(color: AppColors.garis),
        ),
        icon: Container(
          width: 48,
          height: 48,
          decoration: const BoxDecoration(
            color: AppColors.bahayaLembut,
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.logout_rounded,
            color: AppColors.bahaya,
            size: 22,
          ),
        ),
        title: const Text('Yakin ingin keluar?', textAlign: TextAlign.center),
        content: const Text(
          'Anda perlu memasukkan nomor HP dan PIN untuk masuk kembali.',
          textAlign: TextAlign.center,
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(dialog, false),
                  style: OutlinedButton.styleFrom(
                    elevation: 0,
                    minimumSize: const Size(0, 46),
                    foregroundColor: AppColors.teks,
                    side: const BorderSide(color: AppColors.garisKuat),
                    shape: const StadiumBorder(),
                    textStyle: AppText.label,
                  ),
                  child: const Text('Batal'),
                ),
              ),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.pop(dialog, true),
                  style: FilledButton.styleFrom(
                    elevation: 0,
                    minimumSize: const Size(0, 46),
                    backgroundColor: AppColors.merahSelesaiSesi,
                    foregroundColor: AppColors.teksTerbalik,
                    shape: const StadiumBorder(),
                    textStyle: AppText.label,
                  ),
                  child: const Text('Ya, keluar'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    if (ya != true || !mounted) return;
    final berhasil = await state.keluar();
    if (!mounted) return;
    if (berhasil) {
      buka(context, NamaRute.masuk, ganti: true);
    } else if (state.pesanAkun case final teks?) {
      pesan(context, teks);
    }
  }

  static InputDecoration _dekorasiKolom({
    required String label,
    required IconData ikon,
  }) => InputDecoration(
    labelText: label,
    prefixIcon: Icon(ikon, color: AppColors.oranyeTombolMasuk),
    filled: true,
    fillColor: AppColors.latarBeranda,
  );

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final supir = state.supir!;
    final foto = _foto ?? supir.fotoProfil;
    final dapatDiedit =
        state.profilDapatDiedit && !state.akunSibuk && !_memilihFoto;
    final nomorBerubah = state.nomorHpBerubah(_hp.text);
    final adaPerubahan =
        _nama.text.trim() != supir.nama ||
        _email.text.trim() != supir.email ||
        nomorBerubah ||
        _foto != null;

    return Layar(
      judul: 'Profil',
      kembali: true,
      logo: true,
      tampilkanVendor: false,
      tampilkanIndikatorDemo: false,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.s16,
            vertical: AppSpace.s16,
          ),
          decoration: BoxDecoration(
            color: AppColors.permukaan,
            borderRadius: AppRadius.brKartuBesar,
            border: Border.all(color: AppColors.garis),
          ),
          child: Column(
            children: [
              SizedBox.square(
                dimension: 106,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    GestureDetector(
                      onTap: dapatDiedit && foto != null
                          ? () => _aturUlangFotoSaatIni(foto)
                          : null,
                      child: AvatarSopir(
                        foto: foto,
                        radius: 46,
                        tebalBingkai: 3,
                      ),
                    ),
                    if (state.profilDapatDiedit)
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: IconButton.filled(
                          tooltip: 'Edit foto profil',
                          onPressed: dapatDiedit ? _pilihFoto : null,
                          style: IconButton.styleFrom(
                            elevation: 0,
                            minimumSize: const Size(36, 36),
                            backgroundColor: AppColors.oranyeTombolMasuk,
                            foregroundColor: AppColors.teksTerbalik,
                            side: const BorderSide(
                              color: AppColors.permukaan,
                              width: 2.5,
                            ),
                          ),
                          icon: const Icon(Icons.camera_alt_outlined, size: 17),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.s8),
              Text(
                supir.nama,
                textAlign: TextAlign.center,
                style: AppText.subjudul,
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.p2hKartuAktif,
                  borderRadius: AppRadius.brChip,
                  border: Border.all(color: AppColors.p2hGarisAktif),
                ),
                child: Text(
                  'Sopir Operasional · ${supir.vendor.namaSingkat}',
                  style: AppText.mikro.copyWith(
                    color: AppColors.aksenTeks,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (_foto != null && state.profilDapatDiedit) ...[
                const SizedBox(height: AppSpace.s12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: dapatDiedit
                            ? () => setState(() => _foto = null)
                            : null,
                        style: OutlinedButton.styleFrom(
                          elevation: 0,
                          minimumSize: const Size(0, 42),
                          foregroundColor: AppColors.teksSekunder,
                          side: const BorderSide(color: AppColors.garisKuat),
                          shape: const StadiumBorder(),
                          textStyle: AppText.kecilTebal,
                        ),
                        child: const Text('Batal ubah foto'),
                      ),
                    ),
                    const SizedBox(width: AppSpace.s8),
                    Expanded(
                      child: FilledButton(
                        onPressed: dapatDiedit ? _simpan : null,
                        style: FilledButton.styleFrom(
                          elevation: 0,
                          minimumSize: const Size(0, 42),
                          backgroundColor: AppColors.oranyeTombolMasuk,
                          foregroundColor: AppColors.teksTerbalik,
                          shape: const StadiumBorder(),
                          textStyle: AppText.kecilTebal,
                        ),
                        child: Text(
                          state.akunSibuk ? 'Menyimpan…' : 'Simpan foto',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpace.s12),
        _KartuDropdownProfil(
          ikon: Icons.badge_outlined,
          judul: 'Data pribadi',
          ringkasan: '${supir.nama} · ${supir.noHp}',
          terbuka: _bukaDataPribadi,
          onToggle: () => setState(() => _bukaDataPribadi = !_bukaDataPribadi),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Form(
                key: _form,
                onChanged: () => setState(() {}),
                child: Column(
                  children: [
                    TextFormField(
                      controller: _nama,
                      readOnly: !dapatDiedit,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      inputFormatters: [LengthLimitingTextInputFormatter(120)],
                      decoration: _dekorasiKolom(
                        label: 'Nama lengkap',
                        ikon: Icons.person_outline_rounded,
                      ),
                      validator: (nilai) =>
                          nilai == null || nilai.trim().isEmpty
                          ? 'Masukkan nama.'
                          : null,
                    ),
                    const SizedBox(height: AppSpace.s12),
                    TextFormField(
                      controller: _email,
                      readOnly: !dapatDiedit,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autocorrect: false,
                      inputFormatters: [LengthLimitingTextInputFormatter(254)],
                      decoration: _dekorasiKolom(
                        label: 'Email (opsional)',
                        ikon: Icons.mail_outline_rounded,
                      ),
                    ),
                    const SizedBox(height: AppSpace.s12),
                    TextFormField(
                      controller: _hp,
                      readOnly: !dapatDiedit,
                      keyboardType: TextInputType.phone,
                      inputFormatters: [LengthLimitingTextInputFormatter(32)],
                      decoration: _dekorasiKolom(
                        label: 'Nomor HP',
                        ikon: Icons.phone_outlined,
                      ),
                      validator: (nilai) => AppState.hpValid(nilai ?? '')
                          ? null
                          : 'Masukkan nomor HP yang valid.',
                    ),
                    if (nomorBerubah) ...[
                      const SizedBox(height: AppSpace.s12),
                      _KolomPin(
                        label: 'PIN saat ini',
                        controller: _pinLama,
                        aktif: dapatDiedit,
                      ),
                    ],
                  ],
                ),
              ),
              if (state.profilDapatDiedit) ...[
                const SizedBox(height: AppSpace.s8),
                Tombol(
                  'Simpan profil',
                  onTap: dapatDiedit && adaPerubahan ? _simpan : null,
                  sibuk: state.akunSibuk,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpace.s12),
        _KartuDropdownProfil(
          ikon: Icons.local_shipping_outlined,
          judul: 'Penugasan',
          ringkasan:
              '${supir.vendor.namaSingkat} · ${state.truk?.nomor ?? 'Belum dipilih'}',
          terbuka: _bukaPenugasan,
          onToggle: () => setState(() => _bukaPenugasan = !_bukaPenugasan),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _BarisPenugasan(
                ikon: Icons.business_outlined,
                label: 'Vendor',
                nilai: supir.vendor.nama,
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpace.s8),
                child: Divider(height: 1, color: AppColors.garis),
              ),
              _BarisPenugasan(
                ikon: Icons.confirmation_number_outlined,
                label: 'Nomor lambung',
                nilai: state.truk?.nomor ?? 'Belum dipilih',
                pakaiLencana: state.truk != null,
              ),
            ],
          ),
        ),
        if (state.profilDapatDiedit) ...[
          const SizedBox(height: AppSpace.s12),
          _KartuDropdownProfil(
            ikon: Icons.shield_outlined,
            judul: 'Keamanan',
            ringkasan: state.loginGoogleTersedia
                ? (supir.googleTerhubung
                      ? 'PIN 6 digit · Google terhubung'
                      : 'PIN 6 digit & tautan Google')
                : 'Ubah PIN 6 digit',
            terbuka: _bukaKeamanan,
            onToggle: () => setState(() => _bukaKeamanan = !_bukaKeamanan),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Tombol(
                  'Ubah PIN',
                  ikon: Icons.lock_outline_rounded,
                  sekunder: true,
                  onTap: dapatDiedit ? _bukaUbahPin : null,
                ),
                if (state.loginGoogleTersedia) ...[
                  const SizedBox(height: AppSpace.s12),
                  if (supir.googleTerhubung)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.s12,
                        vertical: 10,
                      ),
                      decoration: const BoxDecoration(
                        color: AppColors.suksesLembut,
                        borderRadius: AppRadius.brChip,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.check_circle_rounded,
                            size: 18,
                            color: AppColors.sukses,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Akun Google terhubung.',
                              textAlign: TextAlign.center,
                              style: AppText.kecilTebal.copyWith(
                                color: AppColors.sukses,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    TombolGoogle(
                      'Hubungkan akun Google',
                      onPressed: dapatDiedit ? _hubungkanGoogle : null,
                    ),
                ],
              ],
            ),
          ),
        ],
        if (!state.sesiAktif) ...[
          const SizedBox(height: AppSpace.s20),
          OutlinedButton.icon(
            onPressed: state.akunSibuk ? null : _konfirmasiKeluar,
            style: OutlinedButton.styleFrom(
              elevation: 0,
              minimumSize: const Size(double.infinity, AppUkuran.tombol),
              foregroundColor: AppColors.bahaya,
              backgroundColor: AppColors.bahayaLembut,
              side: const BorderSide(color: AppColors.bahaya),
              shape: const StadiumBorder(),
              textStyle: AppText.tombol,
            ),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Keluar'),
          ),
        ],
      ],
    );
  }
}

class _KartuDropdownProfil extends StatelessWidget {
  const _KartuDropdownProfil({
    required this.ikon,
    required this.judul,
    required this.ringkasan,
    required this.terbuka,
    required this.onToggle,
    required this.child,
  });

  final IconData ikon;
  final String judul;
  final String ringkasan;
  final bool terbuka;
  final VoidCallback onToggle;
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.permukaan,
    shape: RoundedRectangleBorder(
      borderRadius: AppRadius.brKartuBesar,
      side: BorderSide(
        color: terbuka ? AppColors.p2hGarisAktif : AppColors.garis,
      ),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          expanded: terbuka,
          child: InkWell(
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.s16,
                vertical: 14,
              ),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: const BoxDecoration(
                      color: AppColors.aksenLembut,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      ikon,
                      color: AppColors.oranyeTombolMasuk,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: AppSpace.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(judul, style: AppText.label),
                        const SizedBox(height: 2),
                        Text(
                          ringkasan,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.mikro,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpace.s8),
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: terbuka
                          ? AppColors.p2hKartuAktif
                          : AppColors.latarBeranda,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      terbuka
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 20,
                      color: terbuka ? AppColors.aksenTeks : AppColors.teks,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (terbuka) ...[
          const Divider(height: 1, color: AppColors.garis),
          Padding(
            padding: const EdgeInsets.all(AppSpace.s16),
            child: child,
          ),
        ],
      ],
    ),
  );
}

class _LembarAturFotoProfil extends StatefulWidget {
  const _LembarAturFotoProfil({
    required this.gambarAwal,
    required this.onPilihLain,
  });

  final ui.Image gambarAwal;
  final Future<Uint8List?> Function() onPilihLain;

  @override
  State<_LembarAturFotoProfil> createState() => _LembarAturFotoProfilState();
}

class _LembarAturFotoProfilState extends State<_LembarAturFotoProfil> {
  static const double _ukuranBingkai = 256;
  late ui.Image _gambar = widget.gambarAwal;
  double _zoom = 1.0;
  double _zoomAwalGestur = 1.0;
  Offset _geser = Offset.zero;
  Offset _titikAwalGestur = Offset.zero;
  Offset _geserAwalGestur = Offset.zero;
  bool _memproses = false;

  @override
  void dispose() {
    _gambar.dispose();
    super.dispose();
  }

  double get _skalaDasar => math.max(
    _ukuranBingkai / _gambar.width,
    _ukuranBingkai / _gambar.height,
  );

  Offset _batasiGeser(Offset kandidat, double zoom) {
    final lebar = _gambar.width * _skalaDasar * zoom;
    final tinggi = _gambar.height * _skalaDasar * zoom;
    final maksX = math.max(0.0, (lebar - _ukuranBingkai) / 2);
    final maksY = math.max(0.0, (tinggi - _ukuranBingkai) / 2);
    return Offset(
      kandidat.dx.clamp(-maksX, maksX),
      kandidat.dy.clamp(-maksY, maksY),
    );
  }

  Future<void> _gantiFotoLain() async {
    if (_memproses) return;
    final mentah = await widget.onPilihLain();
    if (mentah == null || !mounted) return;
    final codec = await ui.instantiateImageCodec(mentah);
    final bingkai = await codec.getNextFrame();
    if (!mounted) {
      bingkai.image.dispose();
      return;
    }
    final lama = _gambar;
    setState(() {
      _gambar = bingkai.image;
      _zoom = 1.0;
      _geser = Offset.zero;
    });
    lama.dispose();
  }

  Future<Uint8List> _potongKePng(int sisiOutput) async {
    final perekam = ui.PictureRecorder();
    final kanvas = Canvas(perekam);
    final rasio = sisiOutput / _ukuranBingkai;
    final lebar = _gambar.width * _skalaDasar * _zoom * rasio;
    final tinggi = _gambar.height * _skalaDasar * _zoom * rasio;
    final pusat = Offset(
      (_ukuranBingkai / 2 + _geser.dx) * rasio,
      (_ukuranBingkai / 2 + _geser.dy) * rasio,
    );
    kanvas.drawImageRect(
      _gambar,
      Rect.fromLTWH(
        0,
        0,
        _gambar.width.toDouble(),
        _gambar.height.toDouble(),
      ),
      Rect.fromCenter(center: pusat, width: lebar, height: tinggi),
      Paint()..filterQuality = FilterQuality.high,
    );
    final hasilGambar = await perekam.endRecording().toImage(
      sisiOutput,
      sisiOutput,
    );
    try {
      final byteData = await hasilGambar.toByteData(
        format: ui.ImageByteFormat.png,
      );
      return byteData!.buffer.asUint8List();
    } finally {
      hasilGambar.dispose();
    }
  }

  Future<void> _terapkan() async {
    setState(() => _memproses = true);
    try {
      var hasil = await _potongKePng(400);
      if (hasil.lengthInBytes > 900 * 1024) {
        hasil = await _potongKePng(280);
      }
      if (mounted) Navigator.pop(context, hasil);
    } finally {
      if (mounted) setState(() => _memproses = false);
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.layar,
        AppSpace.s12,
        AppSpace.layar,
        AppSpace.s20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 48,
              height: 5,
              decoration: const BoxDecoration(
                color: AppColors.garisKuat,
                borderRadius: AppRadius.brChip,
              ),
            ),
          ),
          const SizedBox(height: AppSpace.s16),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Atur Foto Profil', style: AppText.subjudul),
                    const SizedBox(height: 2),
                    Text(
                      'Geser dan perbesar agar wajah pas di dalam lingkaran.',
                      style: AppText.kecil,
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: _memproses ? null : _gantiFotoLain,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.aksenTeks,
                  textStyle: AppText.kecilTebal,
                ),
                icon: const Icon(Icons.photo_library_outlined, size: 18),
                label: const Text('Foto lain'),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.s16),
          Center(
            child: ClipRRect(
              borderRadius: AppRadius.brKartuBesar,
              child: SizedBox.square(
                dimension: _ukuranBingkai,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onScaleStart: (detail) {
                    _zoomAwalGestur = _zoom;
                    _titikAwalGestur = detail.focalPoint;
                    _geserAwalGestur = _geser;
                  },
                  onScaleUpdate: (detail) {
                    final zoomBaru = (_zoomAwalGestur * detail.scale).clamp(
                      1.0,
                      4.0,
                    );
                    final delta = detail.focalPoint - _titikAwalGestur;
                    setState(() {
                      _zoom = zoomBaru;
                      _geser = _batasiGeser(_geserAwalGestur + delta, zoomBaru);
                    });
                  },
                  child: CustomPaint(
                    painter: _PelukisPratinjauPotong(
                      gambar: _gambar,
                      skala: _skalaDasar * _zoom,
                      geser: _geser,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpace.s12),
          Row(
            children: [
              const Icon(
                Icons.zoom_out_rounded,
                size: 20,
                color: AppColors.teksSekunder,
              ),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: AppColors.oranyeTombolMasuk,
                    inactiveTrackColor: AppColors.garis,
                    thumbColor: AppColors.oranyeTombolMasuk,
                    overlayColor: AppColors.aksenLembut,
                  ),
                  child: Slider(
                    value: _zoom,
                    min: 1.0,
                    max: 4.0,
                    onChanged: _memproses
                        ? null
                        : (nilai) => setState(() {
                            _zoom = nilai;
                            _geser = _batasiGeser(_geser, nilai);
                          }),
                  ),
                ),
              ),
              const Icon(
                Icons.zoom_in_rounded,
                size: 20,
                color: AppColors.teksSekunder,
              ),
            ],
          ),
          const SizedBox(height: AppSpace.s8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _memproses
                      ? null
                      : () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    elevation: 0,
                    minimumSize: const Size(0, AppUkuran.tombol),
                    foregroundColor: AppColors.teks,
                    side: const BorderSide(color: AppColors.garisKuat),
                    shape: const StadiumBorder(),
                    textStyle: AppText.tombol,
                  ),
                  child: const Text('Batal'),
                ),
              ),
              const SizedBox(width: AppSpace.s8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _memproses ? null : _terapkan,
                  style: FilledButton.styleFrom(
                    elevation: 0,
                    minimumSize: const Size(0, AppUkuran.tombol),
                    backgroundColor: AppColors.oranyeTombolMasuk,
                    foregroundColor: AppColors.teksTerbalik,
                    shape: const StadiumBorder(),
                    textStyle: AppText.tombol,
                  ),
                  icon: const Icon(Icons.check_rounded, size: 20),
                  label: Text(_memproses ? 'Memproses…' : 'Pakai foto'),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _PelukisPratinjauPotong extends CustomPainter {
  const _PelukisPratinjauPotong({
    required this.gambar,
    required this.skala,
    required this.geser,
  });

  final ui.Image gambar;
  final double skala;
  final Offset geser;

  @override
  void paint(Canvas canvas, Size size) {
    final rectLuar = Offset.zero & size;
    canvas.drawRect(rectLuar, Paint()..color = AppColors.gelap);

    final lebar = gambar.width * skala;
    final tinggi = gambar.height * skala;
    final pusat = Offset(size.width / 2 + geser.dx, size.height / 2 + geser.dy);
    canvas.drawImageRect(
      gambar,
      Rect.fromLTWH(0, 0, gambar.width.toDouble(), gambar.height.toDouble()),
      Rect.fromCenter(center: pusat, width: lebar, height: tinggi),
      Paint()..filterQuality = FilterQuality.medium,
    );

    final masker = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(rectLuar)
      ..addOval(
        Rect.fromCircle(
          center: Offset(size.width / 2, size.height / 2),
          radius: size.width / 2 - 6,
        ),
      );
    canvas.drawPath(masker, Paint()..color = AppColors.tirai);
    canvas.drawCircle(
      Offset(size.width / 2, size.height / 2),
      size.width / 2 - 6,
      Paint()
        ..color = AppColors.permukaan
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _PelukisPratinjauPotong oldDelegate) =>
      oldDelegate.gambar != gambar ||
      oldDelegate.skala != skala ||
      oldDelegate.geser != geser;
}

class _BarisPenugasan extends StatelessWidget {
  const _BarisPenugasan({
    required this.ikon,
    required this.label,
    required this.nilai,
    this.pakaiLencana = false,
  });

  final IconData ikon;
  final String label;
  final String nilai;
  final bool pakaiLencana;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(ikon, size: 19, color: AppColors.teksSekunder),
      const SizedBox(width: AppSpace.s8),
      Expanded(child: Text(label, style: AppText.kecil)),
      const SizedBox(width: AppSpace.s8),
      if (pakaiLencana)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: const BoxDecoration(
            color: AppColors.gelap,
            borderRadius: AppRadius.brChip,
          ),
          child: Text(
            nilai,
            style: AppText.kecilTebal.copyWith(color: AppColors.teksTerbalik),
          ),
        )
      else
        Flexible(
          child: Text(nilai, textAlign: TextAlign.end, style: AppText.label),
        ),
    ],
  );
}

class _DialogPinGoogle extends StatefulWidget {
  const _DialogPinGoogle();

  @override
  State<_DialogPinGoogle> createState() => _DialogPinGoogleState();
}

class _DialogPinGoogleState extends State<_DialogPinGoogle> {
  final _form = GlobalKey<FormState>();
  final _pin = TextEditingController();

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    elevation: 0,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(24)),
      side: BorderSide(color: AppColors.garis),
    ),
    title: const Text('Hubungkan akun Google'),
    content: Form(
      key: _form,
      child: _KolomPin(label: 'PIN saat ini', controller: _pin, aktif: true),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        style: FilledButton.styleFrom(
          elevation: 0,
          backgroundColor: AppColors.oranyeTombolMasuk,
          foregroundColor: AppColors.teksTerbalik,
          shape: const StadiumBorder(),
        ),
        onPressed: () {
          if (_form.currentState!.validate()) Navigator.pop(context, _pin.text);
        },
        child: const Text('Lanjutkan'),
      ),
    ],
  );
}

class _DialogUbahPin extends StatefulWidget {
  const _DialogUbahPin();

  @override
  State<_DialogUbahPin> createState() => _DialogUbahPinState();
}

class _DialogUbahPinState extends State<_DialogUbahPin> {
  final _form = GlobalKey<FormState>();
  final _lama = TextEditingController();
  final _baru = TextEditingController();
  final _konfirmasi = TextEditingController();
  String? _kesalahan;

  @override
  void dispose() {
    _lama.dispose();
    _baru.dispose();
    _konfirmasi.dispose();
    super.dispose();
  }

  Future<void> _simpan() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final state = AppScope.baca(context);
    setState(() => _kesalahan = null);
    final berhasil = await state.ubahPin(
      pinLama: _lama.text,
      pinBaru: _baru.text,
    );
    if (!mounted) return;
    if (berhasil || !state.sudahMasuk) {
      Navigator.pop(context, berhasil);
    } else {
      setState(
        () => _kesalahan = state.pesanAkun ?? 'PIN gagal diubah. Coba lagi.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sibuk = AppScope.of(context).akunSibuk;
    return AlertDialog(
      elevation: 0,
      title: const Text('Ubah PIN'),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(24)),
        side: BorderSide(color: AppColors.garis),
      ),
      scrollable: true,
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _KolomPin(label: 'PIN saat ini', controller: _lama, aktif: !sibuk),
            const SizedBox(height: AppSpace.s12),
            _KolomPin(
              label: 'PIN baru',
              controller: _baru,
              aktif: !sibuk,
              periksa: (pin) =>
                  pin == _lama.text ? 'Gunakan PIN yang berbeda.' : null,
            ),
            const SizedBox(height: AppSpace.s12),
            _KolomPin(
              label: 'Konfirmasi PIN baru',
              controller: _konfirmasi,
              aktif: !sibuk,
              periksa: (pin) =>
                  pin != _baru.text ? 'Konfirmasi PIN belum sama.' : null,
            ),
            if (_kesalahan case final kesalahan?) ...[
              const SizedBox(height: AppSpace.s12),
              Text(kesalahan, style: const TextStyle(color: AppColors.bahaya)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: sibuk ? null : () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            elevation: 0,
            backgroundColor: AppColors.oranyeTombolMasuk,
            foregroundColor: AppColors.teksTerbalik,
            shape: const StadiumBorder(),
          ),
          onPressed: sibuk ? null : _simpan,
          child: Text(sibuk ? 'Menyimpan…' : 'Simpan PIN'),
        ),
      ],
    );
  }
}

class _KolomPin extends StatelessWidget {
  const _KolomPin({
    required this.label,
    required this.controller,
    required this.aktif,
    this.periksa,
  });

  final String label;
  final TextEditingController controller;
  final bool aktif;
  final String? Function(String)? periksa;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    readOnly: !aktif,
    obscureText: true,
    keyboardType: TextInputType.number,
    autocorrect: false,
    enableSuggestions: false,
    inputFormatters: [
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(6),
    ],
    decoration: const InputDecoration(
      prefixIcon: Icon(
        Icons.lock_outline_rounded,
        color: AppColors.oranyeTombolMasuk,
      ),
      filled: true,
      fillColor: AppColors.latarBeranda,
    ).copyWith(labelText: label),
    validator: (nilai) {
      final pin = nilai ?? '';
      if (!AppState.pinValid(pin)) return 'Masukkan 6 digit angka.';
      return periksa?.call(pin);
    },
  );
}
