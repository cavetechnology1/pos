import 'package:flutter_test/flutter_test.dart';

import 'package:cave_pos/core/utils/accounting.dart';

void main() {
  VatSale s(String d, double total, {double tax = 0, String status = 'completed'}) =>
      (date: DateTime.parse(d), total: total, tax: tax, status: status);

  test('VAT inside VAT-inclusive prices, by month (as the web)', () {
    expect(vatIn(111, 11), 11);
    final r = vatSummary([
      s('2026-09-10', 111),
      s('2026-10-02', 222),
      s('2026-10-03', 50, tax: 5),
      s('2026-10-04', 999, status: 'refunded'),
    ], rate: 11);
    expect(r.months.map((m) => m.key), ['2026-09', '2026-10']);
    expect(r.months[1].sales, 272);
    expect(r.months[1].vat, 27);
    expect(r.months[1].net, 245);
    expect(r.total.orders, 3);
    expect(r.total.vat, 38);
  });

  test('CSV cells and the BOM', () {
    expect(csvCell('a,b'), '"a,b"');
    expect(csvCell('=SUM(A1)'), "'=SUM(A1)");
    expect(csvCell('-5'), '-5');
    expect(toCsv(['A', 'B'], [[1, 'x']]).startsWith('﻿A,B\r\n1,x'), isTrue);
    expect(csvNum(111.0), 111);
  });
}
