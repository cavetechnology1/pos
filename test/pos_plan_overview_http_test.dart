import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:cave_pos/core/services/pos_plan_overview_http.dart';

class Headers extends Fake implements HttpHeaders {
  final values = <String, Object>{};
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    values[name] = value;
  }

  @override
  ContentType? get contentType => ContentType.json;
}

class Response extends Stream<List<int>> implements HttpClientResponse {
  Response(this.body, [this.statusCode = 200]);
  final Map<String, dynamic> body;
  @override
  final int statusCode;
  @override
  final Headers headers = Headers();
  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream.value(utf8.encode(jsonEncode(body))).listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class Request extends Fake implements HttpClientRequest {
  @override
  final Headers headers = Headers();
  @override
  bool followRedirects = true;
  @override
  int maxRedirects = 5;
  Object? written;
  late Future<HttpClientResponse> Function() reply;
  @override
  void write(Object? o) {
    written = o;
  }

  @override
  Future<HttpClientResponse> close() => reply();
}

class Client extends Fake implements HttpClient {
  final request = Request();
  Future<void>? connectionGate;
  Uri? uri;
  bool closed = false;
  @override
  Future<HttpClientRequest> postUrl(Uri u) async {
    uri = u;
    if (connectionGate != null) await connectionGate;
    return request;
  }

  @override
  void close({bool force = false}) {
    closed = force;
  }
}

void main() {
  final time = DateTime.fromMillisecondsSinceEpoch(100000, isUtc: true);
  Map<String, dynamic> body() => {
    'projectId': 'cave-pos',
    'productUid': 'user',
    'installationId': 'install',
    'checkedAt': 100000,
    'validUntil': 150000,
    'catalog': [],
    'activePlanId': null,
    'expiresAt': null,
  };
  PosPlanOverviewHttp source(
    Client c, {
    bool enabled = true,
    String origin = 'https://pos.example.test',
    PosPlanSession? Function()? session,
  }) => PosPlanOverviewHttp(
    productOrigin: Uri.parse(origin),
    installationId: 'install',
    enabled: enabled,
    currentSession:
        session ?? () => const PosPlanSession('user', 'fake-token', 'one'),
    clientFactory: () => c,
    now: () => time,
  );
  test(
    'fixed route bearer, no redirects, force close and fresh free display',
    () async {
      final c = Client();
      c.request.reply = () async => Response(body());
      final value = await source(c).loadOverview();
      expect(
        c.uri.toString(),
        'https://pos.example.test/api/pos/plan-overview',
      );
      expect(c.request.followRedirects, false);
      expect(c.request.maxRedirects, 0);
      expect(c.request.headers.values['authorization'], 'Bearer fake-token');
      expect(jsonDecode(c.request.written as String), {
        'installationId': 'install',
      });
      expect(c.closed, true);
      expect(value.activePlanId, null);
      expect(value.validUntil!.millisecondsSinceEpoch, 150000);
    },
  );
  test('disabled and invalid origins do not create request', () async {
    for (final o in [
      'http://pos.example.test',
      'https://shops.cave.technology',
      'https://pos.example.test/path',
      'https://user@pos.example.test',
      'https://pos.example.test?x=1',
    ]) {
      final c = Client();
      await expectLater(source(c, origin: o).loadOverview(), throwsStateError);
      expect(c.uri, null);
    }
    final c = Client();
    await expectLater(
      source(c, enabled: false).loadOverview(),
      throwsStateError,
    );
    expect(c.uri, null);
  });
  test('redirect and errors never accepted or leaked', () async {
    for (final code in [301, 302, 307, 401, 500]) {
      final c = Client();
      c.request.reply = () async => Response(body(), code);
      await expectLater(
        source(c).loadOverview(),
        throwsA(
          predicate(
            (e) => e.toString() == 'Bad state: pos_online_not_available',
          ),
        ),
      );
      expect(c.closed, true);
    }
  });
  test('response identity, freshness and catalog must be valid', () async {
    for (final edit in <void Function(Map<String, dynamic>)>[
      (b) => b['projectId'] = 'shops',
      (b) => b['productUid'] = 'other',
      (b) => b['installationId'] = 'other',
      (b) => b['validUntil'] = 99999,
      (b) => b['checkedAt'] = 100001,
      (b) => b['validUntil'] = 200000,
      (b) => b['activePlanId'] = 'unknown',
    ]) {
      final c = Client();
      final b = body();
      edit(b);
      c.request.reply = () async => Response(b);
      await expectLater(source(c).loadOverview(), throwsStateError);
      expect(c.closed, true);
    }
  });
  test('late response after same-user session replacement denied', () async {
    var session = const PosPlanSession('user', 'fake-token', 'one');
    final c = Client();
    c.request.reply = () async {
      session = const PosPlanSession('user', 'new-token', 'two');
      return Response(body());
    };
    await expectLater(
      source(c, session: () => session).loadOverview(),
      throwsStateError,
    );
  });
  test('sign-out while connecting never sends old bearer', () async {
    PosPlanSession? session = const PosPlanSession('user', 'fake', 'one');
    final c = Client();
    final gate = Completer<void>();
    c.connectionGate = gate.future;
    final pending = source(c, session: () => session).loadOverview();
    await Future<void>.delayed(Duration.zero);
    session = null;
    gate.complete();
    await expectLater(pending, throwsStateError);
    expect(c.request.headers.values, isEmpty);
    expect(c.request.written, isNull);
    expect(c.closed, true);
  });
  test(
    'oversized response rejected with no response content exposed',
    () async {
      final c = Client();
      final b = body();
      b['extra'] = 'x' * 524289;
      c.request.reply = () async => Response(b);
      await expectLater(source(c).loadOverview(), throwsStateError);
      expect(c.closed, true);
    },
  );
  testWidgets('timeout closes client and late connection sends nothing', (
    tester,
  ) async {
    final c = Client();
    final gate = Completer<void>();
    c.connectionGate = gate.future;
    final pending = expectLater(source(c).loadOverview(), throwsStateError);
    await tester.pump(const Duration(seconds: 16));
    await pending;
    expect(c.closed, true);
    gate.complete();
    await tester.pump();
    expect(c.request.headers.values, isEmpty);
    expect(c.request.written, isNull);
  });
  for (final mode in ['active', 'free', 'revoked']) {
    test(
      'actual Node handler $mode envelope matches desktop contract without network',
      () async {
        final output = await Process.run('node', [
          'server/test/fixtures/overview-response.cjs',
          mode,
        ]).timeout(const Duration(seconds: 10));
        expect(output.exitCode, 0);
        expect(output.stderr, isEmpty);
        final envelope =
            jsonDecode(output.stdout as String) as Map<String, dynamic>;
        expect(
          envelope['headers']['Content-Type'],
          'application/json; charset=utf-8',
        );
        expect(envelope['headers']['Cache-Control'], 'no-store');
        final c = Client();
        c.request.reply =
            () async => Response(
              envelope['body'] as Map<String, dynamic>,
              envelope['status'] as int,
            );
        if (mode == 'revoked') {
          await expectLater(source(c).loadOverview(), throwsStateError);
        } else {
          final overview = await source(c).loadOverview();
          expect(overview.activePlanId, mode == 'active' ? 'synthetic' : null);
          expect(overview.validUntil!.millisecondsSinceEpoch, 160000);
          expect(overview.catalog.single.nameAr, 'اختبار فقط');
          expect(
            overview.activeAt(time)?.id,
            mode == 'active' ? 'synthetic' : null,
          );
        }
        expect(c.closed, true);
      },
    );
  }
}
