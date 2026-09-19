import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/core/services/product_service.dart';
import 'google_device_sign_in.dart';
import 'settings_shared.dart';

class CloudSyncTab extends ConsumerStatefulWidget {
  const CloudSyncTab({super.key});

  @override
  ConsumerState<CloudSyncTab> createState() => _CloudSyncTabState();
}

class _CloudSyncTabState extends ConsumerState<CloudSyncTab> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  bool _obscurePassword = true;
  bool _isLinking = false;
  bool _isSyncingProducts = false;
  bool _isSyncingCustomers = false;
  bool _isSyncingCurrencies = false;
  bool _isSyncingCategories = false;
  bool _isSyncingProfile = false;
  bool _isRetrying = false;
  bool _isSyncingOrders = false;
  bool _isSyncingBrands = false;
  bool _isFullSyncing = false;

  // Progress tracking
  int _productsCurrent = 0, _productsTotal = 0;
  int _customersCurrent = 0, _customersTotal = 0;
  int _currenciesCurrent = 0, _currenciesTotal = 0;
  int _categoriesCurrent = 0, _categoriesTotal = 0;
  int _brandsCurrent = 0, _brandsTotal = 0;
  int _retryingCurrent = 0, _retryingTotal = 0;
  int _ordersCurrent = 0, _ordersTotal = 0;
  int _fullSyncStep = 0, _fullSyncTotal = 10;
  String _fullSyncStepName = '';

  // Two-step link flow state
  List<CloudSyncShop>? _authShops;
  CloudSyncShop? _selectedShop;
  bool _isChangingShop = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _retryOnOpen());
  }

  Future<void> _retryOnOpen() async {
    final enabled = await ref.read(cloudSyncServiceProvider).isSyncEnabled();
    if (!enabled || !mounted) return;
    await ref.read(cloudSyncServiceProvider).retryPendingOrders();
    if (!mounted) return;
    ref.invalidate(cloudSyncSyncStatusProvider);
    ref.invalidate(cloudSyncPendingCountProvider);
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  void _invalidateProviders() {
    ref.invalidate(cloudSyncLinkedEmailProvider);
    ref.invalidate(cloudSyncLinkedShopIdProvider);
    ref.invalidate(cloudSyncLinkedShopNameProvider);
    ref.invalidate(cloudSyncSyncStatusProvider);
    ref.invalidate(cloudSyncPosSyncEnabledProvider);
    ref.invalidate(cloudSyncPendingCountProvider);
  }

  // ── Step 1: Authenticate and fetch shops ──────────────────────────────────

  Future<void> _fetchShops(AppLocalizations t) async {
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;
    if (email.isEmpty || password.isEmpty) return;

    setState(() => _isLinking = true);
    final result = await ref
        .read(cloudSyncServiceProvider)
        .linkAccount(email, password);
    if (!mounted) return;
    setState(() => _isLinking = false);
    _handleShopDiscovery(t, result);
  }

  Future<void> _onGoogleSignedIn(AppLocalizations t) async {
    setState(() => _isLinking = true);
    final result =
        await ref.read(cloudSyncServiceProvider).discoverShopsForSignedInAccount();
    if (!mounted) return;
    setState(() => _isLinking = false);
    _handleShopDiscovery(t, result);
  }

  void _handleShopDiscovery(AppLocalizations t, CloudSyncLinkResult result) {
    if (result.success && result.needsShopSelection) {
      setState(() {
        _authShops = result.shops;
        _selectedShop = result.shops!.isNotEmpty ? result.shops!.first : null;
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.error ?? t.tr('error')),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  Future<void> _forgotPassword(AppLocalizations t) async {
    final email = _emailCtrl.text.trim();
    if (email.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(t.tr('accountEnterEmailFirst')),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
      return;
    }
    final result = await ref
        .read(cloudSyncServiceProvider)
        .sendAccountPasswordReset(email);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.success
              ? t.tr('accountResetEmailSent')
              : (result.error ?? t.tr('error')),
        ),
        backgroundColor:
            result.success ? Colors.green : Theme.of(context).colorScheme.error,
      ),
    );
  }

  // ── Step 2: Confirm the selected shop ─────────────────────────────────────

  Future<void> _confirmLink(AppLocalizations t) async {
    final shop = _selectedShop;
    if (shop == null) return;

    // When changing to a different shop, warn about data mixing
    if (_isChangingShop) {
      final currentShopId =
          await ref.read(cloudSyncServiceProvider).getLinkedShopId();
      if (currentShopId != null &&
          currentShopId.isNotEmpty &&
          currentShopId != shop.shopId) {
        if (!mounted) return;
        final confirm = await showDialog<bool>(
          context: context,
          builder:
              (ctx) => AlertDialog(
                title: Text(t.tr('cloudSyncSwitchShop')),
                content: Text(t.tr('cloudSyncSwitchWarning')),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: Text(t.tr('cancel')),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    style: FilledButton.styleFrom(
                      backgroundColor: Theme.of(ctx).colorScheme.primary,
                    ),
                    child: Text(t.tr('cloudSyncSwitchShop')),
                  ),
                ],
              ),
        );
        if (confirm != true) return;
      }
    }

    // Warn up front if this device's local catalog is already bigger than
    // the target shop's plan allows online - otherwise the owner would
    // only find out as products/customers silently fail to push one by
    // one during the automatic sync right after linking below.
    final preview = await ref
        .read(cloudSyncServiceProvider)
        .previewLinkMigration(shop.shopId);
    if (!mounted) return;
    if (preview != null && preview.anyOverLimit) {
      final parts = <String>[];
      if (preview.productsOverLimit) {
        parts.add(
          t
              .tr('cloudSyncMigrationOverLimitProducts')
              .replaceAll('{local}', '${preview.localProducts}')
              .replaceAll('{limit}', '${preview.productLimit}'),
        );
      }
      if (preview.customersOverLimit) {
        parts.add(
          t
              .tr('cloudSyncMigrationOverLimitCustomers')
              .replaceAll('{local}', '${preview.localCustomers}')
              .replaceAll('{limit}', '${preview.customerLimit}'),
        );
      }
      final proceed = await showDialog<bool>(
        context: context,
        builder:
            (ctx) => AlertDialog(
              title: Text(t.tr('cloudSyncMigrationOverLimitTitle')),
              content: Text(
                '${parts.join('\n\n')}\n\n${t.tr('cloudSyncMigrationOverLimitBody')}',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text(t.tr('cancel')),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(t.tr('cloudSyncMigrationOverLimitProceed')),
                ),
              ],
            ),
      );
      if (proceed != true) return;
    }

    setState(() => _isLinking = true);
    final result = await ref
        .read(cloudSyncServiceProvider)
        .completeLink(shop.shopId, shop.name);
    if (!mounted) return;

    setState(() {
      _isLinking = false;
      _authShops = null;
      _selectedShop = null;
      _isChangingShop = false;
    });
    _emailCtrl.clear();
    _passwordCtrl.clear();

    if (result.success) {
      _invalidateProviders();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(t.tr('cloudSyncLinkedSuccess')),
          backgroundColor: Colors.green,
        ),
      );

      // Get the owner's existing local catalog online right away as part
      // of "joining the ecosystem in simple clicks" - without this, it
      // silently stays local-only until they separately discover and
      // press "Sync Now" themselves. Over-the-limit items were already
      // warned about above and simply stay local-pending (each push
      // still individually respects the plan limit, same as any other
      // create/update).
      setState(() {
        _isFullSyncing = true;
        _fullSyncStep = 0;
        _fullSyncStepName = '';
      });
      final syncResult = await ref
          .read(cloudSyncServiceProvider)
          .fullSync(
            onStepProgress: (current, total, stepName) {
              if (mounted) {
                setState(() {
                  _fullSyncStep = current;
                  _fullSyncTotal = total;
                  _fullSyncStepName = stepName;
                });
              }
            },
          );
      if (!mounted) return;
      setState(() {
        _isFullSyncing = false;
        _fullSyncStep = 0;
        _fullSyncStepName = '';
      });
      ProductService.invalidateGlobalCache();
      _invalidateProviders();
      ref.invalidate(productListProvider);
      ref.invalidate(customerListProvider);
      ref.invalidate(currencyListProvider);
      ref.invalidate(categoryListProvider);
      ref.invalidate(brandListProvider);
      ref.invalidate(orderListProvider);
      ref.invalidate(shopProfileProvider);
      if (!syncResult.success && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(t.tr('cloudSyncInitialSyncFailed')),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.error ?? t.tr('error')),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  void _cancelShopSelection() {
    setState(() {
      _authShops = null;
      _selectedShop = null;
      _isChangingShop = false;
    });
  }

  // ── Unlink ────────────────────────────────────────────────────────────────

  Future<void> _unlinkAccount(AppLocalizations t) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(t.tr('cloudSyncUnlink')),
            content: Text(t.tr('cloudSyncUnlinkConfirm')),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(t.tr('cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                ),
                child: Text(t.tr('cloudSyncUnlink')),
              ),
            ],
          ),
    );
    if (confirm != true) return;

    // Safety net: never unlink without first making sure everything is
    // actually pulled down locally - reuses the same fullSync + progress
    // UI the "Sync Now" button below uses. If this fails, the shop stays
    // linked and nothing is lost; the user can retry.
    setState(() {
      _isFullSyncing = true;
      _fullSyncStep = 0;
      _fullSyncStepName = '';
    });
    final syncResult = await ref
        .read(cloudSyncServiceProvider)
        .fullSync(
          onStepProgress: (current, total, stepName) {
            if (mounted) {
              setState(() {
                _fullSyncStep = current;
                _fullSyncTotal = total;
                _fullSyncStepName = stepName;
              });
            }
          },
        );
    if (!mounted) return;
    setState(() {
      _isFullSyncing = false;
      _fullSyncStep = 0;
      _fullSyncStepName = '';
    });

    if (!syncResult.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(t.tr('cloudSyncUnlinkSyncFailed')),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
      return;
    }

    await ref.read(cloudSyncServiceProvider).unlinkAccount();
    if (!mounted) return;
    ProductService.invalidateGlobalCache();
    _invalidateProviders();
    ref.invalidate(productListProvider);
    ref.invalidate(customerListProvider);
    ref.invalidate(currencyListProvider);
    ref.invalidate(categoryListProvider);
    ref.invalidate(brandListProvider);
    ref.invalidate(orderListProvider);
    ref.invalidate(shopProfileProvider);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(t.tr('cloudSyncUnlinkedSuccess'))));
  }

  // ── Sync actions ──────────────────────────────────────────────────────────

  Future<void> _syncShopProfile(AppLocalizations t) async {
    setState(() => _isSyncingProfile = true);
    final result = await ref.read(cloudSyncServiceProvider).syncShopProfile();
    if (!mounted) return;
    setState(() => _isSyncingProfile = false);
    ref.invalidate(shopProfileProvider);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.success
              ? t.tr('cloudSyncProfileSynced')
              : '${t.tr("cloudSyncError")}: ${result.error}',
        ),
        backgroundColor:
            result.success ? Colors.green : Theme.of(context).colorScheme.error,
      ),
    );
  }

  Future<void> _syncProducts(AppLocalizations t) async {
    setState(() {
      _isSyncingProducts = true;
      _productsCurrent = 0;
      _productsTotal = 0;
    });
    final result = await ref
        .read(cloudSyncServiceProvider)
        .syncProductsFromCloud(
          onProgress: (current, total) {
            if (mounted)
              setState(() {
                _productsCurrent = current;
                _productsTotal = total;
              });
          },
        );
    if (!mounted) return;
    setState(() {
      _isSyncingProducts = false;
      _productsCurrent = 0;
      _productsTotal = 0;
    });

    ProductService.invalidateGlobalCache();
    ref.invalidate(cloudSyncSyncStatusProvider);
    ref.invalidate(productListProvider);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.success
              ? t
                  .tr('cloudSyncProductsSynced')
                  .replaceAll('{count}', '${result.count}')
              : '${t.tr("cloudSyncError")}: ${result.error}',
        ),
        backgroundColor:
            result.success ? Colors.green : Theme.of(context).colorScheme.error,
      ),
    );
  }

  Future<void> _syncCustomers(AppLocalizations t) async {
    setState(() {
      _isSyncingCustomers = true;
      _customersCurrent = 0;
      _customersTotal = 0;
    });
    final result = await ref
        .read(cloudSyncServiceProvider)
        .syncCustomersFromCloud(
          onProgress: (current, total) {
            if (mounted)
              setState(() {
                _customersCurrent = current;
                _customersTotal = total;
              });
          },
        );
    if (!mounted) return;
    setState(() {
      _isSyncingCustomers = false;
      _customersCurrent = 0;
      _customersTotal = 0;
    });
    ref.invalidate(cloudSyncSyncStatusProvider);
    ref.invalidate(customerListProvider);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.success
              ? t
                  .tr('cloudSyncCustomersSynced')
                  .replaceAll('{count}', '${result.count}')
              : '${t.tr("cloudSyncError")}: ${result.error}',
        ),
        backgroundColor:
            result.success ? Colors.green : Theme.of(context).colorScheme.error,
      ),
    );
  }

  Future<void> _syncCurrencies(AppLocalizations t) async {
    setState(() {
      _isSyncingCurrencies = true;
      _currenciesCurrent = 0;
      _currenciesTotal = 0;
    });
    final result = await ref
        .read(cloudSyncServiceProvider)
        .syncCurrenciesFromCloud(
          onProgress: (current, total) {
            if (mounted)
              setState(() {
                _currenciesCurrent = current;
                _currenciesTotal = total;
              });
          },
        );
    if (!mounted) return;
    setState(() {
      _isSyncingCurrencies = false;
      _currenciesCurrent = 0;
      _currenciesTotal = 0;
    });
    ref.invalidate(cloudSyncSyncStatusProvider);
    ref.invalidate(currencyListProvider);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.success
              ? t
                  .tr('cloudSyncCurrenciesSynced')
                  .replaceAll('{count}', '${result.count}')
              : '${t.tr("cloudSyncError")}: ${result.error}',
        ),
        backgroundColor:
            result.success ? Colors.green : Theme.of(context).colorScheme.error,
      ),
    );
  }

  Future<void> _syncCategories(AppLocalizations t) async {
    setState(() {
      _isSyncingCategories = true;
      _categoriesCurrent = 0;
      _categoriesTotal = 0;
    });
    final result = await ref
        .read(cloudSyncServiceProvider)
        .syncCategoriesFromCloud(
          onProgress: (current, total) {
            if (mounted)
              setState(() {
                _categoriesCurrent = current;
                _categoriesTotal = total;
              });
          },
        );
    if (!mounted) return;
    setState(() {
      _isSyncingCategories = false;
      _categoriesCurrent = 0;
      _categoriesTotal = 0;
    });
    ref.invalidate(cloudSyncSyncStatusProvider);
    ref.invalidate(categoryListProvider);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.success
              ? t
                  .tr('cloudSyncCategoriesSynced')
                  .replaceAll('{count}', '${result.count}')
              : '${t.tr("cloudSyncError")}: ${result.error}',
        ),
        backgroundColor:
            result.success ? Colors.green : Theme.of(context).colorScheme.error,
      ),
    );
  }

  Future<void> _syncBrands(AppLocalizations t) async {
    setState(() {
      _isSyncingBrands = true;
      _brandsCurrent = 0;
      _brandsTotal = 0;
    });
    final result = await ref
        .read(cloudSyncServiceProvider)
        .syncBrandsFromCloud(
          onProgress: (current, total) {
            if (mounted)
              setState(() {
                _brandsCurrent = current;
                _brandsTotal = total;
              });
          },
        );
    if (!mounted) return;
    setState(() {
      _isSyncingBrands = false;
      _brandsCurrent = 0;
      _brandsTotal = 0;
    });
    ref.invalidate(cloudSyncSyncStatusProvider);
    ref.invalidate(brandListProvider);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.success
              ? t
                  .tr('cloudSyncBrandsSynced')
                  .replaceAll('{count}', '${result.count}')
              : '${t.tr("cloudSyncError")}: ${result.error}',
        ),
        backgroundColor:
            result.success ? Colors.green : Theme.of(context).colorScheme.error,
      ),
    );
  }

  Future<void> _syncOrders(AppLocalizations t) async {
    setState(() {
      _isSyncingOrders = true;
      _ordersCurrent = 0;
      _ordersTotal = 0;
    });
    final result = await ref
        .read(cloudSyncServiceProvider)
        .syncOrdersFromCloud(
          onProgress: (current, total) {
            if (mounted)
              setState(() {
                _ordersCurrent = current;
                _ordersTotal = total;
              });
          },
        );
    if (!mounted) return;
    setState(() {
      _isSyncingOrders = false;
      _ordersCurrent = 0;
      _ordersTotal = 0;
    });
    ref.invalidate(cloudSyncSyncStatusProvider);
    ref.invalidate(orderListProvider);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.success
              ? t
                  .tr('cloudSyncOrdersSynced')
                  .replaceAll('{count}', '${result.count}')
              : '${t.tr("cloudSyncError")}: ${result.error}',
        ),
        backgroundColor:
            result.success ? Colors.green : Theme.of(context).colorScheme.error,
      ),
    );
  }

  Future<void> _fullSync(AppLocalizations t) async {
    setState(() {
      _isFullSyncing = true;
      _fullSyncStep = 0;
      _fullSyncStepName = '';
    });
    final result = await ref
        .read(cloudSyncServiceProvider)
        .fullSync(
          onStepProgress: (current, total, stepName) {
            if (mounted) {
              setState(() {
                _fullSyncStep = current;
                _fullSyncTotal = total;
                _fullSyncStepName = stepName;
              });
            }
          },
        );
    if (!mounted) return;
    setState(() {
      _isFullSyncing = false;
      _fullSyncStep = 0;
      _fullSyncStepName = '';
    });

    ProductService.invalidateGlobalCache();
    _invalidateProviders();
    ref.invalidate(productListProvider);
    ref.invalidate(customerListProvider);
    ref.invalidate(currencyListProvider);
    ref.invalidate(categoryListProvider);
    ref.invalidate(brandListProvider);
    ref.invalidate(orderListProvider);
    ref.invalidate(shopProfileProvider);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.success
              ? t.tr('cloudSyncFullSyncDone')
              : '${t.tr("cloudSyncError")}: ${result.error}',
        ),
        backgroundColor:
            result.success ? Colors.green : Theme.of(context).colorScheme.error,
      ),
    );
  }

  /// Retries every pending entity type, not just orders - the pending
  /// count shown next to this button now reflects products/customers/
  /// categories/brands/currencies too (see getTotalPendingCount), so this
  /// needs to clear all of them or the count would stay stuck after a
  /// "successful" retry with no explanation.
  Future<void> _retryPending(AppLocalizations t) async {
    setState(() {
      _isRetrying = true;
      _retryingCurrent = 0;
      _retryingTotal = 0;
    });
    final service = ref.read(cloudSyncServiceProvider);
    final orderResult = await service.retryPendingOrders(
      onProgress: (current, total) {
        if (mounted)
          setState(() {
            _retryingCurrent = current;
            _retryingTotal = total;
          });
      },
    );
    final productResult = await service.pushAllLocalProductEdits();
    final customerResult = await service.pushAllLocalCustomerEdits();
    final categoryResult = await service.pushAllLocalCategoryEdits();
    final brandResult = await service.pushAllLocalBrandEdits();
    final currencyResult = await service.pushAllLocalCurrencyEdits();
    if (!mounted) return;
    setState(() {
      _isRetrying = false;
      _retryingCurrent = 0;
      _retryingTotal = 0;
    });
    ref.invalidate(cloudSyncSyncStatusProvider);
    ref.invalidate(cloudSyncPendingCountProvider);

    final totalCount =
        orderResult.count +
        productResult.count +
        customerResult.count +
        categoryResult.count +
        brandResult.count +
        currencyResult.count;
    final anyFailed =
        !orderResult.success ||
        !productResult.success ||
        !customerResult.success ||
        !categoryResult.success ||
        !brandResult.success ||
        !currencyResult.success;

    final cs = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          totalCount > 0
              ? t
                  .tr('cloudSyncRetriedSuccess')
                  .replaceAll('{count}', '$totalCount')
              : (anyFailed
                  ? (orderResult.error ?? t.tr('cloudSyncError'))
                  : t.tr('cloudSyncError')),
        ),
        backgroundColor: totalCount > 0 ? Colors.green : cs.error,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;

    final emailAsync = ref.watch(cloudSyncLinkedEmailProvider);
    final shopIdAsync = ref.watch(cloudSyncLinkedShopIdProvider);
    final shopNameAsync = ref.watch(cloudSyncLinkedShopNameProvider);
    final statusAsync = ref.watch(cloudSyncSyncStatusProvider);
    final posSyncAsync = ref.watch(cloudSyncPosSyncEnabledProvider);

    final linkedEmail = emailAsync.value;
    final isLinked = linkedEmail != null && linkedEmail.isNotEmpty;
    final posSyncEnabled = posSyncAsync.value ?? true;

    // Which card to show in the account section
    Widget accountChild;
    if (emailAsync.isLoading) {
      accountChild = const LinearProgressIndicator();
    } else if (_authShops != null) {
      // Step 2: shop selection dropdown
      accountChild = _ShopSelectionWidget(
        shops: _authShops!,
        selectedShop: _selectedShop,
        isLinking: _isLinking,
        onShopChanged: (shop) => setState(() => _selectedShop = shop),
        onConfirm: () => _confirmLink(t),
        onCancel: _cancelShopSelection,
        t: t,
        cs: cs,
      );
    } else if (isLinked && !_isChangingShop) {
      // Linked state
      accountChild = _LinkedAccountWidget(
        email: linkedEmail,
        shopIdAsync: shopIdAsync,
        shopNameAsync: shopNameAsync,
        isSyncingProfile: _isSyncingProfile,
        onUnlink: () => _unlinkAccount(t),
        onSyncProfile: () => _syncShopProfile(t),
        onChangeShop: () => setState(() => _isChangingShop = true),
        t: t,
        cs: cs,
      );
    } else {
      // Step 1: credentials form
      accountChild = _LinkFormWidget(
        emailCtrl: _emailCtrl,
        passwordCtrl: _passwordCtrl,
        obscurePassword: _obscurePassword,
        isLinking: _isLinking,
        isChangingShop: _isChangingShop,
        onToggleObscure:
            () => setState(() => _obscurePassword = !_obscurePassword),
        onFetchShops: () => _fetchShops(t),
        onForgotPassword: () => _forgotPassword(t),
        onGoogleSignedIn: () => _onGoogleSignedIn(t),
        onCancel: _isChangingShop ? _cancelShopSelection : null,
        t: t,
      );
    }

    return SingleChildScrollView(
      padding: kSettingsPagePadding,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Account Link Section ────────────────────────
              SettingsSectionCard(
                title: t.tr('cloudSyncAccount'),
                subtitle: t.tr('cloudSyncDesc'),
                child: emailAsync.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (e, _) => Text('${t.tr("error")}: $e'),
                  data: (_) => accountChild,
                ),
              ),

              if (isLinked && _authShops == null && !_isChangingShop) ...[
                kSettingsSectionGap,

                // ── Upgrade Required Banner ───────────────────
                if (!posSyncEnabled) _UpgradeRequiredCard(t: t, cs: cs),

                if (!posSyncEnabled) kSettingsSectionGap,

                // ── Full Sync Button ─────────────────────────
                SettingsSectionCard(
                  title: t.tr('cloudSyncFullSync'),
                  child: Column(
                    children: [
                      if (_isFullSyncing) ...[
                        Text(
                          _fullSyncStepName,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value:
                              _fullSyncTotal > 0
                                  ? _fullSyncStep / _fullSyncTotal
                                  : null,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$_fullSyncStep / $_fullSyncTotal',
                          style: Theme.of(
                            context,
                          ).textTheme.bodySmall?.copyWith(color: cs.primary),
                        ),
                      ] else
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed:
                                posSyncEnabled ? () => _fullSync(t) : null,
                            icon: const Icon(Icons.sync, size: 18),
                            label: Text(t.tr('cloudSyncFullSync')),
                          ),
                        ),
                    ],
                  ),
                ),
                kSettingsSectionGap,

                // ── Sync Status Section ──────────────────────
                SettingsSectionCard(
                  title: t.tr('cloudSyncStatus'),
                  subtitle: t.tr('cloudSyncStatusDesc'),
                  child: statusAsync.when(
                    loading: () => const LinearProgressIndicator(),
                    error: (e, _) => Text('${t.tr("error")}: $e'),
                    data:
                        (status) => Column(
                          children: [
                            _SyncStatusRow(
                              label: t.tr('cloudSyncSyncProducts'),
                              lastSync: status.lastProductSync,
                              isSyncing: _isSyncingProducts,
                              currentProgress: _productsCurrent,
                              totalProgress: _productsTotal,
                              onSync: () => _syncProducts(t),
                              enabled: posSyncEnabled,
                              t: t,
                            ),
                            const Divider(height: 16),
                            _SyncStatusRow(
                              label: t.tr('cloudSyncSyncCustomers'),
                              lastSync: status.lastCustomerSync,
                              isSyncing: _isSyncingCustomers,
                              currentProgress: _customersCurrent,
                              totalProgress: _customersTotal,
                              onSync: () => _syncCustomers(t),
                              enabled: posSyncEnabled,
                              t: t,
                            ),
                            const Divider(height: 16),
                            _SyncStatusRow(
                              label: t.tr('cloudSyncSyncCurrencies'),
                              lastSync: status.lastCurrencySync,
                              isSyncing: _isSyncingCurrencies,
                              currentProgress: _currenciesCurrent,
                              totalProgress: _currenciesTotal,
                              onSync: () => _syncCurrencies(t),
                              enabled: posSyncEnabled,
                              t: t,
                            ),
                            const Divider(height: 16),
                            _SyncStatusRow(
                              label: t.tr('cloudSyncSyncCategories'),
                              lastSync: status.lastCategorySync,
                              isSyncing: _isSyncingCategories,
                              currentProgress: _categoriesCurrent,
                              totalProgress: _categoriesTotal,
                              onSync: () => _syncCategories(t),
                              enabled: posSyncEnabled,
                              t: t,
                            ),
                            const Divider(height: 16),
                            _SyncStatusRow(
                              label: t.tr('cloudSyncSyncBrands'),
                              lastSync: status.lastBrandSync,
                              isSyncing: _isSyncingBrands,
                              currentProgress: _brandsCurrent,
                              totalProgress: _brandsTotal,
                              onSync: () => _syncBrands(t),
                              enabled: posSyncEnabled,
                              t: t,
                            ),
                            const Divider(height: 16),
                            _SyncStatusRow(
                              label: t.tr('cloudSyncSyncOrders'),
                              lastSync: status.lastOrderSync,
                              isSyncing: _isSyncingOrders,
                              currentProgress: _ordersCurrent,
                              totalProgress: _ordersTotal,
                              onSync: () => _syncOrders(t),
                              enabled: posSyncEnabled,
                              t: t,
                            ),
                            if (status.lastOrderPush != null) ...[
                              const Divider(height: 16),
                              _LastSyncInfo(
                                label: t.tr('cloudSyncLastOrderPush'),
                                lastSync: status.lastOrderPush,
                                t: t,
                              ),
                            ],
                            if (status.pendingCount > 0) ...[
                              const Divider(height: 16),
                              _PendingUploadsRow(
                                count: status.pendingCount,
                                isRetrying: _isRetrying,
                                onRetry: () => _retryPending(t),
                                t: t,
                                cs: cs,
                                currentProgress: _retryingCurrent,
                                totalProgress: _retryingTotal,
                              ),
                            ] else if (status.lastOrderPush != null) ...[
                              const Divider(height: 16),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.check_circle_outline,
                                    size: 16,
                                    color: Colors.green,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    t.tr('cloudSyncEverythingSynced'),
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(color: Colors.green),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ── Sub-widgets ──────────────────────────────────────────────────────────────

class _ShopSelectionWidget extends StatelessWidget {
  const _ShopSelectionWidget({
    required this.shops,
    required this.selectedShop,
    required this.isLinking,
    required this.onShopChanged,
    required this.onConfirm,
    required this.onCancel,
    required this.t,
    required this.cs,
  });

  final List<CloudSyncShop> shops;
  final CloudSyncShop? selectedShop;
  final bool isLinking;
  final ValueChanged<CloudSyncShop?> onShopChanged;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;
  final AppLocalizations t;
  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t.tr('cloudSyncSelectShop'),
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<CloudSyncShop>(
          initialValue: selectedShop,
          isExpanded: true,
          decoration: InputDecoration(
            border: const OutlineInputBorder(),
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
          ),
          items:
              shops
                  .map(
                    (shop) => DropdownMenuItem<CloudSyncShop>(
                      value: shop,
                      child: Text(
                        shop.name,
                        style: const TextStyle(fontWeight: FontWeight.w500),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
          onChanged: isLinking ? null : onShopChanged,
        ),
        const SizedBox(height: 16),
        if (isLinking)
          const LinearProgressIndicator()
        else
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: selectedShop != null ? onConfirm : null,
                  icon: const Icon(Icons.link, size: 18),
                  label: Text(t.tr('cloudSyncConfirmConnect')),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(onPressed: onCancel, child: Text(t.tr('cancel'))),
            ],
          ),
      ],
    );
  }
}

class _LinkedAccountWidget extends StatelessWidget {
  const _LinkedAccountWidget({
    required this.email,
    required this.shopIdAsync,
    required this.shopNameAsync,
    required this.isSyncingProfile,
    required this.onUnlink,
    required this.onSyncProfile,
    required this.onChangeShop,
    required this.t,
    required this.cs,
  });

  final String email;
  final AsyncValue<String?> shopIdAsync;
  final AsyncValue<String?> shopNameAsync;
  final bool isSyncingProfile;
  final VoidCallback onUnlink;
  final VoidCallback onSyncProfile;
  final VoidCallback onChangeShop;
  final AppLocalizations t;
  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    final shopName = shopNameAsync.value;
    final shopId = shopIdAsync.value;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.cloud_done, color: cs.primary, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${t.tr("cloudSyncLinkedAs")}: $email',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: cs.primary,
                    ),
                  ),
                  if (shopName != null && shopName.isNotEmpty)
                    Text(
                      '${t.tr("cloudSyncLinkedShopName")}: $shopName',
                      style: Theme.of(context).textTheme.bodySmall,
                    )
                  else if (shopId != null && shopId.isNotEmpty)
                    Text(
                      '${t.tr("cloudSyncLinkedShop")}: $shopId',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: onUnlink,
              icon: const Icon(Icons.link_off, size: 16),
              label: Text(t.tr('cloudSyncUnlink')),
              style: OutlinedButton.styleFrom(
                foregroundColor: cs.error,
                side: BorderSide(color: cs.error),
              ),
            ),
            isSyncingProfile
                ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
                : OutlinedButton.icon(
                  onPressed: onSyncProfile,
                  icon: const Icon(Icons.store_outlined, size: 16),
                  label: Text(t.tr('cloudSyncSyncProfile')),
                ),
            OutlinedButton.icon(
              onPressed: onChangeShop,
              icon: const Icon(Icons.swap_horiz, size: 16),
              label: Text(t.tr('cloudSyncChangeShop')),
            ),
          ],
        ),
      ],
    );
  }
}

