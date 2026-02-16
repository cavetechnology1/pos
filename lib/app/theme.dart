import 'package:flutter/material.dart';

/// POS app theme – professional dark sidebar + light content area.
class PosTheme {
  PosTheme._();

  static const _primaryTeal = Color(0xFF2FA7A1);
  static const _softAqua = Color(0xFF8EC6B7);
  static const _midTeal = Color(0xFF1F8E8C);
  static const _deepTeal = Color(0xFF0F6F78);
  static const _oceanBlue = Color(0xFF0A4F67);
  static const _navy = Color(0xFF083B59);
  static const _lightBackground = Color(0xFFF4F8F7);
  static const _dividerGray = Color(0xFFD9E5E3);
  static const _textDark = Color(0xFF1C2B2E);
  static const _textLight = Color(0xFFE6F2F1);
  static const _error = Color(0xFFE0565B);
  static const _selectedRow = Color(0xFFDDF1EE);

  static TextTheme _applyFontSettings(
    TextTheme base, {
    double fontSizeOffset = 0,
    bool fontBold = false,
  }) {
    if (!fontBold) return base;

    TextStyle adjust(TextStyle? style) {
      if (style == null) return const TextStyle();
      return style.copyWith(
        fontWeight: fontBold ? FontWeight.bold : style.fontWeight,
      );
    }

    return base.copyWith(
      displayLarge: adjust(base.displayLarge),
      displayMedium: adjust(base.displayMedium),
      displaySmall: adjust(base.displaySmall),
      headlineLarge: adjust(base.headlineLarge),
      headlineMedium: adjust(base.headlineMedium),
      headlineSmall: adjust(base.headlineSmall),
      titleLarge: adjust(base.titleLarge),
      titleMedium: adjust(base.titleMedium),
      titleSmall: adjust(base.titleSmall),
      bodyLarge: adjust(base.bodyLarge),
      bodyMedium: adjust(base.bodyMedium),
      bodySmall: adjust(base.bodySmall),
      labelLarge: adjust(base.labelLarge),
      labelMedium: adjust(base.labelMedium),
      labelSmall: adjust(base.labelSmall),
    );
  }

  static ThemeData light({
    String? fontFamily,
    double fontSizeOffset = 0,
    bool fontBold = false,
  }) {
    final colorScheme = const ColorScheme(
      brightness: Brightness.light,
      primary: _primaryTeal,
      onPrimary: Colors.white,
      secondary: _midTeal,
      onSecondary: Colors.white,
      error: _error,
      onError: Colors.white,
      surface: Colors.white,
      onSurface: _textDark,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: _lightBackground,
      dividerColor: _dividerGray,
    );

    final adjustedTextTheme = _applyFontSettings(
      base.textTheme,
      fontSizeOffset: fontSizeOffset,
      fontBold: fontBold,
    );
    final coloredTextTheme = adjustedTextTheme.apply(
      bodyColor: _textDark,
      displayColor: _textDark,
    );

    return base.copyWith(
      textTheme: coloredTextTheme,
      primaryTextTheme: coloredTextTheme,
      appBarTheme: const AppBarTheme(
        centerTitle: false,
        elevation: 0,
        backgroundColor: _deepTeal,
        foregroundColor: _textLight,
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: _oceanBlue,
        selectedIconTheme: const IconThemeData(color: _textLight),
        unselectedIconTheme: IconThemeData(
          color: _textLight.withValues(alpha: 0.78),
        ),
        selectedLabelTextStyle: const TextStyle(color: _textLight),
        unselectedLabelTextStyle: TextStyle(
          color: _textLight.withValues(alpha: 0.78),
        ),
        indicatorColor: _deepTeal,
      ),
      cardTheme: CardThemeData(
        elevation: 1,
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      chipTheme: base.chipTheme.copyWith(
        selectedColor: _selectedRow,
        backgroundColor: Colors.white,
        labelStyle: const TextStyle(color: _textDark),
        secondaryLabelStyle: const TextStyle(color: _textDark),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: _primaryTeal,
          foregroundColor: Colors.white,
        ).copyWith(
          overlayColor: WidgetStatePropertyAll(
            _midTeal.withValues(alpha: 0.16),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: _deepTeal,
          side: const BorderSide(color: _deepTeal),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: _deepTeal),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: _deepTeal,
        contentTextStyle: TextStyle(color: _textLight),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: _primaryTeal,
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        filled: true,
        fillColor: Colors.white,
        isDense: true,
      ),
      dataTableTheme: DataTableThemeData(
        headingRowColor: const WidgetStatePropertyAll(_selectedRow),
        headingTextStyle: const TextStyle(fontWeight: FontWeight.bold),
      ),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: _primaryTeal,
        selectionColor: _selectedRow,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return _primaryTeal;
          return _dividerGray;
        }),
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: _deepTeal,
        textColor: _textDark,
      ),
    );
  }

  static ThemeData dark({
    String? fontFamily,
    double fontSizeOffset = 0,
    bool fontBold = false,
  }) {
    final colorScheme = const ColorScheme(
      brightness: Brightness.dark,
      primary: _primaryTeal,
      onPrimary: Colors.white,
      secondary: _softAqua,
      onSecondary: _textDark,
      error: _error,
      onError: Colors.white,
      surface: _oceanBlue,
      onSurface: _textLight,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: _navy,
      dividerColor: _deepTeal,
    );

    final adjustedTextTheme = _applyFontSettings(
      base.textTheme,
      fontSizeOffset: fontSizeOffset,
      fontBold: fontBold,
    );
    final coloredTextTheme = adjustedTextTheme.apply(
      bodyColor: _textLight,
      displayColor: _textLight,
    );

    return base.copyWith(
      textTheme: coloredTextTheme,
      primaryTextTheme: coloredTextTheme,
      appBarTheme: const AppBarTheme(
        centerTitle: false,
        elevation: 0,
        backgroundColor: _deepTeal,
        foregroundColor: _textLight,
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: _oceanBlue,
        selectedIconTheme: const IconThemeData(color: _textLight),
        unselectedIconTheme: IconThemeData(
          color: _textLight.withValues(alpha: 0.76),
        ),
        selectedLabelTextStyle: const TextStyle(color: _textLight),
        unselectedLabelTextStyle: TextStyle(
          color: _textLight.withValues(alpha: 0.76),
        ),
        indicatorColor: _deepTeal,
      ),
      cardTheme: CardThemeData(
        elevation: 1,
        color: _deepTeal,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      chipTheme: base.chipTheme.copyWith(
        selectedColor: _deepTeal,
        backgroundColor: _oceanBlue,
        labelStyle: const TextStyle(color: _textLight),
        secondaryLabelStyle: const TextStyle(color: _textLight),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: _primaryTeal,
          foregroundColor: _textLight,
        ).copyWith(
          overlayColor: WidgetStatePropertyAll(
            _softAqua.withValues(alpha: 0.12),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: _textLight,
          side: const BorderSide(color: _softAqua),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: _softAqua),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: _deepTeal,
        contentTextStyle: TextStyle(color: _textLight),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: _primaryTeal,
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        filled: true,
        fillColor: _oceanBlue,
        isDense: true,
      ),
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStatePropertyAll(
          _deepTeal.withValues(alpha: 0.8),
        ),
        headingTextStyle: const TextStyle(fontWeight: FontWeight.bold),
      ),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: _primaryTeal,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return _primaryTeal;
          return _softAqua;
        }),
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: _textLight,
        textColor: _textLight,
      ),
    );
  }
}
