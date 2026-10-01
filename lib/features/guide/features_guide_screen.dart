import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cave_pos/app/router.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/services/support_contact.dart';
import 'package:cave_pos/features/shared/app_shell.dart';
import 'package:cave_pos/features/shared/responsive_page_header.dart';

class FeaturesGuideScreen extends ConsumerWidget {
  const FeaturesGuideScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final sections = _sections(t);
    final support =
        ref.watch(supportContactProvider).valueOrNull ?? SupportContact.defaults;

    return AppShell(
      currentRoute: Routes.featuresGuide,
      body: Column(
        children: [
          ResponsivePageHeader(
            title: t.tr('featuresGuide'),
            actions: [
              // A specific problem's fix, shared as one link a customer can
              // be sent - see docs/shared-data-contract.md's Help Articles
              // section. This guide screen stays fully offline; the link
              // out is the only part that needs the internet.
              OutlinedButton.icon(
                onPressed:
                    () => launchUrl(
                      Uri.https('shops.cave.technology', '/help', {
                        'lang': t.locale.languageCode,
                      }),
                      mode: LaunchMode.externalApplication,
                    ),
                icon: const Icon(Icons.open_in_new, size: 16),
                label: Text(t.tr('onlineHelpCenter')),
              ),
              // Cave's support (WhatsApp when set, else email) - the
              // number admins set online, remembered for offline use.
              FilledButton.icon(
                onPressed:
                    () => launchUrl(
                      support.whatsappUri() ?? support.mailtoUri(),
                      mode: LaunchMode.externalApplication,
                    ),
                icon: const Icon(Icons.support_agent, size: 16),
                label: Text(t.tr('supportContactUs')),
              ),
            ],
          ),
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
        title: t.tr('guideQuickAddTitle'),
        benefit: t.tr('guideQuickAddBenefit'),
        steps: [
          t.tr('guideQuickAddStep1'),
          t.tr('guideQuickAddStep2'),
          t.tr('guideQuickAddStep3'),
        ],
      ),
      _GuideSection(
        title: t.tr('guideTablesTitle'),
        benefit: t.tr('guideTablesBenefit'),
        steps: [
          t.tr('guideTablesStep1'),
          t.tr('guideTablesStep2'),
          t.tr('guideTablesStep3'),
          t.tr('guideTablesStep4'),
        ],
      ),
      _GuideSection(
        title: t.tr('guideLoyaltyTitle'),
        benefit: t.tr('guideLoyaltyBenefit'),
        steps: [
          t.tr('guideLoyaltyStep1'),
          t.tr('guideLoyaltyStep2'),
          t.tr('guideLoyaltyStep3'),
        ],
      ),
      _GuideSection(
        title: t.tr('guideProfitTitle'),
        benefit: t.tr('guideProfitBenefit'),
        steps: [
          t.tr('guideProfitStep1'),
          t.tr('guideProfitStep2'),
          t.tr('guideProfitStep3'),
        ],
      ),
      _GuideSection(
        title: t.tr('guideBranchesTitle'),
        benefit: t.tr('guideBranchesBenefit'),
        steps: [
          t.tr('guideBranchesStep1'),
          t.tr('guideBranchesStep2'),
          t.tr('guideBranchesStep3'),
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
