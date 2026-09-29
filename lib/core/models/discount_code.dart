/// A shop's own POS checkout coupon, fetched live from Firestore's
/// `discount_codes` collection (see CloudSyncService.fetchDiscountCode) -
/// never cached locally, since this feature is online-only by design (see
/// pos_screen.dart's doc comment on why). Mirrors mobile's DiscountCode
/// entity and web's DiscountCode domain model exactly, including
/// isValid()/calculateDiscount(), so all three platforms apply a code
/// identically.
class DiscountCode {
  const DiscountCode({
    required this.id,
    required this.code,
    this.type = 'percentage',
    required this.value,
    this.minAmount = 0,
    this.maxDiscountAmount,
    this.startDate,
    this.endDate,
    this.usageLimit,
    this.usageCount = 0,
    this.isActive = true,
    this.shopId,
    this.forShopId,
  });

  final String id;
  final String code;
  final String type; // 'percentage' or 'fixed_amount'
  final num value;
  final num minAmount;
  final num? maxDiscountAmount;
  final DateTime? startDate;
  final DateTime? endDate;
  final int? usageLimit;
  final int usageCount;
  final bool isActive;

  /// Always this device's own linked shop when fetched via
  /// fetchDiscountCode (which queries by shopId) - never null in
  /// practice, but kept nullable to mirror the shared shape.
  final String? shopId;

  /// A personal Cave subscription code (e.g. a win-back offer) that only
  /// this one shop may use; null for codes anyone can use.
  final String? forShopId;

  bool isValid() => invalidReason() == null;

  /// Why the code can't be used right now, or null if it can:
  /// 'inactive' | 'notStarted' | 'expired' | 'usedUp' | 'otherShop'.
  String? invalidReason({String? forShop}) {
    if (forShopId != null && forShop != null && forShopId != forShop) {
      return 'otherShop';
    }
    if (!isActive) return 'inactive';
    final now = DateTime.now();
    if (startDate != null && now.isBefore(startDate!)) return 'notStarted';
    if (endDate != null && now.isAfter(endDate!)) return 'expired';
    if (usageLimit != null && usageCount >= usageLimit!) return 'usedUp';
    return null;
  }

  /// Translation key for [invalidReason].
  static String reasonKey(String? reason) => switch (reason) {
    'expired' => 'discountCodeExpired',
    'notStarted' => 'discountCodeNotStarted',
    'usedUp' => 'discountCodeUsedUp',
    'inactive' => 'discountCodeInactive',
    'otherShop' => 'discountCodeOtherShop',
    _ => 'discountCodeInvalid',
  };

  num calculateDiscount(num amount) {
    if (!isValid()) return 0;
    if (amount < minAmount) return 0;

    num discount = 0;
    if (type == 'percentage') {
      discount = (amount * value) / 100;
      if (maxDiscountAmount != null && discount > maxDiscountAmount!) {
        discount = maxDiscountAmount!;
      }
    } else {
      discount = value;
    }
    return discount > amount ? amount : discount;
  }
}
