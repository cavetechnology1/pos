import 'dart:io';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/services/receipt_settings_service.dart';
import 'package:cave_pos/core/utils/currency_utils.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class ReceiptTexts {
  final String tel;
  final String taxId;
  final String receipt;
  final String date;
  final String customer;
  final String item;
  final String qty;
  final String price;
  final String total;
  final String subtotal;
  final String discount;
  final String tax;
  final String totalCaps;
  final String paid;
  final String due;
  final String tendered;
  final String change;
  final String thankYou;
  final bool isRtl;

  const ReceiptTexts({
    this.tel = 'Tel',
    this.taxId = 'Tax ID',
    this.receipt = 'Receipt',
    this.date = 'Date',
    this.customer = 'Customer',
    this.item = 'Item',
    this.qty = 'Qty',
    this.price = 'Price',
    this.total = 'Total',
    this.subtotal = 'Subtotal',
    this.discount = 'Discount',
    this.tax = 'Tax',
    this.totalCaps = 'TOTAL',
    this.paid = 'Paid',
    this.due = 'Due',
    this.tendered = 'Tendered',
    this.change = 'Change',
    this.thankYou = 'Thank you!',
    this.isRtl = false,
  });
}

class ShiftReportTexts {
  final String reportTitle;
  final String shift;
  final String cashier;
  final String openedAt;
  final String closedAt;
  final String openingCash;
  final String cashSales;
  final String cashDuePayments;
  final String expectedCash;
  final String actualCash;
  final String difference;
  final String notes;
  final String thankYou;
  final bool isRtl;

  const ShiftReportTexts({
    this.reportTitle = 'Shift Report',
    this.shift = 'Shift',
    this.cashier = 'Cashier',
    this.openedAt = 'Opened At',
    this.closedAt = 'Closed At',
    this.openingCash = 'Opening Cash',
    this.cashSales = 'Cash Sales',
    this.cashDuePayments = 'Cash Due Payments',
    this.expectedCash = 'Expected Cash',
    this.actualCash = 'Actual Cash',
    this.difference = 'Difference',
    this.notes = 'Notes',
    this.thankYou = 'Thank you!',
    this.isRtl = false,
  });
}

class StatementTexts {
  final String title;
  final String customerLabel;
  final String phoneLabel;
  final String totalOutstanding;
  final String receipt;
  final String date;
  final String total;
  final String paid;
  final String due;

  const StatementTexts({
    this.title = 'Customer Statement',
    this.customerLabel = 'Customer',
    this.phoneLabel = 'Phone',
    this.totalOutstanding = 'Total Outstanding',
    this.receipt = 'Receipt',
    this.date = 'Date',
    this.total = 'Total',
    this.paid = 'Paid',
    this.due = 'Due',
  });
}

/// Generates and prints thermal-style receipts via the OS print dialog,
/// network ESC/POS, or PDF export.
class PrintService {
  bool lastUsedFallback = false;
  String? lastFallbackPdfPath;
  String? lastFallbackImagePath;

  static const _brandName = 'Cave POS';
  static const _brandWebsite = 'www.cave.technology';
  static const _brandEmail = 'info@cave.technology';

  // Full 80 mm roll — no internal margins so the OS/printer driver centres
  // the content on the physical paper rather than treating the page as a
  // narrower 72 mm sheet (the default roll80 width) and shifting it sideways.
  static const _receipt80Format = PdfPageFormat(
    80 * PdfPageFormat.mm,
    double.infinity,
    marginAll: 0,
  );
  static Future<(pw.Font, pw.Font, pw.Font, pw.Font)>? _fontsFuture;

  Future<(pw.Font, pw.Font, pw.Font, pw.Font)> _loadPdfFonts() {
    _fontsFuture ??= () async {
      try {
        final arabicRegularData = await rootBundle.load(
          'assets/fonts/NotoNaskhArabic-Regular.ttf',
        );
        final arabicBoldData = await rootBundle.load(
          'assets/fonts/NotoNaskhArabic-Bold.ttf',
        );
        final latinRegularData = await rootBundle.load(
          'assets/fonts/NotoSans-Regular.ttf',
        );
        final latinBoldData = await rootBundle.load(
          'assets/fonts/NotoSans-Bold.ttf',
        );

        final arabicRegular = pw.Font.ttf(arabicRegularData);
        final arabicBold = pw.Font.ttf(arabicBoldData);
        final latinRegular = pw.Font.ttf(latinRegularData);
        final latinBold = pw.Font.ttf(latinBoldData);

        return (arabicRegular, arabicBold, latinRegular, latinBold);
      } catch (_) {
        return (
          pw.Font.helvetica(),
          pw.Font.helveticaBold(),
          pw.Font.helvetica(),
          pw.Font.helveticaBold(),
        );
      }
    }();
    return _fontsFuture!;
  }

