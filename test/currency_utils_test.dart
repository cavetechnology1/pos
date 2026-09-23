import 'package:flutter_test/flutter_test.dart';

import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/utils/currency_utils.dart';

final _usd = const CurrencyEntity(
  code: 'USD',
  name: 'US Dollar',
  symbol: r'$',
  rateToBase: 1,
);
// LBP configured the way a real shop would: not subdivided in practice.
final _lbp = const CurrencyEntity(
  code: 'LBP',
  name: 'Lebanese Pound',
  symbol: 'LBP',
  rateToBase: 90000,
  decimalPlaces: 0,
);
final _currencies = [_usd, _lbp];

void main() {
  group('convertAmount', () {
    test('base to display and back round-trips', () {
      final toLbp = convertAmount(
        amount: 3,
        fromCode: 'USD',
        toCode: 'LBP',
        currencies: _currencies,
      );
      expect(toLbp, 270000);
      final back = convertAmount(
        amount: toLbp,
        fromCode: 'LBP',
        toCode: 'USD',
        currencies: _currencies,
      );
      expect(back, closeTo(3, 1e-9));
    });

    test('same currency is a no-op even if not in the list', () {
      expect(
        convertAmount(amount: 5, fromCode: 'XYZ', toCode: 'XYZ', currencies: const []),
        5,
      );
    });

    test('an unknown currency code returns the amount unconverted rather than throwing', () {
      expect(
        convertAmount(amount: 5, fromCode: 'USD', toCode: 'EUR', currencies: _currencies),
        5,
      );
    });

    test('a currency with rate 0 (bad data) never divides by zero or explodes the result', () {
      final zeroRate = const CurrencyEntity(
        code: 'ZZZ',
        name: 'Bad',
        symbol: 'Z',
        rateToBase: 0,
      );
      final withBad = [..._currencies, zeroRate];
      expect(
        convertAmount(amount: 5, fromCode: 'ZZZ', toCode: 'USD', currencies: withBad),
        5,
      );
      expect(
        convertAmount(amount: 5, fromCode: 'USD', toCode: 'ZZZ', currencies: withBad),
        5,
      );
    });
  });

  group('formatAmount / displayMoney respect a currency\'s own decimal places', () {
    test('LBP (configured with 0 decimal places) formats with no decimals', () {
      expect(formatAmount(270000, currency: _lbp), '270000');
    });

    test('USD (default 2) still shows cents', () {
      expect(formatAmount(3.5, currency: _usd), '3.50');
    });

    test('an unknown currency falls back to 2 places', () {
      expect(formatAmount(3.5, currency: null), '3.50');
    });

    test('displayMoney in LBP shows a whole number, not fake cents', () {
      expect(
        displayMoney(amount: 3, baseCode: 'USD', displayCode: 'LBP', currencies: _currencies),
        'LBP 270000',
      );
    });
  });

  group('roundToCurrencyPlaces', () {
    test('rounds LBP (0 places) to a whole number - a physically handable amount', () {
      expect(roundToCurrencyPlaces(270000.37, _lbp), 270000);
      expect(roundToCurrencyPlaces(270000.5, _lbp), 270001);
    });

    test('USD (2 places) rounds to the nearest cent', () {
      expect(roundToCurrencyPlaces(3.456, _usd), closeTo(3.46, 1e-9));
    });

    test('an unknown currency rounds to 2 places by default', () {
      expect(roundToCurrencyPlaces(3.456, null), closeTo(3.46, 1e-9));
    });
  });
}
