import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cave_pos/app/router.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/features/auth/user_management_screen.dart';
import 'package:cave_pos/features/shared/app_shell.dart';
import 'package:cave_pos/features/shared/responsive_page_header.dart';
import 'widgets/branding_tab.dart';
import 'widgets/currency_tab.dart';
import 'widgets/backup_tab.dart';
import 'widgets/language_tab.dart';
import 'widgets/appearance_tab.dart';
import 'widgets/font_settings_tab.dart';
import 'widgets/receipt_customization_tab.dart';
import 'widgets/others_tab.dart';
import 'widgets/hardware_tab.dart';
import 'widgets/cloud_sync_tab.dart';
import 'widgets/license_tab.dart';
import 'widgets/account_tab.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 13, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final pendingCount = ref.watch(cloudSyncPendingCountProvider).value ?? 0;

    return AppShell(
      currentRoute: Routes.settings,
      body: Column(
        children: [
          ResponsivePageHeader(title: t.tr('settings')),
          TabBar(
            controller: _tabCtrl,
            isScrollable: true,
            tabs: [
              Tab(text: t.tr('shopBranding')),
              Tab(text: t.tr('currencies')),
              Tab(text: t.tr('usersAndRoles')),
              Tab(text: t.tr('backupRestore')),
              Tab(text: t.tr('language')),
              Tab(text: t.tr('appearance')),
              Tab(text: t.tr('fontSettings')),
              Tab(text: t.tr('receiptCustomization')),
              Tab(text: t.tr('others')),
              Tab(text: t.tr('hardwareSetup')),
              Tab(text: t.tr('account')),
              Tab(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(t.tr('cloudSync')),
                    if (pendingCount > 0) ...[
                      const SizedBox(width: 6),
                      Badge(
                        label: Text('$pendingCount'),
                        backgroundColor: Theme.of(context).colorScheme.error,
                      ),
                    ],
                  ],
                ),
              ),
              Tab(text: t.tr('posLicense')),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabCtrl,
              children: const [
                BrandingTab(),
                CurrencyTab(),
                UserManagementScreen(),
                BackupTab(),
                LanguageTab(),
                AppearanceTab(),
                FontSettingsTab(),
                ReceiptCustomizationTab(),
                OthersTab(),
                HardwareTab(),
                AccountTab(),
                CloudSyncTab(),
                LicenseTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
