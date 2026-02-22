import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/services/update_service.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/shortcuts/shortcut_keys.dart';
import 'package:cave_pos/core/services/app_info_service.dart';
import 'package:cave_pos/app/router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:window_manager/window_manager.dart';
import 'dart:io';

/// Persistent side navigation for the main app shell.
class AppSidebar extends ConsumerStatefulWidget {
  const AppSidebar({super.key, required this.currentRoute});
  final String currentRoute;

  @override
  ConsumerState<AppSidebar> createState() => _AppSidebarState();
}

class _AppSidebarState extends ConsumerState<AppSidebar> with WindowListener {
  bool _isFullscreen = false;
  bool _collapsedManually = false;
  String _appVersion = 'v-';

  bool get _canUseWindowManager =>
      Platform.isWindows || Platform.isLinux || Platform.isMacOS;

  @override
  void initState() {
    super.initState();
    _loadVersion();
    if (_canUseWindowManager) {
      windowManager.addListener(this);
      _syncFullscreenState();
    }
  }

  Future<void> _loadVersion() async {
    final value = await AppInfoService.versionLabel();
    if (!mounted) return;
    setState(() => _appVersion = value);
  }

  @override
  void dispose() {
    if (_canUseWindowManager) {
      windowManager.removeListener(this);
    }
    super.dispose();
  }

  Future<void> _syncFullscreenState() async {
    if (!_canUseWindowManager) return;
    final value = await windowManager.isFullScreen();
    if (mounted) {
      setState(() => _isFullscreen = value);
    }
  }

  @override
  void onWindowEnterFullScreen() {
    if (mounted) {
      setState(() => _isFullscreen = true);
    }
  }

  @override
  void onWindowLeaveFullScreen() {
    if (mounted) {
      setState(() => _isFullscreen = false);
    }
  }

  Future<void> _toggleFullscreen() async {
    if (!_canUseWindowManager) return;
    final isFull = await windowManager.isFullScreen();
    await windowManager.setFullScreen(!isFull);
    if (mounted) {
      setState(() => _isFullscreen = !isFull);
    }
  }

  Future<void> _toggleThemeMode() async {
    final current = ref.read(themeModeProvider);
    final next = current == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    ref.read(themeModeProvider.notifier).state = next;
    final modeStr = next == ThemeMode.dark ? 'dark' : 'light';
    await ref.read(preferencesServiceProvider).setString('theme_mode', modeStr);
  }

