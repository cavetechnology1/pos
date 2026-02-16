import 'package:flutter/material.dart';
import 'package:pos_desktop/app/router.dart';
import 'package:pos_desktop/core/l10n/app_localizations.dart';
import 'package:pos_desktop/features/shared/app_shell.dart';
import 'package:pos_desktop/features/shared/responsive_page_header.dart';

class FeaturesGuideScreen extends StatelessWidget {
  const FeaturesGuideScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final sections = _sections(t);

    return AppShell(
      currentRoute: Routes.featuresGuide,
      body: Column(
        children: [
          ResponsivePageHeader(title: t.tr('featuresGuide')),
          const SizedBox(height: 8),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              itemCount: sections.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, i) {
                final section = sections[i];
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          section.title,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          section.benefit,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          t.tr('howToUse'),
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        ...section.steps.map(
                          (step) => Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text('• $step'),
                          ),
                        ),
                      ],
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

  List<_GuideSection> _sections(AppLocalizations t) {
    return [
      _GuideSection(
        title: t.tr('guideFastSalesTitle'),
        benefit: t.tr('guideFastSalesBenefit'),
        steps: [
          t.tr('guideFastSalesStep1'),
          t.tr('guideFastSalesStep2'),
          t.tr('guideFastSalesStep3'),
        ],
      ),
      _GuideSection(
        title: t.tr('guideShiftTitle'),
        benefit: t.tr('guideShiftBenefit'),
        steps: [
          t.tr('guideShiftStep1'),
          t.tr('guideShiftStep2'),
          t.tr('guideShiftStep3'),
          t.tr('guideShiftStep4'),
        ],
      ),
      _GuideSection(
        title: t.tr('guidePrintTitle'),
        benefit: t.tr('guidePrintBenefit'),
        steps: [
          t.tr('guidePrintStep1'),
          t.tr('guidePrintStep2'),
          t.tr('guidePrintStep3'),
        ],
      ),
      _GuideSection(
        title: t.tr('guideBackupTitle'),
        benefit: t.tr('guideBackupBenefit'),
        steps: [
          t.tr('guideBackupStep1'),
          t.tr('guideBackupStep2'),
          t.tr('guideBackupStep3'),
        ],
      ),
      _GuideSection(
        title: t.tr('guideProductsTitle'),
        benefit: t.tr('guideProductsBenefit'),
        steps: [
          t.tr('guideProductsStep1'),
          t.tr('guideProductsStep2'),
          t.tr('guideProductsStep3'),
        ],
      ),
    ];
  }
}

class _GuideSection {
  const _GuideSection({
    required this.title,
    required this.benefit,
    required this.steps,
  });

  final String title;
  final String benefit;
  final List<String> steps;
}
