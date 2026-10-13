// Read-only local diagnostics. Never prints account tokens or passwords.
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> main(List<String> args) async {
  if (args.isEmpty ||
      args.length > 2 ||
      (args.length == 2 && args[1] != '--cloud')) {
    stderr.writeln(
      'Usage: dart run tool/diagnose_sync.dart <database path> [--cloud]',
    );
    exitCode = 64;
    return;
  }
  sqfliteFfiInit();
  final db = await databaseFactoryFfi.openDatabase(
    args.first,
    options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
  );
  try {
    final settings = await db.rawQuery(
      "SELECT key, value FROM app_settings WHERE key LIKE 'tc_%'",
    );
    final clock = {
      for (final row in settings) row['key'] as String: row['value'] as String,
    };
    final checks = <String, Object?>{};
    final install = clock['tc_install_id'];
    for (final key in [
      'tc_hwm',
      'tc_tampered',
      'tc_rollback_runtime_s',
      'tc_rejected_evidence',
    ]) {
      final value = clock[key];
      if (value == null) continue;
      final expected =
          Hmac(
            sha256,
            utf8.encode('cave-pos/clock/v1/7f3c9a1e5d2b8046/$install'),
          ).convert(utf8.encode('$key|$value')).toString();
      checks[key] = {
        'value': value,
        'signatureValid': expected == clock['${key}_sig'],
      };
    }
    final pending = <String, int>{};
    for (final table in [
      'products',
      'customers',
      'categories',
      'brands',
      'currencies',
      'orders',
      'due_payments',
      'expenses',
      'purchases',
    ]) {
      final rows = await db.rawQuery(
        "SELECT COUNT(*) AS n FROM $table WHERE sync_status IN ('pending', 'deleted')",
      );
      pending[table] = rows.single['n'] as int;
    }
    final cloudReport = args.length == 2 ? await readCloudCurrencies(db) : null;
    stdout.writeln(
      const JsonEncoder.withIndent('  ').convert({
        if (cloudReport != null) 'cloud': cloudReport,
        'localNow': DateTime.now().toIso8601String(),
        'utcNow': DateTime.now().toUtc().toIso8601String(),
        'clock': checks,
        'latestOrder': await db.rawQuery(
          'SELECT MAX(created_at) AS latest FROM orders',
        ),
        'currencies': await db.query(
          'currencies',
          columns: ['code', 'rate_to_base', 'is_base'],
        ),
        'pending': pending,
        'foreignKeyErrors': await db.rawQuery('PRAGMA foreign_key_check'),
      }),
    );
  } finally {
    await db.close();
  }
}

// Optional authenticated read. Refreshes an expired token in memory only.
Future<Map<String, Object?>> readCloudCurrencies(Database db) async {
  Future<String?> setting(String key) async {
    final rows = await db.query(
      'app_settings',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [key],
    );
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  final client = http.Client();
  try {
    final proxy = await setting('api_route_via_proxy') == '1';
    final host = proxy ? 'api.cave.technology' : 'firestore.googleapis.com';
    var token = await setting('cloud_sync_id_token');
    final expiry = DateTime.tryParse(
      await setting('cloud_sync_token_expiry') ?? '',
    );
    if (token == null || expiry == null || expiry.isBefore(DateTime.now())) {
      final refresh = await setting('cloud_sync_refresh_token');
      if (refresh == null) {
        return {'error': 'Sign in to inspect cloud currencies.'};
      }
      final uri = Uri.parse(
        proxy
            ? 'https://api.cave.technology/securetoken/v1/token'
            : 'https://securetoken.googleapis.com/v1/token',
      );
      final response = await client
          .post(
            uri.replace(
              queryParameters: {
                'key': 'AIzaSyCiKO33gcVrlz3aNEilAinlnHTOooMYkYw',
              },
            ),
            body: {'grant_type': 'refresh_token', 'refresh_token': refresh},
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        return {'authHttpStatus': response.statusCode};
      }
      token = (jsonDecode(response.body) as Map)['id_token'] as String?;
    }
    final shop = await setting('cloud_sync_shop_id');
    if (shop == null || token == null) {
      return {'error': 'No linked shop or session.'};
    }
    final response = await client
        .post(
          Uri.https(
            host,
            '/v1/projects/cave-shops/databases/(default)/documents:runQuery',
          ),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'structuredQuery': {
              'from': [
                {'collectionId': 'currencies'},
              ],
              'where': {
                'fieldFilter': {
                  'field': {'fieldPath': 'shopId'},
                  'op': 'EQUAL',
                  'value': {'stringValue': shop},
                },
              },
            },
          }),
        )
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      return {'queryHttpStatus': response.statusCode};
    }
    final shopResponse = await client
        .get(
          Uri.https(
            host,
            '/v1/projects/cave-shops/databases/(default)/documents/shops/$shop',
          ),
          headers: {'Authorization': 'Bearer $token'},
        )
        .timeout(const Duration(seconds: 15));
    final shopFields =
        shopResponse.statusCode == 200
            ? (jsonDecode(shopResponse.body) as Map)['fields'] as Map
            : const {};
    final catalogResponse = await client
        .get(
          Uri.https(
            host,
            '/v1/projects/cave-shops/databases/(default)/documents/globalCurrencies',
            {'pageSize': '100'},
          ),
        )
        .timeout(const Duration(seconds: 15));
    return {
      'shopCurrencyFields': {
        for (final entry in shopFields.entries)
          if (entry.key.toString().toLowerCase().contains('currenc') ||
              entry.key.toString().toLowerCase().contains('rate'))
            entry.key.toString(): entry.value,
      },
      'catalogCurrencies':
          catalogResponse.statusCode == 200
              ? [
                for (final doc
                    in (jsonDecode(catalogResponse.body) as Map)['documents']
                            as List? ??
                        [])
                  {
                    for (final key in [
                      'code',
                      'defaultExchangeRate',
                      'isActive',
                    ])
                      key: doc['fields'][key],
                  },
              ]
              : {'httpStatus': catalogResponse.statusCode},
      'serverDate': response.headers['date'],
      'currencies': [
        for (final row in jsonDecode(response.body) as List)
          if (row['document'] != null)
            {
              for (final key in ['code', 'isActive', 'isBase', 'exchangeRate'])
                key: row['document']['fields'][key],
            },
      ],
    };
  } finally {
    client.close();
  }
}
