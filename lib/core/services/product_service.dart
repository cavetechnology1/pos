import 'dart:async';
import 'dart:convert';

import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/core/services/license_service.dart';
import 'package:cave_pos/core/services/scale_barcode_parser.dart';
import 'package:cave_pos/core/utils/product_csv.dart';

/// Result of creating a product: [id] is always the local row id (even when
/// [limitReached] is true a local id would briefly have existed, but it's
/// rolled back before this returns - see [ProductService.create]).
class ProductCreateResult {
  const ProductCreateResult._(this.id, this.limitReached);
  const ProductCreateResult.ok(int id) : this._(id, false);
  const ProductCreateResult.limitReached() : this._(null, true);
  final int? id;
  final bool limitReached;
}

/// Result of [ProductService.findByScannedCode]: a matched product, plus
/// (for a weight-based product matched via a decoded scale barcode) the
/// weight that was scanned.
class ScannedProductMatch {
  const ScannedProductMatch({required this.product, this.decodedWeightKg});

  final ProductEntity product;

  /// Weight decoded from a scale barcode, normalized to kg regardless of
  /// whether the shop's [ScaleBarcodeConfig.valueType] is 'weightGrams' or
  /// 'price' (for 'price', this is `decodedPrice / product.sellPrice`).
  /// Null for an ordinary exact-barcode match, since no scale decoding was
  /// involved.
  final double? decodedWeightKg;
}

/// Outcome of [ProductService.importCsvRows].
class ProductCsvImportSummary {
  const ProductCsvImportSummary({
    required this.created,
    required this.updated,
    required this.skipped,
    required this.errors,
    required this.limitReached,
  });

  final int created;
  final int updated;
  final int skipped;
  final List<String> errors;

  /// The shop's plan/license product limit stopped the import partway -
  /// rows after the one that hit it were not attempted.
  final bool limitReached;
}

class ProductService {
  ProductService(this._cloudSync, [LicenseService? licenseService])
    : _licenseService = licenseService ?? LicenseService();

  final CloudSyncService _cloudSync;
  final LicenseService _licenseService;
  final _db = AppDatabase.instance;

  static List<ProductEntity>? _activeProductsCache;
  static Map<String, ProductEntity>? _barcodeIndex;
  static Future<void>? _cacheWarmupFuture;

  String _normalizeBarcode(String barcode) => barcode.trim();

  Future<void> warmUpCache() {
    _cacheWarmupFuture ??= _rebuildActiveProductCache();
    return _cacheWarmupFuture!;
  }

  Future<void> _rebuildActiveProductCache() async {
    final rows = await _db.db.query(
      'products',
      where: 'is_active = 1',
      orderBy: 'name',
    );
    final products = rows.map(ProductEntity.fromMap).toList(growable: false);
    final barcodeMap = <String, ProductEntity>{};
    for (final product in products) {
      final normalized = _normalizeBarcode(product.barcode);
      if (normalized.isNotEmpty) {
        barcodeMap[normalized] = product;
      }
    }
    _activeProductsCache = products;
    _barcodeIndex = barcodeMap;
  }

  void _invalidateCache() {
    _activeProductsCache = null;
    _barcodeIndex = null;
    _cacheWarmupFuture = null;
  }

  static void invalidateGlobalCache() {
    _activeProductsCache = null;
    _barcodeIndex = null;
    _cacheWarmupFuture = null;
  }

  // ── Categories ──────────────────────────────

  Future<List<CategoryEntity>> listCategories() async {
    final rows = await _db.db.query(
      'categories',
      orderBy: 'display_order ASC, name ASC',
    );
    return rows.map(CategoryEntity.fromMap).toList();
  }

