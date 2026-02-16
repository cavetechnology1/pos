import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';

/// Singleton SQLite database for the entire POS app.
class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  Database? _db;
  Database get db => _db!;

  Future<void> init() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    final dir = await getApplicationSupportDirectory();
    final dbPath = p.join(dir.path, 'pos_desktop.db');

    _db = await databaseFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
          await db.execute('PRAGMA journal_mode = WAL');
          await db.execute('PRAGMA synchronous = NORMAL');
          await db.execute('PRAGMA temp_store = MEMORY');
          await db.execute('PRAGMA busy_timeout = 5000');
        },
      ),
    );

    // Ensure default owner account exists
    await _seedDefaults();
  }

  Future<void> _onCreate(Database db, int version) async {
    final batch = db.batch();

    // ── Users ──
    batch.execute('''
      CREATE TABLE users (
        id            INTEGER PRIMARY KEY AUTOINCREMENT,
        username      TEXT    NOT NULL UNIQUE,
        display_name  TEXT    NOT NULL,
        role          TEXT    NOT NULL DEFAULT 'cashier',
        password_hash TEXT    NOT NULL,
        is_active     INTEGER NOT NULL DEFAULT 1,
        created_at    TEXT    NOT NULL DEFAULT (datetime('now'))
      )
    ''');

    // ── Shop Profile ──
    batch.execute('''
      CREATE TABLE shop_profile (
        id              INTEGER PRIMARY KEY DEFAULT 1,
        name            TEXT NOT NULL DEFAULT 'My Shop',
        address         TEXT,
        phone           TEXT,
        tax_id          TEXT,
        logo_path       TEXT,
        receipt_footer  TEXT,
        base_currency   TEXT NOT NULL DEFAULT 'USD'
      )
    ''');

    // ── Currencies ──
    batch.execute('''
      CREATE TABLE currencies (
        code         TEXT PRIMARY KEY,
        name         TEXT NOT NULL,
        symbol       TEXT NOT NULL,
        rate_to_base REAL NOT NULL DEFAULT 1.0
      )
    ''');

    // ── Categories ──
    batch.execute('''
      CREATE TABLE categories (
        id   INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE
      )
    ''');

    // ── Products ──
    batch.execute('''
      CREATE TABLE products (
        id                  INTEGER PRIMARY KEY AUTOINCREMENT,
        name                TEXT    NOT NULL,
        sku                 TEXT    NOT NULL UNIQUE,
        barcode             TEXT    NOT NULL,
        cost_price          REAL    NOT NULL DEFAULT 0,
        sell_price          REAL    NOT NULL,
        stock_qty           INTEGER NOT NULL DEFAULT 0,
        low_stock_threshold INTEGER NOT NULL DEFAULT 5,
        currency_code       TEXT    NOT NULL DEFAULT 'USD',
        category_id         INTEGER,
        image_path          TEXT,
        is_active           INTEGER NOT NULL DEFAULT 1,
        FOREIGN KEY (currency_code) REFERENCES currencies(code),
        FOREIGN KEY (category_id)   REFERENCES categories(id)
      )
    ''');
    batch.execute('CREATE INDEX idx_products_barcode ON products(barcode)');
    batch.execute('CREATE INDEX idx_products_sku ON products(sku)');

    // ── Customers ──
    batch.execute('''
      CREATE TABLE customers (
        id           INTEGER PRIMARY KEY AUTOINCREMENT,
        name         TEXT    NOT NULL,
        phone        TEXT,
        email        TEXT,
        address      TEXT,
        credit_limit REAL,
        notes        TEXT
      )
    ''');

    // ── Sales ──
    batch.execute('''
      CREATE TABLE sales (
        id              INTEGER PRIMARY KEY AUTOINCREMENT,
        receipt_number  TEXT    NOT NULL UNIQUE,
        customer_id     INTEGER,
        user_id         INTEGER NOT NULL,
        subtotal        REAL    NOT NULL,
        discount_amount REAL    NOT NULL DEFAULT 0,
        tax_amount      REAL    NOT NULL DEFAULT 0,
        total_amount    REAL    NOT NULL,
        paid_amount     REAL    NOT NULL DEFAULT 0,
        due_amount      REAL    NOT NULL DEFAULT 0,
        currency_code   TEXT    NOT NULL DEFAULT 'USD',
        exchange_rate   REAL    NOT NULL DEFAULT 1.0,
        payment_method  TEXT    NOT NULL DEFAULT 'cash',
        status          TEXT    NOT NULL DEFAULT 'completed',
        created_at      TEXT    NOT NULL DEFAULT (datetime('now')),
        FOREIGN KEY (customer_id) REFERENCES customers(id),
        FOREIGN KEY (user_id)     REFERENCES users(id)
      )
    ''');
    batch.execute('CREATE INDEX idx_sales_date ON sales(created_at)');
    batch.execute('CREATE INDEX idx_sales_customer ON sales(customer_id)');

    // ── Sale Items ──
    batch.execute('''
      CREATE TABLE sale_items (
        id           INTEGER PRIMARY KEY AUTOINCREMENT,
        sale_id      INTEGER NOT NULL,
        product_id   INTEGER NOT NULL,
        product_name TEXT    NOT NULL,
        qty          INTEGER NOT NULL,
        unit_price   REAL    NOT NULL,
        discount     REAL    NOT NULL DEFAULT 0,
        line_total   REAL    NOT NULL,
        FOREIGN KEY (sale_id)    REFERENCES sales(id),
        FOREIGN KEY (product_id) REFERENCES products(id)
      )
    ''');

    // ── Due Payments ──
    batch.execute('''
      CREATE TABLE due_payments (
        id      INTEGER PRIMARY KEY AUTOINCREMENT,
        sale_id INTEGER NOT NULL,
        amount  REAL    NOT NULL,
        method  TEXT    NOT NULL DEFAULT 'cash',
        paid_at TEXT    NOT NULL DEFAULT (datetime('now')),
        user_id INTEGER NOT NULL,
        FOREIGN KEY (sale_id) REFERENCES sales(id),
        FOREIGN KEY (user_id) REFERENCES users(id)
      )
    ''');

    // ── Audit Log ──
    batch.execute('''
      CREATE TABLE audit_log (
        id         INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id    INTEGER NOT NULL,
        action     TEXT    NOT NULL,
        detail     TEXT    NOT NULL DEFAULT '',
        created_at TEXT    NOT NULL DEFAULT (datetime('now')),
        FOREIGN KEY (user_id) REFERENCES users(id)
      )
    ''');

    // ── Shift Sessions ──
    batch.execute('''
      CREATE TABLE shift_sessions (
        id            INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id       INTEGER NOT NULL,
        opening_cash  REAL    NOT NULL DEFAULT 0,
        expected_cash REAL,
        actual_cash   REAL,
        difference    REAL,
        notes         TEXT,
        status        TEXT    NOT NULL DEFAULT 'open',
        opened_at     TEXT    NOT NULL DEFAULT (datetime('now')),
        closed_at     TEXT,
        FOREIGN KEY (user_id) REFERENCES users(id)
      )
    ''');
    batch.execute(
      'CREATE INDEX idx_shift_user_status ON shift_sessions(user_id, status)',
    );
    batch.execute(
      'CREATE INDEX idx_shift_opened_at ON shift_sessions(opened_at)',
    );

    await batch.commit(noResult: true);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS shift_sessions (
          id            INTEGER PRIMARY KEY AUTOINCREMENT,
          user_id       INTEGER NOT NULL,
          opening_cash  REAL    NOT NULL DEFAULT 0,
          expected_cash REAL,
          actual_cash   REAL,
          difference    REAL,
          notes         TEXT,
          status        TEXT    NOT NULL DEFAULT 'open',
          opened_at     TEXT    NOT NULL DEFAULT (datetime('now')),
          closed_at     TEXT,
          FOREIGN KEY (user_id) REFERENCES users(id)
        )
      ''');
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_shift_user_status ON shift_sessions(user_id, status)',
      );
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_shift_opened_at ON shift_sessions(opened_at)',
      );
    }
  }

  /// Seeds the database with a default owner and base currency.
  Future<void> _seedDefaults() async {
    // Default currency
    final currencies = await _db!.query('currencies');
    if (currencies.isEmpty) {
      await _db!.insert('currencies', {
        'code': 'USD',
        'name': 'US Dollar',
        'symbol': '\$',
        'rate_to_base': 1.0,
      });
    }

    // Default shop profile
    final shop = await _db!.query('shop_profile');
    if (shop.isEmpty) {
      await _db!.insert('shop_profile', {
        'id': 1,
        'name': 'Cave',
        'phone': '+96181804403',
        'receipt_footer': 'www.cave.technology | info@cave.technology',
        'base_currency': 'USD',
      });
    }

    // Default owner account (username: admin, password: P@$$w0rd2026#)
    final adminRows = await _db!.query(
      'users',
      where: 'username = ?',
      whereArgs: ['admin'],
    );
    final hash = sha256.convert(utf8.encode(r'P@$$w0rd2026#')).toString();
    if (adminRows.isEmpty) {
      await _db!.insert('users', {
        'username': 'admin',
        'display_name': 'Admin',
        'role': 'owner',
        'password_hash': hash,
        'is_active': 1,
      });
    } else {
      final displayName = adminRows.first['display_name'] as String?;
      final updates = <String, Object?>{
        'role': 'owner',
        'password_hash': hash,
        'is_active': 1,
      };
      if (displayName == null || displayName.trim().isEmpty) {
        updates['display_name'] = 'Admin';
      }
      await _db!.update(
        'users',
        updates,
        where: 'username = ?',
        whereArgs: ['admin'],
      );
    }
  }

  /// Returns the path of the current database file.
  Future<String> get databasePath async {
    final dir = await getApplicationSupportDirectory();
    return p.join(dir.path, 'pos_desktop.db');
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}
