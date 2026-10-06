/// A sale as a WhatsApp message - the same text as the web and mobile apps
/// (web: src/features/orders/domain/receiptText.js).
library;

class ReceiptTextLine {
  const ReceiptTextLine({
    required this.qty,
    required this.name,
    required this.total,
  });
  final double qty;
  final String name;
  final double total;
}

class ReceiptLoyalty {
  const ReceiptLoyalty({
    required this.stamps,
    required this.required,
    this.reward = '',
    this.link,
  });
  final int stamps;
  final int required;
  final String reward;
  final String? link;
}

String _qty(double q) =>
    q == q.roundToDouble()
        ? q.toInt().toString()
        : q.toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), '');

String receiptText({
  required bool arabic,
  required String shopName,
  String branchName = '',
  String number = '',
  String date = '',
  required List<ReceiptTextLine> items,
  double discount = 0,
  double serviceCharge = 0,
  double serviceChargePercent = 0,
  required double total,
  double? paid,
  double change = 0,
  double due = 0,
  required String Function(double) money,
  ReceiptLoyalty? loyalty,
  String? reviewLink,
}) {
  final l = arabic ? _ar : _en;
  final lines = <String>[
    '*$shopName*${branchName.isNotEmpty ? ' - $branchName' : ''}',
    [
      if (number.isNotEmpty) '${l['receipt']} $number',
      if (date.isNotEmpty) date,
    ].join(' · '),
    '',
    for (final it in items) '${_qty(it.qty)} × ${it.name}  ${money(it.total)}',
    '',
    if (discount > 0) '${l['discount']}: -${money(discount)}',
    if (serviceCharge > 0)
      '${l['serviceCharge']}${serviceChargePercent > 0 ? ' (${_qty(serviceChargePercent)}%)' : ''}: ${money(serviceCharge)}',
    '*${l['total']}: ${money(total)}*',
    if (paid != null)
      '${l['paid']}: ${money(paid)}${change > 0 ? ' · ${l['change']}: ${money(change)}' : ''}',
    if (due > 0) '${l['due']}: ${money(due)}',
  ];
  if (loyalty != null && loyalty.required > 0) {
    final reward = loyalty.reward.trim();
    final inCard = loyalty.stamps % loyalty.required;
    final left = loyalty.required - inCard;
    lines.add('');
    if (loyalty.stamps >= loyalty.required) {
      lines.add(
        arabic
            ? '⭐ ${reward.isNotEmpty ? 'مكافأتك جاهزة: $reward!' : 'مكافأتك جاهزة!'}'
            : '⭐ ${reward.isNotEmpty ? 'Your reward is ready: $reward!' : 'Your reward is ready!'}',
      );
    } else {
      final leftText =
          arabic
              ? (reward.isNotEmpty
                  ? 'باقي $left للحصول على $reward'
                  : 'باقي $left للحصول على مكافأتك')
              : (reward.isNotEmpty
                  ? '$left more for $reward'
                  : '$left more for your reward');
      lines.add('⭐ ${l['stamps']}: $inCard/${loyalty.required} - $leftText');
    }
    if (loyalty.link != null) lines.add('${l['card']}: ${loyalty.link}');
  }
  if (reviewLink != null) {
    lines
      ..add('')
      ..add('${l['rate']}: $reviewLink');
  }
  lines
    ..add('')
    ..add(l['thanks']!);
  return lines.join('\n').replaceAll(RegExp(r'\n{3,}'), '\n\n');
}

const _en = {
  'receipt': 'Receipt',
  'discount': 'Discount',
  'serviceCharge': 'Service charge',
  'total': 'Total',
  'paid': 'Paid',
  'change': 'Change',
  'due': 'Still to pay',
  'stamps': 'Stamps',
  'card': 'Your card',
  'rate': 'How was it? Rate us',
  'thanks': 'Thank you!',
};

const _ar = {
  'receipt': 'إيصال',
  'discount': 'خصم',
  'serviceCharge': 'رسوم الخدمة',
  'total': 'المجموع',
  'paid': 'المدفوع',
  'change': 'الباقي',
  'due': 'المتبقي للدفع',
  'stamps': 'الأختام',
  'card': 'بطاقتك',
  'rate': 'كيف كانت تجربتك؟ قيّمنا',
  'thanks': 'شكراً لك!',
};

/// Digits only, Arabic digits converted.
String _digits(String s) => s
    .replaceAllMapped(RegExp('[٠-٩]'), (m) => '${m[0]!.codeUnitAt(0) - 0x0660}')
    .replaceAllMapped(RegExp('[۰-۹]'), (m) => '${m[0]!.codeUnitAt(0) - 0x06F0}')
    .replaceAll(RegExp(r'\D'), '');

/// Same key as the server: digits only, no country code (961) or leading 0.
/// Null when it's too short to be a phone number.
String? phoneKey(String? phone) {
  var d = _digits(phone ?? '');
  if (d.startsWith('00')) d = d.substring(2);
  if (d.startsWith('961') && d.length > 9) d = d.substring(3);
  d = d.replaceFirst(RegExp(r'^0+'), '');
  return d.length >= 6 ? d : null;
}

/// A number for wa.me: Lebanese numbers without a country code get 961.
String whatsappNumber(String? phone) {
  final raw = (phone ?? '').trim();
  final d = _digits(raw);
  if (d.isEmpty) return '';
  if (d.startsWith('00')) return d.substring(2);
  if (raw.startsWith('+') || d.startsWith('961')) return d;
  return '961${d.replaceFirst(RegExp(r'^0+'), '')}';
}

const loyaltyCardBaseUrl = 'https://shops.cave.technology/card/';
