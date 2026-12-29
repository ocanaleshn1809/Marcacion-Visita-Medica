import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Escala de esquinas de Interactive Core: recuadros 12, controles 8.
abstract final class AppRadius {
  static const card = 12.0;
  static const control = 8.0;
}

abstract final class AppTheme {
  /// Alto mínimo cómodo para tocar en el teléfono.
  static const _controlHeight = 48.0;

  static final light = _build(AppColors.light, Brightness.light);
  static final dark = _build(AppColors.dark, Brightness.dark);

  static ThemeData _build(AppColors colors, Brightness brightness) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: colors.brand,
      onPrimary: AppColors.onBrand,
      secondary: colors.brandInk,
      onSecondary: AppColors.onBrand,
      surface: colors.surface,
      primaryContainer: colors.brandSurface,
      onPrimaryContainer: colors.brandInk,
      surfaceContainerLow: colors.surfaceInset,
      surfaceContainer: colors.neutralSurface,
      surfaceContainerHigh: colors.surface,
      surfaceContainerHighest: colors.neutralSurface,
      outline: colors.controlBorder,
      outlineVariant: colors.border,
      onSurface: colors.textPrimary,
      onSurfaceVariant: colors.textSecondary,
      error: colors.danger,
      onError: colors.surface,
      errorContainer: colors.dangerSurface,
      onErrorContainer: colors.dangerInk,
    );

    final controlShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.control),
    );
    final cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.card),
      side: BorderSide(color: colors.border),
    );
    const buttonText = TextStyle(fontSize: 15, fontWeight: FontWeight.w600);

    OutlineInputBorder fieldBorder(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          borderSide: BorderSide(color: color, width: width),
        );

    return ThemeData(
      brightness: brightness,
      extensions: [colors],
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: colors.background,
      textTheme: const TextTheme(
        bodyLarge: TextStyle(letterSpacing: 0),
        bodyMedium: TextStyle(letterSpacing: 0),
        bodySmall: TextStyle(letterSpacing: 0),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surface,
        hintStyle: TextStyle(color: colors.textMuted),
        errorStyle: TextStyle(color: colors.danger, fontSize: 12),
        errorMaxLines: 3,
        suffixIconColor: colors.textMuted,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        enabledBorder: fieldBorder(colors.controlBorder),
        disabledBorder: fieldBorder(colors.border),
        border: fieldBorder(colors.controlBorder),
        focusedBorder: fieldBorder(colors.focus, 2),
        errorBorder: fieldBorder(colors.danger),
        focusedErrorBorder: fieldBorder(colors.danger, 2),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colors.brand,
          foregroundColor: AppColors.onBrand,
          minimumSize: const Size(0, _controlHeight),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          shape: controlShape,
          textStyle: buttonText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: colors.surface,
          foregroundColor: colors.textPrimary,
          minimumSize: const Size(0, _controlHeight),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          side: BorderSide(color: colors.controlBorder),
          shape: controlShape,
          textStyle: buttonText,
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: colors.focus,
        selectionHandleColor: colors.focus,
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colors.brandInk,
          shape: controlShape,
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        side: BorderSide(color: colors.textMuted, width: 1.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colors.surface,
        foregroundColor: colors.textPrimary,
        surfaceTintColor: Colors.transparent,
        shape: Border(bottom: BorderSide(color: colors.border)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        titleTextStyle: TextStyle(
          color: colors.textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
        shape: cardShape,
      ),
      datePickerTheme: DatePickerThemeData(
        shape: cardShape,
        todayForegroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.onBrand
              : colors.brandInk,
        ),
        todayBorder: BorderSide(color: colors.brandInk),
      ),
      timePickerTheme: TimePickerThemeData(shape: cardShape),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadius.card),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: colors.snackBar,
        contentTextStyle: const TextStyle(color: AppColors.onBrand),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
