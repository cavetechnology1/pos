import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:cave_pos/core/cloud/plan_record.dart';
import 'package:cave_pos/core/cloud/pos_backend_client.dart';
import 'package:cave_pos/core/cloud/pos_cloud_api.dart';
import 'package:cave_pos/core/cloud/pos_plan_service.dart';

/// Records signed by Cave Cloud's real signer (see the fixture's note).
final fixture =
    jsonDecode(
          File(
            'test/fixtures/cloud_plan_record_fixture.json',
          ).readAsStringSync(),
        )
        as Map<String, dynamic>;
final storeId = fixture['storeId'] as String;
final t0 = DateTime.fromMillisecondsSinceEpoch(
  fixture['issuedAt'] as int,
  isUtc: true,
);
const day = Duration(days: 1);

PlanRecordVerifier verifier() =>
    PlanRecordVerifier.fromKeysJson(jsonEncode(fixture['keys']));

class FakeSession implements PosSessionSource {
  int calls = 0;
  final refreshes = <bool>[];
  @override
  Future<String> idToken({bool refresh = false}) async {
    calls++;
    refreshes.add(refresh);
    return 'id-token-$calls';
  }
}

/// The POS backend's plan check-in answering [token].
PosCloudApi apiAnswering(String? Function() token, {bool stale = false}) =>
    PosCloudApi(
      PosBackendClient(
        origin: Uri.parse('https://pos.example.test'),
        session: FakeSession(),
        client: MockClient((req) async {
          expect(req.headers['X-Cave-Request'], '1');
          expect(req.url.path, '/api/v1/stores/$storeId/plan');
          return http.Response(
            jsonEncode({'token': token(), 'stale': stale}),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      ),
    );

void main() {
  group('signed plan record', () {
    test('a Cave Cloud record verifies for its own store', () async {
      final r = await verifier().verify(
        fixture['pro'] as String,
        storeId: storeId,
        now: t0,
      );
      expect(r.plan, 'pos-pro');
      expect(r.planNameAr, 'الاحترافي');
      expect(r.features, contains('ANALYTICS'));
      expect(r.limits['staff'], 5);
      expect(r.offlineUntil, t0.add(day * 14));
      expect(r.usableUntil, t0.add(day * 14));
    });

    test(
      'tampering, another store, unknown keys and a clock set back are refused',
      () async {
        final token = fixture['pro'] as String;
        final [body, sig] = token.split('.');
        final raw = utf8.decode(
          base64Url.decode(body.padRight((body.length + 3) ~/ 4 * 4, '=')),
        );
        final forged =
            '${base64Url.encode(utf8.encode(raw.replaceFirst('"staff":5', '"staff":50'))).replaceAll('=', '')}.$sig';
        await expectLater(
          verifier().verify(forged, storeId: storeId, now: t0),
          throwsA(
            isA<PlanRecordException>().having(
              (e) => e.code,
              'code',
              'bad_signature',
            ),
          ),
        );
        await expectLater(
          verifier().verify(token, storeId: 'stSomeoneElse00001', now: t0),
          throwsA(
            isA<PlanRecordException>().having(
              (e) => e.code,
              'code',
              'wrong_record',
            ),
          ),
        );
        await expectLater(
          PlanRecordVerifier(const {}).verify(token, storeId: storeId, now: t0),
          throwsA(
            isA<PlanRecordException>().having(
              (e) => e.code,
              'code',
              'unknown_key',
            ),
          ),
        );
        await expectLater(
          verifier().verify(token, storeId: storeId, now: t0.subtract(day)),
          throwsA(
            isA<PlanRecordException>().having(
              (e) => e.code,
              'code',
              'clock_behind',
            ),
          ),
        );
        expect(
          () => verifier().verify('not-a-token', storeId: storeId, now: t0),
          throwsA(isA<PlanRecordException>()),
        );
      },
    );

    test('the shipped key file is valid and holds no test key', () {
      final keys =
          File('assets/cave-registry/entitlement-keys.json').readAsStringSync();
      final v = PlanRecordVerifier.fromKeysJson(keys);
      expect(keys.contains('fixture-1'), isFalse);
      expect(v, isNotNull);
    });
  });

  group('plan access', () {
    late PlanRecord pro, free;
    setUpAll(() async {
      pro = await verifier().verify(
        fixture['pro'] as String,
        storeId: storeId,
        now: t0,
      );
      free = await verifier().verify(
        fixture['free'] as String,
        storeId: storeId,
        now: t0,
      );
    });

    test('paid tools inside the offline window, then check in, then ended', () {
      final active = PlanAccess.of(pro, t0.add(day * 13));
      expect(active.state, PlanAccessState.active);
      expect(active.hasFeature('PROFIT_REPORTS'), isTrue);
      expect(active.staff, 5);

      final offline = PlanAccess.of(pro, t0.add(day * 15));
      expect(offline.state, PlanAccessState.checkInNeeded);
      expect(offline.hasFeature('PROFIT_REPORTS'), isFalse);
      expect(offline.staff, PlanAccess.freeStaff);

      expect(PlanAccess.of(pro, t0.add(day * 40)).state, PlanAccessState.ended);
    });

    test('Free record and no record: no paid tools, the Free staff number', () {
      expect(PlanAccess.of(free, t0).paid, isFalse);
      expect(PlanAccess.of(free, t0).staff, 2);
      expect(PlanAccess.of(null, t0).hasFeature('ANALYTICS'), isFalse);
      expect(PlanAccess.of(null, t0).staff, 2);
    });

    test('the plan clock never runs behind the newest time already seen', () {
      final seen = t0.add(day * 20).millisecondsSinceEpoch;
      expect(planClock(t0, seen), t0.add(day * 20));
      expect(planClock(t0.add(day * 21), seen), t0.add(day * 21));
    });
  });

  group('PosPlanService', () {
    PosPlanService service(
      MemoryPlanStorage storage,
      DateTime Function() clock,
    ) => PosPlanService(
      storage: storage,
      verifier: Future.value(verifier()),
      clock: clock,
    );

    test(
      'link, check in, keep across restarts; staff allowance follows the plan',
      () async {
        var now = t0;
        final storage = MemoryPlanStorage();
        final s = service(storage, () => now);
        await s.load();
        expect(s.access.state, PlanAccessState.free);
        expect(await s.allowsEmployeeAddition(1), isFalse); // owner + 1 on Free

        await s.link(
          const PosStore(
            storeId: 'stFixtureStore0001',
            name: 'Corner',
            linkedToCloud: true,
          ),
        );
        expect(
          await s.checkIn(apiAnswering(() => fixture['pro'] as String)),
          isTrue,
        );
        expect(s.access.paid, isTrue);
        expect(s.hasFeature('RESTOCK'), isTrue);
        expect(await s.allowsEmployeeAddition(3), isTrue);
        expect(
          await s.allowsEmployeeAddition(4),
          isFalse,
        ); // 5 people incl. owner

        // A restart restores the record from storage.
        final again = service(storage, () => now);
        await again.load();
        expect(again.access.paid, isTrue);
        expect(again.storeName, 'Corner');

        // Fifteen days without a check-in: paid tools pause, data is untouched.
        now = t0.add(day * 15);
        final later = service(storage, () => now);
        await later.load();
        expect(later.access.state, PlanAccessState.checkInNeeded);

        // Setting the clock back does not bring them back.
        now = t0.add(day * 2);
        final rolledBack = service(storage, () => now);
        await rolledBack.load();
        expect(rolledBack.access.state, PlanAccessState.checkInNeeded);
      },
    );

    test(
      'an edited stored record is ignored; an older record never replaces a newer one',
      () async {
        final storage = MemoryPlanStorage();
        final s = service(storage, () => t0);
        await s.link(
          const PosStore(
            storeId: 'stFixtureStore0001',
            name: 'A',
            linkedToCloud: true,
          ),
        );
        await s.checkIn(apiAnswering(() => fixture['pro'] as String));
        await s.checkIn(
          apiAnswering(() => fixture['free'] as String),
        ); // generation 1 < 3
        expect(s.record!.plan, 'pos-pro');

        storage.values['pos_cloud_plan_token'] = '${fixture['pro']}x';
        final edited = service(storage, () => t0);
        await edited.load();
        expect(edited.record, isNull);
        expect(edited.access.state, PlanAccessState.free);
      },
    );

    test(
      'a stale answer keeps the plan but is not a check-in; unlink goes back to Free',
      () async {
        final storage = MemoryPlanStorage();
        final s = service(storage, () => t0);
        await s.link(
          const PosStore(
            storeId: 'stFixtureStore0001',
            name: 'A',
            linkedToCloud: true,
          ),
        );
        expect(
          await s.checkIn(
            apiAnswering(() => fixture['pro'] as String, stale: true),
          ),
          isFalse,
        );
        expect(s.lastCheckIn, isNull);
        expect(s.access.paid, isTrue);
        await expectLater(
          s.checkIn(apiAnswering(() => null)),
          throwsA(
            isA<PosBackendException>().having(
              (e) => e.code,
              'code',
              'plan_unavailable',
            ),
          ),
        );
        await s.unlink();
        expect(s.linked, isFalse);
        expect(s.access.state, PlanAccessState.free);
        expect(await storage.read('pos_cloud_plan_token'), isNull);
      },
    );
  });

  group('PosBackendClient', () {
    test(
      'retries once with a fresh token on 401, then asks to sign in',
      () async {
        final session = FakeSession();
        var n = 0;
        final client = PosBackendClient(
          origin: Uri.parse('https://pos.example.test'),
          session: session,
          client: MockClient((req) async {
            n++;
            return http.Response('{"error":"sign_in_required"}', 401);
          }),
        );
        await expectLater(
          client.get('/api/v1/stores'),
          throwsA(
            isA<PosBackendException>().having(
              (e) => e.code,
              'code',
              'sign_in_required',
            ),
          ),
        );
        expect(n, 2);
        expect(session.refreshes, [false, true]);
      },
    );

    test('maps backend errors and network failures', () async {
      PosBackendClient answering(http.Response Function() r) =>
          PosBackendClient(
            origin: Uri.parse('https://pos.example.test'),
            session: FakeSession(),
            client: MockClient((_) async => r()),
          );
      await expectLater(
        answering(
          () => http.Response(
            '{"error":"discount_invalid","reason":"expired"}',
            409,
          ),
        ).post('/api/v1/stores/x/quote', {}),
        throwsA(
          isA<PosBackendException>()
              .having((e) => e.code, 'code', 'discount_invalid')
              .having((e) => e.reason, 'reason', 'expired'),
        ),
      );
      final down = PosBackendClient(
        origin: Uri.parse('https://pos.example.test'),
        session: FakeSession(),
        client: MockClient((_) async => throw const SocketException('down')),
      );
      await expectLater(
        down.get('/api/v1/stores'),
        throwsA(
          isA<PosBackendException>().having((e) => e.code, 'code', 'offline'),
        ),
      );
    });
  });

  test('Cloud plans and money parse as Cave Cloud sends them', () {
    final p = CloudPlan.from({
      'planId': 'pos-pro',
      'name': {'en': 'Pro', 'ar': 'الاحترافي'},
      'description': {'en': 'd', 'ar': 'د'},
      'prices': {
        'monthly': {'amount': 1000, 'currency': 'USD', 'exponent': 2},
        'yearly': {'amount': 10000, 'currency': 'USD', 'exponent': 2},
        'launchMonthly': {'amount': 500, 'currency': 'USD', 'exponent': 2},
        'launchYearly': {'amount': 5000, 'currency': 'USD', 'exponent': 2},
      },
      'launchOffer': true,
      'custom': false,
      'highlights': [
        {'en': 'h', 'ar': 'ح'},
      ],
    });
    expect(p.price('monthly').format(), r'$5.00');
    expect(p.normalPrice('yearly').format(), r'$100.00');
    expect(p.isFree, isFalse);
    expect(const CloudMoney(150000, 'LBP', 0).format(), '150000 LBP');
  });
}
