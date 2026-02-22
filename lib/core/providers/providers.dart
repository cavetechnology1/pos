import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/services/auth_service.dart';
import 'package:cave_pos/core/services/product_service.dart';
import 'package:cave_pos/core/services/customer_service.dart';
import 'package:cave_pos/core/services/currency_service.dart';
import 'package:cave_pos/core/services/sale_service.dart';
import 'package:cave_pos/core/services/print_service.dart';
import 'package:cave_pos/core/services/backup_service.dart';
import 'package:cave_pos/core/services/analytics_service.dart';
import 'package:cave_pos/core/services/shop_service.dart';
import 'package:cave_pos/core/services/preferences_service.dart';
import 'package:cave_pos/core/services/recovery_key_service.dart';
import 'package:cave_pos/core/services/receipt_settings_service.dart';
import 'package:cave_pos/core/services/shift_service.dart';
import 'package:cave_pos/core/services/update_service.dart';

// ── Service singletons ──────────────────────

final authServiceProvider = Provider((_) => AuthService());
final productServiceProvider = Provider((_) => ProductService());
final customerServiceProvider = Provider((_) => CustomerService());
final currencyServiceProvider = Provider((_) => CurrencyService());
final saleServiceProvider = Provider((_) => SaleService());
final printServiceProvider = Provider((_) => PrintService());
final backupServiceProvider = Provider((_) => BackupService());
final analyticsServiceProvider = Provider((_) => AnalyticsService());
final shopServiceProvider = Provider((_) => ShopService());
final preferencesServiceProvider = Provider((_) => PreferencesService());
final recoveryKeyServiceProvider = Provider((_) => RecoveryKeyService());
final receiptSettingsServiceProvider = Provider(
  (_) => ReceiptSettingsService(),
);
final shiftServiceProvider = Provider((_) => ShiftService());
final updateServiceProvider = Provider((_) => UpdateService());

final shiftFeatureEnabledProvider = FutureProvider<bool>((ref) async {
  final enabled = await ref
      .read(preferencesServiceProvider)
      .getBool('shift_feature_enabled');
  return enabled ?? false;
});

final productImagesEnabledProvider = FutureProvider<bool>((ref) async {
  final enabled = await ref
      .read(preferencesServiceProvider)
      .getBool('product_images_enabled');
  return enabled ?? true;
});

final posImageOnlyModeProvider = FutureProvider<bool>((ref) async {
  final enabled = await ref
      .read(preferencesServiceProvider)
      .getBool('pos_image_only_mode');
  return enabled ?? false;
});

final stockValidationEnabledProvider = FutureProvider<bool>((ref) async {
  final enabled = await ref
      .read(preferencesServiceProvider)
      .getBool('stock_validation_enabled');
  return enabled ?? true;
});

final authBypassEnabledProvider = FutureProvider<bool>((ref) async {
  final enabled = await ref
      .read(preferencesServiceProvider)
      .getBool('auth_bypass_enabled');
  return enabled ?? false;
});

final ownerRecoveryKeyProvider = FutureProvider<String>((ref) async {
  final prefs = ref.read(preferencesServiceProvider);
  final service = ref.read(recoveryKeyServiceProvider);
  return service.ensureRecoveryKey(prefs);
});

final posDisplayCurrencyProvider = FutureProvider<String?>((ref) async {
  final raw = await ref
      .read(preferencesServiceProvider)
      .getString('pos_display_currency');
  if (raw == null || raw.trim().isEmpty) return null;
  return raw.trim().toUpperCase();
});

// ── Locale state ────────────────────────────

final localeProvider = StateProvider<Locale>((ref) => const Locale('en'));

// ── Theme mode ──────────────────────────────

final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.light);

// ── Font settings ───────────────────────────

final fontFamilyProvider = StateProvider<String>((ref) => 'Default');
final fontSizeOffsetProvider = StateProvider<double>(
  (ref) => 0,
); // -2, 0, +2, +4
final fontBoldProvider = StateProvider<bool>((ref) => false);

// ── Auth state ──────────────────────────────

final currentUserProvider = StateProvider<UserSession?>((ref) => null);

// ── Products ────────────────────────────────

final productListProvider = FutureProvider<List<ProductEntity>>((ref) async {
  return ref.read(productServiceProvider).listProducts();
});

final categoryListProvider = FutureProvider<List<CategoryEntity>>((ref) async {
  return ref.read(productServiceProvider).listCategories();
});

// ── Customers ───────────────────────────────

final customerListProvider = FutureProvider<List<CustomerEntity>>((ref) async {
  return ref.read(customerServiceProvider).listCustomers();
});

// ── Currencies ──────────────────────────────

final currencyListProvider = FutureProvider<List<CurrencyEntity>>((ref) async {
  return ref.read(currencyServiceProvider).listCurrencies();
});

// ── Sales ────────────────────────────────────

final saleListProvider = FutureProvider<List<SaleEntity>>((ref) async {
  return ref.read(saleServiceProvider).listSales();
});

final dueSalesProvider = FutureProvider<List<SaleEntity>>((ref) async {
  return ref.read(saleServiceProvider).listDueSales();
});

final activeShiftProvider = FutureProvider<ShiftSessionEntity?>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return null;
  return ref.read(shiftServiceProvider).getOpenShift(user.id);
});

// ── Shop Profile ────────────────────────────

final shopProfileProvider = FutureProvider<ShopProfile>((ref) async {
  return ref.read(shopServiceProvider).getProfile();
});

// ── Cart (in-memory) ────────────────────────

final cartProvider = StateNotifierProvider<CartNotifier, List<CartItem>>((ref) {
  return CartNotifier();
});

class CartNotifier extends StateNotifier<List<CartItem>> {
  CartNotifier() : super([]);

  /// [validateStock] — when true, caps the cart quantity at [product.stockQty].
  /// Returns `false` if the item was blocked by stock validation, `true` otherwise.
  bool addItem(
    ProductEntity product, {
    int qty = 1,
    bool validateStock = false,
  }) {
    final idx = state.indexWhere((i) => i.product.id == product.id);
    if (idx >= 0) {
      final item = state[idx];
      final newQty = item.qty + qty;
      if (validateStock && newQty > product.stockQty) return false;
      item.qty = newQty;
      state = [...state];
    } else {
      if (validateStock && qty > product.stockQty) return false;
      state = [
        ...state,
        CartItem(product: product, qty: qty, unitPrice: product.sellPrice),
      ];
    }
    return true;
  }

  void removeItem(int productId) {
    state = state.where((i) => i.product.id != productId).toList();
  }

  /// [maxQty] — when non-null, caps the quantity at that value.
  void updateQty(int productId, int qty, {int? maxQty}) {
    final idx = state.indexWhere((i) => i.product.id == productId);
    if (idx >= 0) {
      if (qty <= 0) {
        removeItem(productId);
      } else {
        state[idx].qty = maxQty != null ? qty.clamp(1, maxQty) : qty;
        state = [...state];
      }
    }
  }

  void updateDiscount(int productId, double discount) {
    final idx = state.indexWhere((i) => i.product.id == productId);
    if (idx >= 0) {
      state[idx].discount = discount;
      state = [...state];
    }
  }

  void clear() => state = [];

  double get subtotal => state.fold(0, (s, i) => s + i.lineTotal);
}