class _UpgradeRequiredCard extends StatelessWidget {
  const _UpgradeRequiredCard({required this.t, required this.cs});

  final AppLocalizations t;
  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    return SettingsSectionCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.lock_outline, color: cs.error, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.tr('cloudSyncUpgradeRequired'),
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: cs.onSurface),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed:
                      () => launchUrl(
                        Uri.parse('https://shops.cave.technology'),
                        mode: LaunchMode.externalApplication,
                      ),
                  icon: const Icon(Icons.open_in_new, size: 14),
                  label: Text(t.tr('cloudSyncUpgradeButton')),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: cs.primary,
                    side: BorderSide(color: cs.primary),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LinkFormWidget extends StatelessWidget {
  const _LinkFormWidget({
    required this.emailCtrl,
    required this.passwordCtrl,
    required this.obscurePassword,
    required this.isLinking,
    required this.isChangingShop,
    required this.onToggleObscure,
    required this.onFetchShops,
    required this.onForgotPassword,
    required this.onGoogleSignedIn,
    required this.onCancel,
    required this.t,
  });

  final TextEditingController emailCtrl;
  final TextEditingController passwordCtrl;
  final bool obscurePassword;
  final bool isLinking;
  final bool isChangingShop;
  final VoidCallback onToggleObscure;
  final VoidCallback onFetchShops;
  final VoidCallback onForgotPassword;
  final Future<void> Function() onGoogleSignedIn;
  final VoidCallback? onCancel;
  final AppLocalizations t;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              isChangingShop ? Icons.swap_horiz : Icons.cloud_off,
              color: cs.outline,
              size: 18,
            ),
            const SizedBox(width: 8),
            Text(
              isChangingShop
                  ? t.tr('cloudSyncChangeShop')
                  : t.tr('cloudSyncNotLinked'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        const SizedBox(height: 16),
        GoogleDeviceSignIn(onSignedIn: onGoogleSignedIn, enabled: !isLinking),
        const SizedBox(height: 12),
        Center(
          child: Text(
            t.tr('orSignInWithEmail'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: emailCtrl,
          decoration: InputDecoration(
            labelText: t.tr('email'),
            prefixIcon: const Icon(Icons.email_outlined),
            isDense: true,
          ),
          keyboardType: TextInputType.emailAddress,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: passwordCtrl,
          decoration: InputDecoration(
            labelText: t.tr('password'),
            prefixIcon: const Icon(Icons.lock_outline),
            isDense: true,
            suffixIcon: IconButton(
              icon: Icon(
                obscurePassword ? Icons.visibility_off : Icons.visibility,
              ),
              onPressed: onToggleObscure,
            ),
          ),
          obscureText: obscurePassword,
          onSubmitted: (_) => onFetchShops(),
        ),
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: onForgotPassword,
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 28),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              t.tr('forgotPassword'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (isLinking)
          const LinearProgressIndicator()
        else
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: onFetchShops,
                  icon: const Icon(Icons.arrow_forward, size: 18),
                  label: Text(t.tr('cloudSyncNextStep')),
                ),
              ),
              if (onCancel != null) ...[
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: onCancel,
                  child: Text(t.tr('cancel')),
                ),
              ],
            ],
          ),
      ],
    );
  }
}

