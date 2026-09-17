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

/// Returns a formatted sell price string for a product in the display
/// currency. For a weight-based product, [product.sellPrice] is the price
/// per unit (see [ProductEntity.pricingMethod]), so the label is suffixed
/// with "/ unit" (e.g. "$ 4.50 / kg") rather than shown as a flat price.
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
  final base = '$symbol ${converted.toStringAsFixed(2)}';
  if (!product.isWeightBased) return base;
  return '$base / ${product.unit ?? 'kg'}';
}

/// Formats a raw quantity value (e.g. an order line's qty) for display: a
/// whole number shows with no decimals (e.g. "1"), matching pre-decimal
/// behavior for ordinary fixed-price items; a fractional value (only
/// possible for a weight-based item) shows up to 3 decimals (e.g. "0.348").
String formatQty(double qty) =>
    qty % 1 == 0 ? qty.toStringAsFixed(0) : qty.toStringAsFixed(3);

/// Formats a product's stock quantity for display: a weight-based product
/// shows 3 decimals with its unit (e.g. "0.348 kg"), since stock is now
/// decimal-capable; a fixed-price product shows a plain whole number (no
/// trailing ".0") since its qty is always a whole unit count in practice.
String productQtyLabel(ProductEntity product) {
  if (product.isWeightBased) {
    final unit = product.unit ?? 'kg';
    return '${product.stockQty.toStringAsFixed(3)} $unit';
  }
  final qty = product.stockQty;
  return qty % 1 == 0 ? qty.toStringAsFixed(0) : qty.toStringAsFixed(2);
}
