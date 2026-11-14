import 'package:flutter_test/flutter_test.dart';
import 'package:cave_pos/core/utils/catalog_pricing.dart';

void main() {
  test(
    'selected shop default is required; arbitrary markers grant no authority',
    () {
      for (final base in [null, '', 'usd', ' USD', 123]) {
        expect(() => requireCatalogBaseCurrency(base), throwsStateError);
      }
      expect(requireCatalogBaseCurrency('JOD'), 'JOD');
      expect(catalogCurrencyCompatible({'price': 0}, ''), isFalse);
      expect(catalogCurrencyCompatible({'price': 0}, 'JOD'), isTrue);
      expect(
        catalogCurrencyCompatible({
          'currency': 'LBP',
          'pricingProtocol': 'shop-default-v1',
        }, 'USD'),
        isFalse,
      );
    },
  );
  test(
    'outgoing catalog fields strip reserved metadata without changing amounts/history or input',
    () {
      final source = <String, dynamic>{
        'pricingProtocol': 'shop-default-v1',
        'currency': 'JOD',
        'price': 0,
        'costPrice': 1.2345,
        'variations': [
          {'price': 2.3456, 'currency': 'JOD'},
        ],
      };
      final result = inheritedCatalogFields(source);
      expect(result.containsKey('pricingProtocol'), isFalse);
      expect(result.containsKey('currency'), isFalse);
      expect(result['price'], 0);
      expect(result['costPrice'], 1.2345);
      expect((result['variations'] as List).first['price'], 2.3456);
      expect(source['pricingProtocol'], 'shop-default-v1');
      expect((source['variations'] as List).first['currency'], 'JOD');
    },
  );
}
