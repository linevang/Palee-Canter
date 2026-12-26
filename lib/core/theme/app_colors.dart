import 'package:flutter/material.dart';

abstract final class AppColors {
  static const background = Color(0xFF09090B);
  static const backgroundPure = Color(0xFF000000);
  static const surface = Color(0xFF121214);
  static const surfaceElevated = Color(0xFF1C1C1F);
  static const surfacePressed = Color(0xFF242428);

  static const textPrimary = Color(0xFFFFFFFF);
  static const textSecondary = Color(0xFF8E8E93);
  static const textTertiary = Color(0xFF636366);

  static const green = Color(0xFF16A34A);
  static const greenPressed = Color(0xFF15803D);
  static const greenTint = Color(0x2416A34A); // ~14% opacity
  static const greenLight = Color(0xFF4ADE80);

  static const red = Color(0xFFDC2626);
  static const redPressed = Color(0xFFB91C1C);
  static const redTint = Color(0x24DC2626); // ~14% opacity
  static const redLight = Color(0xFFF87171);

  static const amber = Color(0xFFD97706);
  static const amberTint = Color(0x24D97706);

  static const skeletonBase = Color(0xFF18181B);
  static const skeletonHighlight = Color(0xFF27272A);
}
