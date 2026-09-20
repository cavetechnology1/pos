import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:cave_pos/app/router.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/features/shared/app_shell.dart';
import 'package:cave_pos/features/shared/receipt_print_helpers.dart';
import 'package:cave_pos/features/shared/responsive_page_header.dart';

class OrderHistoryScreen extends ConsumerStatefulWidget {
  const OrderHistoryScreen({super.key});

  @override
  ConsumerState<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends ConsumerState<OrderHistoryScreen> {
  int? _printingSaleId;
  int? _whatsappSaleId;
  String _searchQuery = '';
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _localizedMethod(AppLocalizations t, String method) {
    switch (method) {
      case 'cash':
        return t.tr('cash');
      case 'card':
        return t.tr('card');
      case 'due':
        return t.tr('due');
      case 'split':
        return t.tr('split');
      default:
        return method;
    }
  }

  Future<void> _sendWhatsApp(dynamic sale, AppLocalizations t) async {
    // 1. Determine phone number
    String? phone;
    if (sale.customerId != null) {
      final customer = await ref
          .read(customerServiceProvider)
          .getById(sale.customerId as int);
      phone = customer?.phone;
    }

    if (!mounted) return;

    // 2. If no phone found, prompt the user
    if (phone == null || phone.isEmpty) {
      final phoneCtrl = TextEditingController();
      final entered = await showDialog<String>(
        context: context,
        builder:
            (ctx) => AlertDialog(
              title: Text(t.tr('enterPhone')),
              content: SizedBox(
                width: 360,
                child: TextField(
                  controller: phoneCtrl,
                  autofocus: true,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    labelText: t.tr('phoneForWhatsApp'),
                    hintText: '+9611234567',
                    prefixIcon: const Icon(Icons.phone),
                  ),
                  onSubmitted: (_) => Navigator.pop(ctx, phoneCtrl.text.trim()),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(t.tr('cancel')),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, phoneCtrl.text.trim()),
                  child: Text(t.tr('send')),
                ),
              ],
            ),
      );
      if (entered == null || entered.isEmpty) return;
      phone = entered;
    }

    if (!mounted) return;
    setState(() => _whatsappSaleId = sale.id as int);

