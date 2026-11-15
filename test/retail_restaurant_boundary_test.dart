import 'package:cave_pos/core/services/retail_table_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cave_pos/app/router.dart';
import 'package:cave_pos/core/services/pos_product_boundary.dart';
import 'package:cave_pos/features/restaurant/retail_restaurant_boundary.dart';
import 'package:cave_pos/features/sales/pos_screen.dart';

void main() {
  test('settled retail recovery loses table context for subsequent sales', () {
    final session = RetailTableSession('old');
    expect(session.table, 'old');
    // Split payments retain the session until the final bill is settled.
    expect(session.table, 'old');
    session.complete();
    expect(session.table, isNull);
    session.complete();
    expect(session.table, isNull);
  });
  test('retail cannot create restaurant staff but preserves old roles', () {
    expect(PosProductBoundary.restaurantEnabled, isFalse);
    for (final role in ['waiter', 'kitchen']) {
      expect(PosProductBoundary.mayAssignRole(role), isFalse);
      expect(
        PosProductBoundary.mayAssignRole(role, existingRole: role),
        isTrue,
      );
    }
    for (final role in ['owner', 'manager', 'cashier']) {
      expect(PosProductBoundary.mayAssignRole(role), isTrue);
    }
  });
  test('direct kitchen and table POS links cannot bypass retail boundary', () {
    expect(
      buildRoutePage(const RouteSettings(name: Routes.kitchen)),
      isA<RestaurantUnavailablePage>(),
    );
    expect(
      buildRoutePage(const RouteSettings(name: Routes.pos, arguments: 'old')),
      isA<RetailTableRecoveryPage>(),
    );
    expect(
      buildRoutePage(const RouteSettings(name: Routes.pos)),
      isA<PosScreen>(),
    );
  });
}
