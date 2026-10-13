import 'package:flutter_test/flutter_test.dart';
import 'package:cave_pos/core/constants/feature_catalog.dart';
void main() {
  test('all paid feature labels and descriptions are complete in both languages', () {
    expect(featureCatalog.length, 28);
    for(final feature in featureCatalog.values) {
      expect(feature.label('en'), isNot(feature.id));
      expect(feature.label('ar'), isNot(feature.id));
      expect(feature.description('en'), isNotEmpty);
      expect(feature.description('ar'), isNotEmpty);
      for(final dependency in feature.dependencies) {expect(featureCatalog.containsKey(dependency), isTrue);}
    }
    expect(featureLabel('BRANCHES','en'),'Multiple branches');
    expect(featureLabel('SALES_FUNNEL','en'),'Sales funnel analytics');
    expect(featureLabel('CUSTOM_UNKNOWN_CODE','en'),'Legacy feature');
    expect(featureCatalog['MULTI_EMPLOYEE']!.derived,isTrue);
  });
}
