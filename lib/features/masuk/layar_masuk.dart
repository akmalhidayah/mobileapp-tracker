import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_space.dart';
import '../../core/theme/app_text.dart';
import '../../core/theme/app_ukuran.dart';
import '../../core/widgets/komponen.dart';
import '../../core/widgets/tombol_google.dart';
import '../../data/dummy/dummy_data.dart';
import '../../data/models/supir.dart';
import '../../state/app_state.dart';

class FormMasuk extends StatefulWidget {
  const FormMasuk({super.key});
  @override
  State<FormMasuk> createState() => _FormMasukState();
}

class _FormMasukState extends State<FormMasuk> {
  final _form = GlobalKey<FormState>();
  final _hp = TextEditingController(), _pin = TextEditingController();
  bool _sembunyikanPin = true;

  @override
  void dispose() {
    _hp.dispose();
    _pin.dispose();
    super.dispose();
  }

  Future<void> _masuk({bool google = false}) async {
    if (!google && _form.currentState?.validate() != true) return;
    FocusScope.of(context).unfocus();
    final state = AppScope.baca(context);
    final berhasil = google
        ? await state.masukGoogle()
        : await state.masuk(noHp: _hp.text, pin: _pin.text);
    if (!mounted || !berhasil) return;
    _pin.clear();
    buka(context, state.ruteSemestinya, ganti: true);
  }

  OutlineInputBorder _bingkaiInput(Color warna, {double tebal = 1.2}) =>
      OutlineInputBorder(
        borderRadius: AppRadius.brChip,
        borderSide: BorderSide(color: warna, width: tebal),
      );

