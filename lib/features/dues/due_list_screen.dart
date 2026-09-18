import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cave_pos/app/router.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/features/shared/app_shell.dart';
import 'package:cave_pos/features/shared/responsive_page_header.dart';

class DueListScreen extends ConsumerStatefulWidget {
  const DueListScreen({super.key});

  @override
  ConsumerState<DueListScreen> createState() => _DueListScreenState();
}

class _DueListScreenState extends ConsumerState<DueListScreen> {
  Future<void> _payDue(OrderEntity sale) async {
    final user = ref.read(currentUserProvider);
    if (user == null) return;
    final t = AppLocalizations.of(context);

    final amountCtrl = TextEditingController(
      text: sale.dueAmount.toStringAsFixed(2),
    );
    String method = 'cash';

    final result = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (ctx, setDialogState) => AlertDialog(
                  title: Text(t.tr('recordPayment')),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('${t.tr('receipt')}: ${sale.receiptNumber}'),
                      Text(
                        '${t.tr('outstanding')}: ${sale.dueAmount.toStringAsFixed(2)}',
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: amountCtrl,
                        decoration: InputDecoration(
                          labelText: t.tr('amountToPay'),
                        ),
                        keyboardType: TextInputType.number,
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        initialValue: method,
                        decoration: InputDecoration(labelText: t.tr('method')),
                        items: [
                          DropdownMenuItem(
                            value: 'cash',
                            child: Text(t.tr('cash')),
                          ),
                          DropdownMenuItem(
                            value: 'card',
                            child: Text(t.tr('card')),
                          ),
                        ],
                        onChanged:
                            (v) => setDialogState(() => method = v ?? 'cash'),
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: Text(t.tr('cancel')),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: Text(t.tr('pay')),
                    ),
                  ],
                ),
          ),
    );

    if (result != true) return;

    final amount = double.tryParse(amountCtrl.text) ?? 0;
    if (amount <= 0) return;

    final paymentId = await ref
        .read(orderServiceProvider)
        .recordDuePayment(
          orderId: sale.id,
          amount: amount,
          method: method,
          userId: user.id,
        );

    // Best-effort: reflect this payment in the cloud order's payment
    // history (and the linked customer's balance) if cloud sync is set up.
    // Never blocks the UI on network - the local record is already saved.
    unawaited(
      ref
          .read(cloudSyncServiceProvider)
          .pushDuePaymentToCloud(
            orderId: sale.id,
            localPaymentId: paymentId,
            amount: amount,
            method: method,
            userId: user.id,
          ),
    );

    ref.invalidate(dueOrdersProvider);
    ref.invalidate(orderListProvider);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).tr('paymentRecorded')),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final duesAsync = ref.watch(dueOrdersProvider);
    final t = AppLocalizations.of(context);

    return AppShell(
      currentRoute: Routes.dues,
      body: Column(
        children: [
          ResponsivePageHeader(title: t.tr('dueList')),
          const SizedBox(height: 12),
          Expanded(
            child: duesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('${t.tr('error')}: $e')),
              data: (sales) {
                if (sales.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.check_circle,
                          size: 64,
                          color: Colors.green,
                        ),
                        const SizedBox(height: 12),
                        Text(t.tr('noDues')),
                      ],
                    ),
                  );
                }

                final totalDue = sales.fold<double>(
                  0,
                  (s, e) => s + e.dueAmount,
                );

                return Column(
                  children: [
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 24),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.money_off, color: Colors.red),
                          const SizedBox(width: 12),
                          Text(
                            '${t.tr('totalOutstanding')}: ${totalDue.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: Colors.red,
                            ),
                          ),
                          const Spacer(),
                          Text('${sales.length} ${t.tr('ordersCount')}'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: SingleChildScrollView(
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
                                      DataColumn(label: Text(t.tr('actions'))),
                                    ],
                                    rows:
                                        sales
                                            .map(
                                              (s) => DataRow(
                                                cells: [
                                                  DataCell(
                                                    Text(s.receiptNumber),
                                                  ),
                                                  DataCell(Text(s.createdAt)),
                                                  DataCell(
                                                    Text(
                                                      s.totalAmount
                                                          .toStringAsFixed(2),
                                                    ),
                                                  ),
                                                  DataCell(
                                                    Text(
                                                      s.paidAmount
                                                          .toStringAsFixed(2),
                                                    ),
                                                  ),
                                                  DataCell(
                                                    Text(
                                                      s.dueAmount
                                                          .toStringAsFixed(2),
                                                      style: const TextStyle(
                                                        color: Colors.red,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                    ),
                                                  ),
                                                  DataCell(
                                                    FilledButton(
                                                      onPressed:
                                                          () => _payDue(s),
                                                      child: Text(t.tr('pay')),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            )
                                            .toList(),
                                  ),
                                ),
                              ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
