import 'package:flutter/material.dart';
import 'package:sipe_sipe_gestion/core/theme/app_decorations.dart';
import 'package:sipe_sipe_gestion/core/theme/ui_colors.dart';
class AppTheme {
  AppTheme._();

  static ThemeData get light {
    const fontFamily = 'Segoe UI';
    final base = ThemeData(
      useMaterial3: true,
      fontFamily: fontFamily,
      brightness: Brightness.light,
      colorScheme: const ColorScheme.light(
        primary: UiColors.primary,
        onPrimary: Colors.white,
        secondary: UiColors.info,
        onSecondary: Colors.white,
        primaryContainer: UiColors.primarySoft,
        onPrimaryContainer: UiColors.textPrimary,
        surface: UiColors.surface,
        onSurface: UiColors.textPrimary,
        outline: UiColors.border,
        error: UiColors.danger,
      ),
      scaffoldBackgroundColor: UiColors.background,
      dividerColor: UiColors.border,
      iconTheme: const IconThemeData(color: UiColors.primary, size: 22),
    );

    return base.copyWith(
      appBarTheme: const AppBarTheme(
        backgroundColor: UiColors.surface,
        foregroundColor: UiColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: UiColors.primary,
          disabledForegroundColor: UiColors.textMuted.withOpacity(0.45),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: UiColors.primary,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: AppDecorations.borderRadiusMd),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: UiColors.surface,
        border: OutlineInputBorder(borderRadius: AppDecorations.borderRadiusMd),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppDecorations.borderRadiusMd,
          borderSide: const BorderSide(color: UiColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppDecorations.borderRadiusMd,
          borderSide: const BorderSide(color: UiColors.primary, width: 2),
        ),
      ),
      cardTheme: CardTheme(
        color: UiColors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: AppDecorations.borderRadiusLg,
          side: const BorderSide(color: UiColors.borderLight),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
      tooltipTheme: const TooltipThemeData(
        waitDuration: Duration(milliseconds: 400),
      ),
      extensions: const <ThemeExtension<dynamic>>[],
    );
  }
}