class _SyncStatusRow extends StatelessWidget {
  const _SyncStatusRow({
    required this.label,
    required this.lastSync,
    required this.isSyncing,
    this.currentProgress = 0,
    this.totalProgress = 0,
    required this.onSync,
    this.enabled = true,
    required this.t,
  });

  final String label;
  final DateTime? lastSync;
  final bool isSyncing;
  final int currentProgress;
  final int totalProgress;
  final VoidCallback onSync;
  final bool enabled;
  final AppLocalizations t;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  _LastSyncInfo(lastSync: lastSync, t: t),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (isSyncing && totalProgress > 0)
              Text(
                '$currentProgress / $totalProgress',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w500,
                ),
              )
            else if (isSyncing)
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              OutlinedButton.icon(
                onPressed: enabled ? onSync : null,
                icon: const Icon(Icons.sync, size: 16),
                label: Text(t.tr('apply')),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
              ),
          ],
        ),
        if (isSyncing && totalProgress > 0)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: LinearProgressIndicator(
              value: currentProgress / totalProgress,
            ),
          ),
      ],
    );
  }
}

class _PendingUploadsRow extends StatelessWidget {
  const _PendingUploadsRow({
    required this.count,
    required this.isRetrying,
    required this.onRetry,
    required this.t,
    required this.cs,
    this.currentProgress = 0,
    this.totalProgress = 0,
  });

