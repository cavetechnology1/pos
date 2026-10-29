import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:cave_pos/core/services/shop_lifecycle_journal.dart';
import 'package:cave_pos/core/utils/shop_lifecycle_error.dart';

void main() {
  final body = <String, dynamic>{
    'ownerId': 'owner',
    'shopData': {
      'translations': {
        'en': {'name': 'Synthetic'},
      },
    },
  };
  late Map<String, String> store;
  late String? uid;
  late int nonce;
  late List<Map<String, dynamic>> requests;
  Map<String, dynamic> receipt(Map<String, dynamic> request) => {
    'protocol': ShopLifecycleJournal.protocol,
    'action': request['action'],
    'requestId': request['requestId'],
    'actorUid': request['expectedActorUid'],
    if (request['action'] == 'create') ...{
      'id': 'server-shop',
      'shop': {'id': 'server-shop', 'ownerId': request['ownerId']},
    },
    if (request['action'] == 'delete') ...{
      'id': request['shopId'],
      'deleted': true,
    },
    if (request['action'] == 'setQuota') ...{
      'userId': request['userId'],
      'shopLimit': request['limit'],
      'quotaVersion': 1,
    },
  };
  ShopLifecycleJournal client({
    Future<Map<String, dynamic>> Function(Map<String, dynamic>)? call,
    Future<void> Function(String, String?)? write,
    Future<String?> Function(String)? read,
  }) => ShopLifecycleJournal(
    read: read ?? (key) async => store[key],
    write:
        write ??
        (key, value) async {
          if (value == null) {
            store.remove(key);
          } else {
            store[key] = value;
          }
        },
    actor: () async => uid,
    newRequestId: () => 'synthetic_request_${++nonce}',
    call: (data) async {
      requests.add(Map<String, dynamic>.from(data));
      return call == null ? receipt(data) : await call(data);
    },
  );
  setUp(() {
    store = {};
    uid = 'owner';
    nonce = 0;
    requests = [];
  });
  test(
    'unknown outcome survives restart with the exact request ID and immutable body',
    () async {
      await expectLater(
        client(
          call: (_) async => throw TimeoutException('synthetic'),
        ).perform('create', body),
        throwsA(isA<TimeoutException>()),
      );
      final original = requests.single;
      await client().perform('create', body);
      expect(requests.last['requestId'], original['requestId']);
      expect(requests.last['shopData'], original['shopData']);
      expect(store, isEmpty);
    },
  );
  test(
    'changed draft cannot allocate a second request after unknown outcome',
    () async {
      await expectLater(
        client(
          call: (_) async => throw TimeoutException('synthetic'),
        ).perform('create', body),
        throwsA(isA<TimeoutException>()),
      );
      await expectLater(
        client().perform('create', {
          ...body,
          'shopData': {
            'translations': {
              'en': {'name': 'Changed'},
            },
          },
        }),
        throwsStateError,
      );
      expect(requests, hasLength(1));
      expect(nonce, 1);
      expect(store, hasLength(1));
    },
  );
  test('pending original public draft is available after restart', () async {
    await expectLater(
      client(
        call: (_) async => throw StateError('unknown'),
      ).perform('create', body),
      throwsStateError,
    );
    expect(await client().pendingCreate(), body);
  });
  test('same payload concurrent clicks share a single request', () async {
    final gate = Completer<Map<String, dynamic>>();
    final c = client(call: (_) => gate.future);
    final one = c.perform('create', body), two = c.perform('create', body);
    await Future<void>.delayed(Duration.zero);
    expect(requests, hasLength(1));
    gate.complete(receipt(requests.single));
    expect(await one, await two);
    expect(nonce, 1);
  });
  test(
    'actor switch while loading the durable intent prevents calling the backend',
    () async {
      await expectLater(
        client(
          read: (key) async {
            uid = 'other';
            return store[key];
          },
        ).perform('create', body),
        throwsStateError,
      );
      expect(requests, isEmpty);
      expect(store, isEmpty);
    },
  );
  test(
    'actor switch after the reply retains the original intent and refuses receipt',
    () async {
      await expectLater(
        client(
          call: (r) async {
            uid = 'other';
            return receipt(r);
          },
        ).perform('create', body),
        throwsStateError,
      );
      expect(store, hasLength(1));
      uid = 'owner';
      await client().perform('create', body);
      expect(requests[0]['requestId'], requests[1]['requestId']);
    },
  );
  test('failed durable write prevents the mutation', () async {
    await expectLater(
      client(
        write: (_, __) async => throw StateError('storage'),
      ).perform('create', body),
      throwsStateError,
    );
    expect(requests, isEmpty);
  });
  for (final field in [
    'protocol',
    'action',
    'requestId',
    'actorUid',
    'id',
    'ownerId',
  ]) {
    test('malformed $field receipt keeps the intent', () async {
      await expectLater(
        client(
          call: (r) async {
            final out = receipt(r);
            if (field == 'ownerId') {
              out['shop'] = {'id': 'server-shop', 'ownerId': 'other'};
            } else {
              out[field] = 'wrong';
            }
            return out;
          },
        ).perform('create', body),
        throwsStateError,
      );
      expect(store, hasLength(1));
    });
  }
  test(
    'POS-style consumer retains intent until local link is acknowledged',
    () async {
      final c = client();
      final reply = await c.perform('create', body, completeOnSuccess: false);
      expect(store, hasLength(1));
      await client().perform('create', body, completeOnSuccess: false);
      expect(requests[0]['requestId'], requests[1]['requestId']);
      await c.complete('create', body, reply);
      expect(store, isEmpty);
    },
  );
  test('delete must confirm the requested shop and deletion result', () async {
    await expectLater(
      client(
        call: (r) async => {...receipt(r), 'deleted': false},
      ).perform('delete', {'shopId': 'old-shop'}),
      throwsStateError,
    );
    await client().perform('delete', {'shopId': 'old-shop'});
    expect(requests[0]['requestId'], requests[1]['requestId']);
  });
  test('quota receipt must confirm the exact configured limit', () async {
    await expectLater(
      client(
        call: (r) async => {...receipt(r), 'shopLimit': 99},
      ).perform('setQuota', {'userId': 'target', 'limit': 5}),
      throwsStateError,
    );
    await client().perform('setQuota', {'userId': 'target', 'limit': 5});
    expect(store, isEmpty);
  });
  test('missing identity neither loads nor mutates a journal', () async {
    uid = null;
    await expectLater(client().perform('create', body), throwsStateError);
    expect(store, isEmpty);
    expect(requests, isEmpty);
  });
  test('malformed stored request is not replaced by a new ID', () async {
    await expectLater(
      client(
        call: (_) async => throw StateError('unknown'),
      ).perform('create', body),
      throwsStateError,
    );
    final key = store.keys.single;
    store[key] = jsonEncode({
      ...jsonDecode(store[key]!) as Map,
      'requestId': 'short',
    });
    await expectLater(client().perform('create', body), throwsStateError);
    expect(nonce, 1);
  });
  test(
    'recovery messages exist in both languages without promising a new shop',
    () {
      for (final code in [
        'SHOP_LIMIT_REACHED',
        'SHOP_QUOTA_REVIEW_REQUIRED',
        'SHOP_CHANGED',
        'VERIFIED_OWNER_REQUIRED',
        'CLIENT_UPGRADE_REQUIRED',
        'CENTRAL_SIGN_IN_REQUIRED',
      ]) {
        expect(shopLifecycleError(code, arabic: false), isNot(code));
        expect(shopLifecycleError(code, arabic: true), isNot(code));
      }
    },
  );
  test(
    'only a terminal cancellation proof permits a changed draft and fresh ID',
    () async {
      final c = client(
        call: (r) async {
          if (r['action'] == 'cancelPending') {
            return {
              'protocol': ShopLifecycleJournal.protocol,
              'action': r['expectedAction'],
              'requestId': r['requestId'],
              'actorUid': r['expectedActorUid'],
              'operationStatus': 'cancelled',
            };
          }
          if (requests.where((r) => r['action'] == 'create').length == 1) {
            throw TimeoutException('unknown');
          }
          return receipt(r);
        },
      );
      await expectLater(
        c.perform('create', body),
        throwsA(isA<TimeoutException>()),
      );
      final first = requests.single['requestId'];
      expect(
        (await c.cancelPending('create', {
          'ownerId': 'owner',
        }))['operationStatus'],
        'cancelled',
      );
      expect(store, isEmpty);
      await c.perform('create', {
        ...body,
        'shopData': {
          'translations': {
            'en': {'name': 'Changed'},
          },
        },
      });
      expect(requests.last['requestId'], isNot(first));
    },
  );
  test(
    'absence or malformed cancellation never clears the pending request',
    () async {
      await expectLater(
        client(
          call: (_) async => throw StateError('unknown'),
        ).perform('create', body),
        throwsStateError,
      );
      await expectLater(
        client(
          call:
              (r) async => {
                'protocol': ShopLifecycleJournal.protocol,
                'action': 'create',
                'requestId': r['requestId'],
                'actorUid': 'owner',
                'operationStatus': 'absent',
              },
        ).cancelPending('create', {'ownerId': 'owner'}),
        throwsStateError,
      );
      expect(store, hasLength(1));
    },
  );
  test(
    'already completed cancellation response preserves creation for local acknowledgement',
    () async {
      await expectLater(
        client(
          call: (_) async => throw StateError('unknown'),
        ).perform('create', body),
        throwsStateError,
      );
      final c = client(
        call:
            (r) async => {
              ...receipt({...r, 'action': 'create', 'ownerId': 'owner'}),
              'operationStatus': 'completed',
            },
      );
      final out = await c.cancelPending('create', {'ownerId': 'owner'});
      expect(store, hasLength(1));
      await c.complete('create', body, out);
      expect(store, isEmpty);
    },
  );
  test(
    'lost cancellation reply retains the original durable operation',
    () async {
      await expectLater(
        client(
          call: (_) async => throw StateError('unknown'),
        ).perform('create', body),
        throwsStateError,
      );
      final original = store.values.single;
      await expectLater(
        client(
          call: (_) async => throw TimeoutException('cancel unknown'),
        ).cancelPending('create', {'ownerId': 'owner'}),
        throwsA(isA<TimeoutException>()),
      );
      expect(store.values.single, original);
    },
  );
  test(
    'unlimited quota response still requires an explicit limit and authority version',
    () async {
      await expectLater(
        client(
          call:
              (r) async => {
                'protocol': ShopLifecycleJournal.protocol,
                'action': 'setQuota',
                'requestId': r['requestId'],
                'actorUid': 'owner',
                'userId': 'target',
              },
        ).perform('setQuota', {'userId': 'target', 'limit': null}),
        throwsStateError,
      );
      expect(store, hasLength(1));
    },
  );
  test(
    'a delayed second cancellation cannot erase a newer pending request',
    () async {
      await expectLater(
        client(
          call: (_) async => throw StateError('unknown'),
        ).perform('create', body),
        throwsStateError,
      );
      final gates = [
        Completer<Map<String, dynamic>>(),
        Completer<Map<String, dynamic>>(),
      ];
      final cancelRequests = <Map<String, dynamic>>[];
      final c = client(
        call: (r) async {
          cancelRequests.add(r);
          return gates[cancelRequests.length - 1].future;
        },
      );
      final one = c.cancelPending('create', {'ownerId': 'owner'}),
          two = c.cancelPending('create', {'ownerId': 'owner'});
      await Future<void>.delayed(Duration.zero);
      Map<String, dynamic> cancelled(int i) => {
        'protocol': ShopLifecycleJournal.protocol,
        'action': 'create',
        'requestId': cancelRequests[i]['requestId'],
        'actorUid': 'owner',
        'operationStatus': 'cancelled',
      };
      gates[0].complete(cancelled(0));
      await one;
      final nextBody = {
        ...body,
        'shopData': {
          'translations': {
            'en': {'name': 'New'},
          },
        },
      };
      final next = await client().perform(
        'create',
        nextBody,
        completeOnSuccess: false,
      );
      gates[1].complete(cancelled(1));
      await two;
      expect(
        (jsonDecode(store.values.single) as Map)['requestId'],
        next['requestId'],
      );
      await client().complete('create', nextBody, next);
    },
  );
  test(
    'actor switch during durable clear restores the original intent',
    () async {
      await expectLater(
        client(
          write: (key, value) async {
            if (value == null) {
              store.remove(key);
              uid = 'other';
            } else {
              store[key] = value;
            }
          },
        ).perform('create', body),
        throwsStateError,
      );
      expect(store, hasLength(1));
      final id = requests.single['requestId'];
      uid = 'owner';
      await client().perform('create', body);
      expect(requests.last['requestId'], id);
    },
  );
}
