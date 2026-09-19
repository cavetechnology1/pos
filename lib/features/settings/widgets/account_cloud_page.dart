import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/services/product_service.dart';
import 'package:cave_pos/features/settings/account_cloud_state.dart';
import 'account_tab.dart';
import 'cloud_sync_tab.dart';
import 'license_tab.dart';
import 'settings_shared.dart';

/// One place for everything account-related: whether this device is working
/// offline, signed in, licensed, or syncing - and the three steps to get
/// there. Replaces the separate Account / Cloud Sync / POS License tabs,
/// which all edit the same single identity and read as unrelated pages.
class AccountCloudPage extends ConsumerStatefulWidget {
  const AccountCloudPage({super.key, this.autoExpand = true});

  /// Open the first unfinished step on load. Turned off in widget tests
  /// because the step bodies hit the real database.
  final bool autoExpand;

  @override
  ConsumerState<AccountCloudPage> createState() => _AccountCloudPageState();
}

class _AccountCloudPageState extends ConsumerState<AccountCloudPage> {
  int? _expanded;
  bool _initialExpandDone = false;

  bool _isSyncing = false;
  int _syncStep = 0;
  int _syncTotal = 10;

  Future<void> _syncNow(AppLocalizations t) async {
    setState(() {
      _isSyncing = true;
      _syncStep = 0;
    });
    final result = await ref
        .read(cloudSyncServiceProvider)
        .fullSync(
          onStepProgress: (current, total, _) {
            if (mounted) {
              setState(() {
                _syncStep = current;
                _syncTotal = total;
              });
            }
          },
        );
    if (!mounted) return;
    setState(() => _isSyncing = false);

    ProductService.invalidateGlobalCache();
    ref.invalidate(cloudSyncSyncStatusProvider);
    ref.invalidate(cloudSyncPendingCountProvider);
    ref.invalidate(productListProvider);
    ref.invalidate(customerListProvider);
    ref.invalidate(currencyListProvider);
    ref.invalidate(categoryListProvider);
    ref.invalidate(brandListProvider);
    ref.invalidate(orderListProvider);
    ref.invalidate(shopProfileProvider);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.success
              ? t.tr('cloudSyncFullSyncDone')
              : '${t.tr('cloudSyncError')}: ${result.error}',
        ),
        backgroundColor:
            result.success ? Colors.green : Theme.of(context).colorScheme.error,
      ),
    );
  }

  void _toggle(int index) =>
      setState(() => _expanded = _expanded == index ? null : index);

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);

    final email = ref.watch(cloudSyncLinkedEmailProvider).valueOrNull;
    final shopId = ref.watch(cloudSyncLinkedShopIdProvider).valueOrNull;
    final shopName = ref.watch(cloudSyncLinkedShopNameProvider).valueOrNull;
    final posSync =
        ref.watch(cloudSyncPosSyncEnabledProvider).valueOrNull ?? true;
    final online = ref.watch(isOnlineProvider).valueOrNull ?? true;
    final pending = ref.watch(cloudSyncPendingCountProvider).valueOrNull ?? 0;
    final status = ref.watch(cloudSyncSyncStatusProvider).valueOrNull;
    final licenseAsync = ref.watch(posLicenseProvider);
    final license = licenseAsync.valueOrNull;

    final signedIn = email != null && email.isNotEmpty;
    final shopLinked = shopId != null && shopId.isNotEmpty;
    final steps = computeAccountSteps(
      signedIn: signedIn,
      hasLicense: license != null,
      shopLinked: shopLinked,
    );

    // Open the first unfinished step once the data that decides it is in.
    if (widget.autoExpand &&
        !_initialExpandDone &&
        !ref.watch(cloudSyncLinkedEmailProvider).isLoading &&
        !licenseAsync.isLoading) {
      _initialExpandDone = true;
      _expanded = firstCurrentStep(steps);
    }

    // Moving on automatically when a step just got completed. Only a change
    // between two loaded values counts - the first load (loading -> value) is
    // not the owner finishing a step.
    ref.listen(cloudSyncLinkedEmailProvider, (prev, next) {
      if (prev == null || !prev.hasValue || !next.hasValue) return;
      final wasIn = (prev.value ?? '').isNotEmpty;
      final nowIn = (next.value ?? '').isNotEmpty;
      if (!wasIn && nowIn && mounted) {
        setState(() => _expanded = license == null ? 1 : 2);
      }
    });
    ref.listen(posLicenseProvider, (prev, next) {
      if (prev == null || !prev.hasValue || !next.hasValue) return;
      if (prev.value == null && next.value != null && mounted) {
        setState(() => _expanded = shopLinked ? null : 2);
      }
    });

    final kind = computeSyncCardKind(
      signedIn: signedIn,
      shopLinked: shopLinked,
      posSyncEnabled: posSync,
      online: online,
      pendingCount: pending,
    );

    String twoDigits(int n) => n.toString().padLeft(2, '0');
    String dateOf(DateTime d) =>
        '${d.year}-${twoDigits(d.month)}-${twoDigits(d.day)}';

    return SingleChildScrollView(
      padding: kSettingsPagePadding,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                t.tr('accountCloudIntro'),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              SyncStatusCard(
                kind: kind,
                email: email,
                shopName: shopName,
                pendingCount: pending,
                lastSync: latestSync(status),
                isSyncing: _isSyncing,
                syncStep: _syncStep,
                syncTotal: _syncTotal,
                onSyncNow: () => _syncNow(t),
              ),
              const SizedBox(height: 20),
              AccountStepCard(
                number: 1,
                title: t.tr('stepSignIn'),
                summary: signedIn ? email : t.tr('stepNotSignedIn'),
                state: steps.signIn,
                expanded: _expanded == 0,
                onToggle: () => _toggle(0),
                body: const AccountTab(embedded: true),
              ),
              const SizedBox(height: 10),
              AccountStepCard(
                number: 2,
                title: t.tr('stepSubscription'),
                summary:
                    steps.subscription == AccountStepState.locked
                        ? t.tr('stepNeedsSignIn')
                        : license != null
                        ? t
                            .tr('stepSubscriptionActive')
                            .replaceAll('{plan}', license.planName)
                            .replaceAll('{date}', dateOf(license.expiresAt))
                        : t.tr('stepSubscriptionNone'),
                state: steps.subscription,
                expanded: _expanded == 1,
                onToggle: () => _toggle(1),
                body: const LicenseTab(embedded: true),
              ),
              const SizedBox(height: 10),
              AccountStepCard(
                number: 3,
                title: t.tr('stepCloud'),
                summary:
                    steps.cloud == AccountStepState.locked
                        ? t.tr('stepNeedsSignIn')
                        : shopLinked
                        ? t
                            .tr('stepCloudConnected')
                            .replaceAll('{shop}', shopName ?? '')
                        : t.tr('stepCloudNone'),
                state: steps.cloud,
                expanded: _expanded == 2,
                onToggle: () => _toggle(2),
                body: const CloudSyncTab(embedded: true),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The plain-language "am I safe / synced?" card at the top.
class SyncStatusCard extends StatelessWidget {
  const SyncStatusCard({
    super.key,
    required this.kind,
    required this.email,
    required this.shopName,
    required this.pendingCount,
    required this.lastSync,
    required this.isSyncing,
    required this.syncStep,
    required this.syncTotal,
    required this.onSyncNow,
  });

  final SyncCardKind kind;
  final String? email;
  final String? shopName;
  final int pendingCount;
  final DateTime? lastSync;
  final bool isSyncing;
  final int syncStep;
  final int syncTotal;
  final VoidCallback onSyncNow;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;

    late final IconData icon;
    late final Color accent;
    late final String title;
    late final String body;

    switch (kind) {
      case SyncCardKind.offlineMode:
        icon = Icons.cloud_off_outlined;
        accent = cs.outline;
        title = t.tr('syncCardOfflineTitle');
        body = t.tr('syncCardOfflineBody');
      case SyncCardKind.signedInNoShop:
        icon = Icons.person_outline;
        accent = cs.primary;
        title = t
            .tr('syncCardSignedInTitle')
            .replaceAll('{email}', email ?? '');
        body = t.tr('syncCardSignedInBody');
      case SyncCardKind.planLacksSync:
        icon = Icons.lock_outline;
        accent = cs.error;
        title = t.tr('syncCardPlanTitle');
        body = t.tr('syncCardPlanBody');
      case SyncCardKind.noInternet:
        icon = Icons.wifi_off;
        accent = Colors.orange.shade800;
        title = t.tr('syncCardNoInternetTitle');
        body =
            pendingCount > 0
                ? t
                    .tr('syncCardNoInternetBody')
                    .replaceAll('{n}', '$pendingCount')
                : t.tr('syncCardNoInternetNothing');
      case SyncCardKind.uploading:
        icon = Icons.cloud_upload_outlined;
        accent = cs.primary;
        title = t
            .tr('syncCardUploadingTitle')
            .replaceAll('{n}', '$pendingCount');
        body = t.tr('syncCardUploadingBody');
      case SyncCardKind.synced:
        icon = Icons.cloud_done_outlined;
        accent = Colors.green.shade700;
        title = t.tr('syncCardSyncedTitle');
        body = t
            .tr('syncCardSyncedBody')
            .replaceAll('{shop}', shopName ?? '')
            .replaceAll('{when}', formatSyncAgo(t, lastSync, DateTime.now()));
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: accent, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(body, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              if (canSyncNow(kind) && !isSyncing) ...[
                const SizedBox(width: 12),
                FilledButton.icon(
                  onPressed: onSyncNow,
                  icon: const Icon(Icons.sync, size: 18),
                  label: Text(t.tr('syncNow')),
                ),
              ],
            ],
          ),
          if (isSyncing) ...[
            const SizedBox(height: 12),
            LinearProgressIndicator(
              value: syncTotal > 0 ? syncStep / syncTotal : null,
            ),
            const SizedBox(height: 4),
            Text(
              t
                  .tr('syncingProgress')
                  .replaceAll('{step}', '$syncStep')
                  .replaceAll('{total}', '$syncTotal'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

/// One numbered step. Its body (an existing settings page, embedded) is only
/// built while open, so it always loads fresh state and closed steps cost
/// nothing.
class AccountStepCard extends StatelessWidget {
  const AccountStepCard({
    super.key,
    required this.number,
    required this.title,
    required this.summary,
    required this.state,
    required this.expanded,
    required this.onToggle,
    required this.body,
  });

  final int number;
  final String title;
  final String? summary;
  final AccountStepState state;
  final bool expanded;
  final VoidCallback onToggle;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final locked = state == AccountStepState.locked;

    final Widget marker;
    switch (state) {
      case AccountStepState.done:
        marker = CircleAvatar(
          radius: 15,
          backgroundColor: Colors.green.shade600,
          child: const Icon(Icons.check, size: 18, color: Colors.white),
        );
      case AccountStepState.current:
        marker = CircleAvatar(
          radius: 15,
          backgroundColor: cs.primary,
          child: Text(
            '$number',
            style: TextStyle(color: cs.onPrimary, fontWeight: FontWeight.bold),
          ),
        );
      case AccountStepState.todo:
        marker = CircleAvatar(
          radius: 15,
          backgroundColor: Colors.transparent,
          foregroundColor: cs.onSurfaceVariant,
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: cs.outline),
            ),
            alignment: Alignment.center,
            child: Text('$number'),
          ),
        );
      case AccountStepState.locked:
        marker = CircleAvatar(
          radius: 15,
          backgroundColor: cs.surfaceContainerHighest,
          child: Icon(Icons.lock_outline, size: 16, color: cs.outline),
        );
    }

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color:
              state == AccountStepState.current
                  ? cs.primary.withValues(alpha: 0.6)
                  : cs.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: locked ? null : onToggle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  marker,
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: Theme.of(
                            context,
                          ).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: locked ? cs.outline : null,
                          ),
                        ),
                        if (summary != null)
                          Text(
                            summary!,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: cs.onSurfaceVariant),
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                  if (!locked)
                    Icon(
                      expanded ? Icons.expand_less : Icons.expand_more,
                      color: cs.onSurfaceVariant,
                    ),
                ],
              ),
            ),
          ),
          if (expanded && !locked)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: body,
            ),
        ],
      ),
    );
  }
}
