import 'package:flutter/material.dart';

/// POS app theme — colors aligned with the Cave website design system.
class PosTheme {
  PosTheme._();

  // === Fixed design tokens (never change with seed) ===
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
  static const _error = Color(0xFFE0565B);

  // Default brand seed
  static const defaultSeedColor = Color(0xFF3BACB6);

  // ── HSL helpers ─────────────────────────────────────────────────────────────

  static Color _darken(Color c, double amount) {
    final hsl = HSLColor.fromColor(c);
    return hsl
        .withLightness((hsl.lightness - amount).clamp(0.0, 1.0))
        .toColor();
  }

  static Color _lighten(Color c, double amount) {
    final hsl = HSLColor.fromColor(c);
    return hsl
        .withLightness((hsl.lightness + amount).clamp(0.0, 1.0))
        .toColor();
  }

  /// Pastel tint for selected-row / chip / selection backgrounds.
  static Color _selectedTint(Color c) {
    final hsl = HSLColor.fromColor(c);
    return hsl
        .withSaturation((hsl.saturation * 0.55).clamp(0.0, 1.0))
        .withLightness(0.92)
        .toColor();
  }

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
    Color seedColor = defaultSeedColor,
    String? fontFamily,
    double fontSizeOffset = 0,
    bool fontBold = false,
  }) {
    // Derive harmonious brand variants from seed
    final brandMain   = seedColor;
    final brandStrong = _darken(seedColor, 0.14);
    final selectedRow = _selectedTint(seedColor);
    final onBrand = ThemeData.estimateBrightnessForColor(brandMain) ==
            Brightness.dark
        ? Colors.white
        : Colors.black;

    final colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: brandMain,
      onPrimary: onBrand,
      secondary: brandStrong,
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
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        backgroundColor: brandStrong,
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
        indicatorColor: brandStrong,
      ),
      cardTheme: CardThemeData(
        elevation: 1,
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      chipTheme: base.chipTheme.copyWith(
        selectedColor: selectedRow,
        backgroundColor: Colors.white,
        labelStyle: const TextStyle(color: _textDark),
        secondaryLabelStyle: const TextStyle(color: _textDark),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: brandMain,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ).copyWith(
          overlayColor: WidgetStatePropertyAll(
            brandStrong.withValues(alpha: 0.16),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: brandStrong,
          side: BorderSide(color: brandStrong),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: brandStrong),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: brandStrong,
        contentTextStyle: const TextStyle(color: _textOnDark),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: brandMain,
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        filled: true,
        fillColor: Colors.white,
        isDense: true,
      ),
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStatePropertyAll(selectedRow),
        headingTextStyle: const TextStyle(fontWeight: FontWeight.bold),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: brandMain,
        selectionColor: selectedRow,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return brandMain;
          return _dividerGray;
        }),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: brandStrong,
        textColor: _textDark,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: _textDark,
          borderRadius: BorderRadius.circular(8),
        ),
        textStyle: const TextStyle(
          color: Colors.white,
          fontSize: 12,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        elevation: 20,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        titleTextStyle: TextStyle(
          color: _textDark,
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
        contentTextStyle: TextStyle(
          color: _textDark.withValues(alpha: 0.75),
          fontSize: 14,
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: _dividerGray,
        thickness: 1,
        space: 1,
      ),
    );
  }

  static ThemeData dark({
    Color seedColor = defaultSeedColor,
    String? fontFamily,
    double fontSizeOffset = 0,
    bool fontBold = false,
  }) {
    // Derive harmonious brand variants from seed
    final brandMain   = seedColor;
    final brandStrong = _darken(seedColor, 0.14);
    final brandLight  = _lighten(seedColor, 0.09);

    final colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: brandMain,
      onPrimary: Colors.white,
      secondary: brandLight,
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
        indicatorColor: brandStrong,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: _panelDark,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      chipTheme: base.chipTheme.copyWith(
        selectedColor: brandStrong,
        backgroundColor: _panelDark,
        labelStyle: const TextStyle(color: _textOnDark),
        secondaryLabelStyle: const TextStyle(color: _textOnDark),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: brandMain,
          foregroundColor: _textOnDark,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ).copyWith(
          overlayColor: WidgetStatePropertyAll(
            brandLight.withValues(alpha: 0.12),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: _textOnDark,
          side: BorderSide(color: brandLight),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: brandLight),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: _panelDark,
        contentTextStyle: TextStyle(color: _textOnDark),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: brandMain,
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        filled: true,
        fillColor: _panelDark,
        isDense: true,
      ),
      dataTableTheme: DataTableThemeData(
        headingRowColor: WidgetStatePropertyAll(
          brandStrong.withValues(alpha: 0.40),
        ),
        headingTextStyle: const TextStyle(fontWeight: FontWeight.bold),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: brandMain,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return brandMain;
          return _mutedColor;
        }),
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: _textOnDark,
        textColor: _textOnDark,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: _panelDark,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: _mutedColor.withValues(alpha: 0.30),
          ),
        ),
        textStyle: const TextStyle(
          color: _textOnDark,
          fontSize: 12,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: _bgDark,
        elevation: 20,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        titleTextStyle: const TextStyle(
          color: _textOnDark,
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
        contentTextStyle: TextStyle(
          color: _mutedColor,
          fontSize: 14,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: _panelDark,
        thickness: 1,
        space: 1,
      ),
    );
  }
}
