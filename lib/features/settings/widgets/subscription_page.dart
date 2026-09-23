import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:cave_pos/app/router.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/core/utils/currency_utils.dart';
import 'cloud_sync_page.dart';
import 'license_tab.dart';
import 'settings_shared.dart';

/// Everything the owner pays Cave for, in one place:
/// - the POS license, tied to the owner's Cave account (works on any
///   computer they sign in on, with or without a linked shop);
/// - the online store plan, tied to the linked shop (the same subscription
///   mobile and web show, renewable here through Whish);
/// - one payment history covering both.
/// The two are kept as separate records because they're separate products;
/// this page only brings them together so nothing needs another app.
class SubscriptionPage extends ConsumerWidget {
  const SubscriptionPage({super.key, this.showLicense = true});

  /// The license section reads the real database; widget tests turn it off.
  final bool showLicense;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final email = ref.watch(cloudSyncLinkedEmailProvider).valueOrNull;
    final signedIn = email != null && email.isNotEmpty;

    return SingleChildScrollView(
      padding: kSettingsPagePadding,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!signedIn)
                const SignInFirstCard()
              else ...[
                _Section(
                  icon: Icons.point_of_sale,
                  title: t.tr('subPosLicenseTitle'),
                  subtitle: t.tr('subPosLicenseBody'),
                  child:
                      showLicense
                          ? const LicenseTab(embedded: true)
                          : const SizedBox.shrink(),
                ),
                const SizedBox(height: 16),
                const _StoreSubscriptionSection(),
                const SizedBox(height: 16),
                const _PaymentHistorySection(),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.child,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, color: theme.colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(subtitle, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

/// Online-store plan for the linked shop: status, expiry, and renewing or
/// changing plan with Whish from inside the app.
class _StoreSubscriptionSection extends ConsumerStatefulWidget {
  const _StoreSubscriptionSection();

  @override
  ConsumerState<_StoreSubscriptionSection> createState() =>
      _StoreSubscriptionSectionState();
}

class _StoreSubscriptionSectionState
    extends ConsumerState<_StoreSubscriptionSection> {
  Future<StoreSubscription?>? _future;
  String? _loadedFor;

  void _load(String shopId) {
    _loadedFor = shopId;
    _future = ref.read(cloudSyncServiceProvider).fetchStoreSubscription(shopId);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final shopId = ref.watch(cloudSyncLinkedShopIdProvider).valueOrNull;
    final shopName = ref.watch(cloudSyncLinkedShopNameProvider).valueOrNull;
    final linked = shopId != null && shopId.isNotEmpty;
    if (linked && _loadedFor != shopId) _load(shopId);

    return _Section(
      icon: Icons.storefront_outlined,
      title: t.tr('subStoreTitle'),
      subtitle:
          linked
              ? t.tr('subStoreBodyLinked').replaceAll('{shop}', shopName ?? '')
              : t.tr('subStoreBodyNotLinked'),
      trailing:
          linked
              ? IconButton(
                tooltip: t.tr('refresh'),
                icon: const Icon(Icons.refresh),
                onPressed: () => setState(() => _load(shopId)),
              )
              : null,
      child:
          !linked
              ? Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.cloud_outlined),
                  label: Text(t.tr('subConnectShop')),
                  onPressed:
                      () => Navigator.of(context).pushReplacementNamed(
                        Routes.settings,
                        arguments: 'cloudSync',
                      ),
                ),
              )
              : FutureBuilder<StoreSubscription?>(
                future: _future,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const LinearProgressIndicator();
                  }
                  if (snap.hasError) {
                    return Text(t.tr('subNeedsInternet'));
                  }
                  final sub = snap.data;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _StatusLine(sub: sub),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        icon: const Icon(Icons.payment),
                        label: Text(
                          t.tr(
                            sub == null ? 'subChoosePlan' : 'subRenewOrChange',
                          ),
                        ),
                        onPressed: () async {
                          final paid = await showDialog<bool>(
                            context: context,
                            builder: (_) => _StorePlanDialog(shopId: shopId),
                          );
                          if (paid == true && mounted) {
                            setState(() => _load(shopId));
                          }
                        },
                      ),
                    ],
                  );
                },
              ),
    );
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.sub});
  final StoreSubscription? sub;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    if (sub == null) return Text(t.tr('subStoreNone'));
    final active = sub!.isActive;
    final end = sub!.endDate;
    return Wrap(
      spacing: 10,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          sub!.planName,
          style: Theme.of(
            context,
          ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        Chip(
          visualDensity: VisualDensity.compact,
          label: Text(t.tr(active ? 'subActive' : 'subInactive')),
          backgroundColor:
              active ? Colors.green.withValues(alpha: 0.15) : cs.errorContainer,
        ),
        if (end != null)
          Text(
            t
                .tr(active ? 'subValidUntil' : 'subEndedOn')
                .replaceAll('{date}', formatDateTime(end.toIso8601String())),
          ),
      ],
    );
  }
}

/// Pick a store plan, pay with Whish in the browser, and wait here until
/// the payment is confirmed - the same backend mobile and web use.
class _StorePlanDialog extends ConsumerStatefulWidget {
  const _StorePlanDialog({required this.shopId});
  final String shopId;

  @override
  ConsumerState<_StorePlanDialog> createState() => _StorePlanDialogState();
}

