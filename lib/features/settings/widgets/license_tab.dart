import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cave_pos/features/shared/ltr_text.dart';
import 'package:cave_pos/core/utils/currency_utils.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/core/services/license_service.dart';
import 'package:cave_pos/core/services/trusted_clock.dart';
import 'package:cave_pos/core/models/discount_code.dart';
import 'google_device_sign_in.dart';
import 'settings_shared.dart';

/// Desktop POS license / subscription settings tab: the shop owner's own
/// payment for the Cave POS software itself (via Whish), decoupled from
/// any shop's online storefront subscription - works whether this shop is
/// linked (online) or fully offline. See CloudSyncService.signInForLicense/
/// createPosLicensePayment/fetchPosLicenseToken and LicenseService for the
/// underlying sign-in-once, verify-offline design.
class LicenseTab extends ConsumerStatefulWidget {
  const LicenseTab({super.key, this.embedded = false});

  /// Shown inside the Account & Cloud page instead of as its own tab.
  final bool embedded;

  @override
  ConsumerState<LicenseTab> createState() => _LicenseTabState();
}

class _LicenseTabState extends ConsumerState<LicenseTab> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _licenseService = LicenseService();

  bool _obscurePassword = true;
  bool _isSigningIn = false;
  bool _isPaying = false;
  final _discountCodeCtrl = TextEditingController();
  DiscountCode? _appliedDiscountCode;
  bool _isApplyingDiscountCode = false;
  String? _discountCodeError;
  bool _isRefreshing = false;
  bool _isSignedIn = false;
  bool _isWaitingForActivation = false;
  String? _signedInEmail;
  List<PosPlanOption> _plans = [];
  PosPlanOption? _selectedPlan;
  LicensePayload? _cachedLicense;
  Timer? _activationPollTimer;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _activationPollTimer?.cancel();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _discountCodeCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final email = await ref.read(cloudSyncServiceProvider).getLinkedEmail();
    final license = await _licenseService.getCachedLicense();
    final plans =
        await ref.read(cloudSyncServiceProvider).fetchAvailablePlans();
    if (!mounted) return;
    setState(() {
      _isSignedIn = email != null && email.isNotEmpty;
      _signedInEmail = email;
      _cachedLicense = license;
      _plans = plans;
      _selectedPlan = plans.isNotEmpty ? plans.first : null;
    });
  }

  Future<void> _signIn(AppLocalizations t) async {
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;
    if (email.isEmpty || password.isEmpty) return;

    setState(() => _isSigningIn = true);
    final result = await ref
        .read(cloudSyncServiceProvider)
        .signInForLicense(email, password);
    if (!mounted) return;
    setState(() => _isSigningIn = false);

    if (result.success) {
      _passwordCtrl.clear();
      setState(() {
        _isSignedIn = true;
        _signedInEmail = email;
      });
      ref.invalidate(cloudSyncLinkedEmailProvider);
      await _refreshLicense(t, silent: true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.error ?? t.tr('error')),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  Future<void> _onGoogleSignedIn(AppLocalizations t) async {
    await _load();
    ref.invalidate(cloudSyncLinkedEmailProvider);
    if (!mounted) return;
    await _refreshLicense(t, silent: true);
  }

  Future<void> _applyDiscountCode(AppLocalizations t) async {
    final code = _discountCodeCtrl.text.trim();
    if (code.isEmpty) return;
    setState(() {
      _isApplyingDiscountCode = true;
      _discountCodeError = null;
    });
    final result = await ref
        .read(cloudSyncServiceProvider)
        .fetchGlobalDiscountCode(code);
    if (!mounted) return;

    if (result.code == null) {
      setState(() {
        _isApplyingDiscountCode = false;
        _discountCodeError = result.error ?? t.tr('discountCodeInvalid');
      });
      return;
    }
    if (!result.code!.isValid()) {
      setState(() {
        _isApplyingDiscountCode = false;
        _discountCodeError = t.tr('discountCodeInvalid');
      });
      return;
    }
    setState(() {
      _appliedDiscountCode = result.code;
      _isApplyingDiscountCode = false;
      _discountCodeCtrl.clear();
    });
  }

  void _clearDiscountCode() => setState(() => _appliedDiscountCode = null);

  Future<void> _forgotPassword(AppLocalizations t) async {
    final email = _emailCtrl.text.trim();
    if (email.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(t.tr('accountEnterEmailFirst')),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
      return;
    }
    final result = await ref
        .read(cloudSyncServiceProvider)
        .sendAccountPasswordReset(email);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.success
              ? t.tr('accountResetEmailSent')
              : (result.error ?? t.tr('error')),
        ),
        backgroundColor:
            result.success ? Colors.green : Theme.of(context).colorScheme.error,
      ),
    );
  }

  Future<void> _pay(AppLocalizations t) async {
    final plan = _selectedPlan;
    if (plan == null) return;

    setState(() => _isPaying = true);
    final result = await ref
        .read(cloudSyncServiceProvider)
        .createPosLicensePayment(
          plan.id,
          discountCodeId: _appliedDiscountCode?.id,
        );
    if (!mounted) return;
    setState(() => _isPaying = false);

    if (result.success && result.collectUrl != null) {
      await launchUrl(
        Uri.parse(result.collectUrl!),
        mode: LaunchMode.externalApplication,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(t.tr('posLicensePaymentOpened'))));
      // Whish's checkout page is an external browser tab, not something
      // this app gets a callback into when the user finishes paying - the
      // backend activates the license via its own webhook independently
      // (see posLicenseFunctions.js's activatePosLicense), on its own
      // timeline. Without this, the only way to see that reflected here
      // was to know to come back and press "Refresh" - a real payment
      // could (and did) go through with this screen never updating,
      // looking exactly like the money vanished. Poll instead of waiting
      // on the user to notice.
      _startPollingForActivation(t);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.error ?? t.tr('error')),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  /// Polls for the license activating in the background after a payment,
  /// instead of leaving the user staring at an unchanged screen wondering
  /// whether their money went through - see the doc comment where this is
  /// called from _pay(). Every 5s for up to 5 minutes (Whish's own
  /// checkout + webhook round trip is normally well under a minute, but
  /// this leaves real slack); stops the moment activation is detected, or
  /// silently gives up after the window (the "Refresh" button - and this
  /// same poll, next time they open a payment - both still work as a
  /// fallback, this just removes the need to know that's necessary).
  void _startPollingForActivation(AppLocalizations t) {
    _activationPollTimer?.cancel();
    setState(() => _isWaitingForActivation = true);

    var attempts = 0;
    const maxAttempts = 60; // 60 * 5s = 5 minutes
    _activationPollTimer = Timer.periodic(const Duration(seconds: 5), (
      timer,
    ) async {
      attempts++;
      final result =
          await ref.read(cloudSyncServiceProvider).fetchPosLicenseToken();
      if (!mounted) {
        timer.cancel();
        return;
      }

      if (result.hasLicense && result.token != null) {
        timer.cancel();
        final cached = await _licenseService.cacheToken(result.token!);
        if (!mounted) return;
        final license =
            cached ? await _licenseService.getCachedLicense() : null;
        if (!mounted) return;
        setState(() {
          _isWaitingForActivation = false;
          if (license != null) _cachedLicense = license;
        });
        ref.invalidate(posLicenseProvider);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(t.tr('posLicenseActivatedAfterPayment')),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 6),
          ),
        );
        return;
      }

      if (attempts >= maxAttempts) {
        timer.cancel();
        if (!mounted) return;
        setState(() => _isWaitingForActivation = false);
      }
    });
  }

  Future<void> _refreshLicense(
    AppLocalizations t, {
    bool silent = false,
  }) async {
    _activationPollTimer?.cancel();
    if (_isWaitingForActivation) {
      setState(() => _isWaitingForActivation = false);
    }
    setState(() => _isRefreshing = true);
    final result =
        await ref.read(cloudSyncServiceProvider).fetchPosLicenseToken();
    if (!mounted) return;
    setState(() => _isRefreshing = false);

    if (!result.hasLicense || result.token == null) {
      if (!silent) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.error ?? t.tr('posLicenseNoActiveLicenseFound'),
            ),
          ),
        );
      }
      return;
    }

    final cached = await _licenseService.cacheToken(result.token!);
    if (!mounted) return;
    if (cached) {
      final license = await _licenseService.getCachedLicense();
      if (!mounted) return;
      setState(() => _cachedLicense = license);
      ref.invalidate(posLicenseProvider);
      if (!silent) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(t.tr('posLicenseRefreshedSuccess')),
            backgroundColor: Colors.green,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;

    return settingsTabBody(
      embedded: widget.embedded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SettingsSectionCard(
            title: t.tr('posLicenseTitle'),
            subtitle: t.tr('posLicenseDesc'),
            child:
                _isSignedIn
                    ? _SignedInStatus(email: _signedInEmail!, cs: cs)
                    : _SignInForm(
                      emailCtrl: _emailCtrl,
                      passwordCtrl: _passwordCtrl,
                      obscurePassword: _obscurePassword,
                      isSigningIn: _isSigningIn,
                      onToggleObscure:
                          () => setState(
                            () => _obscurePassword = !_obscurePassword,
                          ),
                      onSignIn: () => _signIn(t),
                      onForgotPassword: () => _forgotPassword(t),
                      onGoogleSignedIn: () => _onGoogleSignedIn(t),
                      t: t,
                    ),
          ),

          if (_isSignedIn) ...[
            kSettingsSectionGap,
            SettingsSectionCard(
              title: t.tr('posLicenseCurrentPlan'),
              child: _LicenseStatus(
                license: _cachedLicense,
                licenseService: _licenseService,
                isRefreshing: _isRefreshing,
                onRefresh: () => _refreshLicense(t),
                t: t,
                cs: cs,
              ),
            ),
            kSettingsSectionGap,
            SettingsSectionCard(
              title: t.tr('posLicenseChoosePlan'),
              child: _PlanPicker(
                plans: _plans,
                selectedPlan: _selectedPlan,
                isPaying: _isPaying,
                onPlanChanged: (plan) => setState(() => _selectedPlan = plan),
                onPay: () => _pay(t),
                discountCodeCtrl: _discountCodeCtrl,
                appliedDiscountCode: _appliedDiscountCode,
                isApplyingDiscountCode: _isApplyingDiscountCode,
                discountCodeError: _discountCodeError,
                onApplyDiscountCode: () => _applyDiscountCode(t),
                onClearDiscountCode: _clearDiscountCode,
                t: t,
                cs: cs,
              ),
            ),
            if (_isWaitingForActivation) ...[
              kSettingsSectionGap,
              Card(
                color: cs.secondaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: cs.onSecondaryContainer,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          t.tr('posLicenseWaitingForPayment'),
                          style: TextStyle(color: cs.onSecondaryContainer),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

// ── Sub-widgets ──────────────────────────────────────────────────────────────

class _SignInForm extends StatelessWidget {
  const _SignInForm({
    required this.emailCtrl,
    required this.passwordCtrl,
    required this.obscurePassword,
    required this.isSigningIn,
    required this.onToggleObscure,
    required this.onSignIn,
    required this.onForgotPassword,
    required this.onGoogleSignedIn,
    required this.t,
  });

  final TextEditingController emailCtrl;
  final TextEditingController passwordCtrl;
  final bool obscurePassword;
  final bool isSigningIn;
  final VoidCallback onToggleObscure;
  final VoidCallback onSignIn;
  final VoidCallback onForgotPassword;
  final Future<void> Function() onGoogleSignedIn;
  final AppLocalizations t;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t.tr('posLicenseSignInPrompt'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 16),
        GoogleDeviceSignIn(onSignedIn: onGoogleSignedIn, enabled: !isSigningIn),
        const SizedBox(height: 12),
        Center(
          child: Text(
            t.tr('orSignInWithEmail'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: emailCtrl,
          textDirection: TextDirection.ltr,
          textAlign: ltrValueAlign(context),
          decoration: InputDecoration(
            labelText: t.tr('email'),
            prefixIcon: const Icon(Icons.email_outlined),
            isDense: true,
          ),
          keyboardType: TextInputType.emailAddress,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: passwordCtrl,
          decoration: InputDecoration(
            labelText: t.tr('password'),
            prefixIcon: const Icon(Icons.lock_outline),
            isDense: true,
            suffixIcon: IconButton(
              icon: Icon(
                obscurePassword ? Icons.visibility_off : Icons.visibility,
              ),
              onPressed: onToggleObscure,
            ),
          ),
          obscureText: obscurePassword,
          onSubmitted: (_) => onSignIn(),
        ),
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: onForgotPassword,
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 28),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              t.tr('forgotPassword'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (isSigningIn)
          const LinearProgressIndicator()
        else
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onSignIn,
              icon: const Icon(Icons.login, size: 18),
              label: Text(t.tr('posLicenseSignIn')),
            ),
          ),
      ],
    );
  }
}

class _SignedInStatus extends StatelessWidget {
  const _SignedInStatus({required this.email, required this.cs});

  final String email;
  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(Icons.verified_user, color: cs.primary, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            email,
            style: TextStyle(fontWeight: FontWeight.w600, color: cs.primary),
          ),
        ),
      ],
    );
  }
}

