import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cave_pos/app/router.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/services/expense_service.dart';
import 'package:cave_pos/core/utils/accounting.dart';
import 'package:cave_pos/features/shared/app_shell.dart';
import 'package:cave_pos/features/shared/responsive_page_header.dart';
import 'package:cave_pos/features/shared/cave_ui.dart';

/// Tax & exports, as on the web and the phone: this till's VAT month by
/// month (when the shop is registered) and its sales, items and expenses
/// as CSV files for the accountant (Excel reads them, Arabic included).
class AccountingScreen extends ConsumerStatefulWidget {
  const AccountingScreen({super.key});

  @override
  ConsumerState<AccountingScreen> createState() => _AccountingScreenState();
}

class _AccountingScreenState extends ConsumerState<AccountingScreen> {
  static const _registeredKey = 'vat_registered';
  static const _rateKey = 'vat_rate';
  String _period = 'month';
  bool _registered = false;
  double _rate = 11;
  final _rateCtrl = TextEditingController(text: '11');
  List<({DateTime date, dynamic order})>? _orders;
  List<LocalExpense> _expenses = const [];

  @override
  void initState() {
    super.initState();
    _loadSettings();
    _load();
  }

  @override
  void dispose() {
    _rateCtrl.dispose();
    super.dispose();
  }

  (DateTime?, DateTime?) _range() {
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    return switch (_period) {
      'month' => (DateTime(now.year, now.month), tomorrow),
      'lastMonth' => (
        DateTime(now.year, now.month - 1),
        DateTime(now.year, now.month),
      ),
      '30d' => (DateTime(now.year, now.month, now.day - 29), tomorrow),
      'year' => (DateTime(now.year), tomorrow),
      _ => (null, null),
    };
  }

  Future<void> _loadSettings() async {
    final prefs = ref.read(preferencesServiceProvider);
    final reg = await prefs.getString(_registeredKey);
    final rate = double.tryParse(await prefs.getString(_rateKey) ?? '') ?? 11;
    if (!mounted) return;
    setState(() {
      _registered = reg == 'true';
      _rate = rate;
      _rateCtrl.text =
          rate == rate.roundToDouble() ? '${rate.toInt()}' : '$rate';
    });
  }

  Future<void> _saveSettings() async {
    final prefs = ref.read(preferencesServiceProvider);
    await prefs.setString(_registeredKey, '$_registered');
    await prefs.setString(_rateKey, '$_rate');
  }

  Future<void> _load() async {
    final (from, to) = _range();
    final orders = await ref
        .read(orderServiceProvider)
        .listOrders(from: from, to: to, financialEntries: true);
    final expenses = await ExpenseService().list(from: from, to: to);
    if (!mounted) return;
    setState(() {
      _orders = [
        for (final o in orders)
          (
            date: DateTime.tryParse(o.createdAt)?.toLocal() ?? DateTime.now(),
            order: o,
          ),
      ];
      _expenses = expenses;
    });
  }

