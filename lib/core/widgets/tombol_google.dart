import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_space.dart';
import '../theme/app_text.dart';
import '../theme/app_ukuran.dart';

class TombolGoogle extends StatelessWidget {
  const TombolGoogle(this.label, {super.key, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: onPressed,
    style: OutlinedButton.styleFrom(
      elevation: 0,
      minimumSize: const Size(0, AppUkuran.tombol),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.s20,
        vertical: AppSpace.s12,
      ),
      backgroundColor: AppColors.permukaan,
      foregroundColor: AppColors.googleTeks,
      disabledBackgroundColor: AppColors.latar,
      disabledForegroundColor: AppColors.teksNonaktif,
      side: const BorderSide(color: AppColors.googleGaris, width: 1.2),
      shape: const StadiumBorder(),
      textStyle: AppText.tombol,
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Image.asset(
          'assets/images/google-g.png',
          width: 20,
          height: 20,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => const Icon(
            Icons.account_circle_outlined,
            size: 20,
            color: AppColors.oranyeTombolMasuk,
          ),
        ),
        const SizedBox(width: AppSpace.s12),
        Flexible(child: Text(label, textAlign: TextAlign.center)),
      ],
    ),
  );
}
