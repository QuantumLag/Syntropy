import 'package:flutter/material.dart';
import 'package:syntropy/core/theme/app_colors.dart';

/// Roboto is bundled with the app, so text renders the same with no connection.
class AppTextStyles {
  static TextStyle _t(double size, FontWeight weight, Color color, [double height = 1.4]) =>
      TextStyle(
          fontFamily: 'Roboto', fontSize: size, fontWeight: weight, color: color, height: height);

  static final TextStyle h1 = _t(26, FontWeight.w700, AppColors.textPrimary, 1.25);
  static final TextStyle h2 = _t(20, FontWeight.w700, AppColors.textPrimary, 1.3);
  static final TextStyle h3 = _t(17, FontWeight.w500, AppColors.textPrimary, 1.3);
  static final TextStyle title = _t(15, FontWeight.w500, AppColors.textPrimary);
  static final TextStyle body = _t(15, FontWeight.w400, AppColors.textPrimary, 1.45);
  static final TextStyle bodySmall = _t(14, FontWeight.w400, AppColors.textSecondary, 1.45);
  static final TextStyle caption = _t(13, FontWeight.w400, AppColors.textMuted);
  static final TextStyle label = _t(13, FontWeight.w500, AppColors.textSecondary);
  static final TextStyle micro = _t(12, FontWeight.w400, AppColors.textMuted);

  static final TextStyle figure = _t(26, FontWeight.w700, AppColors.textPrimary, 1.2)
      .copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
}
