import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:syntropy/core/theme/app_colors.dart';

class AppTextStyles {
  static final TextStyle h1 = GoogleFonts.inter(
    fontSize: 32,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
  );

  static final TextStyle h2 = GoogleFonts.inter(
    fontSize: 24,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );

  static final TextStyle h3 = GoogleFonts.inter(
    fontSize: 20,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );

  static final TextStyle body = GoogleFonts.inter(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
  );

  static final TextStyle bodySmall = GoogleFonts.inter(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
  );

  static final TextStyle label = GoogleFonts.spaceMono(
    fontSize: 11,
    fontWeight: FontWeight.w700,
    color: AppColors.textMuted,
    letterSpacing: 1.5,
  );

  static final TextStyle caption = GoogleFonts.inter(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: AppColors.textMuted,
  );

  static final TextStyle micro = GoogleFonts.spaceMono(
    fontSize: 9,
    fontWeight: FontWeight.w400,
    color: AppColors.textMuted,
    letterSpacing: 1.2,
  );

  static final TextStyle terminalGreen = GoogleFonts.spaceMono(
    fontSize: 14,
    fontWeight: FontWeight.w700,
    color: AppColors.accentGreen,
  );

  static final TextStyle codeStyle = GoogleFonts.spaceMono(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
  );

  static TextStyle get scoreXL => GoogleFonts.spaceMono(
    fontSize: 32, fontWeight: FontWeight.w700,
    color: AppColors.textPrimary);

  static TextStyle get scoreMD => GoogleFonts.spaceMono(
    fontSize: 13, fontWeight: FontWeight.w700,
    color: AppColors.textPrimary);

  static TextStyle get scoreSM => GoogleFonts.spaceMono(
    fontSize: 11, fontWeight: FontWeight.w400,
    color: AppColors.textMuted);
}
