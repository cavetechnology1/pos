// ──────────────────────────────────────────────
//  Domain entities — plain Dart, zero dependencies
// ──────────────────────────────────────────────

// ── Auth / Users ────────────────────────────

class UserEntity {
  const UserEntity({
    required this.id,
    required this.username,
    required this.displayName,
    required this.role,
    required this.passwordHash,
    required this.isActive,
    required this.createdAt,
  });

  final int id;
  final String username;
  final String displayName;
  final String role; // 'owner' | 'cashier' | 'manager'
  final String passwordHash;
  final bool isActive;
  final String createdAt;

  factory UserEntity.fromMap(Map<String, Object?> map) => UserEntity(
        id: map['id'] as int,
        username: map['username'] as String,
        displayName: map['display_name'] as String,
        role: map['role'] as String,
        passwordHash: map['password_hash'] as String,
        isActive: (map['is_active'] as int) == 1,
        createdAt: map['created_at'] as String,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'username': username,
        'display_name': displayName,
        'role': role,
        'password_hash': passwordHash,
        'is_active': isActive ? 1 : 0,
        'created_at': createdAt,
      };
}

class UserSession {
  const UserSession({required this.id, required this.username, required this.role});

  final int id;
  final String username;
  final String role;
}

// ── Shop / Branding ─────────────────────────

class ShopProfile {
  const ShopProfile({
    this.id = 1,
    required this.name,
    this.address,
    this.phone,
    this.taxId,
    this.logoPath,
    this.receiptFooter,
    required this.baseCurrency,
  });

  final int id;
  final String name;
  final String? address;
  final String? phone;
  final String? taxId;
  final String? logoPath;
  final String? receiptFooter;
  final String baseCurrency;

  factory ShopProfile.fromMap(Map<String, Object?> map) => ShopProfile(
        id: map['id'] as int,
        name: map['name'] as String,
        address: map['address'] as String?,
        phone: map['phone'] as String?,
        taxId: map['tax_id'] as String?,
        logoPath: map['logo_path'] as String?,
        receiptFooter: map['receipt_footer'] as String?,
        baseCurrency: map['base_currency'] as String,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'address': address,
        'phone': phone,
        'tax_id': taxId,
        'logo_path': logoPath,
        'receipt_footer': receiptFooter,
        'base_currency': baseCurrency,
      };

  ShopProfile copyWith({
    String? name,
    String? address,
    String? phone,
    String? taxId,
    String? logoPath,
    String? receiptFooter,
    String? baseCurrency,
  }) =>
      ShopProfile(
        id: id,
        name: name ?? this.name,
        address: address ?? this.address,
        phone: phone ?? this.phone,
        taxId: taxId ?? this.taxId,
        logoPath: logoPath ?? this.logoPath,
        receiptFooter: receiptFooter ?? this.receiptFooter,
        baseCurrency: baseCurrency ?? this.baseCurrency,
      );
}

// ── Currency ────────────────────────────────

class CurrencyEntity {
  const CurrencyEntity({
    required this.code,
    required this.name,
    required this.symbol,
    required this.rateToBase,
  });

  final String code;
  final String name;
  final String symbol;
  final double rateToBase; // 1 base = rateToBase of this currency

  factory CurrencyEntity.fromMap(Map<String, Object?> map) => CurrencyEntity(
        code: map['code'] as String,
        name: map['name'] as String,
        symbol: map['symbol'] as String,
        rateToBase: (map['rate_to_base'] as num).toDouble(),
      );

  Map<String, Object?> toMap() => {
        'code': code,
        'name': name,
        'symbol': symbol,
        'rate_to_base': rateToBase,
      };
}

// ── Category ────────────────────────────────

class CategoryEntity {
  const CategoryEntity({required this.id, required this.name});

  final int id;
  final String name;

  factory CategoryEntity.fromMap(Map<String, Object?> map) => CategoryEntity(
        id: map['id'] as int,
        name: map['name'] as String,
      );

  Map<String, Object?> toMap() => {'id': id, 'name': name};
}

// ── Product ─────────────────────────────────

class ProductEntity {
  const ProductEntity({
    required this.id,
    required this.name,
    required this.sku,
    required this.barcode,
    required this.costPrice,
    required this.sellPrice,
    required this.stockQty,
    required this.lowStockThreshold,
    required this.currencyCode,
    this.categoryId,
    this.imagePath,
    this.isActive = true,
  });

  final int id;
  final String name;
  final String sku;
  final String barcode;
  final double costPrice;
  final double sellPrice;
  final int stockQty;
  final int lowStockThreshold;
  final String currencyCode;
  final int? categoryId;
  final String? imagePath;
  final bool isActive;

  bool get isLowStock => stockQty <= lowStockThreshold;

