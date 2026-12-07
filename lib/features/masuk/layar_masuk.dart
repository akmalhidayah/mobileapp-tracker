import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radius.dart';
import '../../core/theme/app_space.dart';
import '../../core/theme/app_text.dart';
import '../../core/theme/app_ukuran.dart';
import '../../core/widgets/komponen.dart';
import '../../core/widgets/tombol_google.dart';
import '../../data/dummy/dummy_data.dart';
import '../../data/models/supir.dart';
import '../../data/services/akun_sopir_api.dart';
import '../../state/app_state.dart';
import 'truck_login_button.dart';

class FormMasuk extends StatefulWidget {
  const FormMasuk({super.key});
  @override
  State<FormMasuk> createState() => _FormMasukState();
}

class _FormMasukState extends State<FormMasuk> {
  final _form = GlobalKey<FormState>();
  final _hp = TextEditingController(), _pin = TextEditingController();
  late final TapGestureRecognizer _tapHubungiAdmin = TapGestureRecognizer()
    ..onTap = _infoHubungiAdmin;
  bool _sembunyikanPin = true;
  LoginButtonState _buttonState = LoginButtonState.idle;

  @override
  void dispose() {
    _tapHubungiAdmin.dispose();
    _hp.dispose();
    _pin.dispose();
    super.dispose();
  }

  void _infoHubungiAdmin() {
    if (!mounted) return;
    pesan(
      context,
      'Hubungi admin ekspeditur atau pusat pantau PT Semen Tonasa untuk reset PIN.',
    );
  }

  void _pindahHalusKeTujuan(String ruteTujuan, {required bool kurangiGerak}) {
    final pengaturan = RouteSettings(name: ruteTujuan);
    Navigator.of(context).pushAndRemoveUntil(
      PageRouteBuilder<void>(
        settings: pengaturan,
        transitionDuration: kurangiGerak
            ? Duration.zero
            : const Duration(milliseconds: 340),
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (ctx, _, _) => bangunLayarRute(ctx, pengaturan),
        transitionsBuilder: (_, animasi, _, child) => FadeTransition(
          opacity: CurvedAnimation(
            parent: animasi,
            curve: Curves.easeOutCubic,
          ),
          child: child,
        ),
      ),
      (_) => false,
    );
  }

  Future<void> _masuk({bool google = false}) async {
    if (_buttonState != LoginButtonState.idle) return;
    if (!google && _form.currentState?.validate() != true) return;
    FocusScope.of(context).unfocus();

    final state = AppScope.baca(context);
    final kurangiGerak = MediaQuery.disableAnimationsOf(context);

    if (google) {
      state.sedangAnimasiMasuk = true;
      try {
        final berhasil = await state.masukGoogle();
        if (!mounted || !berhasil) return;
        _pin.clear();
      } finally {
        state.sedangAnimasiMasuk = false;
      }
      _pindahHalusKeTujuan(state.ruteSemestinya, kurangiGerak: kurangiGerak);
      return;
    }

    state.sedangAnimasiMasuk = true;
    setState(() => _buttonState = LoginButtonState.loading);
    try {
      final mulai = DateTime.now();
      final berhasil = await state.masuk(noHp: _hp.text, pin: _pin.text);
      if (!mounted) return;

      if (!kurangiGerak) {
        final selisih = DateTime.now().difference(mulai);
        const durasiMinLoading = Duration(milliseconds: 900);
        if (selisih < durasiMinLoading) {
          await Future<void>.delayed(durasiMinLoading - selisih);
          if (!mounted) return;
        }
      }

      if (!berhasil) {
        setState(() => _buttonState = LoginButtonState.idle);
        return;
      }

      _pin.clear();
      setState(() => _buttonState = LoginButtonState.success);

      if (!kurangiGerak) {
        await Future<void>.delayed(const Duration(milliseconds: 760));
        if (!mounted) return;
      }
    } finally {
      state.sedangAnimasiMasuk = false;
    }
    _pindahHalusKeTujuan(state.ruteSemestinya, kurangiGerak: kurangiGerak);
  }

