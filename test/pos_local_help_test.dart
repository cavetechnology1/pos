import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:cave_pos/app/desktop_workspace.dart';
import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/services/help_service.dart';
import 'package:cave_pos/core/services/preferences_service.dart';
import 'package:cave_pos/features/help/help_center_screen.dart';

class HelpPaths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  HelpPaths(this.root);
  final String root;
  @override
  Future<String?> getApplicationSupportPath() async => root;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temp;
  late PathProviderPlatform oldPaths;
  setUp(() async {
    temp = await Directory.systemTemp.createTemp('fictional-pos-local-help-');
    oldPaths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = HelpPaths(temp.path);
    await AppDatabase.instance.init();
    await PreferencesService().ensureTable();
  });
  tearDown(() async {
    await AppDatabase.instance.close();
    PathProviderPlatform.instance = oldPaths;
    await temp.delete(recursive: true);
  });
  test(
    'product guides ignore but preserve retired cache and never refresh remotely',
    () async {
      final prefs = PreferencesService();
      final retired = jsonEncode([
        {
          'slug': 'retired-shop-builder',
          'title': 'Old online shop',
          'category': 'online-shop',
          'steps': [],
        },
      ]);
      await prefs.setString('help_articles_cache', retired);
      var network = 0;
      final service = HelpService(
        prefs: prefs,
        client: MockClient((_) async {
          network++;
          throw const SocketException('No request allowed');
        }),
      );
      final articles = await service.local();
      expect(articles, hasLength(11));
      expect(
        articles.map((article) => article.slug),
        containsAll([
          'pos-local-setup',
          'pos-local-sales',
          'pos-local-stock',
          'pos-local-returns',
          'pos-local-dues',
          'pos-local-receipts',
          'pos-local-backups',
          'pos-local-employees',
          'pos-manual-whish',
          'pos-optional-cloud',
        ]),
      );
      expect(
        articles.map((article) => article.slug),
        isNot(contains('retired-shop-builder')),
      );
      expect(await service.refresh(), isNull);
      expect(network, 0);
      expect(await prefs.getString('help_articles_cache'), retired);
      await prefs.setString('help_articles_cache', 'retired malformed bytes');
      expect(await service.local(), hasLength(11));
      expect(
        await prefs.getString('help_articles_cache'),
        'retired malformed bytes',
      );
      for (final article in articles) {
        expect(article.titleAr, isNotEmpty);
        expect(article.summaryAr, isNotEmpty);
        expect(article.steps, isNotEmpty);
        for (final step in article.steps) {
          expect(step.textAr, isNotEmpty);
          expect(step.imageUrl, isNull);
          expect(step.imageUrlAr, isNull);
        }
      }
      expect(
        helpArticleMatches(
          articles.singleWhere((a) => a.slug == 'pos-manual-whish'),
          'manual Whish',
        ),
        true,
      );
      expect(
        helpArticleMatches(
          articles.singleWhere((a) => a.slug == 'pos-local-backups'),
          'النسخ الاحتياطي',
        ),
        true,
      );
    },
  );
  for (final locale in ['en', 'ar']) {
    testWidgets(
      'local $locale Help shows bundled guide/dialog without old Shop links or provider reads',
      (tester) async {
        var legacy = 0, support = 0;
        final container = ProviderContainer(
          overrides: [
            cloudSyncServiceProvider.overrideWith((_) {
              legacy++;
              throw StateError('No legacy provider');
            }),
            supportContactProvider.overrideWith((_) {
              support++;
              throw StateError('No retired support query');
            }),
          ],
        );
        container.read(currentUserProvider.notifier).state = const UserSession(
          id: 1,
          username: 'fake',
          displayName: 'Cashier',
          role: 'cashier',
        );
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox.shrink());
          container.dispose();
        });
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              locale: Locale(locale),
              supportedLocales: const [Locale('en'), Locale('ar')],
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: Scaffold(
                body: WorkspaceScope(
                  navigate: (_) {},
                  child: const HelpCenterScreen(),
                ),
              ),
            ),
          ),
        );
        for (
          var i = 0;
          i < 30 &&
              find.byType(CircularProgressIndicator).evaluate().isNotEmpty;
          i++
        ) {
          await tester.runAsync(
            () async => Future<void>.delayed(const Duration(milliseconds: 5)),
          );
          await tester.pump();
        }
        final t = AppLocalizations.of(
          tester.element(find.byType(HelpCenterScreen)),
        );
        expect(find.text(t.tr('helpCenterLocalDescription')), findsOneWidget);
        expect(find.text(t.tr('helpCenterOnline')), findsNothing);
        expect(find.text(t.tr('helpCenterDescription')), findsNothing);
        final title =
            locale == 'ar'
                ? 'البدء بنقطة مبيع كهف المجانية دون اتصال'
                : 'Start with free offline POS';
        await tester.tap(find.text(title));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text(t.tr('helpCenterOpenOnline')), findsNothing);
        expect(legacy, 0);
        expect(support, 0);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
