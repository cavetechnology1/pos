import 'dart:convert';

import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/services/preferences_service.dart';

/// Table ordering settings. The cloud list (shop.restaurant, set on the
/// web or mobile) wins when there is one; a computer that isn't linked can
/// keep its own list.
class RestaurantSettings {
  static const _kCloudEnabled = 'restaurant_enabled';
  static const _kCloudTables = 'restaurant_tables';
  static const _kLocalTables = 'restaurant_local_tables';

  static Future<void> saveCloud({
    required bool enabled,
    required List<String> tables,
  }) async {
    final prefs = PreferencesService();
    await prefs.setString(_kCloudEnabled, enabled ? '1' : '0');
    await prefs.setString(_kCloudTables, jsonEncode(tables));
  }

  static Future<void> saveLocal(List<String> tables) =>
      PreferencesService().setString(_kLocalTables, jsonEncode(tables));

  static Future<List<String>> _list(String key) async {
    try {
      final raw = await PreferencesService().getString(key);
      if (raw == null || raw.isEmpty) return const [];
      return (jsonDecode(raw) as List).map((e) => '$e').toList();
    } catch (_) {
      return const [];
    }
  }

  static Future<bool> cloudEnabled() async =>
      (await PreferencesService().getString(_kCloudEnabled)) == '1';

  /// The tables to show: the cloud's when table ordering is on there,
  /// otherwise this computer's own list.
  static Future<List<String>> tables() async {
    if (await cloudEnabled()) {
      final cloud = await _list(_kCloudTables);
      if (cloud.isNotEmpty) return cloud;
    }
    return _list(_kLocalTables);
  }

  static Future<List<String>> localTables() => _list(_kLocalTables);
}

/// "1-12" -> ['1', ..., '12']; anything else is one name (same as the web).
List<String> expandTableRange(String text) {
  final m = RegExp(r'^(\d{1,3})\s*[-–]\s*(\d{1,3})$').firstMatch(text.trim());
  if (m == null) return text.trim().isEmpty ? const [] : [text.trim()];
  final a = int.parse(m[1]!), b = int.parse(m[2]!);
  if (b < a || b - a >= 200) return const [];
  return [for (var i = a; i <= b; i++) '$i'];
}

/// A table's open bill, as shown on the Tables screen.
class TableTabSummary {
  const TableTabSummary({
    required this.table,
    required this.total,
    required this.items,
    required this.openedAt,
  });
  final String table;
  final double total;
  final double items;
  final DateTime? openedAt;
}

/// One line still to send to the kitchen.
class KitchenLine {
  const KitchenLine(this.qty, this.name);
  final double qty;
  final String name;
}

/// Open bills per table, on this computer (works offline). The bill is
/// the cart's lines; `sent` remembers how much of each product already
/// went to the kitchen, so a kitchen ticket only has what's new.
class TableTabService {
  final _db = AppDatabase.instance;

  Future<Map<String, TableTabSummary>> openTabs() async {
    final rows = await _db.db.query('table_tabs');
    final out = <String, TableTabSummary>{};
    for (final r in rows) {
      final items = _decodeItems(r['items'] as String?);
      if (items.isEmpty) continue;
      final table = r['table_name'] as String;
      out[table] = TableTabSummary(
        table: table,
        total: items.fold(0, (a, i) => a + i.lineTotal),
        items: items.fold(0, (a, i) => a + i.qty),
        openedAt: DateTime.tryParse('${r['opened_at']}Z')?.toLocal(),
      );
    }
    return out;
  }

  /// The bill's lines with today's products (missing products are dropped).
  Future<List<CartItem>> load(String table) async {
    final rows = await _db.db.query(
      'table_tabs',
      where: 'table_name = ?',
      whereArgs: [table],
    );
    if (rows.isEmpty) return const [];
    final saved = _decodeItems(rows.first['items'] as String?);
    final out = <CartItem>[];
    for (final s in saved) {
      final p = await _db.db.query(
        'products',
        where: 'id = ?',
        whereArgs: [s.productId],
      );
      if (p.isEmpty) continue;
      out.add(
        CartItem(
          product: ProductEntity.fromMap(p.first),
          qty: s.qty,
          unitPrice: s.unitPrice,
          discount: s.discount,
        ),
      );
    }
    return out;
  }

