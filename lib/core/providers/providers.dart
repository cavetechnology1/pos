import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pos_desktop/core/models/entities.dart';
import 'package:pos_desktop/core/services/auth_service.dart';
import 'package:pos_desktop/core/services/product_service.dart';
import 'package:pos_desktop/core/services/customer_service.dart';
import 'package:pos_desktop/core/services/currency_service.dart';
import 'package:pos_desktop/core/services/sale_service.dart';
import 'package:pos_desktop/core/services/print_service.dart';
import 'package:pos_desktop/core/services/backup_service.dart';
import 'package:pos_desktop/core/services/analytics_service.dart';
import 'package:pos_desktop/core/services/shop_service.dart';
import 'package:pos_desktop/core/services/preferences_service.dart';
import 'package:pos_desktop/core/services/recovery_key_service.dart';
import 'package:pos_desktop/core/services/receipt_settings_service.dart';
import 'package:pos_desktop/core/services/shift_service.dart';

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

  void addItem(ProductEntity product, {int qty = 1}) {
    final idx = state.indexWhere((i) => i.product.id == product.id);
    if (idx >= 0) {
      final item = state[idx];
      item.qty += qty;
      state = [...state];
    } else {
      state = [
        ...state,
        CartItem(product: product, qty: qty, unitPrice: product.sellPrice),
      ];
    }
  }

  void removeItem(int productId) {
    state = state.where((i) => i.product.id != productId).toList();
  }

  void updateQty(int productId, int qty) {
    final idx = state.indexWhere((i) => i.product.id == productId);
    if (idx >= 0) {
      if (qty <= 0) {
        removeItem(productId);
      } else {
        state[idx].qty = qty;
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
