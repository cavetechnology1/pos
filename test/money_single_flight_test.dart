import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:cave_pos/core/utils/money.dart';
import 'package:cave_pos/core/utils/currency_utils.dart';
import 'package:cave_pos/core/utils/single_flight_action.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/providers/providers.dart';

void main() {
  test(
    'minor units handle decimal ties, binary residue and three/four places',
    () {
      expect(MoneyPrecision(2).round(1.005), 1.01);
      expect(MoneyPrecision(2).round(-1.005), -1.01);
      expect(MoneyPrecision(2).round(0.1 + 0.2), 0.3);
      expect(MoneyPrecision(3).round(1.001), 1.001);
      expect(MoneyPrecision(4).round(0.00015), 0.0002);
      expect(() => MoneyPrecision(2).units(double.nan), throwsArgumentError);
      expect(
        () => MoneyPrecision(2).units(double.infinity),
        throwsArgumentError,
      );
    },
  );
  test(
    'catalogue price and cost are converted once into the cart base currency',
    () {
      const product = ProductEntity(
        id: 1,
        name: 'Synthetic',
        sku: 'X',
        barcode: 'X',
        costPrice: 45000,
        sellPrice: 90000,
        discountPrice: 81000,
        stockQty: 10,
        lowStockThreshold: 1,
        currencyCode: 'LBP',
      );
      const currencies = [
        CurrencyEntity(
          code: 'USD',
          name: 'Dollar',
          symbol: r'$',
          rateToBase: 1,
        ),
        CurrencyEntity(
          code: 'LBP',
          name: 'Pound',
          symbol: 'LBP',
          rateToBase: 90000,
        ),
      ];
      final converted = productForBaseCurrency(
        product: product,
        baseCurrency: 'USD',
        currencies: currencies,
      );
      expect(converted.sellPrice, 1);
      expect(converted.costPrice, 0.5);
      expect(converted.discountPrice, 0.9);
      expect(converted.currencyCode, 'USD');
      expect(
        productForBaseCurrency(
          product: converted,
          baseCurrency: 'USD',
          currencies: currencies,
        ).sellPrice,
        1,
      );
      expect(
        () => productForBaseCurrency(
          product: product,
          baseCurrency: 'USD',
          currencies: [],
        ),
        throwsArgumentError,
      );
    },
  );
  test(
    'single-flight blocks rapid re-entry before asynchronous preparation completes',
    () async {
      final gate = Completer<void>();
      var calls = 0;
      final flight = SingleFlightAction();
      final first = flight.run(() async {
        calls++;
        await gate.future;
      });
      await flight.run(() async {
        calls++;
      });
      expect(calls, 1);
      expect(flight.busy, true);
      gate.complete();
      await first;
      expect(flight.busy, false);
      await expectLater(
        flight.run(() async {
          throw StateError('synthetic failure');
        }),
        throwsStateError,
      );
      expect(flight.busy, false);
      await flight.run(() async {
        calls++;
      });
      expect(calls, 2);
    },
  );
  test(
    'cart, split subtotal and component rounding agree before payment is entered',
    () {
      const product = ProductEntity(
        id: 1,
        name: 'Synthetic weighted item',
        sku: 'X',
        barcode: 'X',
        costPrice: 0,
        sellPrice: 0.1,
        stockQty: 10,
        lowStockThreshold: 1,
        currencyCode: 'USD',
      );
      final cart = CartNotifier(decimalPlaces: () => 2);
      addTearDown(cart.dispose);
      cart.replaceAll(
        List.generate(
          3,
          (_) => const CartItem(product: product, qty: 0.333, unitPrice: 0.1),
        ),
      );
      expect(cart.subtotal, 0.09);
      expect(cart.subtotalFor(cart.state.take(2)), 0.06);
      expect(cart.total(tax: 0.005), 0.1);
      expect(formatAmount(0.001, decimalPlaces: 3), '0.001');
      expect(
        formatMoney(0.001, null, code: 'JOD', decimalPlaces: 3),
        contains('0.001'),
      );
    },
  );
}