    try {
      final items = await ref
          .read(orderServiceProvider)
          .getItems(sale.id as int);
      final shop = await ref.read(shopServiceProvider).getProfile();
      if (!mounted) return;
      await sendReceiptViaWhatsApp(
        sale: sale,
        items: items,
        shop: shop,
        phone: phone,
      );
    } finally {
      if (mounted) setState(() => _whatsappSaleId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final salesAsync = ref.watch(orderListProvider);
    final t = AppLocalizations.of(context);

    return AppShell(
      currentRoute: Routes.orderHistory,
      body: Column(
        children: [
          ResponsivePageHeader(title: t.tr('orderHistory')),
          // ── Search bar ─────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: t.tr('searchOrders'),
                prefixIcon: const Icon(Icons.search),
                suffixIcon:
                    _searchQuery.isNotEmpty
                        ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                        : null,
              ),
              onChanged: (v) => setState(() => _searchQuery = v),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Consumer(
              builder: (context, ref, _) {
                final syncEnabledAsync = ref.watch(cloudSyncEnabledProvider);
                final syncEnabled = syncEnabledAsync.valueOrNull ?? false;
                return salesAsync.when(
                  loading:
                      () => const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Center(child: Text('${t.tr('error')}: $e')),
                  data: (sales) {
                    // ── Apply search filter ──
                    final q = _searchQuery.trim().toLowerCase();
                    final filtered =
                        q.isEmpty
                            ? sales
                            : sales.where((s) {
                              return s.receiptNumber.toLowerCase().contains(
                                    q,
                                  ) ||
                                  s.paymentMethod.toLowerCase().contains(q) ||
                                  s.status.toLowerCase().contains(q) ||
                                  s.totalAmount
                                      .toStringAsFixed(2)
                                      .contains(q) ||
                                  (s.customerName?.toLowerCase().contains(q) ??
                                      false);
                            }).toList();

                    if (filtered.isEmpty) {
                      return Center(
                        child: Text(
                          q.isEmpty ? t.tr('noOrders') : t.tr('noResults'),
                        ),
                      );
                    }
                    return SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: LayoutBuilder(
                        builder:
                            (context, constraints) => SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: ConstrainedBox(
                                constraints: BoxConstraints(
                                  minWidth: constraints.maxWidth,
                                ),
                                child: DataTable(
                                  columns: [
                                    DataColumn(label: Text(t.tr('receipt'))),
                                    DataColumn(label: Text(t.tr('customer'))),
                                    DataColumn(label: Text(t.tr('date'))),
                                    DataColumn(
                                      label: Text(t.tr('total')),
                                      numeric: true,
                                    ),
                                    DataColumn(
                                      label: Text(t.tr('paid')),
                                      numeric: true,
                                    ),
                                    DataColumn(
                                      label: Text(t.tr('due')),
                                      numeric: true,
                                    ),
                                    DataColumn(label: Text(t.tr('method'))),
                                    DataColumn(label: Text(t.tr('status'))),
                                    if (syncEnabled)
                                      DataColumn(
                                        label: Text(t.tr('syncStatus')),
                                      ),
                                    DataColumn(label: Text(t.tr('actions'))),
                                  ],
                                  rows:
                                      filtered.map((s) {
                                        final statusColor =
                                            s.status == 'due'
                                                ? Colors.orange
                                                : s.status == 'refunded'
                                                ? Colors.red
                                                : Colors.green;
                                        final isPrinting =
                                            _printingSaleId == s.id;
                                        final isWhatsApp =
                                            _whatsappSaleId == s.id;
                                        return DataRow(
                                          cells: [
                                            DataCell(
                                              s.notes != null &&
                                                      s.notes!.isNotEmpty
                                                  ? Tooltip(
                                                    message: s.notes!,
                                                    child: Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Text(s.receiptNumber),
                                                        const SizedBox(
                                                          width: 4,
                                                        ),
                                                        const Icon(
                                                          Icons.notes,
                                                          size: 14,
                                                          color: Colors.grey,
                                                        ),
                                                      ],
                                                    ),
                                                  )
                                                  : Text(s.receiptNumber),
                                            ),
                                            DataCell(
                                              Text(
                                                s.customerName?.isNotEmpty ==
                                                        true
                                                    ? s.customerName!
                                                    : '—',
                                              ),
                                            ),
                                            DataCell(Text(s.createdAt)),
                                            DataCell(
                                              Text(
                                                s.totalAmount.toStringAsFixed(
                                                  2,
                                                ),
                                              ),
                                            ),
                                            DataCell(
                                              Text(
                                                s.paidAmount.toStringAsFixed(2),
                                              ),
                                            ),
                                            DataCell(
                                              Text(
                                                s.dueAmount.toStringAsFixed(2),
                                              ),
                                            ),
                                            DataCell(
                                              Text(
                                                _localizedMethod(
                                                  t,
                                                  s.paymentMethod,
                                                ),
                                              ),
                                            ),
                                            DataCell(
                                              Chip(
                                                label: Text(
                                                  localizedSaleStatus(
                                                    t,
                                                    s.status,
                                                  ),
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                  ),
                                                ),
                                                backgroundColor: statusColor
                                                    .withValues(alpha: 0.15),
                                                labelStyle: TextStyle(
                                                  color: statusColor,
                                                ),
                                                visualDensity:
                                                    VisualDensity.compact,
                                              ),
                                            ),
                                            if (syncEnabled)
                                              DataCell(
                                                Icon(
                                                  s.syncStatus == 'synced'
                                                      ? Icons.cloud_done
                                                      : Icons.cloud_upload,
                                                  size: 18,
                                                  color:
                                                      s.syncStatus == 'synced'
                                                          ? Colors.green
                                                          : Colors.orange,
                                                ),
                                              ),
                                            DataCell(
                                              Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  // Print button
                                                  IconButton(
                                                    icon:
                                                        isPrinting
                                                            ? const SizedBox(
                                                              width: 18,
                                                              height: 18,
                                                              child:
                                                                  CircularProgressIndicator(
                                                                    strokeWidth:
                                                                        2,
                                                                  ),
                                                            )
                                                            : const Icon(
                                                              Icons.print,
                                                              size: 18,
                                                            ),
                                                    tooltip: t.tr(
                                                      'reprintReceipt',
                                                    ),
                                                    onPressed:
                                                        isPrinting
                                                            ? null
                                                            : () async {
                                                              setState(
                                                                () =>
                                                                    _printingSaleId =
                                                                        s.id,
                                                              );
                                                              try {
                                                                final items =
                                                                    await ref
                                                                        .read(
                                                                          orderServiceProvider,
                                                                        )
                                                                        .getItems(
                                                                          s.id,
                                                                        );
                                                                final saleTenders =
                                                                    await ref
                                                                        .read(
                                                                          orderServiceProvider,
                                                                        )
                                                                        .getTenders(
                                                                          s.id,
                                                                        );
                                                                final shop =
                                                                    await ref
                                                                        .read(
                                                                          shopServiceProvider,
                                                                        )
                                                                        .getProfile();
                                                                if (!context
                                                                    .mounted) {
                                                                  return;
                                                                }
                                                                final printService =
                                                                    ref.read(
                                                                      printServiceProvider,
                                                                    );
                                                                final preferredPrinter =
                                                                    ref
                                                                        .read(
                                                                          preferredPrinterNameProvider,
                                                                        )
                                                                        .valueOrNull;
                                                                await printService.printReceipt(
                                                                  sale: s,
                                                                  items: items,
                                                                  shop: shop,
                                                                  tenders:
                                                                      saleTenders,
                                                                  receiptTexts:
                                                                      localizedReceiptTexts(
                                                                        context,
                                                                      ),
                                                                  preferredPrinterName:
                                                                      preferredPrinter,
                                                                );
                                                                if (context
                                                                        .mounted &&
                                                                    printService
                                                                        .lastUsedFallback) {
                                                                  await showGeneratedReceiptDialog(
                                                                    context,
                                                                    pdfPath:
                                                                        printService
                                                                            .lastFallbackPdfPath,
                                                                    imagePath:
                                                                        printService
                                                                            .lastFallbackImagePath,
                                                                  );
                                                                }
                                                              } finally {
                                                                if (mounted) {
                                                                  setState(
                                                                    () =>
                                                                        _printingSaleId =
                                                                            null,
                                                                  );
                                                                }
                                                              }
                                                            },
                                                  ),
                                                  // WhatsApp button
                                                  IconButton(
                                                    icon:
                                                        isWhatsApp
                                                            ? const SizedBox(
                                                              width: 18,
                                                              height: 18,
                                                              child:
                                                                  CircularProgressIndicator(
                                                                    strokeWidth:
                                                                        2,
                                                                  ),
                                                            )
                                                            : const FaIcon(
                                                              FontAwesomeIcons
                                                                  .whatsapp,
                                                              size: 18,
                                                              color: Color(
                                                                0xFF25D366,
                                                              ),
                                                            ),
                                                    tooltip: t.tr(
                                                      'sendWhatsApp',
                                                    ),
                                                    onPressed:
                                                        isWhatsApp
                                                            ? null
                                                            : () =>
                                                                _sendWhatsApp(
                                                                  s,
                                                                  t,
                                                                ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        );
                                      }).toList(),
                                ),
                              ),
                            ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