  factory ProductEntity.fromMap(Map<String, Object?> map) => ProductEntity(
        id: map['id'] as int,
        name: map['name'] as String,
        sku: map['sku'] as String,
        barcode: map['barcode'] as String,
        costPrice: (map['cost_price'] as num).toDouble(),
        sellPrice: (map['sell_price'] as num).toDouble(),
        stockQty: map['stock_qty'] as int,
        lowStockThreshold: map['low_stock_threshold'] as int,
        currencyCode: map['currency_code'] as String,
        categoryId: map['category_id'] as int?,
        imagePath: map['image_path'] as String?,
        isActive: (map['is_active'] as int) == 1,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'sku': sku,
        'barcode': barcode,
        'cost_price': costPrice,
        'sell_price': sellPrice,
        'stock_qty': stockQty,
        'low_stock_threshold': lowStockThreshold,
        'currency_code': currencyCode,
        'category_id': categoryId,
        'image_path': imagePath,
        'is_active': isActive ? 1 : 0,
      };

  ProductEntity copyWith({
    String? name,
    String? sku,
    String? barcode,
    double? costPrice,
    double? sellPrice,
    int? stockQty,
    int? lowStockThreshold,
    String? currencyCode,
    int? categoryId,
    String? imagePath,
    bool? isActive,
  }) =>
      ProductEntity(
        id: id,
        name: name ?? this.name,
        sku: sku ?? this.sku,
        barcode: barcode ?? this.barcode,
        costPrice: costPrice ?? this.costPrice,
        sellPrice: sellPrice ?? this.sellPrice,
        stockQty: stockQty ?? this.stockQty,
        lowStockThreshold: lowStockThreshold ?? this.lowStockThreshold,
        currencyCode: currencyCode ?? this.currencyCode,
        categoryId: categoryId ?? this.categoryId,
        imagePath: imagePath ?? this.imagePath,
        isActive: isActive ?? this.isActive,
      );
}

// ── Customer ────────────────────────────────

class CustomerEntity {
  const CustomerEntity({
    required this.id,
    required this.name,
    this.phone,
    this.email,
    this.address,
    this.creditLimit,
    this.notes,
  });

  final int id;
  final String name;
  final String? phone;
  final String? email;
  final String? address;
  final double? creditLimit;
  final String? notes;

  factory CustomerEntity.fromMap(Map<String, Object?> map) => CustomerEntity(
        id: map['id'] as int,
        name: map['name'] as String,
        phone: map['phone'] as String?,
        email: map['email'] as String?,
        address: map['address'] as String?,
        creditLimit: (map['credit_limit'] as num?)?.toDouble(),
        notes: map['notes'] as String?,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'phone': phone,
        'email': email,
        'address': address,
        'credit_limit': creditLimit,
        'notes': notes,
      };

  CustomerEntity copyWith({
    String? name,
    String? phone,
    String? email,
    String? address,
    double? creditLimit,
    String? notes,
  }) =>
      CustomerEntity(
        id: id,
        name: name ?? this.name,
        phone: phone ?? this.phone,
        email: email ?? this.email,
        address: address ?? this.address,
        creditLimit: creditLimit ?? this.creditLimit,
        notes: notes ?? this.notes,
      );
}

// ── Sale ────────────────────────────────────

class SaleEntity {
  const SaleEntity({
    required this.id,
    required this.receiptNumber,
    this.customerId,
    required this.userId,
    required this.subtotal,
    required this.discountAmount,
    required this.taxAmount,
    required this.totalAmount,
    required this.paidAmount,
    required this.dueAmount,
    required this.currencyCode,
    required this.exchangeRate,
    required this.paymentMethod,
    required this.status,
    required this.createdAt,
  });

  final int id;
  final String receiptNumber;
  final int? customerId;
  final int userId;
  final double subtotal;
  final double discountAmount;
  final double taxAmount;
  final double totalAmount;
  final double paidAmount;
  final double dueAmount;
  final String currencyCode;
  final double exchangeRate;
  final String paymentMethod; // cash | card | mixed | due
  final String status; // completed | due | refunded
  final String createdAt;

  factory SaleEntity.fromMap(Map<String, Object?> map) => SaleEntity(
        id: map['id'] as int,
        receiptNumber: map['receipt_number'] as String,
        customerId: map['customer_id'] as int?,
        userId: map['user_id'] as int,
        subtotal: (map['subtotal'] as num).toDouble(),
        discountAmount: (map['discount_amount'] as num).toDouble(),
        taxAmount: (map['tax_amount'] as num).toDouble(),
        totalAmount: (map['total_amount'] as num).toDouble(),
        paidAmount: (map['paid_amount'] as num).toDouble(),
        dueAmount: (map['due_amount'] as num).toDouble(),
        currencyCode: map['currency_code'] as String,
        exchangeRate: (map['exchange_rate'] as num).toDouble(),
        paymentMethod: map['payment_method'] as String,
        status: map['status'] as String,
        createdAt: map['created_at'] as String,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'receipt_number': receiptNumber,
        'customer_id': customerId,
        'user_id': userId,
        'subtotal': subtotal,
        'discount_amount': discountAmount,
        'tax_amount': taxAmount,
        'total_amount': totalAmount,
        'paid_amount': paidAmount,
        'due_amount': dueAmount,
        'currency_code': currencyCode,
        'exchange_rate': exchangeRate,
        'payment_method': paymentMethod,
        'status': status,
        'created_at': createdAt,
      };
}