  Future<void> _save(String name, String content) async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final path = await FilePicker.platform.saveFile(
      dialogTitle: name,
      fileName: name,
      type: FileType.custom,
      allowedExtensions: const ['csv'],
    );
    if (path == null) return;
    final finalPath = path.toLowerCase().endsWith('.csv') ? path : '$path.csv';
    await File(finalPath).writeAsString(content, encoding: utf8);
    CaveToast.showOn(messenger, '${t.tr('accountingSaved')} $finalPath');
  }

  String get _stamp {
    final (from, _) = _range();
    return from == null ? 'all' : isoDay(from);
  }

  Future<void> _exportSales() async {
    final ar = AppLocalizations.of(context).isRtl;
    final header =
        ar
            ? [
              'التاريخ',
              'رقم الإيصال',
              'الزبون',
              'طريقة الدفع',
              'المجموع الفرعي',
              'الخصم',
              'الضريبة',
              'المجموع',
              'المدفوع',
              'المتبقي',
              'العملة',
              'الحالة',
            ]
            : [
              'Date',
              'Receipt',
              'Customer',
              'Payment method',
              'Subtotal',
              'Discount',
              'VAT',
              'Total',
              'Paid',
              'Owed',
              'Currency',
              'Status',
            ];
    final rows = [
      for (final r
          in (_orders ?? const [])..sort((a, b) => a.date.compareTo(b.date)))
        () {
          final o = r.order;
          final double total = o.totalAmount;
          final double vat =
              o.status == 'return_credit'
                  ? o.taxAmount
                  : o.status == 'refunded'
                  ? 0
                  : o.taxAmount != 0
                  ? o.taxAmount
                  : _registered
                  ? vatIn(total, _rate)
                  : 0;
          return <Object?>[
            isoDay(r.date),
            o.receiptNumber,
            o.customerName ?? '',
            o.paymentMethod,
            csvNum(o.subtotal),
            csvNum(o.discountAmount),
            csvNum(vat),
            csvNum(total),
            csvNum(o.paidAmount),
            csvNum(o.dueAmount),
            o.currencyCode,
            o.status,
          ];
        }(),
    ];
    await _save('sales-$_stamp.csv', toCsv(header, rows));
  }

  Future<void> _exportItems() async {
    final ar = AppLocalizations.of(context).isRtl;
    final service = ref.read(orderServiceProvider);
    final rows = <List<Object?>>[];
    for (final r in (_orders ?? const [])) {
      if (r.order.status == 'refunded') continue;
      for (final it in await service.getItems(r.order.id)) {
        rows.add([
          isoDay(r.date),
          r.order.receiptNumber,
          it.productName,
          csvNum(it.qty),
          csvNum(it.unitPrice),
          csvNum(it.lineTotal),
        ]);
      }
    }
    final header =
        ar
            ? [
              'التاريخ',
              'رقم الإيصال',
              'المنتج',
              'الكمية',
              'سعر الوحدة',
              'المجموع',
            ]
            : ['Date', 'Receipt', 'Product', 'Quantity', 'Unit price', 'Total'];
    await _save('items-$_stamp.csv', toCsv(header, rows));
  }

  Future<void> _exportExpenses() async {
    final t = AppLocalizations.of(context);
    final header =
        t.isRtl
            ? ['التاريخ', 'الفئة', 'المبلغ', 'ملاحظة']
            : ['Date', 'Category', 'Amount', 'Note'];
    final rows = [
      for (final e in _expenses)
        <Object?>[
          isoDay(e.date),
          t.tr('expensesCat_${e.category}'),
          csvNum(e.amount),
          e.note,
        ],
    ];
    await _save('expenses-$_stamp.csv', toCsv(header, rows));
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final money = ref.watch(moneyFormatterProvider);
    final orders = _orders;
    final summary =
        orders == null
            ? null
            : vatSummary([
              for (final r in orders)
                (
                  date: r.date,
                  total: (r.order.totalAmount as double),
                  tax: (r.order.taxAmount as double),
                  status: r.order.status as String,
                ),
            ], rate: _registered ? _rate : 0);

    return AppShell(
      currentRoute: Routes.accounting,
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          ResponsivePageHeader(title: t.tr('accountingTitle')),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
            child: Text(
              t.tr('accountingSubtitle'),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                SizedBox(
                  width: 420,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.tr('accountingVat'),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(t.tr('accountingVatRegistered')),
                            value: _registered,
                            onChanged: (v) {
                              setState(() => _registered = v);
                              _saveSettings();
                            },
                          ),
                          if (_registered)
                            SizedBox(
                              width: 160,
                              child: TextField(
                                controller: _rateCtrl,
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  labelText: t.tr('accountingVatRate'),
                                  suffixText: '%',
                                ),
                                onChanged: (v) {
                                  final r = double.tryParse(v);
                                  if (r != null && r >= 0 && r <= 50) {
                                    setState(() => _rate = r);
                                    _saveSettings();
                                  }
                                },
                              ),
                            ),
                          const SizedBox(height: 8),
                          Text(
                            _registered
                                ? t
                                    .tr('accountingVatHint')
                                    .replaceAll('{rate}', _rateCtrl.text)
                                : t.tr('accountingVatOff'),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 420,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            t.tr('accountingExports'),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            t.tr('accountingExportsHint'),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            icon: const Icon(Icons.download),
                            label: Text(
                              '${t.tr('accountingExportSales')} (${orders?.length ?? 0})',
                            ),
                            onPressed: orders == null ? null : _exportSales,
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            icon: const Icon(Icons.download),
                            label: Text(t.tr('accountingExportItems')),
                            onPressed: orders == null ? null : _exportItems,
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            icon: const Icon(Icons.download),
                            label: Text(
                              '${t.tr('accountingExportExpenses')} (${_expenses.length})',
                            ),
                            onPressed: _exportExpenses,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            t.tr('accountingSummary'),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        DropdownButton<String>(
                          value: _period,
                          underline: const SizedBox.shrink(),
                          items: [
                            for (final (p, key) in const [
                              ('month', 'profitPeriod_month'),
                              ('lastMonth', 'profitPeriod_lastMonth'),
                              ('30d', 'profitPeriod_30d'),
                              ('year', 'accountingThisYear'),
                            ])
                              DropdownMenuItem(
                                value: p,
                                child: Text(t.tr(key)),
                              ),
                          ],
                          onChanged: (v) {
                            setState(() {
                              _period = v ?? 'month';
                              _orders = null;
                            });
                            _load();
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (summary == null)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (summary.total.orders == 0)
                      Text(t.tr('accountingNone'))
                    else
                      DataTable(
                        columns: [
                          DataColumn(label: Text(t.tr('accountingMonth'))),
                          DataColumn(
                            label: Text(t.tr('accountingOrders')),
                            numeric: true,
                          ),
                          DataColumn(
                            label: Text(t.tr('accountingSales')),
                            numeric: true,
                          ),
                          DataColumn(
                            label: Text(t.tr('accountingVatCol')),
                            numeric: true,
                          ),
                          DataColumn(
                            label: Text(t.tr('accountingNet')),
                            numeric: true,
                          ),
                        ],
                        rows: [
                          for (final m in [...summary.months, summary.total])
                            DataRow(
                              cells: [
                                DataCell(
                                  Text(
                                    m.key == 'total'
                                        ? t.tr('accountingTotal')
                                        : m.key,
                                  ),
                                ),
                                DataCell(Text('${m.orders}')),
                                DataCell(Text(money(m.sales))),
                                DataCell(Text(money(m.vat))),
                                DataCell(Text(money(m.net))),
                              ],
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
