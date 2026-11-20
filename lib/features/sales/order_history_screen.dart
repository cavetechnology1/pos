import 'package:cave_pos/core/utils/order_date_time.dart';
import 'sale_return_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:cave_pos/features/shared/table_pager.dart';
import 'package:cave_pos/features/shared/table_scroll_view.dart';
import 'package:cave_pos/features/shared/ltr_text.dart';
import 'package:cave_pos/app/router.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/utils/saved_money.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/features/shared/app_shell.dart';
import 'package:cave_pos/features/shared/receipt_print_helpers.dart';
import 'package:cave_pos/features/shared/responsive_page_header.dart';
import 'package:cave_pos/features/shared/whatsapp_receipt.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/services/loyalty_cache.dart';
import 'package:cave_pos/core/models/receipt_history.dart';
import 'package:cave_pos/features/sales/online_orders_panel.dart';
import 'package:cave_pos/app/theme.dart';
import 'package:cave_pos/features/shared/cave_ui.dart';

class OrderHistoryScreen extends ConsumerStatefulWidget {
  const OrderHistoryScreen({super.key});

  @override
  ConsumerState<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends ConsumerState<OrderHistoryScreen> {
  int? _printingSaleId;
  int? _whatsappSaleId;
  // Online orders waiting (the Online tab's count).
  int? _onlineCount;
  String _searchQuery = '';
  final _searchCtrl = TextEditingController();
  // 0 = any time, 1 = today, else the last N days (as the web and phone).
  int _days = 0;
  String _method = 'all';
  int _page = 0;
  int _size = tablePageSizes.first;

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
      case 'whish':
      case 'whish_pay':
        return t.tr('whish');
      case 'due':
        return t.tr('due');
      case 'split':
        return t.tr('split');
      default:
        return method;
    }
  }

  /// The receipt on WhatsApp - same message as right after checkout,
  /// with the customer's loyalty stamps when the shop has loyalty on.
  Future<void> _sendWhatsApp(dynamic sale, AppLocalizations t) async {
    final order = sale as OrderEntity;
    setState(() => _whatsappSaleId = order.id);
    try {
      String? phone;
      if (order.customerId != null) {
        final customer = await ref
            .read(customerServiceProvider)
            .getById(order.customerId!);
        phone = customer?.phone;
      }
      if (!mounted) return;
      final orders = ref.read(orderServiceProvider);
      final items = await orders.getItems(order.id);
      if (!mounted) return;
      final tenders = await orders.getTenders(order.id);
      if (!mounted) return;
      final card = await LoyaltyCache.forPhone(phone);
      if (!mounted) return;
      await sendReceiptOnWhatsApp(
        context,
        ref,
        sale: order,
        items: items,
        tenders: tenders,
        phone: phone,
        card: card,
      );
    } finally {
      if (mounted) setState(() => _whatsappSaleId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final now = DateTime.now();
    final query = (
      search: _searchQuery.trim().toLowerCase(),
      from:
          _days == 0
              ? null
              : DateTime(now.year, now.month, now.day - (_days - 1)),
      method: _method,
      page: _page,
      size: _size,
      customerReference: t.tr('historyCustomerReference'),
    );
    final salesAsync = ref.watch(receiptHistoryProvider(query));

    // Linked to the cloud: online orders and this till's sales in one
    // place - an Online tab to move open orders along, and the history.
    final linked = ref.watch(cloudSyncEnabledProvider).valueOrNull ?? false;
    final history = _history(context, t, salesAsync);
    return AppShell(
      currentRoute: Routes.orderHistory,
      body:
          !linked
              ? Column(
                children: [
                  ResponsivePageHeader(title: t.tr('orderHistory')),
                  Expanded(child: history),
                ],
              )
              : DefaultTabController(
                length: 2,
                child: Column(
                  children: [
                    ResponsivePageHeader(title: t.tr('orderHistory')),
                    TabBar(
                      isScrollable: true,
                      tabAlignment: TabAlignment.start,
                      tabs: [
                        Tab(
                          text:
                              _onlineCount == null || _onlineCount == 0
                                  ? t.tr('onlineTab')
                                  : '${t.tr('onlineTab')} ($_onlineCount)',
                        ),
                        Tab(text: t.tr('allOrdersTab')),
                      ],
                    ),
                    Expanded(
                      child: TabBarView(
                        children: [
                          OnlineOrdersPanel(
                            onCount: (n) {
                              if (mounted && n != _onlineCount) {
                                setState(() => _onlineCount = n);
                              }
                            },
                          ),
                          history,
                        ],
                      ),
                    ),
                  ],
                ),
              ),
    );
  }

  Widget _history(
    BuildContext context,
    AppLocalizations t,
    AsyncValue<ReceiptHistoryPage> salesAsync,
  ) {
    return Column(
      children: [
        CheckboxListTile(
          dense: true,
          title: Text(t.tr('includeArchivedOrders')),
          value: ref.watch(includeArchivedOrdersProvider),
          onChanged: (value) {
            ref.read(includeArchivedOrdersProvider.notifier).state =
                value ?? false;
            setState(() => _page = 0);
          },
        ),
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
                          setState(() {
                            _searchQuery = '';
                            _page = 0;
                          });
                        },
                      )
                      : null,
            ),
            onChanged:
                (v) => setState(() {
                  _searchQuery = v;
                  _page = 0;
                }),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Consumer(
            builder: (context, ref, _) {
              final syncEnabledAsync = ref.watch(cloudSyncEnabledProvider);
              final syncEnabled = syncEnabledAsync.valueOrNull ?? false;
              return salesAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error:
                    (e, _) => CaveEmptyState(
                      icon: Icons.error_outline,
                      title: '${t.tr('error')}: $e',
                    ),
                data: (page) {
                  final currentNames = page.currentNames;
                  final methods = page.methods.where((m) => m != 'all');
                  String customerLabel(OrderEntity sale) =>
                      receiptHistoryCustomerLabel(
                        sale.customerName,
                        sale.customerId,
                        currentNames[sale.customerId],
                        t.tr('historyCustomerReference'),
                      );

                  final filters = Padding(
                    padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          for (final (d, label) in [
                            (0, t.tr('anyTime')),
                            (1, t.tr('today')),
                            (7, t.tr('last7Days')),
                            (30, t.tr('last30Days')),
                          ])
                            ChoiceChip(
                              label: Text(label),
                              selected: _days == d,
                              onSelected:
                                  (_) => setState(() {
                                    _days = d;
                                    _page = 0;
                                  }),
                            ),
                          if (methods.length > 1)
                            DropdownButton<String>(
                              value:
                                  methods.contains(_method) ? _method : 'all',
                              underline: const SizedBox.shrink(),
                              items: [
                                DropdownMenuItem(
                                  value: 'all',
                                  child: Text(t.tr('allPaymentMethods')),
                                ),
                                for (final m in methods)
                                  DropdownMenuItem(
                                    value: m,
                                    child: Text(_localizedMethod(t, m)),
                                  ),
                              ],
                              onChanged:
                                  (v) => setState(() {
                                    _method = v ?? 'all';
                                    _page = 0;
                                  }),
                            ),
                        ],
                      ),
                    ),
                  );
                  final summary = _SavedHistorySummary(page: page);

                  if (page.count == 0) {
                    return Column(
                      children: [
                        filters,
                        summary,
                        Expanded(
                          child: Center(
                            child: Text(
                              _searchQuery.trim().isEmpty &&
                                      _days == 0 &&
                                      _method == 'all'
                                  ? t.tr('noOrders')
                                  : t.tr('noResults'),
                            ),
                          ),
                        ),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      filters,
                      summary,
                      Expanded(
                        child: TableScrollView(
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
                                DataColumn(label: Text(t.tr('syncStatus'))),
                              DataColumn(label: Text(t.tr('actions'))),
                            ],
                            rows:
                                page.orders.map((s) {
                                  final precision = _historyPrecision(s);
                                  final moneyLabel = _historyMoneyLabel(s, t);
                                  final moneyNotice = _historyMoneyNotice(
                                    s,
                                    precision,
                                    t,
                                  );
                                  Widget savedAmount(
                                    double value,
                                    String field,
                                  ) => Tooltip(
                                    message: moneyNotice,
                                    child: LtrText(
                                      '$moneyLabel ${precision.formatNumber(value)}',
                                      key: ValueKey(
                                        'history-row-$field-${s.id}',
                                      ),
                                    ),
                                  );
                                  final isPrinting = _printingSaleId == s.id;
                                  final isWhatsApp = _whatsappSaleId == s.id;
                                  return DataRow(
                                    cells: [
                                      DataCell(
                                        s.notes != null && s.notes!.isNotEmpty
                                            ? Tooltip(
                                              message: s.notes!,
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  LtrText(s.receiptNumber),
                                                  const SizedBox(width: 4),
                                                  const Icon(
                                                    Icons.notes,
                                                    size: 14,
                                                    color: Colors.grey,
                                                  ),
                                                ],
                                              ),
                                            )
                                            : LtrText(s.receiptNumber),
                                      ),
                                      DataCell(
                                        Column(
                                          mainAxisSize: MainAxisSize.min,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              customerLabel(s),
                                              key: ValueKey(
                                                'history-customer-${s.id}',
                                              ),
                                            ),
                                            if ((s.customerName
                                                        ?.trim()
                                                        .isEmpty ??
                                                    true) &&
                                                currentNames[s.customerId]
                                                        ?.isNotEmpty ==
                                                    true)
                                              Text(
                                                t.tr(
                                                  'historyCustomerCurrentName',
                                                ),
                                                style:
                                                    Theme.of(
                                                      context,
                                                    ).textTheme.bodySmall,
                                              ),
                                            // An online order: where it is.
                                            if (s.isOnline &&
                                                s.fulfillmentStatus != null)
                                              Text(
                                                '${t.tr('onlineTab')} · ${t.tr('onlineStatus_${s.fulfillmentStatus}')}',
                                                style:
                                                    Theme.of(
                                                      context,
                                                    ).textTheme.bodySmall,
                                              ),
                                          ],
                                        ),
                                      ),
                                      DataCell(
                                        Text(formatOrderDateTime(s.createdAt)),
                                      ),
                                      DataCell(
                                        savedAmount(s.totalAmount, 'total'),
                                      ),
                                      DataCell(
                                        savedAmount(s.paidAmount, 'paid'),
                                      ),
                                      DataCell(savedAmount(s.dueAmount, 'due')),
                                      DataCell(
                                        Text(
                                          _localizedMethod(t, s.paymentMethod),
                                        ),
                                      ),
                                      DataCell(
                                        CaveBadge(
                                          localizedSaleStatus(t, s.status),
                                          kind: switch (s.status) {
                                            'due' => CaveToneKind.warning,
                                            'refunded' => CaveToneKind.error,
                                            _ => CaveToneKind.success,
                                          },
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
                                                    ? CaveStatus.success
                                                    : CaveStatus.warning,
                                          ),
                                        ),
                                      DataCell(
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (ref
                                                    .watch(currentUserProvider)
                                                    ?.role ==
                                                'owner')
                                              IconButton(
                                                icon: const Icon(
                                                  Icons
                                                      .assignment_return_outlined,
                                                  size: 18,
                                                ),
                                                tooltip: t.tr('returnTitle'),
                                                onPressed:
                                                    () => showSaleReturnDialog(
                                                      context,
                                                      s,
                                                    ),
                                              ),
                                            // Print button
                                            IconButton(
                                              icon:
                                                  isPrinting
                                                      ? const SizedBox(
                                                        width: 18,
                                                        height: 18,
                                                        child:
                                                            CircularProgressIndicator(
                                                              strokeWidth: 2,
                                                            ),
                                                      )
                                                      : const Icon(
                                                        Icons.print,
                                                        size: 18,
                                                      ),
                                              tooltip: t.tr('reprintReceipt'),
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
                                                          final items = await ref
                                                              .read(
                                                                orderServiceProvider,
                                                              )
                                                              .getItems(s.id);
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
                                                          if (context.mounted &&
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
                                                              strokeWidth: 2,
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
                                              tooltip: t.tr('sendWhatsApp'),
                                              onPressed:
                                                  isWhatsApp
                                                      ? null
                                                      : () =>
                                                          _sendWhatsApp(s, t),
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
                      TablePager(
                        count: page.count,
                        page: page.page,
                        size: _size,
                        onPage: (p) => setState(() => _page = p),
                        onSize:
                            (n) => setState(() {
                              _size = n;
                              _page = 0;
                            }),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

SavedMoneyPrecision _historyPrecision(OrderEntity sale) => SavedMoneyPrecision(
  sale.currencyDecimalPlaces,
  [sale.totalAmount, sale.paidAmount, sale.dueAmount],
);

String _historyMoneyLabel(OrderEntity sale, AppLocalizations t) =>
    sale.currencyCode.trim().isEmpty
        ? t.tr('historyCurrencyMissing')
        : sale.currencyCode;

String _historyMoneyNotice(
  OrderEntity sale,
  SavedMoneyPrecision precision,
  AppLocalizations t,
) =>
    !precision.hasFiniteAmounts
        ? t.tr('historyInvalidAmounts')
        : !precision.usable
        ? t.tr('historyRawAmounts')
        : sale.currencyCode.trim().isEmpty
        ? t.tr('historyCurrencyMissingNotice')
        : '';

/// The entire filtered set, never just the visible page. These are recorded
/// units, not today's base currency and not a claim of FX conversion.
class _SavedHistorySummary extends StatelessWidget {
  const _SavedHistorySummary({required this.page});
  final ReceiptHistoryPage page;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final missingCurrency = page.summary.missingCurrency;
    final entries = <Widget>[];
    var incomplete = missingCurrency > 0;
    for (final group in page.summary.currencies) {
      final code = group.code;
      final total = group.total;
      final due = group.due;
      final available = total != null && due != null;
      incomplete |= !available;
      entries.add(
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t
                    .tr('historyCurrencyOrders')
                    .replaceAll('{code}', code)
                    .replaceAll('{count}', '${group.count}'),
                key: ValueKey('history-group-$code'),
              ),
              if (available)
                Wrap(
                  spacing: 16,
                  runSpacing: 4,
                  children: [
                    Wrap(
                      spacing: 4,
                      children: [
                        Text('${t.tr('total')}: '),
                        LtrText(
                          '$code $total',
                          key: ValueKey('history-total-$code'),
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 4,
                      children: [
                        Text('${t.tr('due')}: '),
                        LtrText(
                          '$code $due',
                          key: ValueKey('history-due-$code'),
                        ),
                      ],
                    ),
                  ],
                )
              else
                Text(
                  t.tr('historyTotalsUnavailable'),
                  key: ValueKey('history-unavailable-$code'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
      );
    }
    if (missingCurrency > 0) {
      entries.add(
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            '${t.tr('historyCurrencyOrders').replaceAll('{code}', t.tr('historyCurrencyMissing')).replaceAll('{count}', '$missingCurrency')}. ${t.tr('historyTotalsUnavailable')}',
            key: const ValueKey('history-missing-currency-count'),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            t.tr('historyOrderCount').replaceAll('{count}', '${page.count}'),
            key: const ValueKey('history-saved-count'),
            style: Theme.of(context).textTheme.titleSmall,
          ),
          if (page.count > 0)
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * .22,
              ),
              child: SingleChildScrollView(
                key: const ValueKey('history-saved-summary'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t.tr('historyRecordedTotals')),
                    if (incomplete)
                      Text(
                        t.tr('historyTotalsIncomplete'),
                        key: const ValueKey('history-incomplete-totals'),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ...entries,
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
