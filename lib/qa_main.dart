// Dedicated manual QA harness. Never used by the retail production entrypoint.
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:cave_pos/app/theme.dart';
import 'package:cave_pos/app/router.dart' show generateInitialRoutes;
import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/services/order_service.dart';
import 'package:cave_pos/core/services/sale_return_service.dart';
import 'package:cave_pos/core/services/pos_product_boundary.dart';
import 'package:cave_pos/features/auth/login_screen.dart';
import 'qa/isolation.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final info = await PackageInfo.fromPlatform();
  if (PosProductBoundary.legacyShopsEnabled ||
      PosProductBoundary.restaurantEnabled) {
    throw StateError('QA cannot enable legacy external services');
  }
  final root = await createQaRoot(info.packageName);
  PathProviderPlatform.instance = QaPaths(root.path);
  HttpOverrides.global = QaNoNetwork();
  await AppDatabase.instance.init();
  await File('${root.path}/qa-session.json').writeAsString(
    jsonEncode({
      'bundle': info.packageName,
      'root': root.path,
      'database': await AppDatabase.instance.databasePath,
      'externalServices': false,
    }),
  );
  runApp(
    ProviderScope(
      child: MaterialApp(
        title: 'Cave POS QA - SYNTHETIC DATA ONLY',
        theme: PosTheme.light(),
        supportedLocales: supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        initialRoute: '/login',
        onGenerateInitialRoutes: generateInitialRoutes,
        routes: {
          '/login': (_) => const LoginScreen(),
          '/': (_) => QaTransactions(root: root),
        },
      ),
    ),
  );
}

class QaTransactions extends StatefulWidget {
  const QaTransactions({super.key, required this.root});
  final Directory root;
  @override
  State<QaTransactions> createState() => _QaTransactionsState();
}

class _QaTransactionsState extends State<QaTransactions> {
  String result = 'First-run completed. No real payment or refund will occur.';
  bool started = false;
  Future<void> run() async {
    if (started) return;
    setState(() {
      started = true;
      result = 'Testing synthetic sale and return…';
    });
    try {
      final message = await runQaTransactions(widget.root);
      if (mounted) setState(() => result = message);
    } catch (error) {
      if (mounted) setState(() => result = 'FAIL: $error');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Cave POS QA • SYNTHETIC ONLY')),
    body: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(result, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: started ? null : run,
            child: const Text('Run isolated sale / return'),
          ),
          const SizedBox(height: 24),
          SelectableText('Private test data: ${widget.root.path}'),
        ],
      ),
    ),
  );
}

Future<String> runQaTransactions(Directory root) async {
  final db = AppDatabase.instance.db;
  await db.update('shop_profile', {'track_stock': 1}, where: 'id=1');
  final id = await db.insert('products', {
    'name': 'QA synthetic item',
    'sku': 'QA-ONLY',
    'barcode': 'QA-ONLY',
    'stock_qty': 10,
    'sell_price': 5,
    'cost_price': 2,
  });
  final product = ProductEntity.fromMap(
    (await db.query('products', where: 'id=?', whereArgs: [id])).single,
  );
  final sale = await OrderService().createOrder(
    userId: 1,
    items: [CartItem(product: product, qty: 2, unitPrice: 5)],
    discountAmount: 0,
    taxAmount: 0,
    paidAmount: 10,
    paymentMethod: 'cash',
    currencyCode: 'USD',
    exchangeRate: 1,
  );
  final afterSale =
      (await db.query(
        'products',
        where: 'id=?',
        whereArgs: [id],
      )).single['stock_qty'];
  if ((afterSale as num).toDouble() != 8) {
    throw StateError('Sale stock mismatch');
  }
  final items = await OrderService().getItems(sale.id);
  final returns = SaleReturnService();
  final lines = [ReturnLine(items.single.id, 1, restock: true)];
  final quote = await returns.quote(actorId: 1, orderId: sale.id, lines: lines);
  if (quote.amount != 5) throw StateError('Return amount mismatch');
  await returns.record(
    operationId: 'qa-only-return',
    actorId: 1,
    orderId: sale.id,
    lines: lines,
    reason: 'QA synthetic return',
    method: 'manual',
    expectedAmount: quote.amount,
  );
  final afterReturn =
      (await db.query(
        'products',
        where: 'id=?',
        whereArgs: [id],
      )).single['stock_qty'];
  if ((afterReturn as num).toDouble() != 9) {
    throw StateError('Return stock mismatch');
  }
  final message =
      'PASS: local setup → sale (2 × 5) → manual return (1 × 5).\nStock: 10 → 8 → 9. No real charges or refunds.';
  await File('${root.path}/qa-result.json').writeAsString(
    jsonEncode({
      'passed': true,
      'stock': [10, 8, 9],
      'saleId': sale.id,
      'returnAmount': quote.amount,
      'dataRoot': root.path,
    }),
  );
  return message;
}