  Future<pw.MemoryImage?> _loadThermalBrandingLogo() async {
    try {
      final data = await rootBundle.load('assets/images/cave_logo_thermal.png');
      return pw.MemoryImage(data.buffer.asUint8List());
    } catch (_) {
      return null;
    }
  }

  bool _isThermalPrinter(Printer printer) {
    final name = printer.name.toLowerCase();
    return name.contains('thermal') ||
        name.contains('receipt') ||
        name.contains('pos') ||
        name.contains('80mm') ||
        name.contains('58mm') ||
        name.contains('epson tm') ||
        name.contains('star tsp') ||
        name.contains('xprinter') ||
        name.contains('xp-') ||
        name.contains('bixolon') ||
        name.contains('citizen ct') ||
        name.contains('sewoo');
  }

  Future<({String? pdfPath, String? imagePath})> _saveFallbackFiles(
    Uint8List pdfBytes,
    String receiptNumber,
  ) async {
    try {
      final dir = await getApplicationSupportDirectory();
      final receiptsDir = Directory(p.join(dir.path, 'receipts'));
      if (!receiptsDir.existsSync()) {
        receiptsDir.createSync(recursive: true);
      }

      final safeName = _sanitizeFileName(receiptNumber);
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final pdfPath = p.join(
        receiptsDir.path,
        'receipt_${safeName}_$stamp.pdf',
      );
      await File(pdfPath).writeAsBytes(pdfBytes, flush: true);

      String? imagePath;
      try {
        final raster =
            await Printing.raster(pdfBytes, pages: const [0], dpi: 96).first;
        final pngBytes = await raster.toPng();
        imagePath = p.join(receiptsDir.path, 'receipt_${safeName}_$stamp.png');
        await File(imagePath).writeAsBytes(pngBytes, flush: true);
      } catch (_) {
        imagePath = null;
      }

      return (pdfPath: pdfPath, imagePath: imagePath);
    } catch (_) {
      return (pdfPath: null, imagePath: null);
    }
  }

  String _sanitizeFileName(String value) {
    final buffer = StringBuffer();
    for (final rune in value.runes) {
      final char = String.fromCharCode(rune);
      final isDigit = rune >= 48 && rune <= 57;
      final isUpper = rune >= 65 && rune <= 90;
      final isLower = rune >= 97 && rune <= 122;
      final isSafeSymbol = char == '_' || char == '-';
      if (isDigit || isUpper || isLower || isSafeSymbol) {
        buffer.write(char);
      } else {
        buffer.write('_');
      }
    }
    final normalized = buffer.toString().replaceAll('__', '_');
    if (normalized.isEmpty) return 'receipt';
    return normalized;
  }

  /// Check if printing is available on this platform.
  Future<bool> isPrintingAvailable() async {
    try {
      final printers = await Printing.listPrinters();
      return printers.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Resolve the best available printer: preferred by name → thermal auto-detect → null.
  Future<Printer?> _resolvePrinter(String? preferredPrinterName) async {
    final printers = await Printing.listPrinters();
    if (preferredPrinterName != null && preferredPrinterName.isNotEmpty) {
      final preferred =
          printers
              .where((p) => p.name == preferredPrinterName)
              .cast<Printer?>()
              .firstOrNull;
      if (preferred != null) return preferred;
    }
    return printers.where(_isThermalPrinter).cast<Printer?>().firstOrNull;
  }

  /// Print a short test page to verify the selected printer.
  Future<bool> printTestPage({String? preferredPrinterName}) async {
    lastUsedFallback = false;
    lastFallbackPdfPath = null;
    lastFallbackImagePath = null;

    final (_, _, latinRegular, latinBold) = await _loadPdfFonts();
    final doc = pw.Document();
    final now = DateTime.now().toString().substring(0, 19);
    doc.addPage(
      pw.Page(
        pageFormat: _receipt80Format,
        build:
            (_) => pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Text(
                  'Cave POS',
                  style: pw.TextStyle(font: latinBold, fontSize: 16),
                ),
                pw.SizedBox(height: 6),
                pw.Text(
                  'Test Print',
                  style: pw.TextStyle(font: latinRegular, fontSize: 12),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  now,
                  style: pw.TextStyle(font: latinRegular, fontSize: 9),
                ),
                pw.SizedBox(height: 6),
                pw.Divider(),
                pw.Text(
                  'Printer is working correctly.',
                  style: pw.TextStyle(font: latinRegular, fontSize: 9),
                ),
              ],
            ),
      ),
    );
    final pdfBytes = await doc.save();

    try {
      final printer = await _resolvePrinter(preferredPrinterName);
      if (printer != null) {
        try {
          await Printing.directPrintPdf(
            printer: printer,
            onLayout: (_) async => pdfBytes,
            name: 'Cave-POS-Test',
            format: _receipt80Format,
          );
          return true;
        } catch (_) {}
      }
    } catch (_) {}

    try {
      return await Printing.layoutPdf(
        onLayout: (_) async => pdfBytes,
        name: 'Cave-POS-Test',
        format: _receipt80Format,
      );
    } catch (_) {
      return false;
    }
  }

