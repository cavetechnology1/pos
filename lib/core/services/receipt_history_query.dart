import 'dart:collection';

import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/models/receipt_history.dart';
import 'package:cave_pos/core/utils/order_date_time.dart';
import 'package:cave_pos/core/utils/saved_money.dart';
import 'package:cave_pos/core/utils/search_text.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<ReceiptHistoryPage> queryReceiptHistory(
  Database database,
  Transaction db,
  ReceiptHistoryQuery query, {
  required bool includeArchived,
  required int? userId,
  required bool Function() isCancelled,
  ReceiptHistoryPage? overview,
}) async {
  if (query.page < 0 || query.size < 1 || query.size > 100) {
    throw ArgumentError('Invalid receipt history page');
  }

  final scope = (
    search: query.search,
    from: query.from,
    method: query.method,
    customerReference: query.customerReference,
    includeArchived: includeArchived,
    userId: userId,
  );
  // Capture both kinds of writes inside the same SQLite transaction as the
  // orders. Keep the handle because SQLite can reuse counters after reopen.
  final version =
      (await db.rawQuery(
        'SELECT total_changes() AS local_changes, data_version FROM pragma_data_version',
      )).single;
  final databaseRevision = (
    database: database,
    local: version['local_changes'] as int,
    external: version['data_version'] as int,
  );
  if (overview?.scope != scope ||
      !identical(overview?.databaseRevision?.database, database) ||
      overview?.databaseRevision != databaseRevision) {
    overview = null;
  }

  final filters = [
    if (!includeArchived) 'o.is_archived = 0',
    if (userId != null) 'o.user_id = ?',
  ];
  final args = [if (userId != null) userId];
  if (isCancelled()) throw StateError('Receipt history query cancelled');
  final page =
      overview == null
          ? query.page
          : query.page.clamp(0, _lastPage(overview.count, query.size));
  if (overview != null && query.search.isEmpty && query.from == null) {
    // Normal page navigation only needs the indexed receipt slice. Totals
    // remain scoped to the same committed order/filter revision in Riverpod.
    final directFilters = [
      ...filters,
      if (query.method != 'all') 'o.payment_method = ?',
    ];
    final rows = await db.rawQuery(
      '''
      SELECT page.*, c.name AS current_name
      FROM (
        SELECT o.* FROM orders o
        ${directFilters.isEmpty ? '' : 'WHERE ${directFilters.join(' AND ')}'}
        ORDER BY o.created_at DESC, o.id DESC
        LIMIT ? OFFSET ?
      ) page
      LEFT JOIN customers c ON c.id = page.customer_id
      ORDER BY page.created_at DESC, page.id DESC
    ''',
      [
        ...args,
        if (query.method != 'all') query.method,
        query.size,
        page * query.size,
      ],
    );
    if (isCancelled()) throw StateError('Receipt history query cancelled');
    final expected = (overview.count - page * query.size).clamp(0, query.size);
    if (rows.length == expected) {
      return ReceiptHistoryPage(
        orders: rows.map(OrderEntity.fromMap).toList(),
        page: page,
        count: overview.count,
        methods: overview.methods,
        currentNames: {
          for (final row in rows)
            if (row['customer_id'] case final int id)
              if (row['current_name'] case final String name) id: name.trim(),
        },
        summary: overview.summary,
        scope: scope,
        databaseRevision: databaseRevision,
      );
    }
    // If a write landed before its invalidation, fetch again in this snapshot.
    overview = null;
  }

  final methods = <String>{};
  final summary = ReceiptHistorySummary();
  final requested = <int, String?>{};
  final tail = Queue<(int, String?)>();
  final offset = (overview == null ? query.page : page) * query.size;
  var count = 0;
  String? cursorDate;
  int? cursorId;
  const batchSize = 1024;
  scan:
  while (true) {
    if (isCancelled()) throw StateError('Receipt history query cancelled');
    final where = [
      ...filters,
      if (cursorDate != null) '(o.created_at, o.id) < (?, ?)',
    ];
    final rows = await db.rawQuery(
      '''
      SELECT o.id, o.created_at, o.customer_id, o.customer_name,
             c.name AS current_name,
             COALESCE(o.remote_receipt_number, o.receipt_number) AS receipt,
             o.payment_method, o.status, o.total_amount, o.paid_amount,
             o.due_amount, o.currency_code, o.currency_decimal_places
      FROM orders o
      LEFT JOIN customers c ON c.id = o.customer_id
      ${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}'}
      ORDER BY o.created_at DESC, o.id DESC
      LIMIT $batchSize
    ''',
      [
        ...args,
        if (cursorDate != null) ...[cursorDate, cursorId],
      ],
    );
    if (isCancelled()) throw StateError('Receipt history query cancelled');
    for (final row in rows) {
      final method = row['payment_method'] as String;
      if (overview == null && method.isNotEmpty) methods.add(method);
      if (query.method != 'all' && query.method != method) continue;
      if (query.from case final from?) {
        final date = parseOrderLocalDateTime(row['created_at'] as String);
        if (date == null || date.isBefore(from)) continue;
      }
      final total = (row['total_amount'] as num).toDouble();
      final paid = (row['paid_amount'] as num).toDouble();
      final due = (row['due_amount'] as num).toDouble();
      final places = row['currency_decimal_places'] as int?;
      final currentName = (row['current_name'] as String?)?.trim();
      final q = query.search;
      if (q.isNotEmpty &&
          !(row['receipt'] as String).toLowerCase().contains(q) &&
          !method.toLowerCase().contains(q) &&
          !(row['status'] as String).toLowerCase().contains(q) &&
          !total.toStringAsFixed(2).contains(q) &&
          !SavedMoneyPrecision(places, [
            total,
            paid,
            due,
          ]).formatNumber(total).toLowerCase().contains(q) &&
          !matchesSearch(q, [
            receiptHistoryCustomerLabel(
              row['customer_name'] as String?,
              row['customer_id'] as int?,
              currentName,
              query.customerReference,
            ),
          ])) {
        continue;
      }
      if (overview == null) {
        summary.add(
          currency: row['currency_code'] as String,
          places: places,
          total: total,
          paid: paid,
          due: due,
        );
      }
      final id = row['id'] as int;
      if (count >= offset && requested.length < query.size) {
        requested[id] = currentName;
        if (overview != null && requested.length == query.size) break scan;
      }
      if (overview == null && requested.isEmpty) {
        if (tail.length == query.size) tail.removeFirst();
        tail.addLast((id, currentName));
      }
      count++;
    }
    if (rows.length < batchSize) break;
    cursorDate = rows.last['created_at'] as String;
    cursorId = rows.last['id'] as int;
  }

  if (overview != null &&
      requested.length != (overview.count - offset).clamp(0, query.size)) {
    return queryReceiptHistory(
      database,
      db,
      query,
      includeArchived: includeArchived,
      userId: userId,
      isCancelled: isCancelled,
    );
  }
  final filteredCount = overview?.count ?? count;
  final selectedPage = query.page.clamp(
    0,
    _lastPage(filteredCount, query.size),
  );
  final selected =
      overview != null || selectedPage == query.page
          ? requested
          : Map.fromEntries(
            tail
                .skip(tail.length - (count - selectedPage * query.size))
                .map((entry) => MapEntry(entry.$1, entry.$2)),
          );
  final details =
      selected.isEmpty
          ? const <Map<String, Object?>>[]
          : await db.query(
            'orders',
            where: 'id IN (${List.filled(selected.length, '?').join(', ')})',
            whereArgs: selected.keys.toList(),
          );
  final orders = {
    for (final row in details) row['id'] as int: OrderEntity.fromMap(row),
  };
  return ReceiptHistoryPage(
    orders: [for (final id in selected.keys) orders[id]!],
    page: selectedPage,
    count: filteredCount,
    methods: overview?.methods ?? (methods.toList()..sort()),
    currentNames: {
      for (final entry in selected.entries)
        if (entry.value case final name?)
          if (orders[entry.key]?.customerId case final customerId?)
            customerId: name,
    },
    summary: overview?.summary ?? summary,
    scope: scope,
    databaseRevision: databaseRevision,
  );
}

int _lastPage(int count, int size) => count == 0 ? 0 : (count - 1) ~/ size;
