import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_space.dart';
import '../../core/theme/app_text.dart';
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

  Future<void> _pilihFoto() async {
    setState(() => _memilihFoto = true);
    try {
      final berkas = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 768,
        maxHeight: 768,
        imageQuality: 82,
        requestFullMetadata: false,
      );
      if (berkas == null || !mounted) return;
      if (await berkas.length() > 1024 * 1024) {
        if (mounted) pesan(context, 'Pilih foto yang berukuran maksimal 1 MB.');
        return;
      }
      final foto = await berkas.readAsBytes();
      if (mounted) setState(() => _foto = foto);
    } catch (_) {
      if (mounted) {
        pesan(context, 'Foto tidak bisa dibuka. Coba pilih foto lain.');
      }
    } finally {
      if (mounted) setState(() => _memilihFoto = false);
    }
  }

  Future<void> _simpan() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final state = AppScope.baca(context);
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
      tampilkanVendor: false,
      tampilkanIndikatorDemo: false,
      children: [
        Center(
          child: SizedBox.square(
            dimension: 128,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CircleAvatar(
                  radius: 55,
                  backgroundColor: AppColors.aksenLembut,
                  foregroundColor: AppColors.aksenTeks,
                  foregroundImage: foto == null ? null : MemoryImage(foto),
                  onForegroundImageError: foto == null ? null : (_, _) {},
                  child: const Icon(Icons.person_outline_rounded, size: 52),
                ),
                if (state.profilDapatDiedit)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: IconButton.filled(
                      tooltip: 'Edit foto profil',
                      onPressed: dapatDiedit ? _pilihFoto : null,
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.aksen,
                        foregroundColor: AppColors.teks,
                        side: const BorderSide(
                          color: AppColors.latar,
                          width: 3,
                        ),
                      ),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpace.s24),
        Text('Data pribadi', style: AppText.nomorTruk),
        const SizedBox(height: AppSpace.s12),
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
                decoration: const InputDecoration(
                  labelText: 'Nama lengkap',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
                validator: (nilai) => nilai == null || nilai.trim().isEmpty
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
                decoration: const InputDecoration(
                  labelText: 'Email (opsional)',
                  prefixIcon: Icon(Icons.mail_outline_rounded),
                ),
              ),
              const SizedBox(height: AppSpace.s12),
              TextFormField(
                controller: _hp,
                readOnly: !dapatDiedit,
                keyboardType: TextInputType.phone,
                inputFormatters: [LengthLimitingTextInputFormatter(32)],
                decoration: const InputDecoration(
                  labelText: 'Nomor HP',
                  prefixIcon: Icon(Icons.phone_outlined),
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
        const SizedBox(height: AppSpace.s24),
        Text('Penugasan', style: AppText.nomorTruk),
        const SizedBox(height: AppSpace.s12),
        InputDecorator(
          decoration: const InputDecoration(
            labelText: 'Vendor',
            prefixIcon: Icon(Icons.business_outlined),
          ),
          child: Text(supir.vendor.nama),
        ),
        const SizedBox(height: AppSpace.s12),
        InputDecorator(
          decoration: const InputDecoration(
            labelText: 'Nomor lambung',
            prefixIcon: Icon(Icons.local_shipping_outlined),
          ),
          child: Text(state.truk?.nomor ?? 'Belum dipilih'),
        ),
        if (state.profilDapatDiedit) ...[
          const SizedBox(height: AppSpace.s16),
          Tombol(
            'Simpan profil',
            onTap: dapatDiedit && adaPerubahan ? _simpan : null,
            sibuk: state.akunSibuk,
          ),
          Tombol(
            'Ubah PIN',
            ikon: Icons.lock_outline_rounded,
            sekunder: true,
            onTap: dapatDiedit ? _bukaUbahPin : null,
          ),
          if (state.loginGoogleTersedia) ...[
            const SizedBox(height: AppSpace.s12),
            if (supir.googleTerhubung)
              const Text('Akun Google terhubung.', textAlign: TextAlign.center)
            else
              TombolGoogle(
                'Hubungkan akun Google',
                onPressed: dapatDiedit ? _hubungkanGoogle : null,
              ),
          ],
        ],
      ],
    );
  }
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
      title: const Text('Ubah PIN'),
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.brKartuBesar),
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
    decoration: InputDecoration(labelText: label),
    validator: (nilai) {
      final pin = nilai ?? '';
      if (!AppState.pinValid(pin)) return 'Masukkan 6 digit angka.';
      return periksa?.call(pin);
    },
  );
}
