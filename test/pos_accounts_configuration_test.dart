import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:cave_pos/core/accounts/cave_accounts_client.dart';
import 'package:cave_pos/core/accounts/pos_accounts_configuration.dart';

class _Vault implements CredentialVault {
  final values = <String, String>{};
  bool broken = false;
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async {
    if (broken) throw StateError('vault unavailable');
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}

class _Headers extends Fake implements HttpHeaders {
  final values = <String, Object>{};
  @override
  ContentType? contentType;
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    values[name] = value;
  }
}

class _Response extends StreamView<List<int>> implements HttpClientResponse {
  _Response(Map<String, dynamic> body)
    : super(Stream.value(utf8.encode(jsonEncode(body))));
  @override
  int get statusCode => 200;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Request extends Fake implements HttpClientRequest {
  _Request(this.answer);
  final Future<Map<String, dynamic>> Function(String) answer;
  final body = StringBuffer();
  @override
  final headers = _Headers();
  @override
  bool followRedirects = true;
  @override
  void write(Object? object) {
    body.write(object);
  }

  @override
  Future<HttpClientResponse> close() async =>
      _Response(await answer(body.toString()));
}

class _Http extends Fake implements HttpClient {
  final calls = <(Uri, Map<String, dynamic>)>[];
  String lookupUid = 'pos-subject';
  String grantUid = 'pos-subject';
  Completer<void>? gate;
  Completer<void>? logoutGate;
  Map<String, dynamic>? leaseResponse;
  @override
  Future<HttpClientRequest> postUrl(Uri url) async => _Request((raw) async {
    final body = jsonDecode(raw) as Map<String, dynamic>;
    calls.add((url, body));
    if (url.path.endsWith('native-exchange')) {
      if (gate != null) await gate!.future;
      return {'customToken': 'synthetic-custom', 'productUid': grantUid};
    }
    if (url.path.contains('signInWithCustomToken')) {
      return {
        'idToken': 'synthetic-id',
        'refreshToken': 'synthetic-refresh',
        'expiresIn': '3600',
      };
    }
    if (url.path.contains('lookup')) {
      return {
        'users': [
          {'localId': lookupUid, 'email': 'synthetic@example.test'},
        ],
      };
    }
    if (url.path.endsWith('/session')) {
      return leaseResponse ??
          {
            'productUid': lookupUid,
            'projectId': 'cave-pos',
            'expiresAt':
                DateTime.now()
                    .add(const Duration(hours: 1))
                    .millisecondsSinceEpoch,
          };
    }
    if (url.path.endsWith('/logout') && logoutGate != null) {
      await logoutGate!.future;
    }
    return {};
  });
  @override
  void close({bool force = false}) {}
}

void main() {
  PosAccountsConfiguration config({bool enabled = false, String? origin}) =>
      PosAccountsConfiguration(
        productOrigin: Uri.parse(origin ?? 'https://pos.example.test'),
        firebaseApiKey: 'synthetic-pos-key',
        enabled: enabled,
      );
  Future<CloudSession> complete(CaveAccountsClient c) => c.completeNative(
    code: 'c' * 43,
    state: 's',
    expectedState: 's',
    verifier: 'v' * 43,
    redirectUri: Uri.parse('http://127.0.0.1:12345/cave/callback'),
  );
  test('disabled proposal cannot instantiate an online client', () {
    expect(() => config().createClient(), throwsA(isA<CaveAuthException>()));
  });
  test('unsafe and legacy origins are rejected', () {
    for (final origin in [
      'http://pos.example.test',
      'https://shops.cave.technology',
      'https://shops.cave.technology.',
      'https://cave-shops.web.app',
      'https://user:secret@pos.example.test',
      'https://pos.example.test/?key=x',
    ]) {
      expect(() => config(origin: origin), throwsA(isA<CaveAuthException>()));
    }
  });
  test(
    'fake POS exchange uses central protocol and isolated credentials',
    () async {
      final http = _Http(), vault = _Vault();
      vault.values['cave.accounts.session.cave-shops'] = 'untouched-legacy';
      final c = config(
        enabled: true,
      ).createClient(httpClient: http, vault: vault);
      addTearDown(c.dispose);
      final session = await complete(c);
      expect(session.projectId, 'cave-pos');
      expect(session.productUid, 'pos-subject');
      expect(c.accountsOrigin.host, 'accounts.cave.technology');
      expect(http.calls.first.$1.host, 'pos.example.test');
      expect(http.calls.first.$2['clientId'], 'cave-pos-independent-desktop');
      expect(http.calls.first.$2['verifier'], 'v' * 43);
      expect(
        vault.values['cave.accounts.session.cave-shops'],
        'untouched-legacy',
      );
      expect(vault.values['cave.accounts.session.cave-pos'], isNotNull);
      expect(await c.admissionLease(session), isA<DateTime>());
      http.leaseResponse = {
        'productUid': session.productUid,
        'projectId': 'cave-shops',
        'expiresAt':
            DateTime.now()
                .add(const Duration(minutes: 1))
                .millisecondsSinceEpoch,
      };
      await expectLater(
        c.admissionLease(session),
        throwsA(isA<CaveAuthException>()),
      );
    },
  );
  test('valid different account cannot replace existing POS session', () async {
    final http = _Http(), vault = _Vault();
    final c = config(
      enabled: true,
    ).createClient(httpClient: http, vault: vault);
    addTearDown(c.dispose);
    await complete(c);
    final before = Map<String, String>.from(vault.values);
    http.lookupUid = 'different-valid-account';
    http.grantUid = 'different-valid-account';
    await expectLater(
      complete(c),
      throwsA(
        isA<CaveAuthException>().having(
          (e) => e.code,
          'code',
          'account_switch_requires_review',
        ),
      ),
    );
    expect(vault.values, before);
  });
  test('wrong exchange identity cannot save POS credentials', () async {
    final http = _Http()..lookupUid = 'wrong', vault = _Vault();
    final c = config(
      enabled: true,
    ).createClient(httpClient: http, vault: vault);
    addTearDown(c.dispose);
    await expectLater(complete(c), throwsA(isA<CaveAuthException>()));
    expect(vault.values, isEmpty);
  });
}
