import 'package:flutter/material.dart';
import 'app_colors.dart';

class AppStyles {
  AppStyles._();

  // Border Radius
  static const radiusSmall = 12.0;
  static const radiusMedium = 16.0;
  static const radiusLarge = 20.0;
  static const radiusXLarge = 28.0;
  static const radiusButton = 14.0;
  static const radiusPill = 999.0;

  // Spacing
  static const spacingXS = 4.0;
  static const spacingSM = 8.0;
  static const spacingMD = 12.0;
  static const spacingLG = 16.0;
  static const spacingXL = 20.0;
  static const spacingXXL = 24.0;

  // Icon sizes
  static const iconSmall = 20.0;
  static const iconMedium = 24.0;
  static const iconLarge = 40.0;
  static const iconXLarge = 50.0;

  // Card shadow
  static final cardShadow = [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.04),
      blurRadius: 6,
      offset: const Offset(0, 2),
    ),
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.06),
      blurRadius: 30,
      offset: const Offset(0, 10),
    ),
  ];

  // Card decoration
  static final cardDecoration = BoxDecoration(
    color: AppColors.white,
    borderRadius: BorderRadius.circular(radiusLarge),
    border: Border.all(color: AppColors.cardBorder),
  );

  // Bottom nav height
  static const bottomNavHeight = 84.0;
}
