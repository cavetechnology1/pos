import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/services/auth_service.dart';
import 'package:cave_pos/features/auth/login_screen.dart';

class _LocalAuth extends AuthService {
  String? mode;
  @override
  Future<bool> isFirstRunSetupRequired() async => true;
  @override
  Future<UserSession> completeFirstRunSetup({
    required String displayName,
    required String username,
    required String password,
    String? shopName,
    String signInMode = 'password',
    String? pin,
  }) async {
    mode = signInMode;
    return UserSession(
      id: 1,
      username: username,
      displayName: displayName,
      role: 'owner',
    );
  }
}

void main() {
  for (final language in ['en', 'ar']) {
    testWidgets(
      'local setup proceeds straight to retail without cloud prompt ($language)',
      (tester) async {
        PackageInfo.setMockInitialValues(
          appName: 'Cave POS',
          packageName: 'test.pos',
          version: 'test',
          buildNumber: '1',
          buildSignature: '',
        );
        tester.view.physicalSize = const Size(1100, 1200);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final auth = _LocalAuth();
        final t = AppLocalizations(Locale(language));
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authServiceProvider.overrideWithValue(auth),
              ownerRecoveryKeyProvider.overrideWith(
                (ref) async => 'SYNTHETIC-LOCAL-KEY',
              ),
            ],
            child: MaterialApp(
              locale: Locale(language),
              supportedLocales: supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              initialRoute: '/login',
              routes: {
                '/login': (_) => const LoginScreen(),
                '/': (_) => const Scaffold(body: Text('local-dashboard-ready')),
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(t.tr('localOpenMode')));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextFormField).at(0), 'Test owner');
        await tester.enterText(find.byType(TextFormField).at(1), 'Test retail');
        await tester.ensureVisible(find.text(t.tr('setupCreateAccount')));
        await tester.tap(find.text(t.tr('setupCreateAccount')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.text(t.tr('setupRecoveryKeySaved')));
        await tester.pumpAndSettle();
        expect(auth.mode, 'open');
        expect(find.text('local-dashboard-ready'), findsOneWidget);
        expect(find.text(t.tr('firstRunChoiceTitle')), findsNothing);
        expect(find.text(t.tr('firstRunCloud')), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
