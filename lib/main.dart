import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cave_pos/app/pos_app.dart';
import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/services/backup_service.dart';
import 'package:cave_pos/core/services/preferences_service.dart';
import 'package:cave_pos/core/services/product_service.dart';
import 'package:cave_pos/core/services/recovery_key_service.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:window_manager/window_manager.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
    await windowManager.ensureInitialized();
  }

  await AppDatabase.instance.init();

  // Ensure preferences table exists and load saved prefs
  final prefs = PreferencesService();
  await prefs.ensureTable();
  final savedPrefs = await _loadSavedPreferences(prefs);

  unawaited(ProductService(CloudSyncService()).warmUpCache());
  unawaited(BackupService().ensureScheduledAutoBackup(prefs));
  unawaited(RecoveryKeyService().ensureRecoveryKey(prefs));

  runApp(ProviderScope(overrides: savedPrefs, child: const PosApp()));
}

Future<List<Override>> _loadSavedPreferences(PreferencesService prefs) async {
  final overrides = <Override>[];

  final themeStr = await prefs.getString('theme_mode');
  if (themeStr != null) {
    final mode = switch (themeStr) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.light,
    };
    overrides.add(themeModeProvider.overrideWith((ref) => mode));
  }

  final fontFamily = await prefs.getString('font_family');
  if (fontFamily != null) {
    overrides.add(fontFamilyProvider.overrideWith((ref) => fontFamily));
  }

  final fontSizeOffset = await prefs.getDouble('font_size_offset');
  if (fontSizeOffset != null) {
    final normalized =
        fontSizeOffset.abs() > 1
            ? (fontSizeOffset / 10.0).clamp(-0.15, 0.40)
            : fontSizeOffset.clamp(-0.15, 0.40);
    overrides.add(fontSizeOffsetProvider.overrideWith((ref) => normalized));
  }

  final fontBold = await prefs.getBool('font_bold');
  if (fontBold != null) {
    overrides.add(fontBoldProvider.overrideWith((ref) => fontBold));
  }

  final localeStr = await prefs.getString('locale');
  if (localeStr != null) {
    overrides.add(localeProvider.overrideWith((ref) => Locale(localeStr)));
  }

  final colorHex = await prefs.getString('theme_seed_color');
  if (colorHex != null) {
    final color = Color(int.parse(colorHex));
    overrides.add(themeColorProvider.overrideWith((ref) => color));
  }

  return overrides;
}