  /// Print receipt for a completed sale.
  Future<bool> printReceipt({
    required OrderEntity sale,
    required List<OrderItemEntity> items,
    required ShopProfile shop,
    List<OrderTenderEntity> tenders = const [],
    String? customerName,
    ReceiptSettings? receiptSettings,
    ReceiptTexts? receiptTexts,
    String? preferredPrinterName,
  }) async {
    lastUsedFallback = false;
    lastFallbackPdfPath = null;
    lastFallbackImagePath = null;

    final rSettings = receiptSettings ?? await ReceiptSettingsService().load();
    final fonts = await _loadPdfFonts();
    final logo = await _loadThermalBrandingLogo();
    final doc = _buildReceiptPdf(
      sale: sale,
      items: items,
      shop: shop,
      tenders: tenders,
      customerName: customerName,
      rs: rSettings,
      fonts: fonts,
      texts: receiptTexts ?? const ReceiptTexts(),
      brandingLogo: logo,
    );
    final pdfBytes = await doc.save();

    // 1) Best effort: direct print to preferred/thermal printer.
    try {
      final printer = await _resolvePrinter(preferredPrinterName);
      if (printer != null) {
        try {
          await Printing.directPrintPdf(
            printer: printer,
            onLayout: (_) async => pdfBytes,
            name: 'Receipt-${sale.receiptNumber}',
            format: _receipt80Format,
          );
          return true;
        } catch (_) {
          // Continue to fallback path below.
        }
      }
    } catch (_) {
      // Ignore printer listing errors and fallback below.
    }

    // 2) Fallback best practice: generate local PDF + image artifacts.
    final saved = await _saveFallbackFiles(pdfBytes, sale.receiptNumber);
    if (saved.pdfPath != null || saved.imagePath != null) {
      lastUsedFallback = true;
      lastFallbackPdfPath = saved.pdfPath;
      lastFallbackImagePath = saved.imagePath;
      return true;
    }

    // 3) Final attempt: OS print/share dialog.
    try {
      final result = await Printing.layoutPdf(
        onLayout: (_) async => pdfBytes,
        name: 'Receipt-${sale.receiptNumber}',
        format: _receipt80Format,
      );
      return result;
    } catch (_) {
      return false;
    }
  }

  /// Export receipt to bytes (for file save / share).
  Future<Uint8List> receiptPdfBytes({
    required OrderEntity sale,
    required List<OrderItemEntity> items,
    required ShopProfile shop,
    List<OrderTenderEntity> tenders = const [],
    String? customerName,
    ReceiptSettings? receiptSettings,
    ReceiptTexts? receiptTexts,
  }) async {
    final rSettings = receiptSettings ?? await ReceiptSettingsService().load();
    final fonts = await _loadPdfFonts();
    final logo = await _loadThermalBrandingLogo();
    final doc = _buildReceiptPdf(
      sale: sale,
      items: items,
      shop: shop,
      tenders: tenders,
      customerName: customerName,
      rs: rSettings,
      fonts: fonts,
      texts: receiptTexts ?? const ReceiptTexts(),
      brandingLogo: logo,
    );
    return doc.save();
  }

  bool _isArabicRune(int rune) {
    return (rune >= 0x0600 && rune <= 0x06FF) ||
        (rune >= 0x0750 && rune <= 0x077F) ||
        (rune >= 0x08A0 && rune <= 0x08FF) ||
        (rune >= 0xFB50 && rune <= 0xFDFF) ||
        (rune >= 0xFE70 && rune <= 0xFEFF);
  }

  bool _containsArabic(String value) {
    for (final rune in value.runes) {
      if (_isArabicRune(rune)) return true;
    }
    return false;
  }