  Widget _kolom({
    required String label,
    required IconData ikon,
    required TextEditingController isi,
    required bool pin,
    required String? Function(String?) validator,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpace.s12),
    child: TextFormField(
      controller: isi,
      obscureText: pin && _sembunyikanPin,
      keyboardType: pin ? TextInputType.number : TextInputType.phone,
      textInputAction: pin ? TextInputAction.done : TextInputAction.next,
      onFieldSubmitted: (_) {
        if (pin) _masuk();
      },
      autocorrect: false,
      enableSuggestions: false,
      validator: validator,
      style: AppText.isi,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Padding(
          padding: const EdgeInsets.only(
            left: AppSpace.s16,
            right: AppSpace.s8,
          ),
          child: Icon(ikon, color: AppColors.unguBrand, size: 21),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 48),
        suffixIcon: pin
            ? Padding(
                padding: const EdgeInsets.only(right: AppSpace.s8),
                child: IconButton(
                  tooltip: _sembunyikanPin
                      ? 'Tampilkan PIN'
                      : 'Sembunyikan PIN',
                  onPressed: () =>
                      setState(() => _sembunyikanPin = !_sembunyikanPin),
                  icon: Icon(
                    _sembunyikanPin
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    color: AppColors.teksSekunder,
                    size: 20,
                  ),
                ),
              )
            : null,
        filled: true,
        fillColor: AppColors.permukaan,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpace.s20,
          vertical: AppSpace.s16,
        ),
        border: _bingkaiInput(AppColors.garisKuat),
        enabledBorder: _bingkaiInput(AppColors.garisKuat),
        focusedBorder: _bingkaiInput(AppColors.unguBrand, tebal: 2),
        errorBorder: _bingkaiInput(AppColors.bahaya),
        focusedErrorBorder: _bingkaiInput(AppColors.bahaya, tebal: 2),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return AnimatedPadding(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(
          AppSpace.s24,
          AppSpace.s12,
          AppSpace.s24,
          AppSpace.s24,
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 36,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: 40,
                      height: 4,
                      decoration: const BoxDecoration(
                        color: AppColors.garisKuat,
                        borderRadius: AppRadius.brChip,
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: IconButton(
                        tooltip: 'Tutup login',
                        visualDensity: VisualDensity.compact,
                        onPressed: state.akunSibuk
                            ? null
                            : () => Navigator.pop(context),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: AppColors.teksSekunder,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.s4),
              Semantics(
                header: true,
                child: Text(
                  'Halo, Sopir!',
                  textAlign: TextAlign.center,
                  style: AppText.judul.copyWith(color: AppColors.unguBrand),
                ),
              ),
              const SizedBox(height: AppSpace.s8),
              Text(
                'Masuk dengan nomor HP & PIN operasional Anda.',
                textAlign: TextAlign.center,
                style: AppText.kecil,
              ),
              const SizedBox(height: AppSpace.s24),
              if (state.pembaruanAplikasi case final rilisBaru?)
                BannerPeringatan(
                  'Versi terbaru aplikasi tersedia (v${rilisBaru.versi}${rilisBaru.ukuran.isNotEmpty ? ' · ${rilisBaru.ukuran}' : ''}).',
                  aksiLabel: state.kesiapanAsli ? 'Unduh APK' : null,
                  onAksi: state.kesiapanAsli
                      ? () => state.unduhPembaruanAplikasi()
                      : null,
                ),
              if (!state.loginTersedia)
                const BannerPeringatan(
                  'Server login belum dikonfigurasi. Hubungi admin.',
                )
              else
                Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _kolom(
                        label: 'Nomor HP',
                        ikon: Icons.person_outline_rounded,
                        isi: _hp,
                        pin: false,
                        validator: (v) {
                          if (!AppState.hpValid(v ?? '')) {
                            return 'Masukkan nomor HP 10–15 digit.';
                          }
                          return null;
                        },
                      ),
                      _kolom(
                        label: 'PIN 6 digit',
                        ikon: Icons.shield_outlined,
                        isi: _pin,
                        pin: true,
                        validator: (v) => AppState.pinValid(v ?? '')
                            ? null
                            : 'PIN harus tepat 6 digit angka.',
                      ),
                      Text(
                        'Lupa PIN? Hubungi admin perusahaan.',
                        textAlign: TextAlign.center,
                        style: AppText.mikro,
                      ),
                      const SizedBox(height: AppSpace.s16),
                      if (state.pesanAkun case final pesan?)
                        BannerPeringatan(pesan),
                      FilledButton(
                        onPressed: state.akunSibuk ? null : _masuk,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, AppUkuran.tombol),
                          padding: const EdgeInsets.all(AppSpace.s16),
                          backgroundColor: AppColors.unguBrand,
                          foregroundColor: AppColors.teksTerbalik,
                          disabledBackgroundColor: AppColors.nonaktif,
                          disabledForegroundColor: AppColors.teksNonaktif,
                          shape: const StadiumBorder(),
                          textStyle: AppText.tombol,
                        ),
                        child: Text(
                          state.akunSibuk ? 'Memeriksa akun…' : 'Masuk',
                        ),
                      ),
                    ],
                  ),
                ),
              if (state.tampilkanMasukGoogle) ...[
                const SizedBox(height: AppSpace.s16),
                Row(
                  children: [
                    const Expanded(
                      child: Divider(color: AppColors.garis, height: 1),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.s12,
                      ),
                      child: Text('OR', style: AppText.penanda),
                    ),
                    const Expanded(
                      child: Divider(color: AppColors.garis, height: 1),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.s16),
                TombolGoogle(
                  'Masuk dengan Google',
                  onPressed: state.akunSibuk
                      ? null
                      : () => _masuk(google: true),
                ),
                const SizedBox(height: AppSpace.s8),
                Text.rich(
                  TextSpan(
                    text: 'Masuk cepat dengan ',
                    children: [
                      TextSpan(
                        text: 'akun Google',
                        style: AppText.mikro.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.teks,
                        ),
                      ),
                      const TextSpan(text: ' yang terdaftar'),
                    ],
                  ),
                  textAlign: TextAlign.center,
                  style: AppText.mikro,
                ),
              ],
              if (state.loginDemo) ...[
                const SizedBox(height: AppSpace.s20),
                Container(
                  padding: const EdgeInsets.all(AppSpace.s12),
                  decoration: BoxDecoration(
                    color: AppColors.unguBrandLembut,
                    borderRadius: AppRadius.brKartu,
                    border: Border.all(color: AppColors.garis),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'AKUN DEMO · ketuk untuk mengisi nomor',
                        style: AppText.penanda.copyWith(
                          color: AppColors.unguBrand,
                        ),
                      ),
                      const SizedBox(height: AppSpace.s8),
                      for (final akun in DummyData.akunSupir)
                        _BarisAkunDemo(
                          akun: akun,
                          onTap: () => _hp.text = akun.noHp,
                        ),
                      const SizedBox(height: AppSpace.s4),
                      Text('PIN demo 123456', style: AppText.mikro),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpace.s12),
                const IndikatorDemo(),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _BarisAkunDemo extends StatelessWidget {
  const _BarisAkunDemo({required this.akun, required this.onTap});
  final Supir akun;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: AppRadius.brTombolKecil,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppUkuran.targetSentuh),
      child: Row(
        children: [
          const Icon(
            Icons.business_rounded,
            size: AppUkuran.ikonKecil,
            color: AppColors.unguBrand,
          ),
          const SizedBox(width: AppSpace.s8),
          Expanded(
            child: Text(
              '${akun.vendor.namaSingkat} · ${akun.nama}',
              style: AppText.kecilTebal,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: AppSpace.s8),
          Text(akun.noHp, style: AppText.kecil),
        ],
      ),
    ),
  );
}
