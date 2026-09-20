import 'dart:io';

import 'package:flutter/material.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/services/print_service.dart';
import 'package:cave_pos/core/utils/currency_utils.dart';
import 'package:url_launcher/url_launcher.dart';

ReceiptTexts localizedReceiptTexts(BuildContext context) {
  final t = AppLocalizations.of(context);
  return ReceiptTexts(
    tel: t.tr('receiptTel'),
    taxId: t.tr('receiptTaxId'),
    receipt: t.tr('receipt'),
    date: t.tr('date'),
    customer: t.tr('customer'),
    item: t.tr('receiptItem'),
    qty: t.tr('qty'),
    price: t.tr('price'),
    total: t.tr('total'),
    subtotal: t.tr('subtotal'),
    discount: t.tr('discount'),
    tax: t.tr('tax'),
    totalCaps: t.tr('receiptTotalCaps'),
    paid: t.tr('paid'),
    due: t.tr('due'),
    tendered: t.tr('receiptTendered'),
    change: t.tr('receiptChange'),
    thankYou: t.tr('receiptThankYou'),
    isRtl: t.isRtl,
  );
}

ShiftReportTexts localizedShiftReportTexts(BuildContext context) {
  final t = AppLocalizations.of(context);
  return ShiftReportTexts(
    reportTitle: t.tr('shiftReportTitle'),
    shift: t.tr('shift'),
    cashier: t.tr('cashier'),
    openedAt: t.tr('shiftOpenedAt'),
    closedAt: t.tr('shiftClosedAt'),
    openingCash: t.tr('openingCash'),
    cashSales: t.tr('cashSales'),
    cashDuePayments: t.tr('cashDuePayments'),
    expectedCash: t.tr('expectedCash'),
    actualCash: t.tr('actualCash'),
    difference: t.tr('shiftDifference'),
    notes: t.tr('shiftNotes'),
    thankYou: t.tr('receiptThankYou'),
    isRtl: t.isRtl,
  );
}

StatementTexts localizedStatementTexts(BuildContext context) {
  final t = AppLocalizations.of(context);
  return StatementTexts(
    title: t.tr('statementTitle'),
    customerLabel: t.tr('statementCustomerLabel'),
    phoneLabel: t.tr('statementPhoneLabel'),
    totalOutstanding: t.tr('statementTotalOutstanding'),
    receipt: t.tr('receipt'),
    date: t.tr('date'),
    total: t.tr('total'),
    paid: t.tr('paid'),
    due: t.tr('due'),
  );
}

/// Build a plain-text receipt suitable for sending via WhatsApp.
String buildWhatsAppReceiptText(
  OrderEntity sale,
  List<OrderItemEntity> items,
  ShopProfile shop,
) {
  final lines = <String>[];
  lines.add(shop.name);
  if (shop.phone != null && shop.phone!.isNotEmpty) {
    lines.add(shop.phone!);
  }
  lines.add('─────────────────────');
  lines.add('Receipt: ${sale.receiptNumber}');
  lines.add('Date:    ${sale.createdAt}');
  lines.add('─────────────────────');
  for (final item in items) {
    lines.add(item.productName);
    lines.add(
      '  ${formatQty(item.qty)} × ${item.unitPrice.toStringAsFixed(2)}'
      ' = ${item.lineTotal.toStringAsFixed(2)} ${sale.currencyCode}',
    );
  }
  lines.add('─────────────────────');
  if (sale.discountAmount > 0) {
    lines.add('Discount: -${sale.discountAmount.toStringAsFixed(2)}');
  }
  if (sale.taxAmount > 0) {
    lines.add('Tax:      ${sale.taxAmount.toStringAsFixed(2)}');
  }
  lines.add(
    'Total:    ${sale.totalAmount.toStringAsFixed(2)} ${sale.currencyCode}',
  );
  lines.add('Paid:     ${sale.paidAmount.toStringAsFixed(2)}');
  if (sale.dueAmount > 0) {
    lines.add('Due:      ${sale.dueAmount.toStringAsFixed(2)}');
  }
  return lines.join('\n');
}

/// Open WhatsApp with the receipt pre-filled as the message.
Future<void> sendReceiptViaWhatsApp({
  required OrderEntity sale,
  required List<OrderItemEntity> items,
  required ShopProfile shop,
  required String phone,
}) async {
  final text = buildWhatsAppReceiptText(sale, items, shop);
  final cleaned = phone.replaceAll(RegExp(r'[\s\-\(\)]'), '');
  final uri = Uri.parse(
    'https://wa.me/$cleaned?text=${Uri.encodeComponent(text)}',
  );
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}

String localizedSaleStatus(AppLocalizations t, String status) {
  final normalized = status.trim().toLowerCase();
  switch (normalized) {
    case 'due':
      return t.tr('statusDue');
    case 'refunded':
      return t.tr('statusRefunded');
    case 'paid':
    case 'completed':
      return t.tr('statusPaid');
    default:
      return status;
  }
}

Future<void> showGeneratedReceiptDialog(
  BuildContext context, {
  String? pdfPath,
  String? imagePath,
}) async {
  final t = AppLocalizations.of(context);
  final hasPdf =
      pdfPath != null && pdfPath.isNotEmpty && File(pdfPath).existsSync();
  final hasImage =
      imagePath != null && imagePath.isNotEmpty && File(imagePath).existsSync();
  final folderPath =
      hasPdf
          ? File(pdfPath).parent.path
          : (hasImage ? File(imagePath).parent.path : null);

  Future<void> openPath(String targetPath) async {
    final uri = Uri.file(targetPath);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> showReceiptPreview(String path) async {
    if (!File(path).existsSync()) return;

    await showDialog(
      context: context,
      builder:
          (ctx) => Dialog(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480, maxHeight: 700),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
                    child: Row(
                      children: [
                        const Icon(Icons.receipt_long),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            t.tr('receiptPreviewTitle'),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Container(
                      color: Colors.white,
                      padding: const EdgeInsets.all(8),
                      child: InteractiveViewer(
                        minScale: 0.8,
                        maxScale: 4,
                        child: Image.file(File(path), fit: BoxFit.contain),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
    );
  }

  await showDialog(
    context: context,
    barrierDismissible: false,
    builder:
        (ctx) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.receipt_long),
              const SizedBox(width: 8),
              Expanded(child: Text(t.tr('receiptGeneratedTitle'))),
            ],
          ),
          content: SizedBox(
            width: 520,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.tr('receiptGeneratedMessage')),
                const SizedBox(height: 12),
                if (hasImage)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      color: Colors.white,
                      width: double.infinity,
                      height: 220,
                      alignment: Alignment.center,
                      child: Image.file(File(imagePath), fit: BoxFit.contain),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            if (folderPath != null)
              OutlinedButton.icon(
                onPressed: () => openPath(folderPath),
                icon: const Icon(Icons.folder_open, size: 16),
                label: Text(t.tr('openFolder')),
              ),
            if (hasPdf)
              OutlinedButton.icon(
                onPressed: () => openPath(pdfPath),
                icon: const Icon(Icons.picture_as_pdf, size: 16),
                label: Text(t.tr('openPdf')),
              ),
            if (hasImage)
              OutlinedButton.icon(
                onPressed: () => showReceiptPreview(imagePath),
                icon: const Icon(Icons.image, size: 16),
                label: Text(t.tr('preview')),
              ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(t.tr('ok')),
            ),
          ],
        ),
  );
}
