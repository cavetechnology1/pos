import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:cave_pos/core/legal/shop_creation.dart';

Map<String, dynamic> copy(Map value) =>
    Map<String, dynamic>.from(jsonDecode(jsonEncode(value)) as Map);

class Fixture {
  Fixture() {
    final data =
        jsonDecode(
              File('test/fixtures/shop_legal_contract.json').readAsStringSync(),
            )
            as Map;
    notice = copy(data['notice'] as Map);
    baseReceipt = copy(data['receipt'] as Map);
  }
  String? uid = 'owner';
  late Map<String, dynamic> notice, baseReceipt;
  final storage = <String, String>{},
      results = <String, Map<String, dynamic>>{};
  final requests = <Map<String, dynamic>>[];
  final cancelled = <String>{};
  int ids = 0, commits = 0;
  bool oldServer = false,
      offline = false,
      loseReply = false,
      omitReceipt = false,
      noWrite = false,
      removeFails = false,
      failBeforeCommit = false;
  Completer<void>? gate;
  ShopCreationClient client({bool enabled = true}) => ShopCreationClient(
    enabled: enabled,
    actor: () async => uid,
    call: call,
    read: (k) async => storage[k],
    write: (k, v) async {
      if (!noWrite) storage[k] = v;
    },
    remove: (k) async {
      storage.remove(k);
      if (removeFails) throw StateError('storage failed');
    },
    requestId: () => 'shop_test_request_${++ids}',
  );
  Future<Map<String, dynamic>> call(Map<String, dynamic> request) async {
    requests.add(copy(request));
    if (offline) throw StateError('offline');
    final action = request['action'], id = request['requestId'] as String?;
    if (action == 'legalPolicy') {
      if (oldServer) throw StateError('UNKNOWN_ACTION');
      return copy(notice);
    }
    Map<String, dynamic> envelope(String status) => {
      'protocol': 'shop-lifecycle-v1',
      'action': 'create',
      'requestId': id,
      'actorUid': request['expectedActorUid'],
      'operationStatus': status,
    };
    if (action == 'status') {
      return results.containsKey(id)
          ? {...copy(results[id]!), 'operationStatus': 'completed'}
          : envelope(cancelled.contains(id) ? 'cancelled' : 'absent');
    }
    if (action == 'cancelPending') {
      if (results.containsKey(id)) {
        return {...copy(results[id]!), 'operationStatus': 'completed'};
      }
      cancelled.add(id!);
      return envelope('cancelled');
    }
    if (action != 'create') throw StateError('unexpected action');
    if (gate != null) await gate!.future;
    if (cancelled.contains(id)) throw StateError('SHOP_REQUEST_CANCELLED');
    if (failBeforeCommit) {
      failBeforeCommit = false;
      throw StateError('interrupted before commit');
    }
    if (!results.containsKey(id)) {
      commits++;
      final consent = request['legalConsent'] as Map,
          release = (notice['sharedPolicy'] as Map)['activeRelease'] as Map;
      results[id!] = {
        ...envelope('completed'),
        'id': 'created-$commits',
        'shop': {
          'id': 'created-$commits',
          'ownerId': request['expectedActorUid'],
          'translations': {
            'en': {'name': 'Synthetic shop'},
          },
        },
        if (!omitReceipt)
          'legalAcceptance': {
            ...copy(baseReceipt),
            'actorUid': request['expectedActorUid'],
            'action': 'create-shop',
            'acceptedAt': '2026-11-02T12:00:00.000Z',
            'locale': consent['locale'],
            'versions': notice['versions'],
            'bundleId': release['bundleId'],
            'documentHashes': release['documentHashes'],
            'archiveUrls': release['archiveUrls'],
            'documentUrls': notice['documentUrls'],
          },
      };
    }
    if (loseReply) {
      loseReply = false;
      throw StateError('response lost');
    }
    return copy(results[id]!);
  }

