import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pos_desktop/app/router.dart';
import 'package:pos_desktop/core/providers/providers.dart';
import 'package:pos_desktop/core/l10n/app_localizations.dart';
import 'package:pos_desktop/features/shared/app_shell.dart';
import 'package:pos_desktop/features/shared/receipt_print_helpers.dart';
import 'package:pos_desktop/features/shared/responsive_page_header.dart';

class SaleHistoryScreen extends ConsumerStatefulWidget {
  const SaleHistoryScreen({super.key});

  @override
  ConsumerState<SaleHistoryScreen> createState() => _SaleHistoryScreenState();
}

class _SaleHistoryScreenState extends ConsumerState<SaleHistoryScreen> {
  int? _printingSaleId;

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

  @override
  Widget build(BuildContext context) {
    final salesAsync = ref.watch(saleListProvider);
    final t = AppLocalizations.of(context);

    return AppShell(
      currentRoute: Routes.saleHistory,
      body: Column(
        children: [
          ResponsivePageHeader(title: t.tr('saleHistory')),
          const SizedBox(height: 12),
          Expanded(
            child: salesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('${t.tr('error')}: $e')),
              data: (sales) {
                if (sales.isEmpty) {
                  return Center(child: Text(t.tr('noSales')));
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
                                DataColumn(label: Text(t.tr('actions'))),
                              ],
                              rows:
                                  sales.map((s) {
                                    final statusColor =
                                        s.status == 'due'
                                            ? Colors.orange
                                            : s.status == 'refunded'
                                            ? Colors.red
                                            : Colors.green;
                                    final isPrinting = _printingSaleId == s.id;
                                    return DataRow(
                                      cells: [
                                        DataCell(Text(s.receiptNumber)),
                                        DataCell(Text(s.createdAt)),
                                        DataCell(
                                          Text(
                                            s.totalAmount.toStringAsFixed(2),
                                          ),
                                        ),
                                        DataCell(
                                          Text(s.paidAmount.toStringAsFixed(2)),
                                        ),
                                        DataCell(
                                          Text(s.dueAmount.toStringAsFixed(2)),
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
                                              localizedSaleStatus(t, s.status),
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
                                        DataCell(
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
                                                              saleServiceProvider,
                                                            )
                                                            .getItems(s.id);
                                                        final shop =
                                                            await ref
                                                                .read(
                                                                  shopServiceProvider,
                                                                )
                                                                .getProfile();
                                                        if (!context.mounted) {
                                                          return;
                                                        }
                                                        final printService = ref
                                                            .read(
                                                              printServiceProvider,
                                                            );
                                                        await printService
                                                            .printReceipt(
                                                              sale: s,
                                                              items: items,
                                                              shop: shop,
                                                              receiptTexts:
                                                                  localizedReceiptTexts(
                                                                    context,
                                                                  ),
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
            ),
          ),
        ],
      ),
    );
  }
}
