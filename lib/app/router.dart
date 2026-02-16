import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pos_desktop/core/providers/providers.dart';
import 'package:pos_desktop/features/auth/login_screen.dart';
import 'package:pos_desktop/features/dashboard/dashboard_screen.dart';
import 'package:pos_desktop/features/products/products_screen.dart';
import 'package:pos_desktop/features/products/product_form_screen.dart';
import 'package:pos_desktop/features/customers/customers_screen.dart';
import 'package:pos_desktop/features/customers/customer_form_screen.dart';
import 'package:pos_desktop/features/sales/pos_screen.dart';
import 'package:pos_desktop/features/sales/sale_history_screen.dart';
import 'package:pos_desktop/features/dues/due_list_screen.dart';
import 'package:pos_desktop/features/analytics/analytics_screen.dart';
import 'package:pos_desktop/features/settings/settings_screen.dart';
import 'package:pos_desktop/features/categories/categories_screen.dart';
import 'package:pos_desktop/features/guide/features_guide_screen.dart';

/// Named route constants.
class Routes {
  static const login = '/login';
  static const dashboard = '/';
  static const products = '/products';
  static const productForm = '/products/form';
  static const customers = '/customers';
  static const customerForm = '/customers/form';
  static const pos = '/pos';
  static const saleHistory = '/sales';
  static const dues = '/dues';
  static const analytics = '/analytics';
  static const settings = '/settings';
  static const categories = '/categories';
  static const featuresGuide = '/features-guide';
}

Route<dynamic> generateRoute(RouteSettings settings) {
  switch (settings.name) {
    case Routes.login:
      return _page(const LoginScreen());
    case Routes.dashboard:
      return _page(const DashboardScreen());
    case Routes.products:
      return _page(const ProductsScreen());
    case Routes.productForm:
      final productId = settings.arguments as int?;
      return _page(ProductFormScreen(productId: productId));
    case Routes.customers:
      return _page(const CustomersScreen());
    case Routes.customerForm:
      final customerId = settings.arguments as int?;
      return _page(CustomerFormScreen(customerId: customerId));
    case Routes.pos:
      return _page(const PosScreen());
    case Routes.saleHistory:
      return _page(const SaleHistoryScreen());
    case Routes.dues:
      return _page(const DueListScreen());
    case Routes.analytics:
      return _page(const AnalyticsScreen());
    case Routes.settings:
      return _page(const SettingsScreen());
    case Routes.categories:
      return _page(const CategoriesScreen());
    case Routes.featuresGuide:
      return _page(const FeaturesGuideScreen());
    default:
      return _page(const DashboardScreen());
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
