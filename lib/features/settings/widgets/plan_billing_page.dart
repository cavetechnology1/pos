import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:cave_pos/core/accounts/cave_accounts_client.dart';
import 'package:cave_pos/core/cloud/plan_record.dart';
import 'package:cave_pos/core/cloud/pos_backend_client.dart';
import 'package:cave_pos/core/cloud/pos_cloud_api.dart';
import 'package:cave_pos/core/cloud/pos_cloud_providers.dart';
import 'package:cave_pos/core/cloud/pos_online.dart';
import 'package:cave_pos/core/cloud/pos_plan_service.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'settings_shared.dart';

/// Settings → Plan & billing: sign in with Cave, link this till to a store,
/// see the store's plan and pay for one. Everything here is optional; the till
/// keeps selling offline whatever happens on this page.
class PlanBillingPage extends ConsumerStatefulWidget {
  const PlanBillingPage({super.key});
  @override
  ConsumerState<PlanBillingPage> createState() => _PlanBillingPageState();
}

class _PlanBillingPageState extends ConsumerState<PlanBillingPage> {
  String? _email;
  bool _signedIn = false;
  bool _signingIn = false;
  bool _busy = false;
  String? _error;
  String? _info;
  bool _stale = false;
  List<PosStore>? _stores;
  List<CloudPlan>? _plans;
  List<CloudPayment>? _payments;
  String _cycle = 'monthly';
  final _storeName = TextEditingController();

