import 'package:flutter/material.dart';

/// App-wide color constants for consistent, professional styling.
class AppColors {
  AppColors._();
  
  static final ValueNotifier<bool> isDarkMode = ValueNotifier<bool>(true);

  static Color get primaryDark => const Color(0xFF0D1B2A);
  static Color get primary => const Color(0xFF1B3A5C);
  static Color get primaryLight => const Color(0xFF3D7BC9);
  
  static Color get surface => isDarkMode.value ? const Color(0xFF1C1C1E) : const Color(0xFFFFFFFF);
  static Color get background => isDarkMode.value ? const Color(0xFF000000) : const Color(0xFFF0F2F5);
  
  static Color get success => isDarkMode.value ? const Color(0xFF34C759) : const Color(0xFF1B8A4E);
  static Color get error => isDarkMode.value ? const Color(0xFFFF453A) : const Color(0xFFCC3333);
  
  static Color get textPrimary => isDarkMode.value ? const Color(0xFFFFFFFF) : const Color(0xFF1C1C1E);
  static Color get textSecondary => isDarkMode.value ? const Color(0xFF8E8E93) : const Color(0xFF6B7280);
  
  static Color get border => isDarkMode.value ? const Color(0xFF38383A) : const Color(0xFFE2E5EA);
  static Color get cardShadow => isDarkMode.value ? Colors.transparent : const Color(0x1A000000);
}
