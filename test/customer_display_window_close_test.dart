import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:cave_pos/features/customer_display/customer_display_window_close.dart';

void main() {
  test(
    'stray kiosk/preview notification does not issue another close',
    () async {
      final calls = <String>[];
      final closer = CustomerDisplayWindowCloser(
        setPreventClose: (v) async => calls.add('guard:$v'),
        closeChild: () async => calls.add('close'),
      );
      await closer.request();
      expect(calls, isEmpty);
    },
  );
  test(
    'till releases child guard then closes exactly once across duplicates',
    () async {
      final calls = <String>[];
      final gate = Completer<void>();
      final closer = CustomerDisplayWindowCloser(
        setPreventClose: (v) async {
          calls.add('guard:$v');
          await gate.future;
        },
        closeChild: () async => calls.add('close'),
      );
      final first = closer.request(fromTill: true);
      final second = closer.request(fromTill: true);
      expect(identical(first, second), isTrue);
      gate.complete();
      await Future.wait([first, second]);
      await closer.request(fromTill: true);
      expect(calls, ['guard:false', 'close']);
    },
  );
  test(
    'child close failure restores guard and allows authorized retry',
    () async {
      final calls = <String>[];
      var fail = true;
      final closer = CustomerDisplayWindowCloser(
        setPreventClose: (v) async => calls.add('guard:$v'),
        closeChild: () async {
          calls.add('close');
          if (fail) throw StateError('fake');
        },
      );
      await expectLater(closer.request(fromTill: true), throwsStateError);
      fail = false;
      await closer.request(fromTill: true);
      expect(calls, [
        'guard:false',
        'close',
        'guard:true',
        'guard:false',
        'close',
      ]);
    },
  );
  test(
    'customer child source uses no application destroy and no recursive close listener',
    () {
      final source =
          File(
            'lib/features/customer_display/customer_display_window_app.dart',
          ).readAsStringSync();
      expect(source, isNot(contains('windowManager.destroy')));
      expect(source, contains('closeChild: windowManager.close'));
      expect(source, isNot(contains('void onWindowClose')));
      expect(source, contains('await windowManager.setPreventClose(true)'));
    },
  );
}