  final int count;
  final bool isRetrying;
  final VoidCallback onRetry;
  final AppLocalizations t;
  final ColorScheme cs;
  final int currentProgress;
  final int totalProgress;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(Icons.cloud_upload_outlined, size: 16, color: cs.error),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            t.tr('cloudSyncPendingItems').replaceAll('{count}', '$count'),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: cs.error,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(width: 8),
        if (isRetrying && totalProgress > 0)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text(
              '$currentProgress / $totalProgress',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        isRetrying
            ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
            : OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.upload, size: 14),
              label: Text(t.tr('cloudSyncRetryUploads')),
              style: OutlinedButton.styleFrom(
                foregroundColor: cs.error,
                side: BorderSide(color: cs.error),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
              ),
            ),
      ],
    );
  }
}

class _LastSyncInfo extends StatelessWidget {
  const _LastSyncInfo({this.label, required this.lastSync, required this.t});

  final String? label;
  final DateTime? lastSync;
  final AppLocalizations t;

  @override
  Widget build(BuildContext context) {
    final text =
        lastSync == null ? t.tr('cloudSyncNever') : _formatDateTime(lastSync!);
    final prefix = label ?? t.tr('cloudSyncLastSync');
    return Text(
      '$prefix: $text',
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: Theme.of(context).colorScheme.outline,
      ),
    );
  }

  String _formatDateTime(DateTime dt) {
    final local = dt.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')} '
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }
}
