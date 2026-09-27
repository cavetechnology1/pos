import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:cave_pos/app/router.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/models/discount_code.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/core/utils/currency_utils.dart';
import 'cloud_sync_page.dart';
import 'settings_shared.dart';

/// Settings > Subscription: the shop's one subscription. Everything paid
/// is a feature of it - this app (DESKTOP_POS), sync (DESKTOP_SYNC), the
/// online store - the same subscription and payments mobile and web show.
/// Needs the internet; offline it shows what the saved license allows.
class SubscriptionPage extends ConsumerWidget {
  const SubscriptionPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final email = ref.watch(cloudSyncLinkedEmailProvider).valueOrNull;
    final shopId = ref.watch(cloudSyncLinkedShopIdProvider).valueOrNull;
    final online = ref.watch(isOnlineProvider).valueOrNull ?? true;
    final signedIn = email != null && email.isNotEmpty;
    final linked = shopId != null && shopId.isNotEmpty;

    return SingleChildScrollView(
      padding: kSettingsPagePadding,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _LicenseSummary(),
              const SizedBox(height: 16),
              if (!signedIn)
                const SignInFirstCard()
              else if (!linked)
                _Pointer(
                  text: t.tr('subChooseShopFirst'),
                  button: t.tr('accountOpenShop'),
                  page: 'shop',
                )
              else if (!online)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(t.tr('subNeedsInternet')),
                  ),
                )
              else ...[
                _ShopPlanSection(shopId: shopId),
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

class _Pointer extends StatelessWidget {
  const _Pointer({required this.text, required this.button, required this.page});
  final String text;
  final String button;
  final String page;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text),
          const SizedBox(height: 12),
          FilledButton(
            onPressed:
                () => Navigator.of(
                  context,
                ).pushReplacementNamed(Routes.settings, arguments: page),
            child: Text(button),
          ),
        ],
      ),
    ),
  );
}

/// What this computer is allowed right now, from the saved, signed license
/// - works fully offline.
class _LicenseSummary extends ConsumerWidget {
  const _LicenseSummary();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final status = ref.watch(licenseStatusProvider).valueOrNull;
    final license = status?.license;
    final cs = Theme.of(context).colorScheme;
    String limit(String key) {
      final v = (license?.limits ?? const {})[key];
      return v == null ? t.tr('subUnlimited') : '$v';
    }

    final syncIncluded =
        license != null &&
        (license.hasFeature('DESKTOP_SYNC') || license.hasFeature('POS'));

    return Card(
      color: cs.primaryContainer.withValues(alpha: 0.35),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              license == null
                  ? t.tr('subFreeTier')
                  : t
                      .tr('subLicenseLine')
                      .replaceAll('{plan}', license.planName)
                      .replaceAll(
                        '{date}',
                        formatDateTime(license.expiresAt.toIso8601String()),
                      ),
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              license == null
                  ? t.tr('subFreeTierBody')
                  : '${t.tr('products')}: ${limit('products')}   •   '
                      '${t.tr('customers')}: ${limit('customers')}   •   '
                      '${t.tr('cloudSync')}: ${t.tr(syncIncluded ? 'subIncluded' : 'subNotIncluded')}',
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.icon,
    required this.title,
    required this.child,
    this.trailing,
  });

  final IconData icon;
  final String title;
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
                  child: Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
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

String featureLabel(AppLocalizations t, String key) {
  final label = t.tr('feature_$key');
  return label == 'feature_$key' ? key : label;
}

/// The shop's plan: status, what it includes, and renew or change with
/// Whish from inside the app.
class _ShopPlanSection extends ConsumerStatefulWidget {
  const _ShopPlanSection({required this.shopId});
  final String shopId;

  @override
  ConsumerState<_ShopPlanSection> createState() => _ShopPlanSectionState();
}

class _ShopPlanSectionState extends ConsumerState<_ShopPlanSection> {
  late Future<ShopSubscription?> _future = _load();

