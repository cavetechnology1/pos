import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cave_pos/app/router.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/features/auth/user_management_screen.dart';
import 'package:cave_pos/features/shared/app_shell.dart';
import 'package:cave_pos/features/shared/responsive_page_header.dart';
import 'widgets/account_cloud_page.dart';
import 'widgets/appearance_tab.dart';
import 'widgets/backup_tab.dart';
import 'widgets/branding_tab.dart';
import 'widgets/currency_tab.dart';
import 'widgets/font_settings_tab.dart';
import 'widgets/hardware_tab.dart';
import 'widgets/language_tab.dart';
import 'widgets/others_tab.dart';
import 'widgets/receipt_customization_tab.dart';

/// Ids other screens can pass as the route argument to open a specific page
/// (e.g. the sync status bar opens [SettingsPages.accountCloud]).
abstract final class SettingsPages {
  static const accountCloud = 'accountCloud';
  static const branding = 'branding';
  static const currencies = 'currencies';
  static const users = 'users';
  static const receipt = 'receipt';
  static const hardware = 'hardware';
  static const language = 'language';
  static const appearance = 'appearance';
  static const fonts = 'fonts';
  static const backup = 'backup';
  static const others = 'others';
}

class _PageDef {
  const _PageDef(this.id, this.labelKey, this.icon, this.build);
  final String id;
  final String labelKey;
  final IconData icon;
  final Widget Function() build;
}

class _GroupDef {
  const _GroupDef(this.labelKey, this.pages);
  final String? labelKey;
  final List<_PageDef> pages;
}

final _groups = <_GroupDef>[
  _GroupDef(null, [
    _PageDef(
      SettingsPages.accountCloud,
      'accountAndCloud',
      Icons.cloud_outlined,
      () => const AccountCloudPage(),
    ),
  ]),
  _GroupDef('settingsGroupShop', [
    _PageDef(
      SettingsPages.branding,
      'shopBranding',
      Icons.storefront_outlined,
      () => const BrandingTab(),
    ),
    _PageDef(
      SettingsPages.currencies,
      'currencies',
      Icons.attach_money,
      () => const CurrencyTab(),
    ),
    _PageDef(
      SettingsPages.users,
      'usersAndRoles',
      Icons.group_outlined,
      () => const UserManagementScreen(),
    ),
  ]),
  _GroupDef('settingsGroupReceiptsDevices', [
    _PageDef(
      SettingsPages.receipt,
      'receiptCustomization',
      Icons.receipt_long_outlined,
      () => const ReceiptCustomizationTab(),
    ),
    _PageDef(
      SettingsPages.hardware,
      'hardwareSetup',
      Icons.print_outlined,
      () => const HardwareTab(),
    ),
  ]),
  _GroupDef('settingsGroupLook', [
    _PageDef(
      SettingsPages.language,
      'language',
      Icons.language,
      () => const LanguageTab(),
    ),
    _PageDef(
      SettingsPages.appearance,
      'appearance',
      Icons.palette_outlined,
      () => const AppearanceTab(),
    ),
    _PageDef(
      SettingsPages.fonts,
      'fontSettings',
      Icons.text_fields,
      () => const FontSettingsTab(),
    ),
  ]),
  _GroupDef('settingsGroupData', [
    _PageDef(
      SettingsPages.backup,
      'backupRestore',
      Icons.backup_outlined,
      () => const BackupTab(),
    ),
    _PageDef(
      SettingsPages.others,
      'others',
      Icons.tune,
      () => const OthersTab(),
    ),
  ]),
];

final _allPages = [for (final g in _groups) ...g.pages];

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key, this.initialPage});

  final String? initialPage;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late String _selected;

  @override
  void initState() {
    super.initState();
    _selected =
        _allPages.any((p) => p.id == widget.initialPage)
            ? widget.initialPage!
            : SettingsPages.accountCloud;
  }

  static const double _sidebarWidth = 236;
  static const double _wideBreakpoint = 820;

  Widget _sidebar(BuildContext context, AppLocalizations t, int pendingCount) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: _sidebarWidth,
      decoration: BoxDecoration(
        border: Border(
          right: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.6)),
        ),
      ),
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        children: [
          for (final group in _groups) ...[
            if (group.labelKey != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 16, 12, 6),
                child: Text(
                  t.tr(group.labelKey!).toUpperCase(),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: cs.onSurfaceVariant,
                    letterSpacing: 0.8,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            for (final page in group.pages)
              ListTile(
                dense: true,
                selected: page.id == _selected,
                selectedTileColor: cs.primaryContainer.withValues(alpha: 0.5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                leading: Icon(page.icon, size: 20),
                title: Text(t.tr(page.labelKey)),
                trailing:
                    page.id == SettingsPages.accountCloud && pendingCount > 0
                        ? Badge(
                          label: Text('$pendingCount'),
                          backgroundColor: cs.error,
                        )
                        : null,
                onTap: () => setState(() => _selected = page.id),
              ),
          ],
        ],
      ),
    );
  }

  Widget _compactPicker(AppLocalizations t) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: DropdownButtonFormField<String>(
        initialValue: _selected,
        isExpanded: true,
        decoration: const InputDecoration(
          isDense: true,
          border: OutlineInputBorder(),
        ),
        items: [
          for (final page in _allPages)
            DropdownMenuItem(
              value: page.id,
              child: Row(
                children: [
                  Icon(page.icon, size: 18),
                  const SizedBox(width: 10),
                  Text(t.tr(page.labelKey)),
                ],
              ),
            ),
        ],
        onChanged: (v) {
          if (v != null) setState(() => _selected = v);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final pendingCount = ref.watch(cloudSyncPendingCountProvider).value ?? 0;
    final page = _allPages.firstWhere((p) => p.id == _selected);
    final content = KeyedSubtree(key: ValueKey(page.id), child: page.build());

    return AppShell(
      currentRoute: Routes.settings,
      body: Column(
        children: [
          ResponsivePageHeader(title: t.tr('settings')),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth >= _wideBreakpoint) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _sidebar(context, t, pendingCount),
                      Expanded(child: content),
                    ],
                  );
                }
                return Column(
                  children: [_compactPicker(t), Expanded(child: content)],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
