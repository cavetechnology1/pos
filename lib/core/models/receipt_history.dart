import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/utils/saved_money.dart';

typedef ReceiptHistoryQuery =
    ({
      String search,
      DateTime? from,
      String method,
      int page,
      int size,
      String customerReference,
    });

typedef ReceiptHistoryScope =
    ({
      String search,
      DateTime? from,
      String method,
      String customerReference,
      bool includeArchived,
      int? userId,
    });

class ReceiptHistoryPage {
  const ReceiptHistoryPage({
    required this.orders,
    required this.page,
    required this.count,
    required this.methods,
    required this.currentNames,
    required this.summary,
    this.scope,
    this.databaseRevision,
  });

  final List<OrderEntity> orders;
  final int page;
  final int count;
  final List<String> methods;
  final Map<int, String> currentNames;
  final ReceiptHistorySummary summary;
  final ReceiptHistoryScope? scope;
  final ({Object database, int local, int external})? databaseRevision;
}

String receiptHistoryCustomerLabel(
  String? saved,
  int? customerId,
  String? current,
  String customerReference,
) {
  if (saved != null && saved.trim().isNotEmpty) return saved;
  if (customerId == null) return '—';
  return current?.trim().isNotEmpty == true
      ? current!.trim()
      : customerReference.replaceAll('{id}', '$customerId');
}

class ReceiptHistorySummary {
  final _currencies = <String, ReceiptHistoryCurrency>{};
  int _missingCurrency = 0;

  Iterable<ReceiptHistoryCurrency> get currencies => _currencies.values;
  int get missingCurrency => _missingCurrency;

  void add({
    required String currency,
    required int? places,
    required double total,
    required double paid,
    required double due,
  }) {
    if (currency.trim().isEmpty) {
      _missingCurrency++;
      return;
    }
    (_currencies[currency] ??= ReceiptHistoryCurrency._(currency, places))._add(
      places,
      total,
      paid,
      due,
    );
  }
}

class ReceiptHistoryCurrency {
  ReceiptHistoryCurrency._(this.code, this._places)
    : _total = SavedMoneySum(_places),
      _due = SavedMoneySum(_places);

  final String code;
  final int? _places;
  final SavedMoneySum _total;
  final SavedMoneySum _due;
  int _count = 0;
  bool _compatible = true;

  int get count => _count;
  String? get total => _compatible ? _total.formatted : null;
  String? get due => _compatible ? _due.formatted : null;

  void _add(int? places, double total, double paid, double due) {
    _count++;
    if (!_compatible) return;
    // Validate each original amount before clipping negative outstanding debt.
    _compatible =
        places == _places &&
        SavedMoneyPrecision(places, [total, paid, due]).usable;
    if (_compatible) {
      _total.add(total);
      _due.add(due > 0 ? due : 0);
    }
  }
}
