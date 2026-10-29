/// Safe recovery messages for server-authorized creation and owner quotas.
String shopLifecycleError(String raw, {required bool arabic}) {
  bool has(String value) => raw.contains(value);
  if (has('SHOP_QUOTA_REVIEW_REQUIRED')) {
    return arabic
        ? 'يلزم أن يؤكّد مسؤول كهف حد المتاجر لهذا الحساب قبل إنشاء متجر آخر. متاجرك الحالية محفوظة.'
        : 'A Cave administrator must confirm this account’s shop quota before another shop is created. Existing shops are preserved.';
  }
  if (has('SHOP_LIMIT_REACHED')) {
    return arabic
        ? 'وصلت إلى حد المتاجر التي تملكها. المتاجر المؤرشفة محسوبة، ولا تُحسب عضوية الإدارة في متاجر الآخرين.'
        : 'You reached your owned-shop limit. Archived shops count; staff/admin memberships do not.';
  }
  if (has('PENDING_SHOP_CREATION_REVIEW_REQUIRED') ||
      has('SHOP_RECEIPT_REVIEW_REQUIRED') ||
      has('REQUEST_ID_REUSED') ||
      has('SHOP_CHANGED') ||
      has('OPERATION_STORAGE_UNAVAILABLE')) {
    return arabic
        ? 'عملية المتجر بانتظار التأكيد. أعد المحاولة بالبيانات والحساب الأصليين أو ألغِ الطلب المعلّق بأمان قبل تغييره.'
        : 'The shop operation is awaiting confirmation. Retry the original details and account, or safely cancel the pending request before changing it.';
  }
  if (has('OWNER_ACCOUNT_REQUIRED') ||
      has('OWNER_IDENTITY_REVIEW_REQUIRED') ||
      has('VERIFIED_OWNER_REQUIRED')) {
    return arabic
        ? 'يلزم حساب مالك متحقق منه ومسموح له بإنشاء المتجر. راجع الحساب مع مسؤول كهف.'
        : 'A verified, eligible owner account is required. Review the account with a Cave administrator.';
  }
  if (has('ACCOUNT_CHANGED')) {
    return arabic
        ? 'تغيّر الحساب. أعد العملية بالحساب الأصلي.'
        : 'The account changed. Retry with the original account.';
  }
  if (has('CLIENT_UPGRADE_REQUIRED')) {
    return arabic
        ? 'يلزم تحديث التطبيق والخادم قبل إدارة المتاجر.'
        : 'Update the app and server before managing shops.';
  }
  if (has('CENTRAL_SIGN_IN_REQUIRED') ||
      has('SIGN_IN_REQUIRED') ||
      has('central_sign_in_required') ||
      has('unauthenticated')) {
    return arabic
        ? 'سجّل الدخول عبر حساب كهف ثم أعد المحاولة.'
        : 'Sign in through Cave Accounts, then retry.';
  }
  return raw;
}
