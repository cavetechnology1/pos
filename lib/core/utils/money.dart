/// A currency snapshot uses at most four fractional digits. Convert to integer
/// minor units at persistence/settlement boundaries, not only when displaying it.
class MoneyPrecision {
  MoneyPrecision(int decimalPlaces) : places = decimalPlaces.clamp(0, 4);
  final int places;
  int get factor => [1, 10, 100, 1000, 10000][places];

  int units(double amount) {
    if (!amount.isFinite || amount.abs() * factor > 9007199254740991) {
      throw ArgumentError('Invalid monetary amount');
    }
    // The shortest decimal representation preserves operator-entered decimal
    // ties (1.005 USD -> 1.01), unlike a binary-double multiplication alone.
    final parts = amount.abs().toString().toLowerCase().split('e');
    final mantissa = parts.first;
    final fractional =
        mantissa.contains('.')
            ? mantissa.length - mantissa.indexOf('.') - 1
            : 0;
    final digits = BigInt.parse(mantissa.replaceAll('.', ''));
    final shift =
        places + (parts.length == 2 ? int.parse(parts.last) : 0) - fractional;
    final ten = BigInt.from(10);
    final rounded =
        shift >= 0
            ? digits * ten.pow(shift)
            : (digits + ten.pow(-shift) ~/ BigInt.two) ~/ ten.pow(-shift);
    return (amount.isNegative ? -rounded : rounded).toInt();
  }

  double value(int units) => units / factor;
  double round(double amount) => value(units(amount));
}
