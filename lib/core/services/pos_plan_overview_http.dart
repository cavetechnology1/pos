import 'dart:convert';
import 'dart:io';
import 'pos_plan_overview.dart';

/// Trusted current online session, never a local cashier identity. Revision must
/// change on sign-out/account replacement. No credential persistence here.
class PosPlanSession {
  const PosPlanSession(this.productUid, this.bearer, this.revision);
  final String productUid, bearer, revision;
}

/// Dormant display-only adapter. Deployment must qualify this fixed origin and
/// route, then replace the UI source on session change. No production wiring.
class PosPlanOverviewHttp implements PosPlanOverviewSource {
  PosPlanOverviewHttp({
    required this.productOrigin,
    required this.installationId,
    required this.currentSession,
    this.enabled = false,
    HttpClient Function()? clientFactory,
    DateTime Function()? now,
  }) : _clientFactory = clientFactory ?? HttpClient.new,
       _now = now ?? DateTime.now;
  final Uri productOrigin;
  final String installationId;
  final PosPlanSession? Function() currentSession;
  final bool enabled;
  final HttpClient Function() _clientFactory;
  final DateTime Function() _now;
  static final _id = RegExp(r'^[A-Za-z0-9:_-]{1,128}$');

  bool get _validOrigin =>
      productOrigin.scheme == 'https' &&
      productOrigin.host.isNotEmpty &&
      !productOrigin.host.endsWith('.') &&
      productOrigin.userInfo.isEmpty &&
      !productOrigin.hasQuery &&
      !productOrigin.hasFragment &&
      (productOrigin.path.isEmpty || productOrigin.path == '/') &&
      productOrigin.host != 'shops.cave.technology' &&
      !productOrigin.host.endsWith('.shops.cave.technology') &&
      ![
        'cave-shops.web.app',
        'cave-shops.firebaseapp.com',
      ].contains(productOrigin.host);

  @override
  Future<PosPlanOverview> loadOverview() async {
    HttpClient? client;
    try {
      if (!enabled || !_validOrigin || !_id.hasMatch(installationId)) {
        throw StateError('unavailable');
      }
      final session = currentSession();
      if (session == null ||
          !_id.hasMatch(session.productUid) ||
          session.revision.isEmpty ||
          !RegExp(r'^\S{1,8192}$').hasMatch(session.bearer)) {
        throw StateError('unavailable');
      }
      final started = _now();
      client = _clientFactory();
      final owned = client;
      var expired = false;
      final result = await (() async {
        final request = await owned.postUrl(
          productOrigin.resolve('/api/pos/plan-overview'),
        );
        final beforeSend = currentSession();
        if (expired ||
            beforeSend == null ||
            beforeSend.productUid != session.productUid ||
            beforeSend.revision != session.revision) {
          throw StateError('unavailable');
        }
        request.followRedirects = false;
        request.maxRedirects = 0;
        request.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
        request.headers.set('x-cave-request', '1');
        request.headers.set(
          HttpHeaders.authorizationHeader,
          'Bearer ${session.bearer}',
        );
        request.write(jsonEncode({'installationId': installationId}));
        final response = await request.close();
        if (response.statusCode != 200 ||
            response.headers.contentType?.mimeType != 'application/json') {
          throw StateError('unavailable');
        }
        final bytes = <int>[];
        await for (final chunk in response) {
          if (bytes.length + chunk.length > 524288) {
            throw StateError('unavailable');
          }
          bytes.addAll(chunk);
        }
        final body = jsonDecode(utf8.decode(bytes));
        final current = currentSession();
        final time = _now();
        if (current == null ||
            current.productUid != session.productUid ||
            current.revision != session.revision ||
            time.isBefore(started) ||
            body is! Map<String, dynamic> ||
            body['projectId'] != 'cave-pos' ||
            body['productUid'] != session.productUid ||
            body['installationId'] != installationId) {
          throw StateError('unavailable');
        }
        final checked = body['checkedAt'], until = body['validUntil'];
        if (checked is! int ||
            until is! int ||
            checked < 0 ||
            until <= checked ||
            checked > time.millisecondsSinceEpoch ||
            until <= time.millisecondsSinceEpoch ||
            until - checked > 60000 ||
            checked < started.millisecondsSinceEpoch - 60000) {
          throw StateError('unavailable');
        }
        final catalog = body['catalog'];
        if (catalog is! List || catalog.length > 100) {
          throw StateError('unavailable');
        }
        final plan = body['activePlanId'], end = body['expiresAt'];
        if ((plan == null) != (end == null) ||
            (plan != null && (plan is! String || end is! int || end < until))) {
          throw StateError('unavailable');
        }
        final overview = PosPlanOverview(
          catalog:
              catalog
                  .map(
                    (p) => PosPlanDisplay(
                      id: p['id'] as String,
                      nameEn: p['nameEn'] as String,
                      nameAr: p['nameAr'] as String,
                      descriptionEn: p['descriptionEn'] as String,
                      descriptionAr: p['descriptionAr'] as String,
                    ),
                  )
                  .toList(),
          activePlanId: plan as String?,
          expiresAt:
              end == null
                  ? null
                  : DateTime.fromMillisecondsSinceEpoch(
                    end as int,
                    isUtc: true,
                  ),
          validUntil: DateTime.fromMillisecondsSinceEpoch(until, isUtc: true),
        );
        overview.validate();
        return overview;
      })().timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          expired = true;
          owned.close(force: true);
          throw StateError('unavailable');
        },
      );
      return result;
    } catch (_) {
      // Never expose network errors, URLs, response content or credentials.
      throw StateError('pos_online_not_available');
    } finally {
      client?.close(force: true);
    }
  }
}