class SaleItemEntity {
  const SaleItemEntity({
    required this.id,
    required this.saleId,
    required this.productId,
    required this.productName,
    required this.qty,
    required this.unitPrice,
    required this.discount,
    required this.lineTotal,
  });

  final int id;
  final int saleId;
  final int productId;
  final String productName;
  final int qty;
  final double unitPrice;
  final double discount;
  final double lineTotal;

  factory SaleItemEntity.fromMap(Map<String, Object?> map) => SaleItemEntity(
        id: map['id'] as int,
        saleId: map['sale_id'] as int,
        productId: map['product_id'] as int,
        productName: map['product_name'] as String,
        qty: map['qty'] as int,
        unitPrice: (map['unit_price'] as num).toDouble(),
        discount: (map['discount'] as num).toDouble(),
        lineTotal: (map['line_total'] as num).toDouble(),
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'sale_id': saleId,
        'product_id': productId,
        'product_name': productName,
        'qty': qty,
        'unit_price': unitPrice,
        'discount': discount,
        'line_total': lineTotal,
      };
}

// ── Due / Payment ───────────────────────────

class DuePaymentEntity {
  const DuePaymentEntity({
    required this.id,
    required this.saleId,
    required this.amount,
    required this.method,
    required this.paidAt,
    required this.userId,
  });

  final int id;
  final int saleId;
  final double amount;
  final String method;
  final String paidAt;
  final int userId;

  factory DuePaymentEntity.fromMap(Map<String, Object?> map) =>
      DuePaymentEntity(
        id: map['id'] as int,
        saleId: map['sale_id'] as int,
        amount: (map['amount'] as num).toDouble(),
        method: map['method'] as String,
        paidAt: map['paid_at'] as String,
        userId: map['user_id'] as int,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'sale_id': saleId,
        'amount': amount,
        'method': method,
        'paid_at': paidAt,
        'user_id': userId,
      };
}

// ── Shift ──────────────────────────────────

class ShiftSessionEntity {
  const ShiftSessionEntity({
    required this.id,
    required this.userId,
    required this.openingCash,
    this.expectedCash,
    this.actualCash,
    this.difference,
    this.notes,
    required this.status,
    required this.openedAt,
    this.closedAt,
  });

  final int id;
  final int userId;
  final double openingCash;
  final double? expectedCash;
  final double? actualCash;
  final double? difference;
  final String? notes;
  final String status; // open | closed
  final String openedAt;
  final String? closedAt;

  bool get isOpen => status == 'open' && closedAt == null;

  factory ShiftSessionEntity.fromMap(Map<String, Object?> map) =>
      ShiftSessionEntity(
        id: map['id'] as int,
        userId: map['user_id'] as int,
        openingCash: (map['opening_cash'] as num).toDouble(),
        expectedCash: (map['expected_cash'] as num?)?.toDouble(),
        actualCash: (map['actual_cash'] as num?)?.toDouble(),
        difference: (map['difference'] as num?)?.toDouble(),
        notes: map['notes'] as String?,
        status: map['status'] as String,
        openedAt: map['opened_at'] as String,
        closedAt: map['closed_at'] as String?,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'user_id': userId,
        'opening_cash': openingCash,
        'expected_cash': expectedCash,
        'actual_cash': actualCash,
        'difference': difference,
        'notes': notes,
        'status': status,
        'opened_at': openedAt,
        'closed_at': closedAt,
      };
}

class ShiftCloseSummary {
  const ShiftCloseSummary({
    required this.openingCash,
    required this.cashSales,
    required this.cashDuePayments,
    required this.expectedCash,
  });

  final double openingCash;
  final double cashSales;
  final double cashDuePayments;
  final double expectedCash;
}

// ── Cart (in-memory only) ───────────────────

class CartItem {
  CartItem({
    required this.product,
    required this.qty,
    required this.unitPrice,
    this.discount = 0,
  });

  final ProductEntity product;
  int qty;
  double unitPrice;
  double discount;

  double get lineTotal => (unitPrice * qty) - discount;
}

// ── Audit Log ───────────────────────────────

class AuditLogEntity {
  const AuditLogEntity({
    required this.id,
    required this.userId,
    required this.action,
    required this.detail,
    required this.createdAt,
  });

  final int id;
  final int userId;
  final String action;
  final String detail;
  final String createdAt;

  factory AuditLogEntity.fromMap(Map<String, Object?> map) => AuditLogEntity(
        id: map['id'] as int,
        userId: map['user_id'] as int,
        action: map['action'] as String,
        detail: map['detail'] as String,
        createdAt: map['created_at'] as String,
      );
}
