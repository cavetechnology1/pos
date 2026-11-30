import 'package:cave_pos/core/cloud/pos_backend_client.dart';

/// Money as Cave Cloud sends it: integer minor units, currency, decimals.
class CloudMoney {
  const CloudMoney(this.amount, this.currency, this.exponent);
  final int amount;
  final String currency;
  final int exponent;

  static CloudMoney? from(Object? v) {
    if (v is! Map) return null;
    return CloudMoney(
      v['amount'] as int,
      v['currency'] as String,
      v['exponent'] as int,
    );
  }

  bool get isZero => amount == 0;

  /// "10.00 USD", "$10" style is left to the caller; this is exact.
  String format() {
    final s = (amount.abs() / _pow10(exponent)).toStringAsFixed(exponent);
    final sign = amount < 0 ? '-' : '';
    return currency == 'USD' ? '$sign\$$s' : '$sign$s $currency';
  }

  static int _pow10(int e) {
    var r = 1;
    for (var i = 0; i < e; i++) {
      r *= 10;
    }
    return r;
  }
}

class PosStore {
  const PosStore({
    required this.storeId,
    required this.name,
    required this.linkedToCloud,
  });
  final String storeId;
  final String name;
  final bool linkedToCloud;

  factory PosStore.from(Map<String, dynamic> m) => PosStore(
    storeId: m['storeId'] as String,
    name: m['name'] as String,
    linkedToCloud: m['linkedToCloud'] == true,
  );
}

/// A plan offered for the store (Cave Cloud `plansFor`).
class CloudPlan {
  const CloudPlan({
    required this.planId,
    required this.nameEn,
    required this.nameAr,
    required this.descriptionEn,
    required this.descriptionAr,
    required this.monthly,
    required this.yearly,
    required this.launchMonthly,
    required this.launchYearly,
    required this.launchOffer,
    required this.custom,
    required this.highlights,
  });

  final String planId;
  final String nameEn, nameAr, descriptionEn, descriptionAr;
  final CloudMoney monthly, yearly;
  final CloudMoney? launchMonthly, launchYearly;
  final bool launchOffer;
  final bool custom;

  /// (en, ar) pairs.
  final List<(String, String)> highlights;

  bool get isFree => !custom && monthly.isZero && yearly.isZero;

  CloudMoney price(String cycle) {
    if (cycle == 'yearly') {
      return launchOffer && launchYearly != null ? launchYearly! : yearly;
    }
    return launchOffer && launchMonthly != null ? launchMonthly! : monthly;
  }

  CloudMoney normalPrice(String cycle) => cycle == 'yearly' ? yearly : monthly;

  factory CloudPlan.from(Map<String, dynamic> m) {
    final name = m['name'] as Map, desc = m['description'] as Map;
    final prices = m['prices'] as Map;
    return CloudPlan(
      planId: m['planId'] as String,
      nameEn: name['en'] as String,
      nameAr: name['ar'] as String,
      descriptionEn: desc['en'] as String,
      descriptionAr: desc['ar'] as String,
      monthly: CloudMoney.from(prices['monthly'])!,
      yearly: CloudMoney.from(prices['yearly'])!,
      launchMonthly: CloudMoney.from(prices['launchMonthly']),
      launchYearly: CloudMoney.from(prices['launchYearly']),
      launchOffer: m['launchOffer'] == true,
      custom: m['custom'] == true,
      highlights: [
        for (final h in (m['highlights'] as List? ?? const []))
          ((h as Map)['en'] as String, h['ar'] as String),
      ],
    );
  }
}

class CloudQuote {
  const CloudQuote({
    required this.paid,
    required this.discount,
    required this.fingerprint,
    required this.original,
  });
  final CloudMoney paid, discount, original;
  final String fingerprint;
  factory CloudQuote.from(Map<String, dynamic> q) => CloudQuote(
    paid: CloudMoney.from(q['paid'])!,
    discount: CloudMoney.from(q['discount'])!,
    original: CloudMoney.from(q['originalPrice'])!,
    fingerprint: q['fingerprint'] as String,
  );
}