  Future<void> save(String table, List<CartItem> items) async {
    if (items.isEmpty) {
      // Keep nothing for an empty bill (but remember what was sent until
      // the table is paid or cleared).
      await _db.db.update(
        'table_tabs',
        {'items': '[]', 'updated_at': DateTime.now().toIso8601String()},
        where: 'table_name = ?',
        whereArgs: [table],
      );
      return;
    }
    final encoded = jsonEncode([
      for (final i in items)
        {
          'productId': i.product.id,
          'name': i.product.name,
          'qty': i.qty,
          'unitPrice': i.unitPrice,
          'discount': i.discount,
        },
    ]);
    final updated = await _db.db.update(
      'table_tabs',
      {'items': encoded, 'updated_at': DateTime.now().toIso8601String()},
      where: 'table_name = ?',
      whereArgs: [table],
    );
    if (updated == 0) {
      await _db.db.insert('table_tabs', {
        'table_name': table,
        'items': encoded,
      });
    }
  }

  /// What's new since the last kitchen ticket (pure, for tests).
  static List<KitchenLine> newSince(
    List<CartItem> items,
    Map<String, double> sent,
  ) => [
    for (final i in items)
      if (i.qty - (sent['${i.product.id}'] ?? 0) > 0.0001)
        KitchenLine(i.qty - (sent['${i.product.id}'] ?? 0), i.product.name),
  ];

  /// Lines not sent to the kitchen yet.
  Future<List<KitchenLine>> unsent(String table, List<CartItem> items) async =>
      newSince(items, await _sent(table));

  Future<void> markSent(String table, List<CartItem> items) async {
    await save(table, items);
    await _db.db.update(
      'table_tabs',
      {
        'sent': jsonEncode({for (final i in items) '${i.product.id}': i.qty}),
      },
      where: 'table_name = ?',
      whereArgs: [table],
    );
  }

  /// Adds lines to a table's bill that already went to the kitchen (e.g. a
  /// QR order printed as it was added), keeping the rest of the bill's
  /// "not sent yet" lines as they are.
  Future<void> addSentLines(String table, List<CartItem> add) async {
    final items = [...await load(table)];
    final sent = Map<String, double>.of(await _sent(table));
    for (final a in add) {
      final i = items.indexWhere((x) => x.product.id == a.product.id);
      if (i >= 0) {
        items[i] = items[i].copyWith(qty: items[i].qty + a.qty);
      } else {
        items.add(a);
      }
      sent['${a.product.id}'] = (sent['${a.product.id}'] ?? 0) + a.qty;
    }
    await save(table, items);
    await _db.db.update(
      'table_tabs',
      {'sent': jsonEncode(sent)},
      where: 'table_name = ?',
      whereArgs: [table],
    );
  }

  /// The table is paid (or cleared): its bill is gone.
  Future<void> close(String table) =>
      _db.db.delete('table_tabs', where: 'table_name = ?', whereArgs: [table]);

  Future<Map<String, double>> _sent(String table) async {
    final rows = await _db.db.query(
      'table_tabs',
      columns: ['sent'],
      where: 'table_name = ?',
      whereArgs: [table],
    );
    if (rows.isEmpty) return const {};
    try {
      return (jsonDecode(rows.first['sent'] as String? ?? '{}') as Map).map(
        (k, v) => MapEntry('$k', (v as num).toDouble()),
      );
    } catch (_) {
      return const {};
    }
  }

  static List<_Saved> _decodeItems(String? raw) {
    try {
      return [
        for (final e in jsonDecode(raw ?? '[]') as List)
          _Saved(
            (e['productId'] as num).toInt(),
            (e['qty'] as num).toDouble(),
            (e['unitPrice'] as num).toDouble(),
            (e['discount'] as num?)?.toDouble() ?? 0,
          ),
      ];
    } catch (_) {
      return const [];
    }
  }
}

class _Saved {
  const _Saved(this.productId, this.qty, this.unitPrice, this.discount);
  final int productId;
  final double qty;
  final double unitPrice;
  final double discount;
  double get lineTotal => unitPrice * qty - discount;
}
