import 'package:cave_pos/core/services/pos_product_boundary.dart';
import 'package:cave_pos/core/services/cloud_paid_lease_v3.dart';
import 'package:cave_pos/features/restaurant/retail_restaurant_boundary.dart';
import 'desktop_workspace.dart';
import 'package:flutter/material.dart';
import 'package:cave_pos/features/shared/premium_feature.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/auth/permissions.dart';
import 'package:cave_pos/features/auth/login_screen.dart';
import 'package:cave_pos/features/dashboard/dashboard_screen.dart';
import 'package:cave_pos/features/products/products_screen.dart';
import 'package:cave_pos/features/products/product_form_screen.dart';
import 'package:cave_pos/features/customers/customers_screen.dart';
import 'package:cave_pos/features/customers/customer_form_screen.dart';
import 'package:cave_pos/features/sales/pos_screen.dart';
import 'package:cave_pos/features/sales/order_history_screen.dart';
import 'package:cave_pos/features/dues/due_list_screen.dart';
import 'package:cave_pos/features/analytics/analytics_screen.dart';
import 'package:cave_pos/features/settings/settings_screen.dart';
import 'package:cave_pos/features/categories/categories_screen.dart';
import 'package:cave_pos/features/brands/brands_screen.dart';
import 'package:cave_pos/features/help/help_center_screen.dart';
import 'package:cave_pos/features/reports/expiry_screen.dart';
import 'package:cave_pos/features/reports/accounting_screen.dart';
import 'package:cave_pos/features/reports/profit_screen.dart';
import 'package:cave_pos/features/reports/expenses_screen.dart';
import 'package:cave_pos/features/reports/purchases_screen.dart';
import 'package:cave_pos/features/reports/daily_summary_screen.dart';
import 'package:cave_pos/core/utils/purchases.dart';
import 'package:cave_pos/features/reports/restock_screen.dart';
import 'package:cave_pos/features/restaurant/kitchen_board_screen.dart';
import 'package:cave_pos/features/restaurant/tables_screen.dart';

/// Named route constants.
class Routes {
  static const login = '/login';
  static const dashboard = '/';
  static const products = '/products';
  static const productForm = '/products/form';
  static const customers = '/customers';
  static const customerForm = '/customers/form';
  static const pos = '/pos';
  static const orderHistory = '/orders';
  static const dues = '/dues';
  static const analytics = '/analytics';
  static const settings = '/settings';
  static const categories = '/categories';
  static const brands = '/brands';
  static const featuresGuide = '/features-guide';
  static const profit = '/profit';
  static const accounting = '/accounting';
  static const expiry = '/expiry';
  static const expenses = '/expenses';
  static const purchases = '/purchases';
  static const dailySummary = '/summary';
  static const restock = '/restock';
  static const tables = '/tables';
  static const kitchen = '/kitchen';

  /// Where a fresh sign-in should land. A cashier's nav has no Dashboard
  /// item (it leads with revenue, which is not their business), so they
  /// start on the till instead of a screen they'd immediately have to
  /// leave.
  /// Waiters start on the tables, and the kitchen (no till) only has them.
  static String landingFor(String? role) {
    if (roleCan(role, Permission.viewAnalytics)) return dashboard;
    if (role == 'kitchen') return kitchen;
    if (role == 'waiter' || !roleCan(role, Permission.sell)) return tables;
    return pos;
  }
}

/// Mount only the selected startup route. The default prefix stack would keep
/// an extra '/' workspace below '/login', creating competing tills after a
/// local operator switch. Named workspace/form/table routing remains separate.
List<Route<dynamic>> generateInitialRoutes(String initialRoute) => [
  generateRoute(RouteSettings(name: initialRoute)),
];

Route<dynamic> generateRoute(RouteSettings settings) {
  if (workspaceRoutes.contains(settings.name)) {
    return _page(DesktopWorkspace(initialSettings: settings));
  }
  return _page(buildRoutePage(settings));
}

Widget buildRoutePage(RouteSettings settings) {
  switch (settings.name) {
    case Routes.login:
      return (const LoginScreen());
    case Routes.dashboard:
      return (const DashboardScreen());
    case Routes.products:
      return (const ProductsScreen());
    case Routes.productForm:
      final productId = settings.arguments as int?;
      return (ProductFormScreen(productId: productId));
    case Routes.customers:
      return (const CustomersScreen());
    case Routes.customerForm:
      final customerId = settings.arguments as int?;
      return (CustomerFormScreen(customerId: customerId));
    case Routes.pos:
      final table = settings.arguments as String?;
      if (!PosProductBoundary.restaurantEnabled && table != null) {
        return RetailTableRecoveryPage(table: table);
      }
      return PosScreen(table: table);
    case Routes.orderHistory:
      return (const OrderHistoryScreen());
    case Routes.dues:
      return (const DueListScreen());
    case Routes.analytics:
      return const PremiumFeature(
        feature: cloudFullOfflineCapability,
        route: Routes.analytics,
        child: AnalyticsScreen(),
      );
    case Routes.settings:
      return (SettingsScreen(initialPage: settings.arguments as String?));
    case Routes.categories:
      return (const CategoriesScreen());
    case Routes.brands:
      return (const BrandsScreen());
    case Routes.featuresGuide:
      return (const HelpCenterScreen());
    case Routes.profit:
      return const PremiumFeature(
        feature: cloudFullOfflineCapability,
        route: Routes.profit,
        child: ProfitScreen(),
      );
    case Routes.accounting:
      return (const AccountingScreen());
    case Routes.expiry:
      return (const ExpiryScreen());
    case Routes.expenses:
      return (const ExpensesScreen());
    case Routes.dailySummary:
      return const PremiumFeature(
        feature: cloudFullOfflineCapability,
        route: Routes.dailySummary,
        child: DailySummaryScreen(),
      );
    case Routes.purchases:
      return PurchasesScreen(draft: settings.arguments as List<PurchaseItem>?);
    case Routes.restock:
      return const PremiumFeature(
        feature: cloudFullOfflineCapability,
        route: Routes.restock,
        child: RestockScreen(),
      );
    case Routes.tables:
      return (const TablesScreen());
    case Routes.kitchen:
      if (!PosProductBoundary.restaurantEnabled) {
        return const RestaurantUnavailablePage();
      }
      return const PremiumFeature(
        feature: 'TABLE_ORDERING',
        route: Routes.kitchen,
        child: KitchenBoardScreen(),
      );
    default:
      return (const DashboardScreen());
  }
}

MaterialPageRoute _page(Widget child) =>
    MaterialPageRoute(builder: (_) => child);

/// Auth-aware wrapper: redirects to login if no session.
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    if (user == null) return const LoginScreen();
    return child;
  }
}
