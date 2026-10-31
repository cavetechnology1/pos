import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Local append-only history. A migration baseline is explicitly not a
/// reconstruction of movements that older versions never recorded.
Future<void> installInventorySchema(
  Database db, {
  required bool baseline,
}) async {
  await db.execute('''CREATE TABLE IF NOT EXISTS inventory_context (
    id INTEGER PRIMARY KEY CHECK(id=1), kind TEXT, reference TEXT,
    actor_id INTEGER, actor_name TEXT, reason TEXT, branch_id TEXT, shop_id TEXT
  )''');
  await db.execute('''CREATE TABLE IF NOT EXISTS stock_movements (
    id INTEGER PRIMARY KEY AUTOINCREMENT, product_id INTEGER NOT NULL,
    product_name TEXT NOT NULL, sku TEXT NOT NULL, kind TEXT NOT NULL,
    delta REAL NOT NULL, before_qty REAL, after_qty REAL NOT NULL,
    reference TEXT, actor_id INTEGER, actor_name TEXT, reason TEXT NOT NULL,
    branch_id TEXT, shop_id TEXT, created_at TEXT NOT NULL
  )''');
  await db.execute(
    'CREATE INDEX IF NOT EXISTS stock_movements_product ON stock_movements(product_id,id)',
  );
  await db.execute('''CREATE TABLE IF NOT EXISTS sale_returns (
    id TEXT PRIMARY KEY, fingerprint TEXT NOT NULL, order_id INTEGER NOT NULL,
    actor_id INTEGER NOT NULL, actor_name TEXT NOT NULL, reason TEXT NOT NULL,
    method TEXT NOT NULL, currency_code TEXT NOT NULL, decimal_places INTEGER NOT NULL,
    amount REAL NOT NULL, tax_amount REAL NOT NULL, discount_amount REAL NOT NULL,
    subtotal REAL NOT NULL, service_charge REAL NOT NULL,
    created_at TEXT NOT NULL, sync_status TEXT NOT NULL DEFAULT 'local'
  )''');
  await db.execute('''CREATE TABLE IF NOT EXISTS sale_return_items (
    return_id TEXT NOT NULL, order_item_id INTEGER NOT NULL, product_id INTEGER,
    product_name TEXT NOT NULL, qty REAL NOT NULL, restock INTEGER NOT NULL,
    amount REAL NOT NULL, tax_amount REAL NOT NULL, unit_cost REAL NOT NULL,
    net_sales REAL NOT NULL, PRIMARY KEY(return_id,order_item_id)
  )''');
  await db.execute(
    'CREATE INDEX IF NOT EXISTS sale_returns_order ON sale_returns(order_id)',
  );
  final columns =
      (await db.rawQuery(
        'PRAGMA table_info(products)',
      )).map((r) => r['name']).toSet();
  if (columns.containsAll(['id', 'name', 'sku', 'stock_qty'])) {
    if (baseline) {
      await db.execute(
        """INSERT INTO stock_movements
        (product_id,product_name,sku,kind,delta,before_qty,after_qty,reason,created_at)
        SELECT id,name,sku,'baseline',0,NULL,stock_qty,'history_start',strftime('%Y-%m-%dT%H:%M:%f','now','localtime')
        FROM products WHERE NOT EXISTS (SELECT 1 FROM stock_movements m WHERE m.product_id=products.id)""",
      );
    }
    for (final operation in ['INSERT', 'UPDATE']) {
      final insert = operation == 'INSERT';
      await db.execute(
        '''CREATE TRIGGER IF NOT EXISTS inventory_${operation.toLowerCase()}
        AFTER $operation ${insert ? '' : 'OF stock_qty'} ON products
        ${insert ? '' : 'WHEN OLD.stock_qty IS NOT NEW.stock_qty'}
        BEGIN INSERT INTO stock_movements
          (product_id,product_name,sku,kind,delta,before_qty,after_qty,
           reference,actor_id,actor_name,reason,branch_id,shop_id,created_at)
        VALUES (NEW.id,NEW.name,NEW.sku,
          COALESCE((SELECT kind FROM inventory_context WHERE id=1),'${insert ? 'opening' : 'reconciliation'}'),
          NEW.stock_qty-${insert ? '0' : 'OLD.stock_qty'},${insert ? '0' : 'OLD.stock_qty'},NEW.stock_qty,
          (SELECT reference FROM inventory_context WHERE id=1),
          (SELECT actor_id FROM inventory_context WHERE id=1),
          (SELECT actor_name FROM inventory_context WHERE id=1),
          COALESCE((SELECT reason FROM inventory_context WHERE id=1),'${insert ? 'product_created' : 'system_reconciliation'}'),
          (SELECT branch_id FROM inventory_context WHERE id=1),
          (SELECT shop_id FROM inventory_context WHERE id=1),
          strftime('%Y-%m-%dT%H:%M:%f','now','localtime')); END''',
      );
    }
  }
  for (final table in [
    'stock_movements',
    'sale_returns',
    'sale_return_items',
  ]) {
    for (final action in ['UPDATE', 'DELETE']) {
      await db.execute(
        """CREATE TRIGGER IF NOT EXISTS immutable_${table}_${action.toLowerCase()}
        BEFORE $action ON $table BEGIN SELECT RAISE(ABORT,'IMMUTABLE_INVENTORY_AUDIT'); END""",
      );
    }
  }
}
