import 'package:flutter/material.dart';

/// App-wide color constants for Swopify
/// Brand colors updated to lime green and dark cyan theme
class AppColors {
  // Primary brand colors
  static const Color primary = Color(0xFF32CD32); // Lime green
  static const Color secondary = Color(0xFF073232); // Dark cyan
  static const Color background = Color(0xFFD9D9D9); // Gray background

  // Variations of primary color
  static const Color primaryLight = Color(0xFF66FF66);
  static const Color primaryDark = Color(0xFF28A428);

  // Variations of secondary color
  static const Color secondaryLight = Color(0xFF0A4A4A);
  static const Color secondaryDark = Color(0xFF051F1F);

  // Background variations
  static const Color backgroundLight = Color(0xFFEFEFEF);
  static const Color backgroundDark = Color(0xFFC0C0C0);

  // Functional colors
  static const Color success = Color(0xFF32CD32);
  static const Color error = Color(0xFFDC2626);
  static const Color warning = Color(0xFFF59E0B);
  static const Color info = Color(0xFF073232);

  // Text colors
  static const Color textPrimary = Color(0xFF1F2937);
  static const Color textSecondary = Color(0xFF6B7280);
  static const Color textLight = Color(0xFF9CA3AF);
  static const Color textOnPrimary = Colors.white;
  static const Color textOnSecondary = Colors.white;

  // Surface colors
  static const Color surface = Colors.white;
  static const Color surfaceVariant = Color(0xFFF3F4F6);

  // Border colors
  static const Color border = Color(0xFFE5E7EB);
  static const Color borderLight = Color(0xFFF3F4F6);

  // Helper methods for opacity variations
  static Color primaryWithOpacity(double opacity) =>
      primary.withOpacity(opacity);
  static Color secondaryWithOpacity(double opacity) =>
      secondary.withOpacity(opacity);
  static Color backgroundWithOpacity(double opacity) =>
      background.withOpacity(opacity);
}