  ShopCreationConsent consent({String locale = 'en'}) =>
      ShopLegalNotice.fromServer(
        uid!,
        notice,
      ).consent(locale: locale, terms: true, privacy: true);
  final draft = <String, dynamic>{
    'translations': {
      'en': {'name': 'Synthetic shop'},
    },
    'currencyConfig': {
      'baseCurrency': 'USD',
      'activeCurrencies': ['USD'],
    },
  };
}

Matcher code(String value) =>
    throwsA(predicate((e) => e.toString().contains(value)));
void main() {
  test(
    'rollout defaults disabled; even checked draft cannot send or infer agreement',
    () async {
      expect(nativeShopLegalAcceptanceEnabled, false);
      final f = Fixture(), c = f.client(enabled: false);
      final notice = await c.loadNotice();
      expect(notice.available, false);
      expect(f.requests, isEmpty);
      expect(
        () => notice.consent(locale: 'en', terms: true, privacy: true),
        code('LEGAL_PUBLICATION_PENDING'),
      );
      await expectLater(
        c.create(shopData: f.draft, consent: f.consent()),
        code('LEGAL_PUBLICATION_PENDING'),
      );
      expect(f.requests, isEmpty);
      expect(f.storage, isEmpty);
    },
  );
  test(
    'canonical links use explicit locale and Shops schedule on the official host',
    () {
      for (final language in ['en', 'ar']) {
        for (final kind in shopLegalKinds) {
          final u = shopLegalLink(kind, language);
          expect(u.origin, 'https://cave.technology');
          expect(u.fragment, 'shops');
          expect(u.queryParameters, {'lang': language});
        }
      }
      expect(shopLegalLink('privacy', 'ar').path, '/privacy-policy');
      expect(shopLegalLink('license', 'en').path, '/license');
    },
  );
  test(
    'requires current affirmative choices, supported locale and original actor',
    () async {
      final f = Fixture(),
          c = f.client(),
          n = ShopLegalNotice.fromServer('owner', f.notice);
      expect(
        () => n.consent(locale: 'en', terms: false, privacy: true),
        code('LEGAL_AGREEMENT_REQUIRED'),
      );
      expect(
        () => n.consent(locale: 'ar', terms: true, privacy: false),
        code('LEGAL_AGREEMENT_REQUIRED'),
      );
      expect(
        () => n.consent(locale: 'xx', terms: true, privacy: true),
        code('LEGAL_AGREEMENT_REQUIRED'),
      );
      await expectLater(
        c.create(shopData: f.draft),
        code('LEGAL_AGREEMENT_REQUIRED'),
      );
      final consent = f.consent();
      f.uid = 'another';
      await expectLater(
        c.create(shopData: f.draft, consent: consent),
        code('ACCOUNT_CHANGED'),
      );
      expect(f.requests, isEmpty);
      expect(f.storage, isEmpty);
    },
  );
  test(
    'unpublished, draft, mismatched, malformed and off-origin release metadata fails closed',
    () {
      final f = Fixture();
      for (final mutate in <void Function(Map<String, dynamic>)>[
        (d) => d['publicationStatus'] = 'draft',
        (d) => d['canonicalPublicationStatus'] = 'pending',
        (d) => (d['sharedPolicy'] as Map)['acceptanceEnabled'] = false,
        (d) =>
            ((d['sharedPolicy'] as Map)['activeRelease'] as Map)['bundleId'] =
                'cave-shared-draft.1',
        (d) =>
            (d['documentUrls'] as Map)['terms'] = 'https://other.invalid/terms',
        (d) =>
            (((d['sharedPolicy'] as Map)['activeRelease']
                        as Map)['documentHashes']
                    as Map)['terms'] =
                'bad',
        (d) =>
            (((d['sharedPolicy'] as Map)['activeRelease'] as Map)['versions']
                    as Map)['privacy'] =
                'old',
        (d) =>
            (((d['sharedPolicy'] as Map)['activeRelease'] as Map)['archiveUrls']
                    as Map)['license'] =
                'https://cave.technology/license',
      ]) {
        final data = copy(f.notice);
        mutate(data);
        expect(
          () => ShopLegalNotice.fromServer('owner', data),
          throwsStateError,
        );
      }
    },
  );
  test(
    'old backend fails capability read before journal, direct write or create',
    () async {
      final f = Fixture()..oldServer = true;
      final c = f.client();
      await expectLater(
        c.create(shopData: f.draft, consent: f.consent()),
        code('SHOP_CREATION_UPGRADE_REQUIRED'),
      );
      expect(f.requests.map((r) => r['action']), ['legalPolicy']);
      expect(f.ids, 0);
      expect(f.commits, 0);
      expect(f.storage, isEmpty);
    },
  );
  test(
    'stale policy is refused before mutation; displayed pins are immutable',
    () async {
      final f = Fixture(), c = f.client(), consent = f.consent();
      (f.notice['versions'] as Map)['terms'] = 'test-terms-v2';
      (((f.notice['sharedPolicy'] as Map)['activeRelease'] as Map)['versions']
              as Map)['terms'] =
          'test-terms-v2';
      await expectLater(
        c.create(shopData: f.draft, consent: consent),
        code('LEGAL_VERSION_CHANGED'),
      );
      expect(f.commits, 0);
      expect(f.storage, isEmpty);
      final n = ShopLegalNotice.fromServer('owner', f.notice);
      (n.release['documentHashes'] as Map)['terms'] = 'forged';
      expect(
        (n
                    .consent(locale: 'en', terms: true, privacy: true)
                    .toJson()['documentHashes']
                as Map)
            .values,
        isNot(contains('forged')),
      );
    },
  );
  test(
    'same-frame double clicks share one request; ownership and consent are envelope-only',
    () async {
      final f = Fixture()..gate = Completer<void>();
      final c = f.client(), consent = f.consent();
      final a = c.create(shopData: f.draft, consent: consent),
          b = c.create(shopData: f.draft, consent: consent);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      f.gate!.complete();
      final results = await Future.wait([a, b]);
      expect(results[0].requestId, results[1].requestId);
      expect(f.ids, 1);
      expect(f.commits, 1);
      final sent = f.requests.singleWhere((r) => r['action'] == 'create');
      expect(sent['ownerId'], 'owner');
      expect((sent['shopData'] as Map).containsKey('legalAcceptance'), false);
      expect((sent['shopData'] as Map).containsKey('legalConsent'), false);
      expect(sent['legalConsent'], containsPair('application', 'shops'));
      expect(sent['legalConsent'], isNot(contains('actorUid')));
      expect(sent['legalConsent'], isNot(contains('acceptedAt')));
      expect(sent['legalConsent'], isNot(contains('marketing')));
      await c.acknowledge(results.first);
      expect(f.storage, isEmpty);
    },
  );
  test(
    'unknown reply survives a new client instance and recovers the same receipt without a second create',
    () async {
      final f = Fixture()..loseReply = true;
      final first = f.client();
      await expectLater(
        first.create(shopData: f.draft, consent: f.consent()),
        throwsStateError,
      );
      expect(f.storage, isNotEmpty);
      final result = await f.client().retryPending();
      expect(result.shopId, 'created-1');
      expect(f.commits, 1);
      expect(f.requests.where((r) => r['action'] == 'create').length, 1);
      await f.client().acknowledge(result);
      expect(f.storage, isEmpty);
    },
  );
  test(
    'missing or forged receipt never becomes success; request is preserved',
    () async {
      final f = Fixture()..omitReceipt = true;
      await expectLater(
        f.client().create(shopData: f.draft, consent: f.consent()),
        code('SHOP_REPLY_UNCERTAIN'),
      );
      expect(f.storage, isNotEmpty);
      expect(f.commits, 1);
      await expectLater(
        f.client().retryPending(),
        code('SHOP_REPLY_UNCERTAIN'),
      );
      expect(f.commits, 1);
    },
  );
  test(
    'changed intent cannot replace uncertain request, and cancellation is a server tombstone, not a shop deletion',
    () async {
      final f = Fixture(), c = f.client();
      f.gate = Completer<void>();
      final attempt = c.create(shopData: f.draft, consent: f.consent());
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await expectLater(
        c.create(
          shopData: {...f.draft, 'phoneNumber': 'different'},
          consent: f.consent(),
        ),
        code('SHOP_OPERATION_PENDING'),
      );
      await expectLater(c.cancelPending(), code('SHOP_OPERATION_PENDING'));
      f.gate!.complete();
      await attempt;
      final recovered = await c.cancelPending();
      expect(recovered?.shopId, 'created-1');
      expect(f.commits, 1);
      expect(f.storage, isNotEmpty);
      await c.acknowledge(recovered!);
      expect(f.storage, isEmpty);
      expect(f.requests.any((r) => r['action'] == 'delete'), false);
    },
  );
  test(
    'absent cancellation is acknowledged by the server without inventing new agreement',
    () async {
      final f = Fixture()..failBeforeCommit = true;
      final c = f.client();
      await expectLater(
        c.create(shopData: f.draft, consent: f.consent()),
        throwsStateError,
      );
      expect(f.commits, 0);
      expect(await c.cancelPending(), isNull);
      expect(f.cancelled.length, 1);
      expect(f.storage, isEmpty);
      expect(f.requests.last['legalConsent'], isNull);
    },
  );
  test(
    'actor changes after an asynchronous request cannot acknowledge or attach another owner',
    () async {
      final f = Fixture()..gate = Completer<void>();
      final c = f.client(), consent = f.consent();
      final run = c.create(shopData: f.draft, consent: consent);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      f.uid = 'second';
      f.gate!.complete();
      await expectLater(run, code('ACCOUNT_CHANGED'));
      expect(f.storage, isNotEmpty);
      expect(
        f.requests
            .where((r) => r['action'] == 'create')
            .single['expectedActorUid'],
        'owner',
      );
      f.uid = 'owner';
      final recovered = await c.retryPending();
      expect(recovered.actorUid, 'owner');
      await c.acknowledge(recovered);
    },
  );
  test(
    'failed persistence prevents mutation and failed durable clearing restores the same original request',
    () async {
      final f = Fixture()..noWrite = true;
      final c = f.client();
      await expectLater(
        c.create(shopData: f.draft, consent: f.consent()),
        code('SHOP_STORAGE_UNAVAILABLE'),
      );
      expect(f.commits, 0);
      f.noWrite = false;
      final result = await c.create(shopData: f.draft, consent: f.consent());
      final raw = f.storage.values.single;
      f.removeFails = true;
      await expectLater(
        c.acknowledge(result),
        code('SHOP_STORAGE_UNAVAILABLE'),
      );
      expect(f.storage.values.single, raw);
      f.removeFails = false;
      await c.acknowledge(result);
      expect(f.storage, isEmpty);
    },
  );
  test(
    'offline policy read has no unversioned or cached-draft fallback',
    () async {
      final f = Fixture()..offline = true;
      await expectLater(
        f.client().create(shopData: f.draft, consent: f.consent()),
        throwsStateError,
      );
      expect(f.commits, 0);
      expect(f.storage, isEmpty);
    },
  );
  test(
    'a stale pending request is never rebased; cancel then explicit fresh agreement gets a new ID',
    () async {
      final f = Fixture()..failBeforeCommit = true;
      final c = f.client();
      await expectLater(
        c.create(shopData: f.draft, consent: f.consent()),
        throwsStateError,
      );
      final saved = f.storage.values.single;
      expect(f.commits, 0);
      (f.notice['versions'] as Map)['terms'] = 'test-terms-v2';
      (((f.notice['sharedPolicy'] as Map)['activeRelease'] as Map)['versions']
              as Map)['terms'] =
          'test-terms-v2';
      await expectLater(c.retryPending(), code('LEGAL_VERSION_CHANGED'));
      expect(f.storage.values.single, saved);
      expect(f.commits, 0);
      expect(f.ids, 1);
      expect(await c.cancelPending(), isNull);
      final result = await c.create(shopData: f.draft, consent: f.consent());
      expect(f.ids, 2);
      expect(f.commits, 1);
      await c.acknowledge(result);
    },
  );
  test(
    'missing cached consent is not invented or backfilled on recovery',
    () async {
      final f = Fixture()..loseReply = true;
      final c = f.client();
      await expectLater(
        c.create(shopData: f.draft, consent: f.consent()),
        throwsStateError,
      );
      final key = f.storage.keys.single,
          raw = jsonDecode(f.storage.values.single) as Map;
      ((raw['draft'] as Map)['legalConsent'] as Map).remove(
        'privacyAcknowledged',
      );
      f.storage[key] = jsonEncode(raw);
      await expectLater(
        c.retryPending(),
        code('SHOP_OPERATION_REVIEW_REQUIRED'),
      );
      expect(f.commits, 1);
      expect(
        ((jsonDecode(f.storage[key]!) as Map)['draft'] as Map)['legalConsent'],
        isNot(contains('privacyAcknowledged')),
      );
    },
  );
  test(
    'cancel while the journal write is still pending cannot claim the create was cancelled',
    () async {
      final f = Fixture(),
          base = f.client(),
          entered = Completer<void>(),
          gate = Completer<void>();
      final c = ShopCreationClient(
        enabled: true,
        actor: base.actor,
        call: base.call,
        read: base.read,
        remove: base.remove,
        requestId: () => 'shop_slow_journal_request',
        write: (key, value) async {
          if (!entered.isCompleted) entered.complete();
          await gate.future;
          await base.write(key, value);
        },
      );
      final run = c.create(shopData: f.draft, consent: f.consent());
      await entered.future;
      await expectLater(c.cancelPending(), code('SHOP_OPERATION_PENDING'));
      gate.complete();
      final result = await run;
      expect(f.commits, 1);
      await c.acknowledge(result);
    },
  );
  test('read-only pending check never resubmits an absent operation', () async {
    final f = Fixture()..failBeforeCommit = true;
    final c = f.client();
    await expectLater(
      c.create(shopData: f.draft, consent: f.consent()),
      throwsStateError,
    );
    await expectLater(c.checkPending(), code('SHOP_OPERATION_PENDING'));
    expect(f.commits, 0);
    expect(f.requests.where((r) => r['action'] == 'create').length, 1);
    expect(f.storage, isNotEmpty);
  });
  test(
    'disabled rollout can recover an already-committed receipt without recording new consent',
    () async {
      final f = Fixture()..loseReply = true;
      await expectLater(
        f.client().create(shopData: f.draft, consent: f.consent()),
        throwsStateError,
      );
      final before = f.requests.length;
      final disabled = f.client(enabled: false),
          result = await disabled.retryPending();
      expect(f.requests.skip(before).map((r) => r['action']), ['status']);
      expect(f.commits, 1);
      await disabled.acknowledge(result);
    },
  );
  test(
    'a receipt for another owner cannot attach a shop or clear the original request',
    () async {
      final f = Fixture()..loseReply = true;
      await expectLater(
        f.client().create(shopData: f.draft, consent: f.consent()),
        throwsStateError,
      );
      (f.results.values.single['shop'] as Map)['ownerId'] = 'intruder';
      await expectLater(
        f.client().retryPending(),
        code('SHOP_REPLY_UNCERTAIN'),
      );
      expect(f.storage, isNotEmpty);
    },
  );
}
