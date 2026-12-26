import 'package:flutter/material.dart';
import 'app_colors.dart';

abstract final class AppTypography {
  // Generous line heights ensure Lao, Hmong, and English vowels/tone marks never clip.
  static const TextStyle screenTitle = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
    height: 1.32,
    letterSpacing: -0.3,
  );

  static const TextStyle sectionTitle = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 1.38,
  );

  static const TextStyle body = TextStyle(
    fontSize: 15.5,
    fontWeight: FontWeight.w400,
    color: AppColors.textPrimary,
    height: 1.48,
  );

  static const TextStyle bodyMedium = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w500,
    color: AppColors.textPrimary,
    height: 1.45,
  );

  static const TextStyle caption = TextStyle(
    fontSize: 12.5,
    fontWeight: FontWeight.w400,
    color: AppColors.textSecondary,
    height: 1.4,
  );

  static const TextStyle tabular = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
    height: 1.35,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}
