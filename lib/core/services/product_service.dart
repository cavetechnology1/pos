import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/models/entities.dart';

class ProductService {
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
    final rows = await _db.db.query('categories', orderBy: 'display_order ASC, name ASC');
    return rows.map(CategoryEntity.fromMap).toList();
  }

  Future<int> createCategory(String name, {String? imageUrl}) async {
    final data = <String, dynamic>{'name': name};
    if (imageUrl != null && imageUrl.isNotEmpty) data['image_url'] = imageUrl;
    return await _db.db.insert('categories', data);
  }

  Future<void> updateCategory(int id, String name, {String? imageUrl}) async {
    final data = <String, dynamic>{'name': name};
    data['image_url'] = (imageUrl?.isNotEmpty == true) ? imageUrl : null;
    await _db.db.update(
      'categories',
      data,
      where: 'id = ?',
      whereArgs: [id],
    );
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
    final rows = await _db.db.query('brands', orderBy: 'display_order ASC, name ASC');
    return rows.map(BrandEntity.fromMap).toList();
  }

  Future<int> createBrand(String name, {String? imageUrl}) async {
    final data = <String, dynamic>{'name': name};
    if (imageUrl != null && imageUrl.isNotEmpty) data['image_url'] = imageUrl;
    return await _db.db.insert('brands', data);
  }

  Future<void> updateBrand(int id, String name, {String? imageUrl}) async {
    final data = <String, dynamic>{'name': name};
    data['image_url'] = (imageUrl?.isNotEmpty == true) ? imageUrl : null;
    await _db.db.update(
      'brands',
      data,
      where: 'id = ?',
      whereArgs: [id],
    );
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

  Future<int> create(ProductEntity p) async {
    final map = p.toMap()..remove('id');
    map['sync_status'] = 'pending';
    map['updated_at'] = DateTime.now().toUtc().toIso8601String();
    final id = await _db.db.insert('products', map);
    _invalidateCache();
    return id;
  }

  Future<void> update(ProductEntity p) async {
    final map = p.toMap()..remove('id');
    map['sync_status'] = 'pending';
    map['updated_at'] = DateTime.now().toUtc().toIso8601String();
    await _db.db.update('products', map, where: 'id = ?', whereArgs: [p.id]);
    _invalidateCache();
  }

  Future<void> adjustStock(int productId, int delta) async {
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

  Future<void> deactivate(int id) async {
    await _db.db.update(
      'products',
      {'is_active': 0},
      where: 'id = ?',
      whereArgs: [id],
    );
    _invalidateCache();
  }
}
