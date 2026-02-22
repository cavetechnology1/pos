import 'package:cave_pos/core/models/entities.dart';

CurrencyEntity? currencyByCode(
  List<CurrencyEntity> currencies,
  String code,
) {
  for (final currency in currencies) {
    if (currency.code == code) return currency;
  }
  return null;
}

double convertAmount({
  required double amount,
  required String fromCode,
  required String toCode,
  required List<CurrencyEntity> currencies,
}) {
  if (fromCode == toCode) return amount;
  final from = currencyByCode(currencies, fromCode);
  final to = currencyByCode(currencies, toCode);
  if (from == null || to == null || from.rateToBase == 0) return amount;
  return (amount / from.rateToBase) * to.rateToBase;
}

/// Returns a formatted amount string (e.g. "$ 12.50") in the display currency.
String displayMoney({
  required double amount,
  required String baseCode,
  required String displayCode,
  required List<CurrencyEntity> currencies,
}) {
  final converted = convertAmount(
    amount: amount,
    fromCode: baseCode,
    toCode: displayCode,
    currencies: currencies,
  );
  final currency = currencyByCode(currencies, displayCode);
  final prefix =
      currency?.symbol.isNotEmpty == true
          ? '${currency!.symbol} '
          : '$displayCode ';
  return '$prefix${converted.toStringAsFixed(2)}';
}

/// Returns a formatted sell price string for a product in the display currency.
String productPriceLabel({
  required ProductEntity product,
  required List<CurrencyEntity> currencies,
  required String displayCode,
}) {
  final converted = convertAmount(
    amount: product.sellPrice,
    fromCode: product.currencyCode,
    toCode: displayCode,
    currencies: currencies,
  );
  final displayCurrency = currencyByCode(currencies, displayCode);
  final symbol =
      displayCurrency?.symbol.isNotEmpty == true
          ? displayCurrency!.symbol
          : displayCode;
  return '$symbol ${converted.toStringAsFixed(2)}';
}