class _LicenseStatus extends StatelessWidget {
  const _LicenseStatus({
    required this.license,
    required this.licenseService,
    required this.isRefreshing,
    required this.onRefresh,
    required this.t,
    required this.cs,
  });

  final LicensePayload? license;
  final LicenseService licenseService;
  final bool isRefreshing;
  final VoidCallback onRefresh;
  final AppLocalizations t;
  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    final l = license;
    final freeLimits = LicenseService.freeTierLimits;

    Widget statusLine;
    if (l == null) {
      statusLine = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.info_outline, size: 16, color: cs.outline),
              const SizedBox(width: 6),
              Expanded(child: Text(t.tr('posLicenseNoLicense'))),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            t
                .tr('posLicenseFreeTierDesc')
                .replaceAll('{products}', '${freeLimits['products']}')
                .replaceAll('{categories}', '${freeLimits['categories']}')
                .replaceAll('{brands}', '${freeLimits['brands']}')
                .replaceAll('{customers}', '${freeLimits['customers']}'),
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          ),
        ],
      );
    } else {
      // Judged against the trusted clock, not the raw OS date.
      final status = evaluateLicense(l, TrustedClock.instance.lastHealth);
      final isPastGrace = status.softLocked;
      final expired =
          status.state == LicenseState.inGrace ||
          status.state == LicenseState.expired ||
          status.state == LicenseState.clockVerifyRequired;
      final daysRemaining = status.daysLeft ?? 0;

      statusLine = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isPastGrace
                    ? Icons.lock_outline
                    : (expired
                        ? Icons.warning_amber
                        : Icons.check_circle_outline),
                size: 16,
                color:
                    isPastGrace
                        ? cs.error
                        : (expired ? Colors.orange : Colors.green),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  l.planName,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${t.tr("posLicenseExpiresOn")}: ${_formatDate(l.expiresAt)}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (!expired)
            Text(
              t
                  .tr('posLicenseDaysRemaining')
                  .replaceAll('{days}', '$daysRemaining'),
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            )
          else
            Text(
              isPastGrace
                  ? t.tr('posLicenseExpiredLocked')
                  : t.tr('posLicenseExpiredInGrace'),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: isPastGrace ? cs.error : Colors.orange,
                fontWeight: FontWeight.w500,
              ),
            ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        statusLine,
        const SizedBox(height: 12),
        if (isRefreshing)
          const LinearProgressIndicator()
        else
          OutlinedButton.icon(
            onPressed: onRefresh,
            icon: const Icon(Icons.refresh, size: 16),
            label: Text(t.tr('posLicenseRefresh')),
          ),
      ],
    );
  }

  String _formatDate(DateTime dt) {
    final local = dt.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
  }
}