  OutlineInputBorder _bingkaiInput(Color warna, {double tebal = 1.2}) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(30),
        borderSide: BorderSide(color: warna, width: tebal),
      );

  Widget _kolom({
    required String hint,
    required IconData ikon,
    required TextEditingController isi,
    required bool pin,
    required bool aktif,
    required String? Function(String?) validator,
  }) => TextFormField(
    controller: isi,
    enabled: aktif,
    obscureText: pin && _sembunyikanPin,
    keyboardType: pin ? TextInputType.number : TextInputType.phone,
    textInputAction: pin ? TextInputAction.done : TextInputAction.next,
    maxLength: pin ? 6 : null,
    inputFormatters: pin
        ? [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ]
        : null,
    onFieldSubmitted: (_) {
      if (pin && aktif) _masuk();
    },
    autocorrect: false,
    enableSuggestions: false,
    validator: validator,
    style: AppText.isi,
    decoration: InputDecoration(
      hintText: hint,
      counterText: '',
      prefixIcon: Padding(
        padding: const EdgeInsets.only(left: AppSpace.s16, right: AppSpace.s8),
        child: Icon(ikon, color: AppColors.oranyeMulaiTua, size: 21),
      ),
      prefixIconConstraints: const BoxConstraints(minWidth: 48),
      suffixIcon: pin
          ? Padding(
              padding: const EdgeInsets.only(right: AppSpace.s8),
              child: IconButton(
                tooltip: _sembunyikanPin ? 'Tampilkan PIN' : 'Sembunyikan PIN',
                onPressed: aktif
                    ? () => setState(() => _sembunyikanPin = !_sembunyikanPin)
                    : null,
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
      border: _bingkaiInput(AppColors.abuGarisInputLogin),
      enabledBorder: _bingkaiInput(AppColors.abuGarisInputLogin),
      disabledBorder: _bingkaiInput(
        AppColors.abuGarisInputLogin.withValues(alpha: 0.65),
      ),
      focusedBorder: _bingkaiInput(AppColors.oranyeTombolAnimasi, tebal: 1.8),
      errorBorder: _bingkaiInput(AppColors.bahaya),
      focusedErrorBorder: _bingkaiInput(AppColors.bahaya, tebal: 1.8),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final terkunci =
        _buttonState != LoginButtonState.idle || state.akunSibuk;

    return ColoredBox(
      color: AppColors.permukaan,
      child: Padding(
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
                        width: 44,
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
                          onPressed: terkunci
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
                    style: AppText.judul.copyWith(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: AppColors.cokelatJudulLogin,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Masuk dengan nomor HP & PIN operasional Anda.',
                  textAlign: TextAlign.center,
                  style: AppText.isi.copyWith(
                    fontSize: 14,
                    color: AppColors.abuSubjudulLogin,
                  ),
                ),
                const SizedBox(height: AppSpace.s20),
                const BannerPembaruanAplikasi(),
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
                          hint: 'Nomor HP',
                          ikon: Icons.person_outline_rounded,
                          isi: _hp,
                          pin: false,
                          aktif: !terkunci,
                          validator: (v) {
                            if (!AppState.hpValid(v ?? '')) {
                              return 'Masukkan nomor HP 10–15 digit.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        _kolom(
                          hint: 'PIN 6 digit',
                          ikon: Icons.shield_outlined,
                          isi: _pin,
                          pin: true,
                          aktif: !terkunci,
                          validator: (v) => AppState.pinValid(v ?? '')
                              ? null
                              : 'PIN harus tepat 6 digit angka.',
                        ),
                        const SizedBox(height: AppSpace.s12),
                        Text.rich(
                          TextSpan(
                            text: 'Lupa PIN? ',
                            children: [
                              TextSpan(
                                text: 'Hubungi admin perusahaan.',
                                recognizer: terkunci ? null : _tapHubungiAdmin,
                                style: AppText.mikro.copyWith(
                                  fontSize: 13,
                                  color: AppColors.cokelatTautanAdmin,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          textAlign: TextAlign.center,
                          style: AppText.mikro.copyWith(
                            fontSize: 13,
                            color: AppColors.abuSubjudulLogin,
                          ),
                        ),
                        const SizedBox(height: AppSpace.s16),
                        if (state.pesanAkun case final pesanAkun?)
                          BannerPeringatan(pesanAkun),
                        TruckLoginButton(
                          state: _buttonState,
                          onPressed: state.akunSibuk ? null : _masuk,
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
                        child: Text(
                          'ATAU',
                          style: AppText.penanda.copyWith(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const Expanded(
                        child: Divider(color: AppColors.garis, height: 1),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.s16),
                  SizedBox(
                    height: 54,
                    child: TombolGoogle(
                      'Masuk dengan Google',
                      onPressed: terkunci ? null : () => _masuk(google: true),
                    ),
                  ),
                ],
                if (state.loginDemo) ...[
                  const SizedBox(height: AppSpace.s20),
                  Container(
                    padding: const EdgeInsets.all(AppSpace.s12),
                    decoration: BoxDecoration(
                      color: AppColors.aksenLembut,
                      borderRadius: AppRadius.brKartu,
                      border: Border.all(color: AppColors.oranyeGarisPod),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'AKUN DEMO · ketuk untuk mengisi nomor',
                          style: AppText.penanda.copyWith(
                            color: AppColors.aksenTeks,
                          ),
                        ),
                        const SizedBox(height: AppSpace.s8),
                        for (final akun in DummyData.akunSupir)
                          _BarisAkunDemo(
                            akun: akun,
                            onTap: terkunci ? null : () => _hp.text = akun.noHp,
                          ),
                        const SizedBox(height: AppSpace.s4),
                        Text('PIN demo 123456', style: AppText.mikro),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpace.s12),
                  const IndikatorDemo(),
                ],
                const SizedBox(height: AppSpace.s20),
                Text(
                  'Versi $versiAplikasiSaatIni',
                  textAlign: TextAlign.center,
                  style: AppText.mikro.copyWith(
                    fontSize: 13,
                    color: AppColors.abuVersiLogin,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BarisAkunDemo extends StatelessWidget {
  const _BarisAkunDemo({required this.akun, required this.onTap});
  final Supir akun;
  final VoidCallback? onTap;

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
            color: AppColors.aksenTeks,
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