  Future<ShopSubscription?> _load() =>
      ref.read(cloudSyncServiceProvider).fetchShopSubscription(widget.shopId);

  Future<void> _refresh() async {
    setState(() => _future = _load());
    await ref.read(cloudSyncServiceProvider).refreshShopLicense();
    ref.invalidate(posLicenseProvider);
    ref.invalidate(licenseStatusProvider);
    ref.invalidate(cloudSyncPosSyncEnabledProvider);
    ref.invalidate(cloudSyncEnabledProvider);
    ref.invalidate(shopPaymentsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    return _Section(
      icon: Icons.workspace_premium_outlined,
      title: t.tr('subShopPlanTitle'),
      trailing: IconButton(
        tooltip: t.tr('refresh'),
        icon: const Icon(Icons.refresh),
        onPressed: _refresh,
      ),
      child: FutureBuilder<ShopSubscription?>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const LinearProgressIndicator();
          }
          if (snap.hasError) return Text(t.tr('subNeedsInternet'));
          final sub = snap.data;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (sub == null)
                Text(t.tr('subNoPlan'))
              else ...[
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      sub.planName,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text(
                        t.tr(sub.isActive ? 'subActive' : 'subInactive'),
                      ),
                      backgroundColor:
                          sub.isActive
                              ? Colors.green.withValues(alpha: 0.15)
                              : cs.errorContainer,
                    ),
                    if (sub.endDate != null)
                      Text(
                        t
                            .tr(sub.isActive ? 'subValidUntil' : 'subEndedOn')
                            .replaceAll(
                              '{date}',
                              formatDateTime(sub.endDate!.toIso8601String()),
                            ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final f in sub.features)
                      Chip(
                        visualDensity: VisualDensity.compact,
                        label: Text(featureLabel(t, f)),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              FilledButton.icon(
                icon: const Icon(Icons.payment),
                label: Text(
                  t.tr(sub == null ? 'subChoosePlan' : 'subRenewOrChange'),
                ),
                onPressed: () async {
                  final paid = await showDialog<bool>(
                    context: context,
                    builder: (_) => _PlanDialog(shopId: widget.shopId),
                  );
                  if (paid == true && mounted) await _refresh();
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Pick a plan, optionally apply a discount code, pay with Whish in the
/// browser, and wait here until the payment is confirmed.
class _PlanDialog extends ConsumerStatefulWidget {
  const _PlanDialog({required this.shopId});
  final String shopId;

  @override
  ConsumerState<_PlanDialog> createState() => _PlanDialogState();
}

class _PlanDialogState extends ConsumerState<_PlanDialog> {
  late final Future<List<ShopPlanOption>> _plans = ref
      .read(cloudSyncServiceProvider)
      .fetchShopPlans(widget.shopId);
  final _codeCtrl = TextEditingController();
  ShopPlanOption? _selected;
  DiscountCode? _discount;
  bool _busy = false;
  String? _externalId;
  String? _error;
  Timer? _poll;

  @override
  void dispose() {
    _poll?.cancel();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _applyCode() async {
    final t = AppLocalizations.of(context);
    final code = _codeCtrl.text.trim();
    if (code.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await ref
        .read(cloudSyncServiceProvider)
        .fetchGlobalDiscountCode(code);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r.code != null && r.code!.isValid()) {
        _discount = r.code;
      } else {
        _discount = null;
        _error = r.error ?? t.tr('discountCodeInvalid');
      }
    });
  }

  String _message(Object e) {
    final t = AppLocalizations.of(context);
    final msg = '$e'.replaceFirst('Exception: ', '');
    if (msg.contains('PENDING_PAYMENT')) return t.tr('subPendingBlocks');
    return msg;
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
          .createShopPlanPayment(
            shopId: widget.shopId,
            planId: plan.id,
            description: plan.name,
            discountCodeId: _discount?.id,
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
      if (mounted) setState(() => _error = _message(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Returns true once the payment is settled (paid or failed).
  Future<bool> _check({bool silent = false}) async {
    final id = _externalId;
    if (id == null) return false;
    final t = AppLocalizations.of(context);
    try {
      final status = await ref
          .read(cloudSyncServiceProvider)
          .verifyShopPlanPayment(id);
      if (!mounted) return true;
      if (status == 'paid') {
        _poll?.cancel();
        Navigator.of(context).pop(true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(t.tr('subPaidActivated')),
            backgroundColor: Colors.green,
          ),
        );
        return true;
      }
      if (status != 'pending') {
        setState(() => _error = t.tr('subPaymentFailed'));
        return true;
      }
      if (!silent) setState(() => _error = t.tr('subStillPending'));
    } catch (e) {
      if (!silent && mounted) setState(() => _error = _message(e));
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final waiting = _externalId != null;
    final errorText =
        _error == null
            ? null
            : Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            );
    return AlertDialog(
      title: Text(t.tr('subShopPlanTitle')),
      content: SizedBox(
        width: 480,
        child:
            waiting
                ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const LinearProgressIndicator(),
                    const SizedBox(height: 12),
                    Text(t.tr('subWaitingForPayment')),
                    if (errorText != null) ...[
                      const SizedBox(height: 8),
                      errorText,
                    ],
                  ],
                )
                : FutureBuilder<List<ShopPlanOption>>(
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
                    final isAr =
                        Localizations.localeOf(context).languageCode == 'ar';
                    return SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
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
                                    title: Text(
                                      isAr && (p.nameAr?.isNotEmpty ?? false)
                                          ? p.nameAr!
                                          : p.name,
                                    ),
                                    subtitle: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${formatMoney(p.price, null, code: p.currency)} / '
                                          '${t.tr(p.billingCycle == 'yearly' ? 'subPerYear' : 'subPerMonth')}',
                                        ),
                                        if (p.features.isNotEmpty)
                                          Text(
                                            p.features
                                                .map((f) => featureLabel(t, f))
                                                .join(' • '),
                                            style:
                                                Theme.of(
                                                  context,
                                                ).textTheme.bodySmall,
                                          ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _codeCtrl,
                                  textDirection: TextDirection.ltr,
                                  decoration: InputDecoration(
                                    labelText: t.tr('discountCode'),
                                    isDense: true,
                                    suffixIcon:
                                        _discount == null
                                            ? null
                                            : const Icon(
                                              Icons.check_circle,
                                              color: Colors.green,
                                            ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton(
                                onPressed: _busy ? null : _applyCode,
                                child: Text(t.tr('apply')),
                              ),
                            ],
                          ),
                          if (_discount != null && _selected != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                '${t.tr('discount')}: ${formatMoney(-_discount!.calculateDiscount(_selected!.price).toDouble(), null, code: _selected!.currency)}',
                              ),
                            ),
                          if (errorText != null) ...[
                            const SizedBox(height: 8),
                            errorText,
                          ],
                        ],
                      ),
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

/// The shop's payment history - the same records mobile and web show.
class _PaymentHistorySection extends ConsumerWidget {
  const _PaymentHistorySection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final payments = ref.watch(shopPaymentsProvider);
    String methodLabel(String method) {
      final label = t.tr('paymentMethod_$method');
      return label == 'paymentMethod_$method' ? method : label;
    }

    return _Section(
      icon: Icons.receipt_long_outlined,
      title: t.tr('subPaymentsTitle'),
      trailing: IconButton(
        tooltip: t.tr('refresh'),
        icon: const Icon(Icons.refresh),
        onPressed: () => ref.invalidate(shopPaymentsProvider),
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
                  leading: const Icon(Icons.receipt_outlined),
                  title: Text(
                    p.description?.isNotEmpty == true
                        ? p.description!
                        : t.tr('subShopPlanTitle'),
                  ),
                  subtitle: Text(
                    [
                      methodLabel(p.method),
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
