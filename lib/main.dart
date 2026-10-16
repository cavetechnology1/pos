import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cave_pos/app/startup_window.dart';
import 'package:cave_pos/app/theme.dart';
import 'package:cave_pos/core/services/app_info_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cave_pos/core/services/api_route.dart';
import 'package:cave_pos/app/pos_app.dart';
import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/services/backup_service.dart';
import 'package:cave_pos/core/services/preferences_service.dart';
import 'package:cave_pos/core/services/product_service.dart';
import 'package:cave_pos/core/services/recovery_key_service.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/core/services/sync_scheduler.dart';
import 'package:cave_pos/core/services/trusted_clock.dart';
import 'package:cave_pos/core/services/license_maintenance.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:window_manager/window_manager.dart';
import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:cave_pos/features/customer_display/customer_display_window_app.dart';
import 'package:cave_pos/core/services/print_station.dart';
import 'package:cave_pos/core/services/platform_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // The customer display is a second window with its own engine that runs this
  // same main(): it draws what the till sends and nothing else (no database,
  // no cloud, no login), so it is started before any of that.
  if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
    try {
      final window = await WindowController.fromCurrentEngine();
      final display = CustomerDisplayWindowArgs.tryParse(window.arguments);
      if (display != null) {
        await runCustomerDisplayWindow(display);
        return;
      }
    } catch (_) {
      // The main window has no window arguments; carry on as the till.
    }
  }

  if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
    await windowManager.ensureInitialized();
    // Every screen is laid out for at least this much room (checked in
    // test/screens_smoke_test.dart, English and Arabic); smaller, the
    // till's product grid and tables stop being usable.
    await windowManager.setMinimumSize(const Size(1000, 680));
  }

  // A rare-but-real failure here (a locked db file, a full disk, a
  // corrupted database, a failed migration) used to propagate straight out
  // of main() unhandled - the app just failed to launch with no UI at all.
  // Now it's caught and shown as an actual error screen instead of a
  // silent crash.
  try {
    await AppDatabase.instance.init();
    await AppInfoService.initialize();

    // Ensure preferences table exists and load saved prefs
    final prefs = PreferencesService();
    await prefs.ensureTable();
    final savedPrefs = await _loadSavedPreferences(prefs);
    // Full screen by default (Settings > Appearance turns it off).
    await applyStartupWindow(prefs);
    // Through Cave's proxy where Google is blocked (saved from last time;
    // checked again once online).
    await ApiRoute.load(prefs);

    unawaited(ProductService(CloudSyncService()).warmUpCache());
    unawaited(BackupService().ensureScheduledAutoBackup(prefs));
    unawaited(RecoveryKeyService().ensureRecoveryKey(prefs));
    SyncScheduler(CloudSyncService()).start();
    // Restaurants: this till prints new orders in the kitchen when set to.
    if (await PrintStation.isEnabled()) PrintStation.instance.start();
    TrustedClock.instance.start();
    LicenseMaintenance().start();

    runApp(ProviderScope(overrides: savedPrefs, child: const PosApp()));
  } catch (e, st) {
    debugPrint('[main] startup failed: $e\n$st');
    runApp(_StartupErrorApp(error: e));
  }
}

/// Shown when the app can't even get past database initialization - the
/// one failure mode nothing else in the app can recover from or explain to
/// the user on its own.
class _StartupErrorApp extends StatelessWidget {
  const _StartupErrorApp({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: CaveTokens.gray50,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.error_outline,
                  size: 56,
                  color: CaveStatus.error,
                ),
                const SizedBox(height: 16),
                const Text(
                  "Couldn't open the local database",
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                const Text(
                  'The app data file may be locked by another program, the '
                  'disk may be full, or the file may be damaged. Try '
                  'restarting the app or the computer. If this keeps '
                  'happening, contact support with the details below.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                SelectableText(
                  '$error',
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12,
                    color: Colors.black54,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<List<Override>> _loadSavedPreferences(PreferencesService prefs) async {
  final overrides = <Override>[];

  final themeStr = await prefs.getString('theme_mode');
  if (themeStr != null) {
    // 'black' is the near-black theme: dark, plus the black flag.
    final mode = switch (themeStr) {
      'dark' || 'black' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.light,
    };
    overrides.add(themeModeProvider.overrideWith((ref) => mode));
    if (themeStr == 'black') {
      overrides.add(themeBlackProvider.overrideWith((ref) => true));
    }
  }

  // The platform's default dark theme as last fetched (what System means on a
  // dark device); refreshed in the background once the app is up.
  if (await PlatformTheme.load(prefs) == PlatformTheme.black) {
    overrides.add(platformDarkIsBlackProvider.overrideWith((ref) => true));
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
    final saved = Color(int.parse(colorHex));
    // The old default teals now mean the Cave default.
    final color =
        saved.toARGB32() == PosTheme.legacyDefaultSeedColor.toARGB32() ||
                saved.toARGB32() == PosTheme.legacyWebTealSeedColor.toARGB32()
            ? PosTheme.defaultSeedColor
            : saved;
    overrides.add(themeColorProvider.overrideWith((ref) => color));
  }

  return overrides;
}