class CloudPayment {
  const CloudPayment({
    required this.paymentId,
    required this.status,
    required this.plan,
    required this.paid,
    required this.method,
    required this.receiptNumber,
    required this.createdAt,
  });
  final String paymentId;

  /// pending | paid | rejected | canceled | review_required | refunded
  final String status;
  final String plan;
  final CloudMoney paid;
  final String method;
  final String? receiptNumber;
  final DateTime createdAt;

  factory CloudPayment.from(Map<String, dynamic> p) => CloudPayment(
    paymentId: p['paymentId'] as String,
    status: p['status'] as String,
    plan: p['plan'] as String,
    paid: CloudMoney.from(p['paid'])!,
    method: p['method'] as String,
    receiptNumber: p['receiptNumber'] as String?,
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      p['createdAt'] as int,
      isUtc: true,
    ),
  );
}

/// The POS backend's store and billing calls (functions/src/http.js).
class PosCloudApi {
  PosCloudApi(this.client);
  final PosBackendClient client;

  static String _id(String storeId) => Uri.encodeComponent(storeId);

  Future<List<PosStore>> stores() async => [
    for (final s in (await client.get('/api/v1/stores'))['stores'] as List)
      PosStore.from(s as Map<String, dynamic>),
  ];

  Future<PosStore> createStore(String name) async => PosStore.from(
    (await client.post('/api/v1/stores', {'name': name}))['store']
        as Map<String, dynamic>,
  );

  /// The check-in: `{ token, record, stale }`.
  Future<({String? token, bool stale})> plan(String storeId) async {
    final r = await client.get('/api/v1/stores/${_id(storeId)}/plan');
    return (token: r['token'] as String?, stale: r['stale'] == true);
  }

  Future<List<CloudPlan>> plans(String storeId) async => [
    for (final p
        in (await client.get('/api/v1/stores/${_id(storeId)}/plans'))['plans']
            as List)
      CloudPlan.from(p as Map<String, dynamic>),
  ];

  Future<CloudQuote> quote(
    String storeId, {
    required String planId,
    required String cycle,
    required int periods,
    String? code,
  }) async => CloudQuote.from(
    (await client.post('/api/v1/stores/${_id(storeId)}/quote', {
          'planId': planId,
          'cycle': cycle,
          'periods': periods,
          'code': code,
        }))['quote']
        as Map<String, dynamic>,
  );

  /// Whish: `url` is the payment page. Cash: `url` is null and Cave approves it.
  Future<({CloudPayment payment, Uri? url})> checkout(
    String storeId, {
    required String planId,
    required String cycle,
    required int periods,
    required String method,
    required String key,
    required String fingerprint,
    String? code,
  }) async {
    final r = await client.post('/api/v1/stores/${_id(storeId)}/checkout', {
      'planId': planId,
      'cycle': cycle,
      'periods': periods,
      'code': code,
      'method': method,
      'key': key,
      'expectedFingerprint': fingerprint,
    });
    final url = r['url'];
    return (
      payment: CloudPayment.from(r['payment'] as Map<String, dynamic>),
      url: url is String ? Uri.parse(url) : null,
    );
  }

  Future<CloudPayment> payment(
    String storeId,
    String paymentId,
  ) async => CloudPayment.from(
    (await client.get(
          '/api/v1/stores/${_id(storeId)}/payments/${Uri.encodeComponent(paymentId)}',
        ))['payment']
        as Map<String, dynamic>,
  );

  /// Payments of this store, newest first.
  Future<List<CloudPayment>> payments(String storeId) async {
    final b = await client.get('/api/v1/stores/${_id(storeId)}/billing');
    return [
      for (final p in (b['payments'] as List? ?? const []))
        CloudPayment.from(p as Map<String, dynamic>),
    ];
  }
}
