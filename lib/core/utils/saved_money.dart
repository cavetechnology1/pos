/// Display-only policy for recorded amounts. Never mutates or converts money.
/// Accept only binary representation noise, not a real recorded fraction.
bool fitsSavedMoneyPrecision(double value, int places) {
  if (!value.isFinite || places < 0 || places > 4) return false;
  final factor = [1, 10, 100, 1000, 10000][places];
  if (value.abs() * factor > 9007199254740991) return false;
  final rounded = double.parse(value.toStringAsFixed(places));
  final magnitude = value.abs() > rounded.abs() ? value.abs() : rounded.abs();
  final tolerance = 8 * 2.220446049250313e-16 * magnitude;
  if (tolerance >= 0.01 / factor) return false;
  if (value == rounded) return true;
  if (value != 0 && rounded == 0) return false;
  return (value - rounded).abs() <= tolerance;
}

/// One consistent precision decision for a set of saved source amounts.
/// Computed receipt values retain this source decision, rather than treating
/// accumulation noise in a derived sum as a new source-grid conflict.
class SavedMoneyPrecision {
  SavedMoneyPrecision(this.places, Iterable<double> sourceAmounts)
    : amounts = List<double>.unmodifiable(sourceAmounts);

  final int? places;
  final List<double> amounts;
  bool get hasPrecision => places != null && places! >= 0 && places! <= 4;
  late final bool hasFiniteAmounts = amounts.every((value) => value.isFinite);
  late final bool unsafePrecision =
      hasPrecision &&
      amounts.any((value) => !fitsSavedMoneyPrecision(value, places!));
  late final bool usable = hasPrecision && hasFiniteAmounts && !unsafePrecision;

  String formatNumber(double value) =>
      usable && value.isFinite
          ? value.toStringAsFixed(places!)
          : value.toString();
}

/// Sum only compatible saved values as exact integer minor units. Empty or
/// unsafe inputs have no monetary result, not an invented zero. Render the
/// integer directly: conversion back through double can erase a minor unit.
String? sumSavedMoney(Iterable<double> values, int? places) {
  final sum = SavedMoneySum(places);
  if (!sum.valid) return null;
  for (final value in values) {
    sum.add(value);
    if (!sum.valid) return null;
  }
  return sum.formatted;
}

/// Adds recorded values incrementally while retaining exact minor units.
class SavedMoneySum {
  SavedMoneySum(this._places);

  final int? _places;
  BigInt _units = BigInt.zero;
  bool _hasValue = false;
  late bool _valid = _places != null && _places >= 0 && _places <= 4;
  static final _maxUnits = BigInt.from(9007199254740991);

  bool get valid => _valid;

  void add(double value) {
    if (!_valid) return;
    if (!fitsSavedMoneyPrecision(value, _places!)) {
      _valid = false;
      return;
    }
    final fixed = value.toStringAsFixed(_places);
    _units += BigInt.parse(fixed.replaceAll('.', ''));
    _hasValue = true;
  }

  String? get formatted {
    if (!_valid || !_hasValue || _units.abs() > _maxUnits) return null;
    final places = _places!;
    final digits = _units.abs().toString().padLeft(places + 1, '0');
    final number =
        places == 0
            ? digits
            : '${digits.substring(0, digits.length - places)}.${digits.substring(digits.length - places)}';
    return '${_units.isNegative ? '-' : ''}$number';
  }
}
