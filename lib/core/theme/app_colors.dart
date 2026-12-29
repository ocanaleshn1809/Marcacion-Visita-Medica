import 'package:flutter/material.dart';

/// Misma paleta que Interactive Core (tailwind.config.cjs e index.css), en
/// claro y en oscuro. El azul de marca es solo para acciones; verde, ámbar,
/// rojo y violeta solo comunican estados; todo lo demás va en gris neutro.
///
/// En los widgets se lee con `context.colors`.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors._({
    required this.background,
    required this.surface,
    required this.surfaceInset,
    required this.neutralSurface,
    required this.border,
    required this.controlBorder,
    required this.iconMuted,
    required this.textStrong,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.brand,
    required this.brandInk,
    required this.brandSurface,
    required this.focus,
    required this.danger,
    required this.dangerInk,
    required this.dangerBorder,
    required this.dangerSurface,
    required this.success,
    required this.successInk,
    required this.successSurface,
    required this.warningInk,
    required this.warningSurface,
    required this.rescheduledInk,
    required this.rescheduledSurface,
    required this.snackBar,
  });

  static const light = AppColors._(
    background: Color(0xFFF3F7FB),
    surface: Color(0xFFFFFFFF),
    surfaceInset: Color(0xFFF9FAFB),
    neutralSurface: Color(0xFFF3F4F6),
    border: Color(0xFFE5E7EB),
    controlBorder: Color(0xFFD1D5DB),
    iconMuted: Color(0xFF9CA3AF),
    textStrong: Color(0xFF111827),
    textPrimary: Color(0xFF374151),
    textSecondary: Color(0xFF4B5563),
    // gray-500 un punto más oscuro: así llega a 4.5 sobre el fondo azulado.
    textMuted: Color(0xFF697080),
    brand: Color(0xFF0D4F7C),
    brandInk: Color(0xFF093A5C),
    brandSurface: Color(0xFFEFF5FA),
    focus: Color(0xFF0D4F7C),
    danger: Color(0xFFB42318),
    dangerInk: Color(0xFF921C13),
    dangerBorder: Color(0xFFFECEC5),
    dangerSurface: Color(0xFFFEF4F3),
    success: Color(0xFF1E7A55),
    successInk: Color(0xFF0B6443),
    successSurface: Color(0xFFECFBF3),
    warningInk: Color(0xFF744100),
    warningSurface: Color(0xFFFEF5ED),
    rescheduledInk: Color(0xFF4F456C),
    rescheduledSurface: Color(0xFFF7F5FE),
    snackBar: Color(0xFF111827),
  );

  static const dark = AppColors._(
    background: Color(0xFF18181B),
    surface: Color(0xFF242427),
    surfaceInset: Color(0xFF1D1D20),
    neutralSurface: Color(0xFF3F3F46),
    border: Color(0xFF3F3F46),
    controlBorder: Color(0xFF52525B),
    iconMuted: Color(0xFFA1A1AA),
    textStrong: Color(0xFFFAFAFA),
    textPrimary: Color(0xFFE4E4E7),
    textSecondary: Color(0xFFD4D4D8),
    textMuted: Color(0xFFA1A1AA),
    brand: Color(0xFF2F72AD),
    brandInk: Color(0xFF9CC6E9),
    brandSurface: Color(0xFF222D39),
    focus: Color(0xFF7DB2E0),
    danger: Color(0xFFE88576),
    dangerInk: Color(0xFFFFA698),
    dangerBorder: Color(0xFF751911),
    dangerSurface: Color(0xFF351E1E),
    success: Color(0xFF68B891),
    successInk: Color(0xFF68B891),
    successSurface: Color(0xFF192C27),
    warningInk: Color(0xFFE2A266),
    warningSurface: Color(0xFF2F251B),
    rescheduledInk: Color(0xFFC3BAE2),
    rescheduledSurface: Color(0xFF2A2636),
    snackBar: Color(0xFF3F3F46),
  );

  /// Banda de marca del acceso: igual en los dos modos.
  static const brandPanel = Color(0xFF082F4B);
  static const brandAccent = Color(0xFF8EB8DC);
  static const onBrand = Colors.white;

  final Color background;
  final Color surface;
  final Color surfaceInset;
  final Color neutralSurface;
  final Color border;
  final Color controlBorder;
  final Color iconMuted;
  final Color textStrong;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color brand;
  final Color brandInk;
  final Color brandSurface;
  final Color focus;
  final Color danger;
  final Color dangerInk;
  final Color dangerBorder;
  final Color dangerSurface;
  final Color success;
  final Color successInk;
  final Color successSurface;
  final Color warningInk;
  final Color warningSurface;
  final Color rescheduledInk;
  final Color rescheduledSurface;
  final Color snackBar;

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(AppColors? other, double t) =>
      other == null || t < .5 ? this : other;
}

extension AppColorsContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}
