import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'package:cave_pos/core/accounts/cave_accounts_client.dart';

/// A refusal or failure from the POS backend. [code] is the backend's error
/// code (`sign_in_required`, `cloud_unavailable`, `discount_invalid`, …) or
/// `offline` when the backend could not be reached.
class PosBackendException implements Exception {
  const PosBackendException(this.code, [this.reason]);
  final String code;

  /// For `discount_invalid`: not_found | expired | not_started | …
  final String? reason;
  @override
  String toString() => 'PosBackendException($code)';
}

/// The signed-in Cave account's Firebase ID token for project cave-pos.
abstract interface class PosSessionSource {
  Future<String> idToken({bool refresh = false});
}

/// [PosSessionSource] backed by the Cave Accounts client of the till.
class AccountsSessionSource implements PosSessionSource {
  AccountsSessionSource(this.client);
  final CaveAccountsClient client;

  @override
  Future<String> idToken({bool refresh = false}) async {
    try {
      var session = await client.restore();
      if (session == null) throw const PosBackendException('sign_in_required');
      final soon = DateTime.now().toUtc().add(const Duration(minutes: 2));
      if (refresh || session.expiresAt.isBefore(soon)) {
        session = await client.renew();
      }
      return session.idToken;
    } on CaveAuthException catch (e) {
      throw PosBackendException(
        e.code == 'sign_in_required' ? 'sign_in_required' : 'offline',
      );
    }
  }
}

/// JSON calls to the POS backend (`/api/v1/...`) as the signed-in person.
class PosBackendClient {
  PosBackendClient({
    required this.origin,
    required this.session,
    http.Client? client,
    this.timeout = const Duration(seconds: 20),
  }) : _http = client ?? http.Client();

  final Uri origin;
  final PosSessionSource session;
  final Duration timeout;
  final http.Client _http;

  Future<Map<String, dynamic>> get(String path) => _send('GET', path, null);
  Future<Map<String, dynamic>> post(String path, Map<String, Object?> body) =>
      _send('POST', path, body);

  Future<Map<String, dynamic>> _send(
    String method,
    String path,
    Map<String, Object?>? body,
  ) async {
    if (!path.startsWith('/api/v1/')) throw ArgumentError(path);
    for (var attempt = 0; ; attempt++) {
      final token = await session.idToken(refresh: attempt > 0);
      final request =
          http.Request(method, origin.resolve(path))
            ..followRedirects = false
            ..headers.addAll({
              'Authorization': 'Bearer $token',
              'X-Cave-Request': '1',
              'Accept': 'application/json',
              if (body != null) 'Content-Type': 'application/json',
            });
      if (body != null) request.body = jsonEncode(body);
      final http.Response res;
      try {
        res = await http.Response.fromStream(
          await _http.send(request).timeout(timeout),
        ).timeout(timeout);
      } on TimeoutException {
        throw const PosBackendException('offline');
      } catch (_) {
        throw const PosBackendException('offline');
      }
      Map<String, dynamic>? json;
      try {
        final decoded = jsonDecode(utf8.decode(res.bodyBytes));
        if (decoded is Map<String, dynamic>) json = decoded;
      } catch (_) {
        json = null;
      }
      if (res.statusCode == 401 && attempt == 0) continue; // fresh token once
      if (res.statusCode >= 200 && res.statusCode < 300 && json != null) {
        return json;
      }
      final code = json?['error'];
      throw PosBackendException(
        res.statusCode == 401
            ? 'sign_in_required'
            : code is String
            ? code
            : 'unavailable',
        json?['reason'] as String?,
      );
    }
  }

  void close() => _http.close();
}
