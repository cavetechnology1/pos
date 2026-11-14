import 'package:cave_pos/app/router.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/features/shared/registration_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final locale in [const Locale('en'), const Locale('ar')]) {
    testWidgets(
      'registration uses Accounts entry when central mode is enabled: $locale',
      (tester) async {
        RouteSettings? destination;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              currentUserProvider.overrideWith(
                (_) => const UserSession(
                  id: 1,
                  username: 'synthetic',
                  displayName: 'Synthetic',
                  role: 'owner',
                ),
              ),
              localCapacityProvider.overrideWith(
                (_) async => {'products': 100},
              ),
            ],
            child: MaterialApp(
              locale: locale,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: supportedLocales,
              onGenerateRoute: (settings) {
                destination = settings;
                return MaterialPageRoute<void>(
                  settings: settings,
                  builder:
                      (_) => const Scaffold(
                        body: Text('Synthetic account destination'),
                      ),
                );
              },
              home: const Scaffold(body: RegistrationCard()),
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (CloudSyncService.useCentralAccounts) {
          await tester.tap(find.byType(FilledButton));
          await tester.pumpAndSettle();
          expect(destination?.name, Routes.settings);
          expect(destination?.arguments, 'account');
          expect(find.text('Synthetic account destination'), findsOneWidget);
        } else {
          // Do not invoke the retained legacy browser path during this test.
          expect(find.byType(FilledButton), findsOneWidget);
          expect(destination, isNull);
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