  pw.Widget _scriptText({
    required String text,
    required pw.Font arabicRegular,
    required pw.Font arabicBold,
    required pw.Font latinRegular,
    required pw.Font latinBold,
    required double fontSize,
    required bool isRtl,
    bool bold = false,
    bool forceLtr = false,
    pw.TextAlign? textAlign,
  }) {
    final hasArabic = _containsArabic(text);
    final primaryRegular = hasArabic ? arabicRegular : latinRegular;
    final primaryBold = hasArabic ? arabicBold : latinBold;
    final fallbackRegular = hasArabic ? latinRegular : arabicRegular;
    final fallbackBold = hasArabic ? latinBold : arabicBold;

    final style = pw.TextStyle(
      font: bold ? primaryBold : primaryRegular,
      fontSize: fontSize,
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
      fontFallback: [bold ? fallbackBold : fallbackRegular, fallbackRegular],
    );

    final direction =
        forceLtr
            ? pw.TextDirection.ltr
            : (hasArabic && isRtl
                ? pw.TextDirection.rtl
                : pw.TextDirection.ltr);

    return pw.Directionality(
      textDirection: direction,
      child: pw.Text(text, textAlign: textAlign, style: style),
    );
  }

  pw.Widget _keyValueLine({
    required String label,
    required String value,
    required pw.Font arabicRegular,
    required pw.Font arabicBold,
    required pw.Font latinRegular,
    required pw.Font latinBold,
    required double fontSize,
    required bool isRtl,
    bool valueForceLtr = false,
  }) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Expanded(
          child: _scriptText(
            text: label,
            arabicRegular: arabicRegular,
            arabicBold: arabicBold,
            latinRegular: latinRegular,
            latinBold: latinBold,
            fontSize: fontSize,
            isRtl: isRtl,
            textAlign: isRtl ? pw.TextAlign.right : pw.TextAlign.left,
          ),
        ),
        pw.SizedBox(width: 8),
        _scriptText(
          text: value,
          arabicRegular: arabicRegular,
          arabicBold: arabicBold,
          latinRegular: latinRegular,
          latinBold: latinBold,
          fontSize: fontSize,
          isRtl: isRtl,
          forceLtr: valueForceLtr,
          textAlign: pw.TextAlign.right,
        ),
      ],
    );
  }

  pw.Document _buildReceiptPdf({
    required OrderEntity sale,
    required List<OrderItemEntity> items,
    required ShopProfile shop,
    List<OrderTenderEntity> tenders = const [],
    String? customerName,
    required ReceiptSettings rs,
    required (pw.Font, pw.Font, pw.Font, pw.Font) fonts,
    required ReceiptTexts texts,
    pw.MemoryImage? brandingLogo,
  }) {
    final (arabicRegular, arabicBold, latinRegular, latinBold) = fonts;
    final doc = pw.Document();
    final fs = rs.fontSize;
    final regularFont = texts.isRtl ? arabicRegular : latinRegular;
    final boldFont = texts.isRtl ? arabicBold : latinBold;
    final fallbackRegular = texts.isRtl ? latinRegular : arabicRegular;
    final fallbackBold = texts.isRtl ? latinBold : arabicBold;

    // Use the full 80mm paper width with no internal margins so the
    // printer driver centres content on the actual roll rather than
    // treating the page as a 72mm sheet and leaving an 8mm gap on one side.
    doc.addPage(
      pw.Page(
        pageFormat: _receipt80Format,
        build: (pw.Context context) {
          return pw.Directionality(
            textDirection:
                texts.isRtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
            child: pw.Container(
              color: PdfColors.white,
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 4 * PdfPageFormat.mm,
                vertical: 3 * PdfPageFormat.mm,
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  _scriptText(
                    text: shop.name,
                    arabicRegular: arabicRegular,
                    arabicBold: arabicBold,
                    latinRegular: latinRegular,
                    latinBold: latinBold,
                    fontSize: fs + 7,
                    isRtl: texts.isRtl,
                    bold: true,
                    textAlign: pw.TextAlign.center,
                  ),
                  if (shop.address != null)
                    _scriptText(
                      text: shop.address!,
                      arabicRegular: arabicRegular,
                      arabicBold: arabicBold,
                      latinRegular: latinRegular,
                      latinBold: latinBold,
                      fontSize: fs,
                      isRtl: texts.isRtl,
                      textAlign: pw.TextAlign.center,
                    ),
                  if (shop.phone != null)
                    _keyValueLine(
                      label: texts.tel,
                      value: shop.phone!,
                      arabicRegular: arabicRegular,
                      arabicBold: arabicBold,
                      latinRegular: latinRegular,
                      latinBold: latinBold,
                      fontSize: fs,
                      isRtl: texts.isRtl,
                      valueForceLtr: true,
                    ),
                  if (rs.showTaxId && shop.taxId != null)
                    _keyValueLine(
                      label: texts.taxId,
                      value: shop.taxId!,
                      arabicRegular: arabicRegular,
                      arabicBold: arabicBold,
                      latinRegular: latinRegular,
                      latinBold: latinBold,
                      fontSize: fs,
                      isRtl: texts.isRtl,
                      valueForceLtr: true,
                    ),
                  pw.SizedBox(height: 8),
                  pw.Divider(),
                  _keyValueLine(
                    label: texts.receipt,
                    value: sale.receiptNumber,
                    arabicRegular: arabicRegular,
                    arabicBold: arabicBold,
                    latinRegular: latinRegular,
                    latinBold: latinBold,
                    fontSize: fs,
                    isRtl: texts.isRtl,
                    valueForceLtr: true,
                  ),
                  _keyValueLine(
                    label: texts.date,
                    value: sale.createdAt,
                    arabicRegular: arabicRegular,
                    arabicBold: arabicBold,
                    latinRegular: latinRegular,
                    latinBold: latinBold,
                    fontSize: fs,
                    isRtl: texts.isRtl,
                    valueForceLtr: true,
                  ),
                  if (rs.showCustomerInfo && customerName != null)
                    _keyValueLine(
                      label: texts.customer,
                      value: customerName,
                      arabicRegular: arabicRegular,
                      arabicBold: arabicBold,
                      latinRegular: latinRegular,
                      latinBold: latinBold,
                      fontSize: fs,
                      isRtl: texts.isRtl,
                    ),
                  pw.Divider(),
                  pw.TableHelper.fromTextArray(
                    headerStyle: pw.TextStyle(
                      font: boldFont,
                      fontSize: fs - 1,
                      fontWeight: pw.FontWeight.bold,
                      fontFallback: [fallbackBold, fallbackRegular],
                    ),
                    cellStyle: pw.TextStyle(
                      font: regularFont,
                      fontSize: fs - 1,
                      fontFallback: [fallbackRegular],
                    ),
                    headers: [texts.item, texts.qty, texts.price, texts.total],
                    data:
                        items
                            .map(
                              (i) => [
                                i.productName,
                                formatQty(i.qty),
                                i.unitPrice.toStringAsFixed(2),
                                i.lineTotal.toStringAsFixed(2),
                              ],
                            )
                            .toList(),
                  ),
                  pw.Divider(),
                  _summaryRow(
                    texts.subtotal,
                    sale.subtotal,
                    fontSize: fs,
                    regularFont: regularFont,
                    boldFont: boldFont,
                    fallbackRegular: fallbackRegular,
                    fallbackBold: fallbackBold,
                    isRtl: texts.isRtl,
                  ),
                  if (sale.discountAmount > 0)
                    _summaryRow(
                      texts.discount,
                      -sale.discountAmount,
                      fontSize: fs,
                      regularFont: regularFont,
                      boldFont: boldFont,
                      fallbackRegular: fallbackRegular,
                      fallbackBold: fallbackBold,
                      isRtl: texts.isRtl,
                    ),
                  if (sale.taxAmount > 0)
                    _summaryRow(
                      texts.tax,
                      sale.taxAmount,
                      fontSize: fs,
                      regularFont: regularFont,
                      boldFont: boldFont,
                      fallbackRegular: fallbackRegular,
                      fallbackBold: fallbackBold,
                      isRtl: texts.isRtl,
                    ),
                  _summaryRow(
                    '${texts.totalCaps} (${sale.currencyCode})',
                    sale.totalAmount,
                    bold: true,
                    fontSize: fs,
                    regularFont: regularFont,
                    boldFont: boldFont,
                    fallbackRegular: fallbackRegular,
                    fallbackBold: fallbackBold,
                    isRtl: texts.isRtl,
                  ),
                  _summaryRow(
                    texts.paid,
                    sale.paidAmount,
                    fontSize: fs,
                    regularFont: regularFont,
                    boldFont: boldFont,
                    fallbackRegular: fallbackRegular,
                    fallbackBold: fallbackBold,
                    isRtl: texts.isRtl,
                  ),
                  if (sale.dueAmount > 0)
                    _summaryRow(
                      texts.due,
                      sale.dueAmount,
                      fontSize: fs,
                      regularFont: regularFont,
                      boldFont: boldFont,
                      fallbackRegular: fallbackRegular,
                      fallbackBold: fallbackBold,
                      isRtl: texts.isRtl,
                    ),
                  // Mixed-currency detail (see order_tenders' table comment
                  // in app_database.dart) - additive, below the base-
                  // currency paid/due lines above which stay exactly as
                  // they always have.
                  for (final tender in tenders)
                    _summaryRow(
                      '${tender.kind == 'change' ? texts.change : texts.tendered} (${tender.currencyCode})',
                      tender.amount,
                      fontSize: fs,
                      regularFont: regularFont,
                      boldFont: boldFont,
                      fallbackRegular: fallbackRegular,
                      fallbackBold: fallbackBold,
                      isRtl: texts.isRtl,
                    ),
                  pw.SizedBox(height: 8),
                  _scriptText(
                    text: sale.paymentMethod.toUpperCase(),
                    arabicRegular: arabicRegular,
                    arabicBold: arabicBold,
                    latinRegular: latinRegular,
                    latinBold: latinBold,
                    fontSize: fs,
                    isRtl: texts.isRtl,
                    bold: true,
                    forceLtr: true,
                    textAlign: pw.TextAlign.center,
                  ),
                  pw.Divider(),
                  if (rs.customField1Label != null &&
                      rs.customField1Value != null)
                    _keyValueLine(
                      label: rs.customField1Label!,
                      value: rs.customField1Value!,
                      arabicRegular: arabicRegular,
                      arabicBold: arabicBold,
                      latinRegular: latinRegular,
                      latinBold: latinBold,
                      fontSize: fs,
                      isRtl: texts.isRtl,
                    ),
                  if (rs.customField2Label != null &&
                      rs.customField2Value != null)
                    _keyValueLine(
                      label: rs.customField2Label!,
                      value: rs.customField2Value!,
                      arabicRegular: arabicRegular,
                      arabicBold: arabicBold,
                      latinRegular: latinRegular,
                      latinBold: latinBold,
                      fontSize: fs,
                      isRtl: texts.isRtl,
                    ),
                  if (rs.socialMedia != null && rs.socialMedia!.isNotEmpty)
                    _scriptText(
                      text: rs.socialMedia!,
                      arabicRegular: arabicRegular,
                      arabicBold: arabicBold,
                      latinRegular: latinRegular,
                      latinBold: latinBold,
                      fontSize: fs,
                      isRtl: texts.isRtl,
                      forceLtr: rs.socialMedia!.contains('@'),
                      textAlign: pw.TextAlign.center,
                    ),
                  if (shop.receiptFooter != null)
                    _scriptText(
                      text: shop.receiptFooter!,
                      arabicRegular: arabicRegular,
                      arabicBold: arabicBold,
                      latinRegular: latinRegular,
                      latinBold: latinBold,
                      fontSize: fs,
                      isRtl: texts.isRtl,
                      textAlign: pw.TextAlign.center,
                    ),
                  pw.SizedBox(height: 4),
                  _scriptText(
                    text: rs.thankYouMessage ?? texts.thankYou,
                    arabicRegular: arabicRegular,
                    arabicBold: arabicBold,
                    latinRegular: latinRegular,
                    latinBold: latinBold,
                    fontSize: fs + 1,
                    isRtl: texts.isRtl,
                    bold: true,
                    textAlign: pw.TextAlign.center,
                  ),
                  pw.Divider(),
                  if (brandingLogo != null)
                    pw.Image(brandingLogo, height: 30, fit: pw.BoxFit.contain),
                  if (brandingLogo != null) pw.SizedBox(height: 4),
                  _scriptText(
                    text: _brandName,
                    arabicRegular: arabicRegular,
                    arabicBold: arabicBold,
                    latinRegular: latinRegular,
                    latinBold: latinBold,
                    fontSize: fs + 1,
                    isRtl: texts.isRtl,
                    bold: true,
                    forceLtr: true,
                    textAlign: pw.TextAlign.center,
                  ),
                  _scriptText(
                    text: _brandWebsite,
                    arabicRegular: arabicRegular,
                    arabicBold: arabicBold,
                    latinRegular: latinRegular,
                    latinBold: latinBold,
                    fontSize: fs - 1,
                    isRtl: texts.isRtl,
                    forceLtr: true,
                    textAlign: pw.TextAlign.center,
                  ),
                  _scriptText(
                    text: _brandEmail,
                    arabicRegular: arabicRegular,
                    arabicBold: arabicBold,
                    latinRegular: latinRegular,
                    latinBold: latinBold,
                    fontSize: fs - 1,
                    isRtl: texts.isRtl,
                    forceLtr: true,
                    textAlign: pw.TextAlign.center,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    return doc;
  }

  pw.Widget _summaryRow(
    String label,
    double amount, {
    bool bold = false,
    double fontSize = 9,
    required pw.Font regularFont,
    required pw.Font boldFont,
    required pw.Font fallbackRegular,
    required pw.Font fallbackBold,
    required bool isRtl,
  }) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Expanded(
          child: pw.Directionality(
            textDirection: isRtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
            child: pw.Text(
              label,
              textAlign: isRtl ? pw.TextAlign.right : pw.TextAlign.left,
              style: pw.TextStyle(
                font: bold ? boldFont : regularFont,
                fontSize: fontSize,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
                fontFallback: [bold ? fallbackBold : fallbackRegular],
              ),
            ),
          ),
        ),
        pw.SizedBox(width: 8),
        pw.Directionality(
          textDirection: pw.TextDirection.ltr,
          child: pw.Text(
            amount.toStringAsFixed(2),
            style: pw.TextStyle(
              font: bold ? boldFont : regularFont,
              fontSize: fontSize,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              fontFallback: [bold ? fallbackBold : fallbackRegular],
            ),
          ),
        ),
      ],
    );
  }

  /// Print a customer account statement.
  Future<bool> printStatement({
    required CustomerEntity customer,
    required List<OrderEntity> dueSales,
    required double totalDue,
    required ShopProfile shop,
    StatementTexts? texts,
  }) async {
    final tr = texts ?? const StatementTexts();
    final (_, _, regularFont, boldFont) = await _loadPdfFonts();
    final doc = pw.Document();
    doc.addPage(
      pw.Page(
        build: (pw.Context ctx) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                shop.name,
                style: pw.TextStyle(
                  font: boldFont,
                  fontSize: 18,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.Text(
                tr.title,
                style: pw.TextStyle(font: regularFont, fontSize: 14),
              ),
              pw.SizedBox(height: 10),
              pw.Text(
                '${tr.customerLabel}: ${customer.name}',
                style: pw.TextStyle(font: regularFont),
              ),
              if (customer.phone != null)
                pw.Text(
                  '${tr.phoneLabel}: ${customer.phone}',
                  style: pw.TextStyle(font: regularFont),
                ),
              pw.Divider(),
              pw.TableHelper.fromTextArray(
                headerStyle: pw.TextStyle(
                  font: boldFont,
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                ),
                cellStyle: pw.TextStyle(font: regularFont, fontSize: 9),
                headers: [
                  tr.receipt,
                  tr.date,
                  '${tr.total} (${shop.baseCurrency})',
                  tr.paid,
                  tr.due,
                ],
                data:
                    dueSales
                        .map(
                          (s) => [
                            s.receiptNumber,
                            s.createdAt,
                            s.totalAmount.toStringAsFixed(2),
                            s.paidAmount.toStringAsFixed(2),
                            s.dueAmount.toStringAsFixed(2),
                          ],
                        )
                        .toList(),
              ),
              pw.Divider(),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    '${tr.totalOutstanding} (${shop.baseCurrency})',
                    style: pw.TextStyle(
                      font: boldFont,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(
                    totalDue.toStringAsFixed(2),
                    style: pw.TextStyle(
                      font: boldFont,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
    await Printing.layoutPdf(
      onLayout: (_) async => doc.save(),
      name: 'Statement-${customer.name}',
    );
    return true;
  }

  Future<bool> printShiftReport({
    required ShiftSessionEntity shift,
    required ShiftCloseSummary summary,
    required double actualCash,
    required ShopProfile shop,
    String? cashierName,
    ShiftReportTexts? texts,
    String? preferredPrinterName,
  }) async {
    lastUsedFallback = false;
    lastFallbackPdfPath = null;
    lastFallbackImagePath = null;

    final tr = texts ?? const ShiftReportTexts();
    final fonts = await _loadPdfFonts();
    final logo = await _loadThermalBrandingLogo();
    final (arabicRegular, arabicBold, latinRegular, latinBold) = fonts;

    final doc = pw.Document();
    final fs = 9.0;

    final difference = actualCash - summary.expectedCash;
    final diffPrefix = difference >= 0 ? '+' : '';

    pw.Widget kv(
      String label,
      String value, {
      bool valueLtr = false,
      bool bold = false,
    }) {
      return _keyValueLine(
        label: label,
        value: value,
        arabicRegular: arabicRegular,
        arabicBold: arabicBold,
        latinRegular: latinRegular,
        latinBold: latinBold,
        fontSize: bold ? fs + 0.5 : fs,
        isRtl: tr.isRtl,
        valueForceLtr: valueLtr,
      );
    }

    doc.addPage(
      pw.Page(
        pageFormat: _receipt80Format,
        build:
            (ctx) => pw.Directionality(
              textDirection:
                  tr.isRtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
              child: pw.Container(
                color: PdfColors.white,
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 6,
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    _scriptText(
                      text: shop.name,
                      arabicRegular: arabicRegular,
                      arabicBold: arabicBold,
                      latinRegular: latinRegular,
                      latinBold: latinBold,
                      fontSize: fs + 6,
                      isRtl: tr.isRtl,
                      bold: true,
                      textAlign: pw.TextAlign.center,
                    ),
                    pw.SizedBox(height: 4),
                    _scriptText(
                      text: tr.reportTitle,
                      arabicRegular: arabicRegular,
                      arabicBold: arabicBold,
                      latinRegular: latinRegular,
                      latinBold: latinBold,
                      fontSize: fs + 2,
                      isRtl: tr.isRtl,
                      bold: true,
                      textAlign: pw.TextAlign.center,
                    ),
                    pw.Divider(),
                    kv(tr.shift, '#${shift.id}', valueLtr: true),
                    if (cashierName != null && cashierName.trim().isNotEmpty)
                      kv(tr.cashier, cashierName),
                    kv(tr.openedAt, shift.openedAt, valueLtr: true),
                    kv(
                      tr.closedAt,
                      shift.closedAt ?? DateTime.now().toIso8601String(),
                      valueLtr: true,
                    ),
                    pw.Divider(),
                    kv(
                      '${tr.openingCash} (${shop.baseCurrency})',
                      summary.openingCash.toStringAsFixed(2),
                      valueLtr: true,
                    ),
                    kv(
                      tr.cashSales,
                      summary.cashOrders.toStringAsFixed(2),
                      valueLtr: true,
                    ),
                    kv(
                      tr.cashDuePayments,
                      summary.cashDuePayments.toStringAsFixed(2),
                      valueLtr: true,
                    ),
                    kv(
                      tr.expectedCash,
                      summary.expectedCash.toStringAsFixed(2),
                      valueLtr: true,
                      bold: true,
                    ),
                    kv(
                      tr.actualCash,
                      actualCash.toStringAsFixed(2),
                      valueLtr: true,
                      bold: true,
                    ),
                    kv(
                      tr.difference,
                      '$diffPrefix${difference.toStringAsFixed(2)}',
                      valueLtr: true,
                      bold: true,
                    ),
                    if (shift.notes != null &&
                        shift.notes!.trim().isNotEmpty) ...[
                      pw.Divider(),
                      kv(tr.notes, shift.notes!.trim()),
                    ],
                    pw.Divider(),
                    if (logo != null)
                      pw.Image(logo, height: 28, fit: pw.BoxFit.contain),
                    if (logo != null) pw.SizedBox(height: 4),
                    _scriptText(
                      text: _brandName,
                      arabicRegular: arabicRegular,
                      arabicBold: arabicBold,
                      latinRegular: latinRegular,
                      latinBold: latinBold,
                      fontSize: fs + 1,
                      isRtl: tr.isRtl,
                      bold: true,
                      forceLtr: true,
                      textAlign: pw.TextAlign.center,
                    ),
                    _scriptText(
                      text: _brandWebsite,
                      arabicRegular: arabicRegular,
                      arabicBold: arabicBold,
                      latinRegular: latinRegular,
                      latinBold: latinBold,
                      fontSize: fs - 1,
                      isRtl: tr.isRtl,
                      forceLtr: true,
                      textAlign: pw.TextAlign.center,
                    ),
                    _scriptText(
                      text: _brandEmail,
                      arabicRegular: arabicRegular,
                      arabicBold: arabicBold,
                      latinRegular: latinRegular,
                      latinBold: latinBold,
                      fontSize: fs - 1,
                      isRtl: tr.isRtl,
                      forceLtr: true,
                      textAlign: pw.TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
      ),
    );

    final pdfBytes = await doc.save();
    final reportName = 'Shift-${shift.id}';

    try {
      final printer = await _resolvePrinter(preferredPrinterName);
      if (printer != null) {
        try {
          await Printing.directPrintPdf(
            printer: printer,
            onLayout: (_) async => pdfBytes,
            name: reportName,
            format: _receipt80Format,
          );
          return true;
        } catch (_) {}
      }
    } catch (_) {}

    final saved = await _saveFallbackFiles(pdfBytes, 'SHIFT-${shift.id}');
    if (saved.pdfPath != null || saved.imagePath != null) {
      lastUsedFallback = true;
      lastFallbackPdfPath = saved.pdfPath;
      lastFallbackImagePath = saved.imagePath;
      return true;
    }

    try {
      final result = await Printing.layoutPdf(
        onLayout: (_) async => pdfBytes,
        name: reportName,
        format: _receipt80Format,
      );
      return result;
    } catch (_) {
      return false;
    }
  }
}
