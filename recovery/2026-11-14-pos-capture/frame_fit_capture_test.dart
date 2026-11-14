// Frames for the "Make your first sale" tutorial video: the till through one sale, from an
// empty cart to the receipt, at 1920x1080. Not part of the test suite:
//
//   SCREENS_OUT=/dir IMAGES=/dir-with-cafe flutter test tool_screens/tutorial_first_sale_test.dart
//   (TUTORIAL_LANG=ar for Arabic names and layout)

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/services/print_service.dart';
import 'package:cave_pos/features/sales/pos_screen.dart';

import 'tutorial_harness.dart';

/// No printer in a test: pretend the receipt printed.
class _Printer extends PrintService {
  @override
  Future<bool> printReceipt({
    required sale,
    required items,
    required shop,
    tenders = const [],
    String? customerName,
    receiptSettings,
    receiptTexts,
    String? preferredPrinterName,
  }) async => true;
}

void main() {
  final kit = TutorialKit()..install();
  final arabic = kit.arabic;

  desktopTest('till: one sale from start to receipt', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(double.parse(Platform.environment['FRAME_WIDTH'] ?? '1334'), double.parse(Platform.environment['FRAME_HEIGHT'] ?? '721'));
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...kit.shopOverrides(),
          if (Platform.environment['FRAME_OFFLINE'] == '1') isOnlineProvider.overrideWith((_) => Stream.value(false)),
          printServiceProvider.overrideWithValue(_Printer()),
        ],
        child: kit.app(key, const PosScreen()),
      ),
    );
    await kit.settle(tester, 20);
    await kit.shot(tester, key, 'sale-0');
    if (Platform.environment['FRAME_ONLY_EMPTY'] == '1') { await tester.pumpWidget(const SizedBox()); return; }

    Future<void> tapText(String en, String ar) async {
      await tester.ensureVisible(find.text(arabic ? ar : en).first);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text(arabic ? ar : en).first);
      await tester.pump(const Duration(milliseconds: 300));
      await kit.settle(tester, 4);
    }

    // 1. A product is tapped.
    await tapText('Butter Croissant', 'كرواسون بالزبدة');
    await kit.shot(tester, key, 'sale-1');

    // 1. ... or a barcode is typed in the search box (F2 jumps there) and Enter is pressed.
    await tester.sendKeyEvent(LogicalKeyboardKey.f2);
    await kit.settle(tester, 3);
    await tester.enterText(find.byType(TextField).first, '1003');
    await kit.settle(tester, 3);
    await kit.shot(tester, key, 'sale-search');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await kit.settle(tester, 6);
    await kit.shot(tester, key, 'sale-2');

    // 2. The cart: plus on the croissant.
    await tester.tap(find.byIcon(Icons.add_circle).first);
    await kit.settle(tester, 4);
    await kit.shot(tester, key, 'sale-qty');

    // 3. The payment method list.
    await tester.tap(find.text(arabic ? 'نقد' : 'Cash').first);
    await kit.settle(tester, 6);
    await kit.shot(tester, key, 'sale-method');
    await tester.tap(find.text(arabic ? 'نقد' : 'Cash').last);
    await kit.settle(tester, 4);

    // 4. Checkout, and the amount received.
    await tester.tap(find.text(arabic ? 'إتمام البيع' : 'Checkout').first);
    await kit.settle(tester, 10);
    await kit.shot(tester, key, 'sale-checkout-0');
    await tester.enterText(
      find
          .descendant(of: find.byType(Dialog), matching: find.byType(TextField))
          .first,
      '10.00',
    );
    await kit.settle(tester, 6);
    await kit.shot(tester, key, 'sale-checkout');

    // 5. Confirm: the sale is saved, the cart is empty, "Order completed!".
    await tester.tap(find.text(arabic ? 'تأكيد' : 'Confirm').first);
    await kit.settle(tester, 20);
    await kit.shot(tester, key, 'sale-done');
    await tester.pumpWidget(const SizedBox());
  });
}
