import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'package:cave_pos/app/startup_window.dart';
import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/services/preferences_service.dart';

class _Paths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  _Paths(this.path);
  final String path;
  @override
  Future<String?> getApplicationSupportPath() async => path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late PreferencesService prefs;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('cave_startup_window_');
    PathProviderPlatform.instance = _Paths(root.path);
    await AppDatabase.instance.init();
    prefs = PreferencesService();
    await prefs.ensureTable();
  });

  tearDown(() async {
    await AppDatabase.instance.close();
    await root.delete(recursive: true);
  });

  test('the till opens in full screen unless the owner turned it off', () async {
    expect(await startsFullScreen(prefs), isTrue, reason: 'on by default');
    await prefs.setBool(startFullScreenKey, false);
    expect(await startsFullScreen(prefs), isFalse);
    await prefs.setBool(startFullScreenKey, true);
    expect(await startsFullScreen(prefs), isTrue);
  });

  test('a window that cannot change never stops the app starting', () async {
    // No window plugin in a test: this must still return normally.
    await applyStartupWindow(prefs);
  });
}
