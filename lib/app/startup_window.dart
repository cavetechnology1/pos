import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:window_manager/window_manager.dart';

import 'package:cave_pos/core/services/preferences_service.dart';

/// Saved choice: open the till in full screen. On unless the owner turns it
/// off in Settings > Appearance.
const startFullScreenKey = 'start_fullscreen';

Future<bool> startsFullScreen(PreferencesService prefs) async =>
    await prefs.getBool(startFullScreenKey) ?? true;

/// Puts the main window in full screen when the owner wants it (desktop only).
/// Never stops the app from starting.
Future<void> applyStartupWindow(PreferencesService prefs) async {
  if (kIsWeb || !(Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
    return;
  }
  try {
    if (await startsFullScreen(prefs)) {
      await windowManager.setFullScreen(true);
    }
  } catch (_) {
    /* A window that cannot go full screen just stays as it is. */
  }
}
