/// Release boundary while independent POS services are qualified.
/// Legacy code and local records are retained, but the retail release must not
/// dispatch to Cave Shops. The opt-in exists only for archived protocol tests.
abstract final class PosProductBoundary {
  static const legacyShopsEnabled = bool.fromEnvironment(
    'CAVE_POS_LEGACY_SHOPS_ENABLED',
    defaultValue: false,
  );
  // Restaurant builds live in a separate product; archived tests may opt in.
  static const restaurantEnabled = bool.fromEnvironment(
    'CAVE_POS_RESTAURANT_ENABLED',
    defaultValue: false,
  );

  static bool mayAssignRole(String role, {String? existingRole}) =>
      restaurantEnabled ||
      role == existingRole ||
      (role != 'waiter' && role != 'kitchen');

  static const backendProjectId = 'cave-pos';
  // Provisioning and central product registration have not been qualified.
  static const independentBackendReady = false;
}
