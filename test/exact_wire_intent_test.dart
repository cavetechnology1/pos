import 'dart:io';
import 'package:cave_pos/core/services/exact_wire_intent.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Database db;
  setUp(() async {
    sqfliteFfiInit();
    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await db.execute(ExactWireIntentStore.schema);
  });
  tearDown(() async => db.close());
  test('Node and Dart hash the exact same UTF-8 bytes and numbers', () {
    const payload =
        '{"expectedActorUid":"actor","orderId":"o","amount":1.0,"note":"العربية ☃"}';
    expect(
      ExactWireIntentStore.fingerprint('order-payment', 'actor', payload),
      'a087128d201536b41bca0dfbdc75f0dd183763ef97dbaa00b32913d31ae29898',
    );
  });
  test(
    'legacy rows and missing identity stay held; frozen request survives retry',
    () async {
      const kind = 'order-payment';
      final request = {
        'orderId': 'order',
        'paymentId': 'stable-payment',
        'amount': 1.0,
        'expectedActorUid': 'actor',
      };
      Future<FrozenWireIntent> freeze({
        String actor = 'actor',
        String snapshot = 'before',
        Map<String, dynamic>? value,
      }) => db.transaction(
        (tx) => ExactWireIntentStore.freeze(
          tx,
          kind: kind,
          localId: 1,
          actor: actor,
          shop: 'shop',
          request: value ?? request,
          snapshot: snapshot,
        ),
      );
      await expectLater(freeze(), throwsStateError);
      await db.transaction(
        (tx) => ExactWireIntentStore.enrollNew(
          tx,
          kind: kind,
          localId: 1,
          actor: null,
          shop: 'shop',
        ),
      );
      await expectLater(freeze(), throwsStateError);
      await db.transaction(
        (tx) => ExactWireIntentStore.enrollNew(
          tx,
          kind: kind,
          localId: 1,
          actor: 'actor',
          shop: 'shop',
        ),
      );
      final initial = await freeze(), retry = await freeze();
      expect(retry.payload, initial.payload);
      expect(retry.fingerprint, initial.fingerprint);
      await expectLater(freeze(actor: 'other'), throwsStateError);
      await expectLater(freeze(snapshot: 'changed'), throwsStateError);
      await expectLater(
        freeze(value: {...request, 'amount': 2.0}),
        throwsStateError,
      );
      expect(ExactWireIntentStore.verifyResponse(initial, {}), false);
      expect(
        ExactWireIntentStore.verifyResponse(initial, {
          'intentReceipt': {
            'protocol': 'exact-wire-v2',
            'fingerprint': 'other',
          },
        }),
        false,
      );
      expect(
        ExactWireIntentStore.verifyResponse(initial, {
          'intentReceipt': {
            'protocol': 'exact-wire-v2',
            'fingerprint': initial.fingerprint,
          },
        }),
        true,
      );
    },
  );
  test('database rollback leaves no eligible operation', () async {
    await expectLater(
      db.transaction((tx) async {
        await ExactWireIntentStore.enrollNew(
          tx,
          kind: 'order-create',
          localId: 5,
          actor: 'actor',
          shop: 'shop',
        );
        throw StateError('rollback');
      }),
      throwsStateError,
    );
    expect(await db.query('exact_wire_intents'), isEmpty);
  });
  test('frozen bytes survive a real database close and reopen', () async {
    final dir = await Directory.systemTemp.createTemp('exact-wire-test-');
    final path = '${dir.path}/journal.db';
    final disk = await databaseFactoryFfi.openDatabase(path);
    try {
      await disk.execute(ExactWireIntentStore.schema);
      await disk.transaction(
        (tx) => ExactWireIntentStore.enrollNew(
          tx,
          kind: 'order-create',
          localId: 7,
          actor: 'actor',
          shop: 'shop',
        ),
      );
      final request = {
        'expectedActorUid': 'actor',
        'orderId': 'sale',
        'total': 1.0,
      };
      final first = await disk.transaction(
        (tx) => ExactWireIntentStore.freeze(
          tx,
          kind: 'order-create',
          localId: 7,
          actor: 'actor',
          shop: 'shop',
          request: request,
          snapshot: 'sale-snapshot',
        ),
      );
      await disk.close();
      final reopened = await databaseFactoryFfi.openDatabase(path);
      try {
        final retry = await reopened.transaction(
          (tx) => ExactWireIntentStore.freeze(
            tx,
            kind: 'order-create',
            localId: 7,
            actor: 'actor',
            shop: 'shop',
            request: request,
            snapshot: 'sale-snapshot',
          ),
        );
        expect(retry.payload, first.payload);
        expect(retry.fingerprint, first.fingerprint);
        expect((await reopened.query('exact_wire_intents')).length, 1);
      } finally {
        await reopened.close();
      }
    } finally {
      if (disk.isOpen) await disk.close();
      await dir.delete(recursive: true);
    }
  });
  test(
    'lost response replays committed payload and rejects changed local state',
    () async {
      await db.transaction(
        (tx) => ExactWireIntentStore.enrollNew(
          tx,
          kind: 'order-payment',
          localId: 9,
          actor: 'actor',
          shop: 'shop',
        ),
      );
      final initial = await db.transaction(
        (tx) => ExactWireIntentStore.freeze(
          tx,
          kind: 'order-payment',
          localId: 9,
          actor: 'actor',
          shop: 'shop',
          request: {
            'orderId': 'sale',
            'paymentId': 'p',
            'expectedActorUid': 'actor',
            'amount': 3.0,
          },
          snapshot: 'financial-state',
        ),
      );
      // A synthetic server commits once but its response is lost.
      final server = <String, String>{};
      server['p'] = initial.fingerprint;
      final retry = await db.transaction(
        (tx) => ExactWireIntentStore.loadFrozen(
          tx,
          kind: 'order-payment',
          localId: 9,
          actor: 'actor',
          shop: 'shop',
          snapshot: 'financial-state',
        ),
      );
      expect(retry.envelope, initial.envelope);
      expect(
        ExactWireIntentStore.verifyResponse(retry, {
          'intentReceipt': {
            'protocol': 'exact-wire-v2',
            'fingerprint': server['p'],
          },
        }),
        isTrue,
      );
      expect(server.length, 1);
      await expectLater(
        db.transaction(
          (tx) => ExactWireIntentStore.loadFrozen(
            tx,
            kind: 'order-payment',
            localId: 9,
            actor: 'other',
            shop: 'shop',
            snapshot: 'financial-state',
          ),
        ),
        throwsStateError,
      );
      await expectLater(
        db.transaction(
          (tx) => ExactWireIntentStore.loadFrozen(
            tx,
            kind: 'order-payment',
            localId: 9,
            actor: 'actor',
            shop: 'other',
            snapshot: 'financial-state',
          ),
        ),
        throwsStateError,
      );
      await expectLater(
        db.transaction(
          (tx) => ExactWireIntentStore.loadFrozen(
            tx,
            kind: 'order-payment',
            localId: 9,
            actor: 'actor',
            shop: 'shop',
            snapshot: 'changed',
          ),
        ),
        throwsStateError,
      );
    },
  );
}
