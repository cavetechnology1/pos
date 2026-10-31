/// Tax and exports for the shop's accountant - the same rules as the web
/// (src/features/reports/accounting.js) and the phone app.
///
/// VAT: prices include VAT, so a sale's VAT is the part of its total at
/// [rate]: total × rate / (100 + rate); a sale that recorded its own tax
/// counts that. Refunded sales don't count.
library;

double _round2(double v) => (v * 100).roundToDouble() / 100;

double vatIn(double total, double rate) =>
    rate > 0 ? _round2(total * rate / (100 + rate)) : 0;

class VatMonth {
  VatMonth(this.key);
  final String key; // yyyy-MM
  double sales = 0;
  double vat = 0;
  int orders = 0;
  double get net => _round2(sales - vat);
}

/// A sale for the summary: when, its total, its recorded tax, its status.
typedef VatSale = ({DateTime date, double total, double tax, String status});

({List<VatMonth> months, VatMonth total}) vatSummary(
  List<VatSale> sales, {
  required double rate,
}) {
  final months = <String, VatMonth>{};
  final total = VatMonth('total');
  for (final s in sales) {
    if (s.status == 'refunded' || s.status == 'cancelled') continue;
    final key = '${s.date.year}-${s.date.month.toString().padLeft(2, '0')}';
    final vat =
        s.status == 'return_credit'
            ? s.tax
            : s.tax != 0
            ? s.tax
            : vatIn(s.total, rate);
    final m = months.putIfAbsent(key, () => VatMonth(key));
    m.sales += s.total;
    m.vat += vat;
    if (s.status != 'return_credit') m.orders += 1;
    total.sales += s.total;
    total.vat += vat;
    if (s.status != 'return_credit') total.orders += 1;
  }
  for (final m in [...months.values, total]) {
    m.sales = _round2(m.sales);
    m.vat = _round2(m.vat);
  }
  final list = months.values.toList()..sort((a, b) => a.key.compareTo(b.key));
  return (months: list, total: total);
}

/// A CSV cell: quoted when needed, safe from spreadsheet formulas.
String csvCell(Object? v) {
  var s = v == null ? '' : '$v';
  if (RegExp(r'^[=+\-@\t\r]').hasMatch(s) &&
      !RegExp(r'^-?\d+(\.\d+)?$').hasMatch(s)) {
    s = "'$s";
  }
  return RegExp(r'[",\n\r]').hasMatch(s) ? '"${s.replaceAll('"', '""')}"' : s;
}

/// CSV text with a BOM (so Excel reads Arabic).
String toCsv(List<Object?> header, List<List<Object?>> rows) =>
    '﻿${[header, ...rows].map((r) => r.map(csvCell).join(',')).join('\r\n')}\r\n';

String isoDay(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// A number as the CSV shows it: no trailing .0.
Object csvNum(double v) {
  final r = _round2(v);
  return r == r.roundToDouble() ? r.toInt() : r;
}
