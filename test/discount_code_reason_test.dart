import 'package:flutter_test/flutter_test.dart';
import 'package:cave_pos/core/l10n/translations_ar.dart';
import 'package:cave_pos/core/l10n/translations_en.dart';
import 'package:cave_pos/core/models/discount_code.dart';

void main() {
  final now = DateTime.now();
  DiscountCode code({DateTime? start, DateTime? end, int? limit, int used = 0, bool active = true}) =>
      DiscountCode(
        id: 'd',
        code: 'SAVE',
        value: 10,
        startDate: start,
        endDate: end,
        usageLimit: limit,
        usageCount: used,
        isActive: active,
      );

  test('an expired code says it expired, in both languages', () {
    final reasons = {
      code(end: now.subtract(const Duration(days: 1))): 'discountCodeExpired',
      code(start: now.add(const Duration(days: 1))): 'discountCodeNotStarted',
      code(limit: 1, used: 1): 'discountCodeUsedUp',
      code(active: false): 'discountCodeInactive',
    };
    reasons.forEach((c, key) {
      expect(c.isValid(), isFalse);
      expect(DiscountCode.reasonKey(c.invalidReason()), key);
      expect(translationsEn[key], isNotNull, reason: key);
      expect(translationsAr[key], isNotNull, reason: key);
    });
    expect(code().invalidReason(), isNull);
  });
}
