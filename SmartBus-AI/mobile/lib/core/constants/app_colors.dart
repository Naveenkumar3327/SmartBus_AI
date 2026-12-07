import 'package:flutter/material.dart';

/// Centralized color palette for SmartBus AI (Dark Navy + Light themes).
class AppColors {
  AppColors._();

  // Dark Navy Theme Tokens (Phase 3 specification)
  static const Color darkBackground = Color(0xFF080D19);
  static const Color darkNavigation = Color(0xFF070E1B);
  static const Color darkSurface = Color(0xFF111B30);
  static const Color darkSecondarySurface = Color(0xFF17233A);
  static const Color darkPrimaryText = Color(0xFFF8FAFC);
  static const Color darkSecondaryText = Color(0xFF94A3B8);
  static const Color darkBorder = Color(0x263B82F6);
  static const Color darkBorderStrong = Color(0x4D3B82F6);

  // Light Theme Tokens
  static const Color lightBackground = Color(0xFFF4F7FC);
  static const Color lightNavigation = Color(0xFFFFFFFF);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSecondarySurface = Color(0xFFEBF1FA);
  static const Color lightPrimaryText = Color(0xFF0F172A);
  static const Color lightSecondaryText = Color(0xFF475569);
  static const Color lightBorder = Color(0xFFE2E8F0);
  static const Color lightBorderStrong = Color(0xFFCBD5E1);

  // Shared Brand & Semantic Accents
  static const Color primaryBlue = Color(0xFF2563EB);
  static const Color electricBlue = Color(0xFF3B82F6);
  static const Color cyan = Color(0xFF06B6D4);
  static const Color deepNavy = Color(0xFF0B162C);
  static const Color royalBlue = Color(0xFF1D4ED8);

  static const Color success = Color(0xFF10B981);
  static const Color warning = Color(0xFFF59E0B);
  static const Color danger = Color(0xFFEF4444);
  static const Color purple = Color(0xFF8B5CF6);

  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0B162C), Color(0xFF162C58), Color(0xFF2563EB)],
  );

  static const LinearGradient electricGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primaryBlue, electricBlue, cyan],
  );

  static const LinearGradient successGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF059669), success],
  );

  static const LinearGradient warningGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFD97706), warning],
  );

  static const LinearGradient dangerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFDC2626), danger],
  );
}
