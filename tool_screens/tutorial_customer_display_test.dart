// ignore_for_file: invalid_use_of_visible_for_testing_member
// Frames for the customer display tutorial video: the till (cart growing item by
// item), the customer display (idle, selling, paying, thank you) and the
// Settings > Customer display page, all at 1920x1080 (the settings page is
// taller, for the video to scroll). Not part of the test suite:
//
//   SCREENS_OUT=/dir IMAGES=/dir-with-cafe flutter test tool_screens/tutorial_customer_display_test.dart
//   (LANG=ar for Arabic names and layout)

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cave_pos/features/sales/pos_screen.dart';
import 'package:cave_pos/features/customer_display/display_models.dart';
import 'package:cave_pos/features/customer_display/customer_display_service.dart';
import 'package:cave_pos/features/customer_display/ui/customer_display_host.dart';
import 'package:cave_pos/features/customer_display/ui/customer_display_screen.dart';
import 'package:cave_pos/features/settings/settings_screen.dart';

import 'tutorial_harness.dart';

void main() {
  final kit = TutorialKit()..install();
  final arabic = kit.arabic;
  final lang = kit.lang;
  final images = kit.images;
  String? pic(String name) => kit.pic(name);

  desktopTest('till: the cart grows item by item', (tester) async {
    tester.view.devicePixelRatio = 4 / 3;
    tester.view.physicalSize = const Size(1920, 1080);
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(
      ProviderScope(
        overrides: kit.shopOverrides(),
        child: kit.app(key, const PosScreen()),
      ),
    );
    await kit.settle(tester, 20);
    await kit.shot(tester, key, 'till-0');
    Future<void> add(String en, String ar, String name) async {
      await tester.tap(find.text(arabic ? ar : en).first);
      await tester.pump(const Duration(milliseconds: 300));
      await kit.settle(tester, 4);
      await kit.shot(tester, key, name);
    }

    await add('Butter Croissant', 'كرواسون بالزبدة', 'till-1a');
    await tester.tap(
      find.text(arabic ? 'كرواسون بالزبدة' : 'Butter Croissant').first,
    );
    await kit.settle(tester, 3);
    await kit.shot(tester, key, 'till-1');
    await add('Cappuccino', 'كابتشينو', 'till-2');
    await add('Caramel Iced Latte', 'آيس لاتيه بالكراميل', 'till-3');
    await add('Cinnamon Roll', 'سينامون رول', 'till-4');
    await tester.tap(find.text(arabic ? 'الدفع' : 'Checkout').first);
    await kit.settle(tester, 10);
    // The customer hands over $20: the display shows the change as it is typed.
    await tester.enterText(
      find
          .descendant(of: find.byType(Dialog), matching: find.byType(TextField))
          .first,
      '20.00',
    );
    await kit.settle(tester, 6);
    await kit.shot(tester, key, 'till-checkout');
    await tester.pumpWidget(const SizedBox());
  });

  desktopTest('settings: customer display page', (tester) async {
    tester.view.devicePixelRatio = 4 / 3;
    tester.view.physicalSize = const Size(1920, 1700);
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(
      ProviderScope(
        overrides: kit.shopOverrides(),
        child: kit.app(
          key,
          const SettingsScreen(initialPage: 'customerDisplay'),
        ),
      ),
    );
    await kit.settle(tester, 20);
    await kit.shot(tester, key, 'settings-off');
    final toggle = find.byType(SwitchListTile).first;
    await tester.tap(toggle);
    await kit.settle(tester, 10);
    // As it looks on a computer with a second monitor connected.
    CustomerDisplayService.instance.monitorName = 'LG UltraFine (1920x1080)';
    CustomerDisplayService.instance.status.value = DisplayStatus.showing;
    await kit.settle(tester, 6);
    await kit.shot(tester, key, 'settings-on');
    await tester.pumpWidget(const SizedBox());
  });

  DisplayLine line(
    String en,
    String ar,
    String qty,
    String unit,
    String total,
    String image, {
    String? note,
    String? noteAr,
  }) => DisplayLine(
    name: arabic ? ar : en,
    qtyText: qty,
    unitText: unit,
    totalText: total,
    imagePath: pic(image),
    note: arabic ? noteAr : note,
  );
  final lines = [
    line(
      'Butter Croissant',
      'كرواسون بالزبدة',
      '2',
      r'$2.50',
      r'$5.00',
      'croissant',
    ),
    line('Cappuccino', 'كابتشينو', '1', r'$3.50', r'$3.50', 'flat-white'),
    line(
      'Caramel Iced Latte',
      'آيس لاتيه بالكراميل',
      '1',
      r'$4.50',
      r'$4.50',
      'iced-latte',
      note: 'No sugar',
      noteAr: 'بدون سكر',
    ),
    line(
      'Cinnamon Roll',
      'سينامون رول',
      '1',
      r'$3.00',
      r'$3.00',
      'cinnamon-roll',
    ),
  ];
  final totals = [r'$5.00', r'$8.50', r'$13.00', r'$16.00'];
  final counts = [2, 3, 4, 5];

  final displayShots = <String, DisplaySnapshot>{
    'display-idle': DisplaySnapshot.idle,
    for (var n = 1; n <= 4; n++)
      'display-sell-$n': DisplaySnapshot(
        stage: DisplayStage.selling,
        lines: lines.sublist(0, n),
        changedIndex: n - 1,
        itemCount: counts[n - 1],
        subtotalText: totals[n - 1],
        totalText: totals[n - 1],
      ),
    'display-paying': DisplaySnapshot(
      stage: DisplayStage.paying,
      lines: lines,
      totalText: r'$16.00',
      payment: DisplayPayment.cash,
      tenderedText: r'$20.00',
      changeText: r'$4.00',
    ),
    'display-thanks': const DisplaySnapshot(
      stage: DisplayStage.thanks,
      changeText: r'$4.00',
      receiptNumber: 'INV-2026-00042',
      pointsText: '4/10',
      reviewUrl: 'https://shops.cave.technology/review/sample',
    ),
  };
  for (final entry in displayShots.entries) {
    desktopTest('display ${entry.key}', (tester) async {
      tester.view.devicePixelRatio = 4 / 3;
      tester.view.physicalSize = const Size(1920, 1080);
      addTearDown(tester.view.reset);
      final config = DisplayConfig(
        language: lang,
        theme: 'light',
        shopName: 'Corner Shop',
        shopNameAr: 'متجر الزاوية',
        logoPath: images == null ? null : '$images/cafe/logo.jpg',
        welcomeEn: 'Fresh bread and coffee, every morning',
        welcomeAr: 'خبز وقهوة طازجة كل صباح',
        shopUrl: 'https://shops.cave.technology/shops/corner-shop',
      );
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: customerDisplayTheme(config),
            home: CustomerDisplayScreen(config: config, snapshot: entry.value),
          ),
        ),
      );
      await kit.settle(tester, 12);
      await kit.shot(tester, key, entry.key);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
