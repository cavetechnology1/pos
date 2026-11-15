import 'package:cave_pos/main.dart' as production;
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/services/secret_store.dart';
import 'package:cave_pos/qa/isolation.dart';
import 'package:cave_pos/qa_main.dart' show runQaTransactions;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('QA refuses production app identity before creating data', () async {
    await expectLater(createQaRoot('technology.cave.pos'), throwsStateError);
    if (!qaBuild) await expectLater(createQaRoot(qaBundleId), throwsStateError);
  });
  if (!qaBuild) return;
  test('production entrypoint rejects QA flags before startup', () async {
    await expectLater(production.main(), throwsStateError);
  });
  test('QA blocks HTTP client creation', () {
    expect(
      () =>
          HttpOverrides.runWithHttpOverrides(() => HttpClient(), QaNoNetwork()),
      throwsStateError,
    );
  });
  test('QA synthetic sale and manual return preserve stock', () async {
    final root = await createQaRoot(qaBundleId);
    final old = PathProviderPlatform.instance;
    PathProviderPlatform.instance = QaPaths(root.path);
    addTearDown(() async {
      await AppDatabase.instance.close();
      PathProviderPlatform.instance = old;
      await root.delete(recursive: true);
    });
    await AppDatabase.instance.init();
    final store = SecretStore();
    await store.set('qa-isolation-fixture', 'synthetic');
    expect(await store.get('qa-isolation-fixture'), 'synthetic');
    expect(await AppDatabase.instance.databasePath, startsWith(root.path));
    expect(await runQaTransactions(root), startsWith('PASS:'));
    expect(await File('${root.path}/qa-result.json').exists(), isTrue);
  });
}
