import 'package:flutter/material.dart';

/// Uygulamanın modern yeşil renk paleti.
class AppColors {
  const AppColors._();

  // Ana yeşil tonları
  static const Color primary = Color(0xFF00A86B);
  static const Color primaryDark = Color(0xFF00794D);
  static const Color primaryLight = Color(0xFF3ECF97);
  static const Color accent = Color(0xFF7BE495);

  // Yüzeyler
  static const Color background = Color(0xFFF4FAF7);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceTint = Color(0xFFE8F7F0);

  static const Color darkBackground = Color(0xFF0C1512);
  static const Color darkSurface = Color(0xFF15201C);
  static const Color darkSurfaceTint = Color(0xFF1D2C26);

  // Metin
  static const Color textPrimary = Color(0xFF0E1F1A);
  static const Color textSecondary = Color(0xFF5F7A72);
  static const Color textTertiary = Color(0xFF9AB0A9);

  // Durum renkleri
  static const Color available = Color(0xFF00C07F);
  static const Color busy = Color(0xFFFF8A3D);
  static const Color maintenance = Color(0xFFE5484D);
  static const Color offline = Color(0xFF8E9E99);

  static const Color divider = Color(0xFFE1EDE8);
  static const Color darkDivider = Color(0xFF23332D);

  /// Kart ve başlıklarda kullanılan yumuşak yeşil gradyan.
  static const LinearGradient primaryGradient = LinearGradient(
    colors: <Color>[Color(0xFF00A86B), Color(0xFF00C98A)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient heroGradient = LinearGradient(
    colors: <Color>[Color(0xFF00794D), Color(0xFF00B074), Color(0xFF3ECF97)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}