  Future<int> createCategory(
    String name, {
    String? imageUrl,
    int displayOrder = 0,
    bool isActive = true,
    int? parentId,
  }) async {
    final data = <String, dynamic>{
      'name': name,
      'display_order': displayOrder,
      'is_active': isActive ? 1 : 0,
      'parent_id': parentId,
      'sync_status': 'pending',
    };
    if (imageUrl != null && imageUrl.isNotEmpty) data['image_url'] = imageUrl;
    return await _db.db.insert('categories', data);
  }

  Future<void> updateCategory(
    int id,
    String name, {
    String? imageUrl,
    int displayOrder = 0,
    bool isActive = true,
    int? parentId,
  }) async {
    final data = <String, dynamic>{
      'name': name,
      'display_order': displayOrder,
      'is_active': isActive ? 1 : 0,
      'parent_id': parentId,
      'sync_status': 'pending',
    };
    data['image_url'] = (imageUrl?.isNotEmpty == true) ? imageUrl : null;
    await _db.db.update('categories', data, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteCategory(int id) async {
    // Unlink products from this category first
    await _db.db.rawUpdate(
      'UPDATE products SET category_id = NULL WHERE category_id = ?',
      [id],
    );
    await _db.db.delete('categories', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> productCountForCategory(int categoryId) async {
    final result = await _db.db.rawQuery(
      'SELECT COUNT(*) as cnt FROM products WHERE category_id = ? AND is_active = 1',
      [categoryId],
    );
    return (result.first['cnt'] as int?) ?? 0;
  }

  // ── Brands ────────────────────────────────

  Future<List<BrandEntity>> listBrands() async {
    final rows = await _db.db.query(
      'brands',
      orderBy: 'display_order ASC, name ASC',
    );
    return rows.map(BrandEntity.fromMap).toList();
  }

  Future<int> createBrand(
    String name, {
    String? imageUrl,
    int displayOrder = 0,
    bool isActive = true,
  }) async {
    final data = <String, dynamic>{
      'name': name,
      'display_order': displayOrder,
      'is_active': isActive ? 1 : 0,
      'sync_status': 'pending',
    };
    if (imageUrl != null && imageUrl.isNotEmpty) data['image_url'] = imageUrl;
    return await _db.db.insert('brands', data);
  }

  Future<void> updateBrand(
    int id,
    String name, {
    String? imageUrl,
    int displayOrder = 0,
    bool isActive = true,
  }) async {
    final data = <String, dynamic>{
      'name': name,
      'display_order': displayOrder,
      'is_active': isActive ? 1 : 0,
      'sync_status': 'pending',
    };
    data['image_url'] = (imageUrl?.isNotEmpty == true) ? imageUrl : null;
    await _db.db.update('brands', data, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteBrand(int id) async {
    await _db.db.rawUpdate(
      'UPDATE products SET brand_id = NULL WHERE brand_id = ?',
      [id],
    );
    await _db.db.delete('brands', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> productCountForBrand(int brandId) async {
    final result = await _db.db.rawQuery(
      'SELECT COUNT(*) as cnt FROM products WHERE brand_id = ? AND is_active = 1',
      [brandId],
    );
    return (result.first['cnt'] as int?) ?? 0;
  }

  // ── Products ────────────────────────────────

  Future<List<ProductEntity>> listProducts({bool activeOnly = true}) async {
    if (activeOnly && _activeProductsCache != null) {
      return List<ProductEntity>.unmodifiable(_activeProductsCache!);
    }

    final where = activeOnly ? 'is_active = 1' : null;
    final rows = await _db.db.query('products', where: where, orderBy: 'name');
    final products = rows.map(ProductEntity.fromMap).toList();
    if (activeOnly) {
      _activeProductsCache = products;
      final barcodeMap = <String, ProductEntity>{};
      for (final product in products) {
        final normalized = _normalizeBarcode(product.barcode);
        if (normalized.isNotEmpty) {
          barcodeMap[normalized] = product;
        }
      }
      _barcodeIndex = barcodeMap;
    }
    return List<ProductEntity>.unmodifiable(products);
  }

  Future<ProductEntity?> findByBarcode(String barcode) async {
    final normalized = _normalizeBarcode(barcode);
    if (normalized.isEmpty) return null;

    if (_barcodeIndex == null) {
      await warmUpCache();
    }

    final cached = _barcodeIndex?[normalized];
    if (cached != null) return cached;

    final rows = await _db.db.query(
      'products',
      where: 'barcode = ? AND is_active = 1',
      whereArgs: [normalized],
    );
    return rows.isEmpty ? null : ProductEntity.fromMap(rows.first);
  }

  /// Tries an exact barcode match first (same as [findByBarcode]); if that
  /// fails and this shop has a scale-barcode config enabled, tries decoding
  /// [raw] as a scale-printed barcode (PLU + weight/price) and matching a
  /// weight-based product by its PLU. Returns null if neither matches.
  Future<ScannedProductMatch?> findByScannedCode(String raw) async {
    final exact = await findByBarcode(raw);
    if (exact != null) return ScannedProductMatch(product: exact);

    final config = await _scaleBarcodeConfig();
    if (config == null || !config.enabled) return null;

    final decoded = ScaleBarcodeParser.parse(_normalizeBarcode(raw), config);
    if (decoded == null) return null;

    final rows = await _db.db.query(
      'products',
      where: "barcode = ? AND pricing_method = 'weight' AND is_active = 1",
      whereArgs: [decoded.plu],
    );
    if (rows.isEmpty) return null;
    final product = ProductEntity.fromMap(rows.first);

    var weightKg = decoded.weightKg;
    if (weightKg == null &&
        decoded.decodedPrice != null &&
        product.sellPrice > 0) {
      weightKg = decoded.decodedPrice! / product.sellPrice;
    }
    return ScannedProductMatch(product: product, decodedWeightKg: weightKg);
  }

  Future<ScaleBarcodeConfig?> _scaleBarcodeConfig() async {
    final rows = await _db.db.query(
      'shop_profile',
      columns: ['scale_barcode_config'],
      where: 'id = 1',
    );
    if (rows.isEmpty) return null;
    final raw = rows.first['scale_barcode_config'] as String?;
    if (raw == null || raw.isEmpty) return null;
    try {
      return ScaleBarcodeConfig.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (_) {
      return null;
    }
  }

  Future<ProductEntity?> findBySku(String sku) async {
    final rows = await _db.db.query(
      'products',
      where: 'sku = ? AND is_active = 1',
      whereArgs: [sku],
    );
    return rows.isEmpty ? null : ProductEntity.fromMap(rows.first);
  }

  Future<List<ProductEntity>> search(String query) async {
    final rows = await _db.db.query(
      'products',
      where: '(name LIKE ? OR sku LIKE ? OR barcode LIKE ?) AND is_active = 1',
      whereArgs: ['%$query%', '%$query%', '%$query%'],
    );
    return rows.map(ProductEntity.fromMap).toList();
  }

  /// Creates a product locally, then - if this shop is linked (online mode)
  /// - immediately pushes it to Firestore before returning, so plan-limit
  /// feedback ("you're at your product limit") happens right here at
  /// creation time, the same moment web/mobile check it, instead of
  /// surfacing later during a background sync. If the shop is over its
  /// limit, the local row is rolled back entirely (nothing is created,
  /// locally or remotely) and [ProductCreateResult.limitReached] is
  /// returned. Any other push failure (e.g. temporarily offline even
  /// though linked) leaves the product locally as 'pending' - it'll be
  /// picked up by the next [CloudSyncService.pushAllLocalProductEdits],
  /// same as it always has been. An unlinked (offline-mode) shop is
  /// unaffected: this never talks to the network at all for it.
  Future<ProductCreateResult> create(ProductEntity p) async {
    final online = await _cloudSync.isSyncEnabled();

    final limit =
        online ? null : (await _licenseService.localLimits())['products'];
    final map = p.toMap()..remove('id');
    map['sync_status'] = 'pending';
    map['updated_at'] = DateTime.now().toUtc().toIso8601String();
    final id = await _db.db.transaction<int?>((txn) async {
      final rows = await txn.rawQuery(
        'SELECT COUNT(*) AS cnt FROM products WHERE is_active = 1',
      );
      if (!online &&
          p.isActive &&
          !limitAllowsCreation(limit, rows.first['cnt'] as int)) {
        return null;
      }
      return txn.insert('products', map);
    });
    if (id == null) return const ProductCreateResult.limitReached();
    _invalidateCache();

    if (online) {
      final result = await _cloudSync.pushProductToCloud(id);
      if (result.limitReached) {
        await _db.db.delete('products', where: 'id = ?', whereArgs: [id]);
        _invalidateCache();
        return const ProductCreateResult.limitReached();
      }
    }
    return ProductCreateResult.ok(id);
  }

  Future<void> update(ProductEntity p) async {
    final map = p.toMap()..remove('id');
    map['sync_status'] = 'pending';
    map['updated_at'] = DateTime.now().toUtc().toIso8601String();
    final online = await _cloudSync.isSyncEnabled();
    final limit =
        online ? null : (await _licenseService.localLimits())['products'];
    await _db.db.transaction((txn) async {
      final existing = await txn.query(
        'products',
        where: 'id = ?',
        whereArgs: [p.id],
        limit: 1,
      );
      if (!online &&
          p.isActive &&
          existing.isNotEmpty &&
          existing.first['is_active'] != 1) {
        final count =
            (await txn.rawQuery(
                  'SELECT COUNT(*) AS cnt FROM products WHERE is_active = 1',
                )).first['cnt']
                as int;
        if (!limitAllowsCreation(limit, count)) {
          throw StateError('PRODUCT_LIMIT_REACHED');
        }
      }
      await txn.update('products', map, where: 'id = ?', whereArgs: [p.id]);
    });
    _invalidateCache();

    if (await _cloudSync.isSyncEnabled()) {
      await _cloudSync.pushProductToCloud(p.id);
    }
  }

  /// Bulk create-or-update from validated CSV rows (see parseProductCsv).
  /// A row matches an existing product by SKU, else by barcode; anything
  /// unmatched is created. Category/brand names are matched
  /// case-insensitively and created on the fly if new. Goes through the
  /// normal [create]/[update] paths - so pending sync status, license and
  /// plan limits, and cloud push all behave exactly as if each product
  /// were added by hand. A bad row is recorded and skipped, never allowed
  /// to abort the rest of the import.
  Future<ProductCsvImportSummary> importCsvRows(
    List<ProductCsvRow> rows, {
    void Function(int done, int total)? onProgress,
  }) async {
    final profile = await _db.db.query('shop_profile', limit: 1);
    final baseCurrency =
        profile.isEmpty
            ? 'USD'
            : (profile.first['base_currency'] as String? ?? 'USD');

    final categoryIds = {
      for (final c in await listCategories()) c.name.toLowerCase(): c.id,
    };
    final brandIds = {
      for (final b in await listBrands()) b.name.toLowerCase(): b.id,
    };

    Future<int?> resolveCategory(String? name) async {
      if (name == null) return null;
      final key = name.toLowerCase();
      final existing = categoryIds[key];
      if (existing != null) return existing;
      final id = await createCategory(name);
      categoryIds[key] = id;
      unawaited(_cloudSync.pushCategoryToCloud(id));
      return id;
    }

    Future<int?> resolveBrand(String? name) async {
      if (name == null) return null;
      final key = name.toLowerCase();
      final existing = brandIds[key];
      if (existing != null) return existing;
      final id = await createBrand(name);
      brandIds[key] = id;
      unawaited(_cloudSync.pushBrandToCloud(id));
      return id;
    }

    var created = 0, updated = 0, skipped = 0;
    var limitReached = false;
    final errors = <String>[];

    for (var i = 0; i < rows.length; i++) {
      final row = rows[i];
      try {
        final categoryId = await resolveCategory(row.categoryName);
        final brandId = await resolveBrand(row.brandName);

        List<Map<String, Object?>> match = const [];
        if (row.sku != null) {
          match = await _db.db.query(
            'products',
            where: 'sku = ?',
            whereArgs: [row.sku],
            limit: 1,
          );
        }
        if (match.isEmpty && row.barcode != null) {
          match = await _db.db.query(
            'products',
            where: 'barcode = ?',
            whereArgs: [row.barcode],
            limit: 1,
          );
        }

        if (match.isNotEmpty) {
          final existing = ProductEntity.fromMap(match.first);
          await update(
            existing.copyWith(
              name: row.name,
              sellPrice: row.sellPrice,
              costPrice: row.costPrice,
              discountPrice: row.discountPrice,
              stockQty: row.stockQty,
              barcode: row.barcode,
              description: row.description,
              categoryId: categoryId,
              brandId: brandId,
              pricingMethod: row.pricingMethod,
              unit: row.unit,
              isActive: row.isActive,
            ),
          );
          updated++;
        } else {
          final result = await create(
            ProductEntity(
              id: 0,
              name: row.name,
              // SKU is NOT NULL + UNIQUE: fall back to the barcode, then to
              // a generated one, so a file with no SKU column still imports.
              sku:
                  row.sku ??
                  row.barcode ??
                  'IMP-${DateTime.now().millisecondsSinceEpoch}-${row.rowNumber}',
              barcode: row.barcode ?? '',
              costPrice: row.costPrice ?? 0,
              sellPrice: row.sellPrice ?? 0,
              discountPrice: row.discountPrice,
              stockQty: row.stockQty ?? 0,
              lowStockThreshold: 5,
              currencyCode: baseCurrency,
              categoryId: categoryId,
              brandId: brandId,
              description: row.description,
              isActive: row.isActive ?? true,
              pricingMethod: row.pricingMethod ?? 'fixed',
              unit: row.unit,
            ),
          );
          if (result.limitReached) {
            limitReached = true;
            break;
          }
          created++;
        }
      } catch (e) {
        skipped++;
        final message = '$e';
        errors.add(
          'Row ${row.rowNumber}: '
          '${message.contains('UNIQUE') ? "SKU is already used by another product" : message}',
        );
      }
      onProgress?.call(i + 1, rows.length);
    }

    return ProductCsvImportSummary(
      created: created,
      updated: updated,
      skipped: skipped,
      errors: errors,
      limitReached: limitReached,
    );
  }

  Future<void> adjustStock(int productId, double delta) async {
    await _db.db.rawUpdate(
      'UPDATE products SET stock_qty = stock_qty + ? WHERE id = ?',
      [delta, productId],
    );
    _invalidateCache();
  }

  Future<List<ProductEntity>> lowStockProducts() async {
    final rows = await _db.db.rawQuery(
      'SELECT * FROM products WHERE stock_qty <= low_stock_threshold AND is_active = 1',
    );
    return rows.map(ProductEntity.fromMap).toList();
  }

  /// Deactivating never used to mark the row 'pending' - meaning it was
  /// silently invisible to both the immediate push below and the
  /// background pushAllLocalProductEdits (which only ever looks at
  /// 'pending' rows), so a deactivated product stayed "active" in
  /// Firestore/web/mobile indefinitely. Now behaves like create/update:
  /// marks pending, and if linked, pushes right away.
  Future<void> deactivate(int id) async {
    await _db.db.update(
      'products',
      {
        'is_active': 0,
        'sync_status': 'pending',
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
    _invalidateCache();

    if (await _cloudSync.isSyncEnabled()) {
      await _cloudSync.pushProductToCloud(id);
    }
  }
}
