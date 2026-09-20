import 'package:flutter_test/flutter_test.dart';

import 'package:cave_pos/core/auth/permissions.dart';

void main() {
  test('owner can do everything', () {
    for (final p in Permission.values) {
      expect(roleCan('owner', p), isTrue, reason: '$p');
    }
  });

  test('cashier can do none of the gated things', () {
    for (final p in Permission.values) {
      expect(roleCan('cashier', p), isFalse, reason: '$p');
    }
  });

  test('manager can run the shop day to day, but not touch users/backup/account', () {
    expect(roleCan('manager', Permission.manageCatalog), isTrue);
    expect(roleCan('manager', Permission.manageCustomers), isTrue);
    expect(roleCan('manager', Permission.viewAnalytics), isTrue);
    expect(roleCan('manager', Permission.manualDiscount), isTrue);
    expect(roleCan('manager', Permission.viewAllOrders), isTrue);
    expect(roleCan('manager', Permission.manageShopSettings), isTrue);

    expect(roleCan('manager', Permission.manageUsers), isFalse);
    expect(roleCan('manager', Permission.manageBackup), isFalse);
    expect(roleCan('manager', Permission.manageAccountAndCloud), isFalse);
  });

  test('an unknown or missing role is treated as least-privileged, not trusted', () {
    for (final p in Permission.values) {
      expect(roleCan(null, p), isFalse, reason: '$p');
      expect(roleCan('nonsense', p), isFalse, reason: '$p');
    }
  });
}
