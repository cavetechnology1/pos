/// What a signed-in user is allowed to do, based on their role. This is a
/// UI-level boundary, not a security boundary against a technically
/// determined cashier on the same machine (this is a single local desktop
/// app with no server-side enforcement) - the point is to keep an honest
/// cashier from casually opening the catalog, seeing margins, reconfiguring
/// the shop, or giving away a discount nobody approved, in the ordinary
/// course of running a till.
enum Permission {
  /// Products/categories/brands, including cost price and CSV import/export.
  manageCatalog,

  /// Editing/deleting existing customers (adding a new one during a sale is
  /// always allowed, for every role).
  manageCustomers,

  /// Dashboard revenue widgets and the Analytics screen.
  viewAnalytics,

  /// Typing an arbitrary discount amount at checkout. A verified discount
  /// *code* is always allowed - its value is whatever the code says, not
  /// whatever the cashier types.
  manualDiscount,

  /// Seeing every order, not just the ones this user rang up.
  viewAllOrders,

  /// Shop branding, currencies, receipt layout, hardware, and other
  /// non-financial shop configuration.
  manageShopSettings,

  manageUsers,
  manageBackup,

  /// Sign-in, subscription/payment, and cloud sync linking.
  manageAccountAndCloud,
}

const Set<Permission> _ownerPermissions = {...Permission.values};

const Set<Permission> _managerPermissions = {
  Permission.manageCatalog,
  Permission.manageCustomers,
  Permission.viewAnalytics,
  Permission.manualDiscount,
  Permission.viewAllOrders,
  Permission.manageShopSettings,
};

const Set<Permission> _cashierPermissions = {};

const Map<String, Set<Permission>> rolePermissions = {
  'owner': _ownerPermissions,
  'manager': _managerPermissions,
  'cashier': _cashierPermissions,
};

/// `null` (e.g. auth-bypass sessions with no stored role) is treated as
/// the least-privileged role, never as implicitly trusted.
bool roleCan(String? role, Permission permission) =>
    (rolePermissions[role] ?? _cashierPermissions).contains(permission);

/// Route path -> permission required to reach it (absent/null = every
/// role). Keyed by the literal path rather than `Routes.*` so this stays a
/// leaf file with no dependency on app/router.dart, which itself depends on
/// this file for [Permission]-based routing decisions.
const Map<String, Permission?> routePermissions = {
  '/': Permission.viewAnalytics, // dashboard
  '/products': Permission.manageCatalog,
  '/categories': Permission.manageCatalog,
  '/brands': Permission.manageCatalog,
  '/analytics': Permission.viewAnalytics,
  '/profit': Permission.viewAnalytics,
  '/restock': Permission.manageCatalog,
};

bool roleCanReachRoute(String? role, String route) {
  final permission = routePermissions[route];
  return permission == null || roleCan(role, permission);
}
