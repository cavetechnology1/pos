import 'package:flutter/material.dart';

/// POS app theme — colors aligned with the Cave website design system.
class PosTheme {
  PosTheme._();

  // === Website design tokens ===
  static const _brand       = Color(0xFF3BACB6); // --brand
  static const _brandLight  = Color(0xFF4FD1C5); // --brand-light
  static const _brandStrong = Color(0xFF2C7A7B); // --brand-strong

  // Dark palette (matches website --bg / --panel)
  static const _bgDark    = Color(0xFF1A202C); // --bg
  static const _panelDark = Color(0xFF2D3748); // --panel

  // Text
  static const _textOnDark = Color(0xFFF7FAFC); // --text on dark surfaces
  static const _mutedColor  = Color(0xFFCBD5E0); // --muted
  static const _textDark    = Color(0xFF1C2B2E); // text on light surfaces

  // Light palette
  static const _lightBackground = Color(0xFFF4F8F7);
  static const _dividerGray     = Color(0xFFD9E5E3);

  // Utility
  static const _error       = Color(0xFFE0565B);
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
      primary: _brand,
      onPrimary: Colors.white,
      secondary: _brandStrong,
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
        backgroundColor: _brandStrong,
        foregroundColor: _textOnDark,
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: _panelDark,
        selectedIconTheme: const IconThemeData(color: _textOnDark),
        unselectedIconTheme: IconThemeData(
          color: _textOnDark.withValues(alpha: 0.70),
        ),
        selectedLabelTextStyle: const TextStyle(color: _textOnDark),
        unselectedLabelTextStyle: TextStyle(
          color: _textOnDark.withValues(alpha: 0.70),
        ),
        indicatorColor: _brandStrong,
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
          backgroundColor: _brand,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ).copyWith(
          overlayColor: WidgetStatePropertyAll(
            _brandStrong.withValues(alpha: 0.16),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: _brandStrong,
          side: const BorderSide(color: _brandStrong),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: _brandStrong),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: _brandStrong,
        contentTextStyle: TextStyle(color: _textOnDark),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: _brand,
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
        cursorColor: _brand,
        selectionColor: _selectedRow,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return _brand;
          return _dividerGray;
        }),
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: _brandStrong,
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
      primary: _brand,
      onPrimary: Colors.white,
      secondary: _brandLight,
      onSecondary: _textDark,
      error: _error,
      onError: Colors.white,
      surface: _panelDark,
      onSurface: _textOnDark,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: _bgDark,
      dividerColor: _panelDark,
    );

    final adjustedTextTheme = _applyFontSettings(
      base.textTheme,
      fontSizeOffset: fontSizeOffset,
      fontBold: fontBold,
    );
    final coloredTextTheme = adjustedTextTheme.apply(
      bodyColor: _textOnDark,
      displayColor: _textOnDark,
    );

    return base.copyWith(
      textTheme: coloredTextTheme,
      primaryTextTheme: coloredTextTheme,
      appBarTheme: const AppBarTheme(
        centerTitle: false,
        elevation: 0,
        backgroundColor: _bgDark,
        foregroundColor: _textOnDark,
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: _panelDark,
        selectedIconTheme: const IconThemeData(color: _textOnDark),
        unselectedIconTheme: IconThemeData(
          color: _mutedColor.withValues(alpha: 0.80),
        ),
        selectedLabelTextStyle: const TextStyle(color: _textOnDark),
        unselectedLabelTextStyle: TextStyle(
          color: _mutedColor.withValues(alpha: 0.80),
        ),
        indicatorColor: _brandStrong,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: _panelDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      chipTheme: base.chipTheme.copyWith(
        selectedColor: _brandStrong,
        backgroundColor: _panelDark,
        labelStyle: const TextStyle(color: _textOnDark),
        secondaryLabelStyle: const TextStyle(color: _textOnDark),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: _brand,
          foregroundColor: _textOnDark,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ).copyWith(
          overlayColor: WidgetStatePropertyAll(
            _brandLight.withValues(alpha: 0.12),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: _textOnDark,
          side: const BorderSide(color: _brandLight),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: _brandLight),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: _panelDark,
        contentTextStyle: TextStyle(color: _textOnDark),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: _brand,
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        filled: true,
        fillColor: _panelDark,
        isDense: true,
      ),
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStatePropertyAll(
          _brandStrong.withValues(alpha: 0.40),
        ),
        headingTextStyle: const TextStyle(fontWeight: FontWeight.bold),
      ),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: _brand,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return _brand;
          return _mutedColor;
        }),
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: _textOnDark,
        textColor: _textOnDark,
      ),
    );
  }
}
