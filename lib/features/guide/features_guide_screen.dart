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
    final sections = t.isRtl ? _arabicSections() : _englishSections();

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
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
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
                          style: Theme.of(context)
                              .textTheme
                              .labelLarge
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

  List<_GuideSection> _englishSections() {
    return const [
      _GuideSection(
        title: 'Fast Sales Screen',
        benefit:
            'Use scanner + keyboard shortcuts for fast cashier operation with low-latency product lookup.',
        steps: [
          'Open POS from sidebar.',
          'Scan barcode or search by name/SKU/barcode.',
          'Use F2 (search), F4 (discount), F8 (checkout), Esc (cancel sale).',
        ],
      ),
      _GuideSection(
        title: 'Shift Management (Optional) & Reconciliation',
        benefit:
            'Optional control layer for cashier accountability: when enabled it enforces shifts, tracks expected vs actual cash, and helps detect differences at day close.',
        steps: [
          'Enable Shift feature from Settings → Appearance when your operation needs shift control.',
          'Open shift before first sale and enter opening cash.',
          'Close shift at day end and enter actual counted cash.',
          'Review difference and keep printed shift report.',
        ],
      ),
      _GuideSection(
        title: 'Receipt & Shift Report Printing',
        benefit:
            'Thermal-first printing with PDF/image fallback when printer is unavailable.',
        steps: [
          'Complete sale to print receipt.',
          'Close shift to print Z-report.',
          'If fallback appears, use Preview/Open PDF/Open Folder actions.',
        ],
      ),
      _GuideSection(
        title: 'Backup & Restore',
        benefit:
            'Automatic daily backup protects data; manual backup/restore is available in settings.',
        steps: [
          'Go to Settings → Backup & Restore.',
          'Use Create Backup Now for manual backup.',
          'Use Restore/Import to recover when needed.',
        ],
      ),
      _GuideSection(
        title: 'Products, Customers, Dues',
        benefit:
            'Manage products with stock, manage customers, and settle due payments safely.',
        steps: [
          'Manage items in Products/Categories screens.',
          'Select customer during checkout when needed.',
          'Use Dues screen to record partial/full due payments.',
        ],
      ),
    ];
  }

  List<_GuideSection> _arabicSections() {
    return const [
      _GuideSection(
        title: 'شاشة بيع سريعة',
        benefit:
            'تشغيل سريع للكاشير باستخدام الماسح والاختصارات مع بحث فوري عن المنتجات.',
        steps: [
          'افتح نقطة البيع من الشريط الجانبي.',
          'امسح الباركود أو ابحث بالاسم/الرمز.',
          'استخدم F2 للبحث، F4 للخصم، F8 للدفع، Esc لإلغاء البيع.',
        ],
      ),
      _GuideSection(
        title: 'إدارة الورديات (اختياري) ومطابقة الصندوق',
        benefit:
            'طبقة تحكم اختيارية لمحاسبة الكاشير: عند التفعيل تفرض الوردية وتطابق الرصيد المتوقع مع الفعلي وتكشف الفروقات بنهاية اليوم.',
        steps: [
          'فعّل ميزة الوردية من الإعدادات ← المظهر عندما تحتاج تشغيل بنظام الورديات.',
          'افتح وردية قبل أول عملية بيع وأدخل رصيد البداية.',
          'أغلق الوردية في نهاية اليوم وأدخل الرصيد الفعلي.',
          'راجع الفرق واحتفظ بتقرير الوردية المطبوع.',
        ],
      ),
      _GuideSection(
        title: 'طباعة الإيصالات وتقارير الوردية',
        benefit:
            'الطباعة الحرارية أولاً مع بديل PDF/صورة عند عدم توفر الطابعة.',
        steps: [
          'أتمم البيع لطباعة الإيصال.',
          'أغلق الوردية لطباعة تقرير Z.',
          'عند ظهور البديل استخدم المعاينة أو فتح PDF أو فتح المجلد.',
        ],
      ),
      _GuideSection(
        title: 'النسخ الاحتياطي والاستعادة',
        benefit:
            'نسخة احتياطية تلقائية يومية مع إمكانية النسخ اليدوي والاستعادة من الإعدادات.',
        steps: [
          'اذهب إلى الإعدادات ← النسخ الاحتياطي والاستعادة.',
          'استخدم إنشاء نسخة احتياطية الآن للنسخ اليدوي.',
          'استخدم الاستعادة/الاستيراد عند الحاجة.',
        ],
      ),
      _GuideSection(
        title: 'المنتجات والعملاء والمستحقات',
        benefit:
            'إدارة المنتجات والمخزون والعملاء وتحصيل المستحقات بشكل منظم.',
        steps: [
          'أدر المنتجات والفئات من شاشات المنتجات والفئات.',
          'اختر العميل أثناء البيع عند الحاجة.',
          'استخدم شاشة المستحقات لتسجيل الدفعات الجزئية أو الكاملة.',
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