class _PlanPicker extends StatelessWidget {
  const _PlanPicker({
    required this.plans,
    required this.selectedPlan,
    required this.isPaying,
    required this.onPlanChanged,
    required this.onPay,
    required this.discountCodeCtrl,
    required this.appliedDiscountCode,
    required this.isApplyingDiscountCode,
    required this.discountCodeError,
    required this.onApplyDiscountCode,
    required this.onClearDiscountCode,
    required this.t,
    required this.cs,
  });

  final List<PosPlanOption> plans;
  final PosPlanOption? selectedPlan;
  final bool isPaying;
  final ValueChanged<PosPlanOption?> onPlanChanged;
  final VoidCallback onPay;
  final TextEditingController discountCodeCtrl;
  final DiscountCode? appliedDiscountCode;
  final bool isApplyingDiscountCode;
  final String? discountCodeError;
  final VoidCallback onApplyDiscountCode;
  final VoidCallback onClearDiscountCode;
  final AppLocalizations t;
  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    if (plans.isEmpty) {
      return const LinearProgressIndicator();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<PosPlanOption>(
          initialValue: selectedPlan,
          isExpanded: true,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            isDense: true,
            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          ),
          items:
              plans
                  .map(
                    (plan) => DropdownMenuItem<PosPlanOption>(
                      value: plan,
                      child: Text(
                        '${plan.name} — ${formatMoney(plan.price.toDouble(), null, code: plan.currency)}'
                        '${plan.billingCycle == 'yearly' ? t.tr('posLicensePerYear') : t.tr('posLicensePerMonth')}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
          onChanged: isPaying ? null : onPlanChanged,
        ),
        const SizedBox(height: 14),
        if (appliedDiscountCode != null)
          Row(
            children: [
              Icon(Icons.local_offer, size: 16, color: cs.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  t
                      .tr('discountCodeApplied')
                      .replaceAll('{code}', appliedDiscountCode!.code),
                  style: TextStyle(
                    color: cs.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (selectedPlan != null)
                Text(
                  formatMoney(
                    -appliedDiscountCode!
                        .calculateDiscount(selectedPlan!.price)
                        .toDouble(),
                    null,
                    code: selectedPlan!.currency,
                  ),
                  style: TextStyle(
                    color: cs.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              IconButton(
                icon: const Icon(Icons.close, size: 16),
                onPressed: isPaying ? null : onClearDiscountCode,
              ),
            ],
          )
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: discountCodeCtrl,
                  enabled: !isPaying,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                    labelText: t.tr('discountCode'),
                    isDense: true,
                    errorText: discountCodeError,
                  ),
                  onSubmitted: (_) => onApplyDiscountCode(),
                ),
              ),
              const SizedBox(width: 8),
              isApplyingDiscountCode
                  ? const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                  : Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: TextButton(
                      onPressed: isPaying ? null : onApplyDiscountCode,
                      child: Text(t.tr('apply')),
                    ),
                  ),
            ],
          ),
        const SizedBox(height: 16),
        if (isPaying)
          const LinearProgressIndicator()
        else
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: selectedPlan != null ? onPay : null,
              icon: const Icon(Icons.payment, size: 18),
              label: Text(t.tr('posLicensePayWithWhish')),
            ),
          ),
      ],
    );
  }
}
