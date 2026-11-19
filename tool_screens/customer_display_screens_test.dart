// Renders the customer display (idle, selling, paying, thank-you) to PNGs
// for the website, the help article and a visual review. Not part of the suite:
//
//   SCREENS_OUT=/some/dir IMAGES=/dir/with/cafe flutter test tool_screens/customer_display_screens_test.dart
//   (IMAGES: a folder holding cafe/*.jpg for the product pictures)
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cave_pos/features/customer_display/display_models.dart';
import 'package:cave_pos/features/customer_display/ui/customer_display_host.dart';
import 'package:cave_pos/features/customer_display/ui/customer_display_screen.dart';

Future<void> _loadFonts() async {
  Future<void> family(String name, List<String> files) async {
    final loader = FontLoader(name);
    for (final f in files) {
      loader.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
    }
    await loader.load();
  }

  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ??
      '/opt/homebrew/Caskroom/flutter/3.29.3/flutter';
  await family('MaterialIcons', [
    '$flutterRoot/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ]);
  for (final name in ['IBMPlexSans', 'IBMPlexSansArabic']) {
    await family(name, [for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) 'assets/fonts/$name-$weight.ttf']);
  }
  await family('Poppins', [
    'assets/fonts/Poppins-Light.ttf',
    'assets/fonts/Poppins-Regular.ttf',
    'assets/fonts/Poppins-Medium.ttf',
    'assets/fonts/Poppins-SemiBold.ttf',
    'assets/fonts/Poppins-Bold.ttf',
  ]);
  await family('Almarai', [
    'assets/fonts/Almarai-Light.ttf',
    'assets/fonts/Almarai-Regular.ttf',
    'assets/fonts/Almarai-Bold.ttf',
  ]);
  await family('Hero', ['assets/fonts/Hero.otf']);
}

void main() {
  final out = Platform.environment['SCREENS_OUT'] ?? Directory.systemTemp.path;
  final images = Platform.environment['IMAGES'];
  String? pic(String name) => images == null ? null : '$images/cafe/$name.jpg';

  DisplaySnapshot selling(bool ar) {
    final lines = [
      DisplayLine(
        name: ar ? 'كرواسون بالزبدة' : 'Butter Croissant',
        qtyText: '2',
        unitText: r'$2.50',
        totalText: r'$5.00',
        imagePath: pic('croissant'),
      ),
      DisplayLine(
        name: ar ? 'كابتشينو' : 'Cappuccino',
        qtyText: '1',
        unitText: r'$3.50',
        totalText: r'$3.50',
        imagePath: pic('flat-white'),
      ),
      DisplayLine(
        name: ar ? 'آيس لاتيه بالكراميل' : 'Caramel Iced Latte',
        qtyText: '1',
        unitText: r'$4.50',
        totalText: r'$4.50',
        imagePath: pic('iced-latte'),
        note: ar ? 'بدون سكر' : 'No sugar',
      ),
      DisplayLine(
        name: ar ? 'سينامون رول' : 'Cinnamon Roll',
        qtyText: '1',
        unitText: r'$3.00',
        totalText: r'$2.00',
        imagePath: pic('cinnamon-roll'),
        discountText: r'-$1.00',
      ),
    ];
    return DisplaySnapshot(
      stage: DisplayStage.selling,
      lines: lines,
      changedIndex: 3,
      itemCount: 5,
      subtotalText: r'$16.00',
      discountText: r'-$1.00',
      taxText: r'$0.75',
      totalText: r'$15.75',
    );
  }

  final snapshots = <String, DisplaySnapshot Function(bool)>{
    'selling': selling,
    'paying':
        (ar) => DisplaySnapshot(
          stage: DisplayStage.paying,
          lines: selling(ar).lines,
          totalText: r'$15.75',
          payment: DisplayPayment.cash,
          tenderedText: r'$20.00',
          changeText: r'$4.25',
        ),
    'thanks':
        (ar) => const DisplaySnapshot(
          stage: DisplayStage.thanks,
          changeText: r'$4.25',
          receiptNumber: 'INV-2026-00042',
          pointsText: '4/10',
          reviewUrl: 'https://shops.cave.technology/review/sample',
        ),
    'idle': (ar) => DisplaySnapshot.idle,
  };

  setUpAll(_loadFonts);

  for (final lang in ['en', 'ar']) {
    for (final theme in ['light', 'dark', 'black']) {
      for (final stage in snapshots.keys) {
        testWidgets('display $stage $lang $theme', (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(1440, 900);
          addTearDown(tester.view.reset);
          final config = DisplayConfig(
            language: lang,
            theme: theme,
            shopName: 'Corner Shop',
            shopNameAr: 'متجر الزاوية',
            welcomeEn: 'Fresh bread every morning',
            welcomeAr: 'خبز طازج كل صباح',
            shopUrl: 'https://shops.cave.technology/shops/sample',
          );
          final key = GlobalKey();
          await tester.pumpWidget(
            RepaintBoundary(
              key: key,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: customerDisplayTheme(config),
                home: CustomerDisplayScreen(
                  config: config,
                  snapshot: snapshots[stage]!(lang == 'ar'),
                ),
              ),
            ),
          );
          for (var i = 0; i < 12; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 40)),
            );
            await tester.pump(const Duration(milliseconds: 120));
          }
          expect(tester.takeException(), isNull);
          final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          await tester.runAsync(() async {
            final image = await boundary.toImage(pixelRatio: 1);
            final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
            File('$out/display-$stage-$lang-$theme.png').writeAsBytesSync(bytes!.buffer.asUint8List());
            image.dispose();
          });
          await tester.pumpWidget(const SizedBox());
        });
      }
    }
  }
}