class _StorePlanDialogState extends ConsumerState<_StorePlanDialog> {
  late final Future<List<PosPlanOption>> _plans = ref
      .read(cloudSyncServiceProvider)
      .fetchStorePlans(widget.shopId);
  PosPlanOption? _selected;
  bool _busy = false;
  String? _externalId;
  String? _error;
  Timer? _poll;

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _pay() async {
    final plan = _selected;
    if (plan == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final payment = await ref
          .read(cloudSyncServiceProvider)
          .createStorePlanPayment(
            shopId: widget.shopId,
            planId: plan.id,
            description: plan.name,
          );
      await launchUrl(
        Uri.parse(payment.collectUrl),
        mode: LaunchMode.externalApplication,
      );
      if (!mounted) return;
      setState(() => _externalId = payment.externalId);
      // Whish is an external browser page with no callback into this app;
      // the server activates the plan on its own. Check every 5s for up to
      // 5 minutes, and offer a manual check as well.
      var attempts = 0;
      _poll = Timer.periodic(const Duration(seconds: 5), (timer) async {
        attempts++;
        final done = await _check(silent: true);
        if (done || attempts >= 60) timer.cancel();
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e'.replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Returns true once the payment is settled (paid or failed).
  Future<bool> _check({bool silent = false}) async {
    final id = _externalId;
    if (id == null) return false;
    try {
      final status = await ref
          .read(cloudSyncServiceProvider)
          .verifyStorePlanPayment(id);
      if (!mounted) return true;
      if (status == 'paid') {
        _poll?.cancel();
        ref.invalidate(accountPaymentsProvider);
        Navigator.of(context).pop(true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).tr('subPaidActivated')),
            backgroundColor: Colors.green,
          ),
        );
        return true;
      }
      if (status != 'pending') {
        setState(
          () => _error = AppLocalizations.of(context).tr('subPaymentFailed'),
        );
        return true;
      }
      if (!silent) {
        setState(
          () => _error = AppLocalizations.of(context).tr('subStillPending'),
        );
      }
    } catch (e) {
      if (!silent && mounted) {
        setState(() => _error = '$e'.replaceFirst('Exception: ', ''));
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final waiting = _externalId != null;
    return AlertDialog(
      title: Text(t.tr('subStoreTitle')),
      content: SizedBox(
        width: 420,
        child:
            waiting
                ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const LinearProgressIndicator(),
                    const SizedBox(height: 12),
                    Text(t.tr('subWaitingForPayment')),
                    if (_error != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                  ],
                )
                : FutureBuilder<List<PosPlanOption>>(
                  future: _plans,
                  builder: (context, snap) {
                    if (snap.connectionState != ConnectionState.done) {
                      return const SizedBox(
                        height: 80,
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    if (snap.hasError) return Text(t.tr('subNeedsInternet'));
                    final plans = snap.data ?? const [];
                    if (plans.isEmpty) return Text(t.tr('subNoPlans'));
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        RadioGroup<String>(
                          groupValue: _selected?.id,
                          onChanged:
                              (id) => setState(
                                () =>
                                    _selected = plans.firstWhere(
                                      (p) => p.id == id,
                                    ),
                              ),
                          child: Column(
                            children: [
                              for (final p in plans)
                                RadioListTile<String>(
                                  value: p.id,
                                  title: Text(p.name),
                                  subtitle: Text(
                                    '${formatMoney(p.price, null, code: p.currency)} / '
                                    '${t.tr(p.billingCycle == 'yearly' ? 'subPerYear' : 'subPerMonth')}',
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (_error != null)
                          Text(
                            _error!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                      ],
                    );
                  },
                ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(t.tr(waiting ? 'close' : 'cancel')),
        ),
        if (waiting)
          FilledButton(
            onPressed: () => _check(),
            child: Text(t.tr('subCheckNow')),
          )
        else
          FilledButton.icon(
            icon:
                _busy
                    ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                    : const Icon(Icons.open_in_new),
            label: Text(t.tr('subPayWithWhish')),
            onPressed: _selected == null || _busy ? null : _pay,
          ),
      ],
    );
  }
}

/// One history of every payment to Cave - POS license and online store.
class _PaymentHistorySection extends ConsumerWidget {
  const _PaymentHistorySection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final payments = ref.watch(accountPaymentsProvider);
    return _Section(
      icon: Icons.receipt_long_outlined,
      title: t.tr('subPaymentsTitle'),
      subtitle: t.tr('subPaymentsBody'),
      trailing: IconButton(
        tooltip: t.tr('refresh'),
        icon: const Icon(Icons.refresh),
        onPressed: () => ref.invalidate(accountPaymentsProvider),
      ),
      child: payments.when(
        loading: () => const LinearProgressIndicator(),
        error: (_, __) => Text(t.tr('subNeedsInternet')),
        data: (list) {
          if (list.isEmpty) return Text(t.tr('subNoPayments'));
          return Column(
            children: [
              for (final p in list)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    p.forPosLicense
                        ? Icons.point_of_sale
                        : Icons.storefront_outlined,
                  ),
                  title: Text(
                    p.description?.isNotEmpty == true
                        ? p.description!
                        : t.tr(
                          p.forPosLicense ? 'subPosLicenseTitle' : 'subStoreTitle',
                        ),
                  ),
                  subtitle: Text(
                    [
                      t.tr(
                        p.forPosLicense ? 'subPosLicenseTitle' : 'subStoreTitle',
                      ),
                      if (p.createdAt != null)
                        formatDateTime(p.createdAt!.toIso8601String()),
                    ].join('  •  '),
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        formatMoney(p.amount, null, code: p.currency),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        t.tr('paymentStatus_${p.status}'),
                        style: TextStyle(
                          fontSize: 12,
                          color:
                              p.status == 'paid'
                                  ? Colors.green.shade700
                                  : p.status == 'pending'
                                  ? Colors.orange.shade800
                                  : Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