  CaveAccountsClient? get _accounts => ref.read(posAccountsClientProvider);
  PosCloudApi? get _api => ref.read(posCloudApiProvider);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    _storeName.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    final accounts = _accounts;
    if (accounts == null) return;
    try {
      final s = await accounts.restore();
      if (!mounted) return;
      setState(() {
        _signedIn = s != null;
        _email = s?.email;
      });
    } catch (_) {
      /* No saved session. */
    }
    if (_signedIn) await _refresh(quiet: true);
  }

  /// Run [work] with a busy state and a readable error.
  Future<void> _run(Future<void> Function() work, {bool quiet = false}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      if (!quiet) _error = null;
      _info = null;
    });
    try {
      await work();
    } on PosBackendException catch (e) {
      if (e.code == 'sign_in_required') {
        _signedIn = false;
      }
      if (!quiet || e.code == 'sign_in_required') _error = _errorText(e);
    } on CaveAuthException catch (e) {
      if (e.code != 'sign_in_cancelled') {
        _error = _errorText(PosBackendException(e.code));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _errorText(PosBackendException e) {
    final t = AppLocalizations.of(context);
    return switch (e.code) {
      'offline' => t.tr('ppErrOffline'),
      'sign_in_required' || 'sign_in_expired' => t.tr('ppErrSignIn'),
      'cloud_unavailable' ||
      'pos_online_unavailable' ||
      'unavailable' => t.tr('ppErrCloud'),
      'discount_invalid' => t.tr('ppErrDiscount'),
      'plan_unavailable' || 'plan_unknown_key' => t.tr('ppErrPlanUnavailable'),
      _ => t.tr('ppErrGeneric').replaceAll('{code}', e.code),
    };
  }

  Future<void> _signIn() async {
    final accounts = _accounts;
    if (accounts == null) return;
    setState(() {
      _signingIn = true;
      _error = null;
    });
    try {
      final lang = AppLocalizations.of(context).isRtl ? 'ar' : 'en';
      final s = await accounts.signInDesktop(language: lang);
      if (!mounted) return;
      setState(() {
        _signedIn = true;
        _email = s.email;
      });
      await _refresh();
    } on CaveAuthException catch (e) {
      if (mounted && e.code != 'sign_in_cancelled') {
        setState(() => _error = _errorText(PosBackendException(e.code)));
      }
    } finally {
      if (mounted) setState(() => _signingIn = false);
    }
  }

  Future<void> _signOut() async {
    await _accounts?.signOut();
    if (!mounted) return;
    setState(() {
      _signedIn = false;
      _email = null;
      _stores = null;
      _plans = null;
      _payments = null;
    });
  }

  /// Stores (when not linked) or the plan check-in, plans and payments.
  Future<void> _refresh({bool quiet = false}) => _run(() async {
    final api = _api;
    if (api == null) return;
    final plan = ref.read(posPlanServiceProvider);
    if (!plan.linked) {
      _stores = await api.stores();
      return;
    }
    final id = plan.storeId!;
    _stale = !await plan.checkIn(api);
    _plans = await api.plans(id);
    _payments = await api.payments(id);
  }, quiet: quiet);

  Future<void> _createStore() async {
    final name = _storeName.text.trim();
    if (name.isEmpty) return;
    PosStore? store;
    await _run(() async {
      store = await _api!.createStore(name);
      _storeName.clear();
      await ref.read(posPlanServiceProvider).link(store!);
    });
    if (store != null) await _refresh();
  }

  Future<void> _useStore(PosStore store) async {
    await ref.read(posPlanServiceProvider).link(store);
    await _refresh();
  }

  Future<void> _unlink() async {
    final t = AppLocalizations.of(context);
    final plan = ref.read(posPlanServiceProvider);
    final ok = await showDialog<bool>(
      context: context,
      builder:
          (c) => AlertDialog(
            content: Text(
              t
                  .tr('ppUnlinkConfirm')
                  .replaceAll('{name}', plan.storeName ?? ''),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: Text(t.tr('ppCancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: Text(t.tr('ppUnlink')),
              ),
            ],
          ),
    );
    if (ok != true) return;
    await plan.unlink();
    setState(() {
      _plans = null;
      _payments = null;
    });
    if (_signedIn) await _refresh();
  }

  Future<void> _choose(CloudPlan p) async {
    final t = AppLocalizations.of(context);
    if (p.custom) {
      await launchUrl(
        Uri.parse('https://pos.cave.technology/support'),
        mode: LaunchMode.externalApplication,
      );
      return;
    }
    final id = ref.read(posPlanServiceProvider).storeId;
    final api = _api;
    if (id == null || api == null) return;
    final result = await showDialog<String>(
      context: context,
      builder:
          (_) => _CheckoutDialog(
            api: api,
            storeId: id,
            plan: p,
            cycle: _cycle,
            errorText: _errorText,
          ),
    );
    if (!mounted || result == null) return;
    setState(
      () =>
          _info = t.tr(
            result == 'cash'
                ? 'ppCashSent'
                : result == 'done'
                ? 'ppFreeActivated'
                : 'ppWhishOpened',
          ),
    );
    if (result == 'done') await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    if (!PosOnline.enabled || _accounts == null) {
      return settingsTabBody(
        embedded: false,
        maxWidth: 760,
        child: SettingsSectionCard(
          icon: Icons.workspace_premium_outlined,
          title: t.tr('settingsPagePlanBilling'),
          child: Text(t.tr('ppOfflineBuild')),
        ),
      );
    }
    final plan = ref.watch(posPlanServiceProvider);
    return settingsTabBody(
      embedded: false,
      maxWidth: 900,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null) ...[
            _Banner(text: _error!, error: true),
            kSettingsSectionGap,
          ],
          if (_info != null) ...[
            _Banner(text: _info!, error: false),
            kSettingsSectionGap,
          ],
          _accountCard(t),
          if (plan.linked) ...[
            kSettingsSectionGap,
            _currentPlanCard(t, plan.access, plan),
          ] else if (_signedIn) ...[
            kSettingsSectionGap,
            _storesCard(t),
          ],
          if (plan.linked && _signedIn && _plans != null) ...[
            kSettingsSectionGap,
            _plansCard(t, plan.access),
          ],
          if (plan.linked && _signedIn && (_payments?.isNotEmpty ?? false)) ...[
            kSettingsSectionGap,
            _paymentsCard(t),
          ],
        ],
      ),
    );
  }

  Widget _accountCard(AppLocalizations t) => SettingsSectionCard(
    icon: Icons.account_circle_outlined,
    title: t.tr('settingsPagePlanBilling'),
    subtitle: _signedIn ? null : t.tr('ppIntro'),
    child: Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (_signedIn) ...[
          Text(t.tr('ppSignedInAs').replaceAll('{email}', _email ?? '')),
          TextButton(
            onPressed: _busy ? null : _signOut,
            child: Text(t.tr('ppSignOut')),
          ),
        ] else if (_signingIn) ...[
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          Text(t.tr('ppSigningIn')),
          TextButton(
            onPressed: () => _accounts?.cancelSignIn(),
            child: Text(t.tr('ppCancel')),
          ),
        ] else
          FilledButton.icon(
            key: const ValueKey('pp-sign-in'),
            onPressed: _signIn,
            icon: const Icon(Icons.login),
            label: Text(t.tr('ppSignIn')),
          ),
      ],
    ),
  );

  Widget _storesCard(AppLocalizations t) {
    final stores = _stores;
    return SettingsSectionCard(
      icon: Icons.storefront_outlined,
      title: t.tr('ppChooseStore'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (stores == null)
            const Center(child: CircularProgressIndicator())
          else if (stores.isEmpty)
            Text(t.tr('ppNoStores'))
          else
            for (final s in stores)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.store_outlined),
                title: Text(s.name),
                trailing: OutlinedButton(
                  onPressed: _busy ? null : () => _useStore(s),
                  child: Text(t.tr('ppUseStore')),
                ),
              ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('pp-store-name'),
                  controller: _storeName,
                  maxLength: 80,
                  decoration: InputDecoration(
                    labelText: t.tr('ppStoreName'),
                    counterText: '',
                  ),
                  onSubmitted: (_) => _createStore(),
                ),
              ),
              const SizedBox(width: 12),
              FilledButton(
                onPressed: _busy ? null : _createStore,
                child: Text(t.tr('ppCreateStore')),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _date(DateTime d) =>
      MaterialLocalizations.of(context).formatMediumDate(d.toLocal());

  Widget _currentPlanCard(
    AppLocalizations t,
    PlanAccess access,
    PosPlanService plan,
  ) {
    final r = access.record;
    final ar = t.isRtl;
    final (label, positive) = switch (access.state) {
      PlanAccessState.free => (t.tr('ppStatusFree'), true),
      PlanAccessState.active => (t.tr('ppStatusActive'), true),
      PlanAccessState.checkInNeeded => (t.tr('ppStatusCheckIn'), false),
      PlanAccessState.ended => (t.tr('ppStatusEnded'), false),
    };
    final staff = access.staff;
    final lines = <String>[
      if (access.state == PlanAccessState.active && r?.validUntil != null)
        t
            .tr('ppPaidUntil')
            .replaceAll('{date}', _date(r!.periodEnd ?? r.validUntil!)),
      if (access.state == PlanAccessState.active && r?.offlineUntil != null)
        t.tr('ppOfflineUntil').replaceAll('{date}', _date(r!.offlineUntil!)),
      if (access.state == PlanAccessState.checkInNeeded)
        t.tr('ppCheckInNeeded'),
      if (access.state == PlanAccessState.ended) t.tr('ppEndedBody'),
      staff == null
          ? t.tr('ppStaffUnlimited')
          : t.tr('ppStaff').replaceAll('{count}', '$staff'),
      if (plan.lastCheckIn != null)
        t.tr('ppLastCheck').replaceAll('{date}', _date(plan.lastCheckIn!)),
      if (_stale) t.tr('ppStaleNote'),
    ];
    final name =
        r == null ? t.tr('ppStatusFree') : (ar ? r.planNameAr : r.planNameEn);
    return SettingsSectionCard(
      icon: Icons.workspace_premium_outlined,
      title: t.tr('ppCurrentPlan'),
      trailing: SettingsStatusChip(
        label: label,
        icon: positive ? Icons.check_circle_outline : Icons.error_outline,
        positive: positive,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(name, style: Theme.of(context).textTheme.headlineSmall),
          Text('${t.tr('ppStore')}: ${plan.storeName ?? ''}'),
          const SizedBox(height: 8),
          for (final l in lines)
            Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(l)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              if (_signedIn)
                FilledButton.tonalIcon(
                  key: const ValueKey('pp-check'),
                  onPressed: _busy ? null : () => _refresh(),
                  icon:
                      _busy
                          ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                          : const Icon(Icons.refresh),
                  label: Text(t.tr('ppCheckAgain')),
                ),
              TextButton(
                onPressed: _busy ? null : _unlink,
                child: Text(t.tr('ppUnlink')),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _plansCard(AppLocalizations t, PlanAccess access) {
    final ar = t.isRtl;
    final current = access.paid ? access.record?.plan : null;
    return SettingsSectionCard(
      icon: Icons.sell_outlined,
      title: t.tr('ppPlans'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SegmentedButton<String>(
            segments: [
              ButtonSegment(value: 'monthly', label: Text(t.tr('ppMonthly'))),
              ButtonSegment(value: 'yearly', label: Text(t.tr('ppYearly'))),
            ],
            selected: {_cycle},
            onSelectionChanged: (v) => setState(() => _cycle = v.first),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final p in _plans!)
                SizedBox(
                  width: 260,
                  child: Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color:
                            p.planId == current
                                ? Theme.of(context).colorScheme.primary
                                : Theme.of(context).dividerColor,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ar ? p.nameAr : p.nameEn,
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 4),
                          if (!p.custom) ...[
                            Text(
                              t
                                  .tr(
                                    _cycle == 'yearly'
                                        ? 'ppPerYear'
                                        : 'ppPerMonth',
                                  )
                                  .replaceAll(
                                    '{price}',
                                    p.price(_cycle).format(),
                                  ),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            if (p.price(_cycle).amount !=
                                p.normalPrice(_cycle).amount)
                              Text(
                                '${t.tr('ppLaunch')} · ${p.normalPrice(_cycle).format()}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                          ],
                          const SizedBox(height: 8),
                          Text(ar ? p.descriptionAr : p.descriptionEn),
                          const SizedBox(height: 8),
                          for (final h in p.highlights)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.check, size: 16),
                                const SizedBox(width: 6),
                                Expanded(child: Text(ar ? h.$2 : h.$1)),
                              ],
                            ),
                          const SizedBox(height: 12),
                          if (!p.isFree)
                            SizedBox(
                              width: double.infinity,
                              child:
                                  p.planId == current
                                      ? OutlinedButton(
                                        onPressed:
                                            _busy ? null : () => _choose(p),
                                        child: Text(t.tr('ppRenew')),
                                      )
                                      : FilledButton(
                                        key: ValueKey('pp-choose-${p.planId}'),
                                        onPressed:
                                            _busy ? null : () => _choose(p),
                                        child: Text(
                                          t.tr(
                                            p.custom
                                                ? 'ppContactUs'
                                                : 'ppChoose',
                                          ),
                                        ),
                                      ),
                            )
                          else if (current == null)
                            Text(
                              t.tr('ppYourPlan'),
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _paymentsCard(AppLocalizations t) => SettingsSectionCard(
    icon: Icons.receipt_long_outlined,
    title: t.tr('ppPayments'),
    child: Column(
      children: [
        for (final p in _payments!)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              '${p.plan.replaceFirst('pos-', '')} · ${p.paid.format()}',
            ),
            subtitle: Text(
              [
                _date(p.createdAt),
                if (p.receiptNumber != null)
                  t.tr('ppReceipt').replaceAll('{number}', p.receiptNumber!),
              ].join(' · '),
            ),
            trailing: Text(
              t.tr(switch (p.status) {
                'paid' => 'ppPaymentPaid',
                'pending' => 'ppPaymentPending',
                'review_required' => 'ppPaymentReview',
                'refunded' => 'ppPaymentRefunded',
                _ => 'ppPaymentFailed',
              }),
            ),
          ),
      ],
    ),
  );
}

class _Banner extends StatelessWidget {
  const _Banner({required this.text, required this.error});
  final String text;
  final bool error;
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: error ? cs.errorContainer : cs.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            error ? Icons.error_outline : Icons.info_outline,
            color: error ? cs.onErrorContainer : cs.onSecondaryContainer,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: error ? cs.onErrorContainer : cs.onSecondaryContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Price from Cave Cloud (discount code optional), then Whish or cash.
/// Pops 'whish', 'cash' or 'done' (a 100% code activates at once).
class _CheckoutDialog extends StatefulWidget {
  const _CheckoutDialog({
    required this.api,
    required this.storeId,
    required this.plan,
    required this.cycle,
    required this.errorText,
  });
  final PosCloudApi api;
  final String storeId;
  final CloudPlan plan;
  final String cycle;
  final String Function(PosBackendException) errorText;
  @override
  State<_CheckoutDialog> createState() => _CheckoutDialogState();
}

class _CheckoutDialogState extends State<_CheckoutDialog> {
  final _code = TextEditingController();
  final _key = base64Url
      .encode(List.generate(18, (_) => Random.secure().nextInt(256)))
      .replaceAll('=', '');
  CloudQuote? _quote;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _price();
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  String? get _codeValue =>
      _code.text.trim().isEmpty ? null : _code.text.trim();

  Future<void> _price() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final q = await widget.api.quote(
        widget.storeId,
        planId: widget.plan.planId,
        cycle: widget.cycle,
        periods: 1,
        code: _codeValue,
      );
      if (mounted) setState(() => _quote = q);
    } on PosBackendException catch (e) {
      if (mounted) setState(() => _error = widget.errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pay(String method) async {
    final q = _quote;
    if (q == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await widget.api.checkout(
        widget.storeId,
        planId: widget.plan.planId,
        cycle: widget.cycle,
        periods: 1,
        method: method,
        key: _key,
        fingerprint: q.fingerprint,
        code: _codeValue,
      );
      if (r.url != null) {
        await launchUrl(r.url!, mode: LaunchMode.externalApplication);
      }
      if (!mounted) return;
      Navigator.pop(
        context,
        r.payment.status == 'paid'
            ? 'done'
            : (r.url != null ? 'whish' : 'cash'),
      );
    } on PosBackendException catch (e) {
      if (mounted) setState(() => _error = widget.errorText(e));
      if (e.code == 'quote_changed') await _price();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final ar = t.isRtl;
    final q = _quote;
    return AlertDialog(
      title: Text(
        t
            .tr('ppConfirmTitle')
            .replaceAll('{plan}', ar ? widget.plan.nameAr : widget.plan.nameEn)
            .replaceAll(
              '{cycle}',
              t.tr(widget.cycle == 'yearly' ? 'ppYearly' : 'ppMonthly'),
            ),
      ),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _code,
                    maxLength: 40,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      labelText: t.tr('ppDiscountCode'),
                      counterText: '',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: _busy ? null : _price,
                  child: Text(t.tr('ppApplyCode')),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (q != null) ...[
              if (!q.discount.isZero)
                Text(
                  t.tr('ppDiscount').replaceAll('{price}', q.discount.format()),
                ),
              Text(
                t.tr('ppTotal').replaceAll('{price}', q.paid.format()),
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.tr('ppCancel')),
        ),
        OutlinedButton(
          onPressed: _busy || q == null ? null : () => _pay('cash'),
          child: Text(t.tr('ppPayCash')),
        ),
        FilledButton(
          onPressed: _busy || q == null ? null : () => _pay('whish'),
          child: Text(t.tr('ppPayWhish')),
        ),
      ],
    );
  }
}
