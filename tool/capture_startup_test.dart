// Capture real production widgets with bundled fonts, without shop data.
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cave_pos/app/startup.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final font in [
      ('Poppins', 'Poppins-Regular.ttf'),
      ('Poppins', 'Poppins-SemiBold.ttf'),
      ('Almarai', 'Almarai-Regular.ttf'),
      ('Almarai', 'Almarai-Bold.ttf'),
    ]) {
      await (FontLoader(font.$1)
        ..addFont(rootBundle.load('assets/fonts/${font.$2}'))).load();
    }
  });
  for (final language in ['en', 'ar']) {
    testWidgets('capture $language production splash', (tester) async {
      tester.view.physicalSize = const Size(642, 396);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: PosStartup(
            locale: Locale(language),
            initialize: () => Completer<Widget>().future,
          ),
        ),
      );
      await tester.pump();
      final context = tester.element(find.byType(PosStartupSplash));
      await tester.runAsync(
        () => precacheImage(
          const AssetImage('assets/images/cave_pos_logo.png'),
          context,
        ),
      );
      await tester.pump(const Duration(milliseconds: 350));
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final directory = Directory('build/startup-captures')
          ..createSync(recursive: true);
        await File(
          '${directory.path}/cave-pos-actual-splash-$language.png',
        ).writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
      expect(tester.takeException(), isNull);
    });
  }
}