  Future<void> _pickPosDisplayCurrency(AppLocalizations t) async {
    final currencies = await ref.read(currencyListProvider.future);
    final shop = await ref.read(shopProfileProvider.future);
    final selectedRaw = await ref.read(posDisplayCurrencyProvider.future);
    final selected = selectedRaw ?? shop.baseCurrency;

    if (!mounted) return;

    final next = await showDialog<String?>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Text(t.tr('chooseCurrency')),
            content: SizedBox(
              width: 360,
              child: ListView(
                shrinkWrap: true,
                children: [
                  ListTile(
                    leading: const Icon(Icons.home_work_outlined),
                    title: Text(t.tr('useBaseCurrency')),
                    subtitle: Text(shop.baseCurrency),
                    selected: selected == shop.baseCurrency,
                    onTap: () => Navigator.pop(ctx, shop.baseCurrency),
                  ),
                  ...currencies.map(
                    (currency) => ListTile(
                      leading: CircleAvatar(child: Text(currency.symbol)),
                      title: Text('${currency.code} — ${currency.name}'),
                      subtitle: Text(
                        '${t.tr('rateToBaseLabel')}: ${currency.rateToBase}',
                      ),
                      selected: selected == currency.code,
                      onTap: () => Navigator.pop(ctx, currency.code),
                    ),
                  ),
                ],
              ),
            ),
          ),
    );

    if (next == null) return;
    final valueToStore = next == shop.baseCurrency ? '' : next;
    await ref
        .read(preferencesServiceProvider)
        .setString('pos_display_currency', valueToStore);
    ref.invalidate(posDisplayCurrencyProvider);
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.parse(url);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _showCompanyInfoDialog(
    BuildContext context,
    AppLocalizations t,
  ) async {
    await showDialog(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.asset(
                    'assets/images/cave_logo.png',
                    width: 28,
                    height: 28,
                    errorBuilder: (_, __, ___) => const Icon(Icons.info),
                  ),
                ),
                const SizedBox(width: 8),
                Text(t.tr('companyInfo')),
              ],
            ),
            content: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.tr('brandDisplay'),
                    style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _InfoRow(
                    icon: Icons.language,
                    label: t.tr('website'),
                    value: 'https://www.cave.technology',
                    onTap: () => _openUrl('https://www.cave.technology'),
                  ),
                  _InfoRow(
                    icon: Icons.email,
                    label: t.tr('email'),
                    value: 'info@cave.technology',
                    onTap: () => _openUrl('mailto:info@cave.technology'),
                  ),
                  _InfoRow(
                    icon: Icons.phone,
                    label: t.tr('phone'),
                    value: '+96181804403',
                    forceLtr: true,
                    onTap: () => _openUrl('tel:+96181804403'),
                  ),
                  _InfoRow(
                    icon: Icons.chat,
                    label: t.tr('whatsapp'),
                    value: '+96181804403',
                    forceLtr: true,
                    onTap: () => _openUrl('https://wa.me/96181804403'),
                  ),
                  _InfoRow(
                    icon: Icons.alternate_email,
                    label: t.tr('socialMediaHandles'),
                    value: '@cavetechnology',
                    forceLtr: true,
                  ),
                  _InfoRow(
                    icon: Icons.business,
                    label: t.tr('linkedin'),
                    value: '@cavetechnology',
                    forceLtr: true,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed:
                            () => _openUrl('https://www.cave.technology/terms'),
                        icon: const Icon(Icons.gavel, size: 16),
                        label: Text(t.tr('terms')),
                      ),
                      OutlinedButton.icon(
                        onPressed:
                            () =>
                                _openUrl('https://www.cave.technology/privacy'),
                        icon: const Icon(Icons.privacy_tip, size: 16),
                        label: Text(t.tr('privacy')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${t.tr('appVersion')}: $_appVersion',
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            actions: [
              TextButton.icon(
                onPressed: () async {
                  await Clipboard.setData(
                    const ClipboardData(
                      text:
                          'https://www.cave.technology\ninfo@cave.technology\n+96181804403\n@cavetechnology',
                    ),
                  );
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(
                      ctx,
                    ).showSnackBar(SnackBar(content: Text(t.tr('copied'))));
                  }
                },
                icon: const Icon(Icons.copy, size: 16),
                label: Text(t.tr('copy')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(t.tr('close')),
              ),
            ],
          ),
    );
  }

  Widget _logoWidget(String? path, {double size = 40}) {
    bool canReadFile(String? filePath) {
      if (filePath == null || filePath.isEmpty) return false;
      try {
        final file = File(filePath);
        if (!file.existsSync()) return false;
        final handle = file.openSync(mode: FileMode.read);
        handle.closeSync();
        return true;
      } catch (_) {
        return false;
      }
    }

    if (path == null || path.isEmpty) {
      return Image.asset(
        'assets/images/cave_logo.png',
        width: size,
        height: size,
        fit: BoxFit.contain,
      );
    }
    if (path.startsWith('assets/')) {
      return Image.asset(path, width: size, height: size, fit: BoxFit.contain);
    }
    if (!canReadFile(path)) {
      return Image.asset(
        'assets/images/cave_logo.png',
        width: size,
        height: size,
        fit: BoxFit.contain,
      );
    }
    return Image.file(
      File(path),
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder:
          (_, __, ___) => Image.asset(
            'assets/images/cave_logo.png',
            width: size,
            height: size,
            fit: BoxFit.contain,
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final shopAsync = ref.watch(shopProfileProvider);
    final cs = Theme.of(context).colorScheme;
    final t = AppLocalizations.of(context);
    final appBrandName = t.isRtl ? 'كهف' : 'Cave';

    String roleLabel(String? role) {
      switch (role) {
        case 'owner':
          return t.tr('adminRole');
        case 'manager':
          return t.tr('shopAdminRole');
        case 'cashier':
          return t.tr('cashier');
        default:
          return role ?? '';
      }
    }

    final shopName = shopAsync.maybeWhen(
      data: (shop) => shop.name,
      orElse: () => t.isRtl ? 'المتجر' : 'Shop',
    );

    final shopLogoPath = shopAsync.maybeWhen(
      data: (shop) => shop.logoPath,
      orElse: () => null,
    );

    final wideScreen = MediaQuery.of(context).size.width > 1100;
    final isExtended = wideScreen && !_collapsedManually;
    final topLogoSize = isExtended ? 88.0 : 68.0;
    final bottomLogoSize = isExtended ? 30.0 : 24.0;
    final topFontSize = isExtended ? 24.0 : 18.0;
    final bottomFontSize = isExtended ? 11.0 : 10.0;

    return NavigationRail(
      extended: isExtended,
      backgroundColor: cs.surfaceContainerHighest,
      selectedIconTheme: IconThemeData(color: cs.primary),
      unselectedIconTheme: IconThemeData(color: cs.onSurfaceVariant),
      selectedLabelTextStyle: TextStyle(
        color: cs.primary,
        fontWeight: FontWeight.w700,
      ),
      unselectedLabelTextStyle: TextStyle(color: cs.onSurfaceVariant),
      selectedIndex: _indexForRoute(widget.currentRoute),
      onDestinationSelected: (i) => _navigate(context, i),
      leading: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Collapse/expand toggle at very top ──
          if (wideScreen)
            Align(
              alignment:
                  t.isRtl ? Alignment.centerLeft : Alignment.centerRight,
              child: Tooltip(
                message: _collapsedManually
                    ? t.tr('expandDrawer')
                    : t.tr('collapseDrawer'),
                child: IconButton(
                  icon: Icon(
                    _collapsedManually ? Icons.menu : Icons.menu_open,
                    size: 20,
                  ),
                  onPressed: () => setState(
                    () => _collapsedManually = !_collapsedManually,
                  ),
                ),
              ),
            ),
          // ── Shop logo + name ────────────────────
          Padding(
            padding: EdgeInsets.only(
              top: wideScreen ? 4 : 12,
              bottom: 12,
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => _showCompanyInfoDialog(context, t),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: _logoWidget(shopLogoPath, size: topLogoSize),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    width: isExtended ? 220 : 150,
                    child: Text(
                      shopName,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 2,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: cs.primary,
                        fontSize: topFontSize,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      trailing: Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // ── Quick-action icon column ────────────
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      Tooltip(
                        message: t.tr('keyboardShortcuts'),
                        child: IconButton(
                          icon: const Icon(Icons.keyboard, size: 18),
                          onPressed: () => showShortcutsDialog(context, t.tr),
                        ),
                      ),
                      Tooltip(
                        message: t.tr('chooseCurrency'),
                        child: IconButton(
                          icon: const Icon(Icons.currency_exchange, size: 18),
                          onPressed: () => _pickPosDisplayCurrency(t),
                        ),
                      ),
                      Tooltip(
                        message: t.tr('toggleFullscreen'),
                        child: IconButton(
                          icon: Icon(
                            _isFullscreen
                                ? Icons.fullscreen_exit
                                : Icons.fullscreen,
                            size: 18,
                          ),
                          onPressed: _toggleFullscreen,
                        ),
                      ),
                      Tooltip(
                        message: t.tr('appearance'),
                        child: IconButton(
                          icon: Icon(
                            ref.watch(themeModeProvider) == ThemeMode.dark
                                ? Icons.dark_mode
                                : Icons.light_mode,
                            size: 18,
                          ),
                          onPressed: _toggleThemeMode,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // ── User info + logout ──────────────────
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 10,
                  ),
                  child: Column(
                    children: [
                      Text(
                        user?.displayName ?? '',
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: cs.onSurface),
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (user != null)
                        Text(
                          roleLabel(user.role),
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: cs.onSurfaceVariant),
                        ),
                      TextButton.icon(
                        icon: const Icon(Icons.logout, size: 16),
                        label: Text(t.tr('logout')),
                        onPressed: () {
                          ref.read(currentUserProvider.notifier).state = null;
                          Navigator.of(
                            context,
                          ).pushReplacementNamed(Routes.login);
                        },
                      ),
                    ],
                  ),
                ),
              ),

              // ── Cave brand footer ───────────────────
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => _showCompanyInfoDialog(context, t),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  child: Column(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: _logoWidget(
                          'assets/images/cave_logo.png',
                          size: bottomLogoSize,
                        ),
                      ),
                      const SizedBox(height: 4),
                      SizedBox(
                        width: isExtended ? 140 : 90,
                        child: Text(
                          appBrandName,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: cs.primary,
                            fontSize: bottomFontSize,
                          ),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        _appVersion,
                        style: TextStyle(fontSize: 10, color: cs.outline),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      destinations: [
        NavigationRailDestination(
          icon: const Icon(Icons.dashboard),
          label: Text(t.tr('navDashboard')),
        ),
        NavigationRailDestination(
          icon: const Icon(Icons.point_of_sale),
          label: Text(t.tr('navPos')),
        ),
        NavigationRailDestination(
          icon: const Icon(Icons.inventory_2),
          label: Text(t.tr('navProducts')),
        ),
        NavigationRailDestination(
          icon: const Icon(Icons.category),
          label: Text(t.tr('navCategories')),
        ),
        NavigationRailDestination(
          icon: const Icon(Icons.people),
          label: Text(t.tr('navCustomers')),
        ),
        NavigationRailDestination(
          icon: const Icon(Icons.receipt_long),
          label: Text(t.tr('navSales')),
        ),
        NavigationRailDestination(
          icon: const Icon(Icons.money_off),
          label: Text(t.tr('navDues')),
        ),
        NavigationRailDestination(
          icon: const Icon(Icons.analytics),
          label: Text(t.tr('navAnalytics')),
        ),
        NavigationRailDestination(
          icon: const Icon(Icons.menu_book),
          label: Text(t.tr('navGuide')),
        ),
        NavigationRailDestination(
          icon: const Icon(Icons.settings),
          label: Text(t.tr('navSettings')),
        ),
      ],
    );
  }

  int _indexForRoute(String route) {
    switch (route) {
      case Routes.dashboard:
        return 0;
      case Routes.pos:
        return 1;
      case Routes.products:
        return 2;
      case Routes.categories:
        return 3;
      case Routes.customers:
        return 4;
      case Routes.saleHistory:
        return 5;
      case Routes.dues:
        return 6;
      case Routes.analytics:
        return 7;
      case Routes.featuresGuide:
        return 8;
      case Routes.settings:
        return 9;
      default:
        return 0;
    }
  }

  void _navigate(BuildContext context, int index) {
    final routes = [
      Routes.dashboard,
      Routes.pos,
      Routes.products,
      Routes.categories,
      Routes.customers,
      Routes.saleHistory,
      Routes.dues,
      Routes.analytics,
      Routes.featuresGuide,
      Routes.settings,
    ];
    if (index < routes.length && routes[index] != widget.currentRoute) {
      Navigator.of(context).pushReplacementNamed(routes[index]);
    }
  }
}

/// Wraps a page body with the sidebar, global keyboard shortcuts,
/// and the silent update notification banner.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.currentRoute, required this.body});
  final String currentRoute;
  final Widget body;

  void _handleShortcut(BuildContext context, String route) {
    if (route != currentRoute) {
      Navigator.of(context).pushReplacementNamed(route);
    }
  }

  Future<void> _toggleFullscreen() async {
    if (!(Platform.isWindows || Platform.isLinux || Platform.isMacOS)) return;
    final isFull = await windowManager.isFullScreen();
    await windowManager.setFullScreen(!isFull);
  }

  Widget _buildUpdateBanner(
    BuildContext context,
    WidgetRef ref,
    UpdateCheckResult result,
    AppLocalizations t,
  ) {
    final isRequired = result.status == UpdateCheckStatus.updateRequired;
    final cs = Theme.of(context).colorScheme;
    final bannerColor =
        isRequired ? cs.errorContainer : cs.secondaryContainer;
    final onBannerColor =
        isRequired ? cs.onErrorContainer : cs.onSecondaryContainer;

    return Material(
      color: bannerColor,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Icon(
              isRequired
                  ? Icons.warning_amber_rounded
                  : Icons.system_update_alt,
              color: onBannerColor,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    isRequired
                        ? t.tr('updateRequired')
                        : t.tr('updateAvailable'),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: onBannerColor,
                      fontSize: 13,
                    ),
                  ),
                  if ((result.latestVersion ?? '').isNotEmpty)
                    Text(
                      '${t.tr('latestVersion')}: ${result.latestVersion}',
                      style: TextStyle(
                        fontSize: 12,
                        color: onBannerColor.withValues(alpha: 0.75),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            // "Skip this version" only for optional updates
            if (!isRequired)
              TextButton(
                style: TextButton.styleFrom(foregroundColor: onBannerColor),
                onPressed: () async {
                  if ((result.latestVersion ?? '').isNotEmpty) {
                    await ref
                        .read(preferencesServiceProvider)
                        .setString(
                          'skipped_update_version',
                          result.latestVersion!,
                        );
                  }
                  ref
                      .read(updateBannerDismissedProvider.notifier)
                      .state = true;
                },
                child: Text(t.tr('updateSkipVersion')),
              ),
            if (!isRequired)
              TextButton(
                style: TextButton.styleFrom(foregroundColor: onBannerColor),
                onPressed: () =>
                    ref
                        .read(updateBannerDismissedProvider.notifier)
                        .state = true,
                child: Text(t.tr('updateRemindLater')),
              ),
            const SizedBox(width: 4),
            FilledButton.icon(
              icon: const Icon(Icons.download, size: 16),
              label: Text(t.tr('downloadUpdate')),
              style: FilledButton.styleFrom(
                backgroundColor: isRequired ? cs.error : cs.primary,
                foregroundColor: isRequired ? cs.onError : cs.onPrimary,
              ),
              onPressed: () async {
                if ((result.downloadUrl ?? '').isNotEmpty) {
                  await launchUrl(
                    Uri.parse(result.downloadUrl!),
                    mode: LaunchMode.externalApplication,
                  );
                }
                if (!isRequired) {
                  ref
                      .read(updateBannerDismissedProvider.notifier)
                      .state = true;
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final updateAsync = ref.watch(silentUpdateCheckProvider);
    final bannerDismissed = ref.watch(updateBannerDismissedProvider);
    final updateResult = updateAsync.valueOrNull;
    final showBanner = updateResult != null && !bannerDismissed;

    return Scaffold(
      body: Column(
        children: [
          if (showBanner)
            _buildUpdateBanner(context, ref, updateResult, t),
          Expanded(
            child: CallbackShortcuts(
              bindings: {
                PosShortcutKeys.dashboard:
                    () => _handleShortcut(context, Routes.dashboard),
                PosShortcutKeys.newSale:
                    () => _handleShortcut(context, Routes.pos),
                PosShortcutKeys.products:
                    () => _handleShortcut(context, Routes.products),
                PosShortcutKeys.customers:
                    () => _handleShortcut(context, Routes.customers),
                PosShortcutKeys.saleHistory:
                    () => _handleShortcut(context, Routes.saleHistory),
                PosShortcutKeys.categories:
                    () => _handleShortcut(context, Routes.categories),
                PosShortcutKeys.analytics:
                    () => _handleShortcut(context, Routes.analytics),
                PosShortcutKeys.dues:
                    () => _handleShortcut(context, Routes.dues),
                PosShortcutKeys.settings:
                    () => _handleShortcut(context, Routes.settings),
                PosShortcutKeys.fullscreen: _toggleFullscreen,
                PosShortcutKeys.shortcutsHelp:
                    () => showShortcutsDialog(context, t.tr),
              },
              child: Focus(
                autofocus: true,
                child: HeroMode(
                  enabled: false,
                  child: Row(
                    children: [
                      AppSidebar(currentRoute: currentRoute),
                      const VerticalDivider(width: 1, thickness: 1),
                      Expanded(child: body),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.forceLtr = false,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool forceLtr;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, size: 18),
      title: Text(label, style: Theme.of(context).textTheme.labelMedium),
      subtitle: Directionality(
        textDirection:
            forceLtr ? TextDirection.ltr : Directionality.of(context),
        child: Text(value),
      ),
      trailing:
          onTap == null
              ? null
              : IconButton(
                icon: const Icon(Icons.open_in_new, size: 16),
                onPressed: onTap,
              ),
      onTap: onTap,
    );
  }
}
