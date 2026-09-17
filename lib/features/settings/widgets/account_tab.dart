import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'settings_shared.dart';

/// The single shared Cave account identity: sign in, forgot password, view/
/// edit profile, change password, sign out. Cloud Sync (shop linking) and
/// the desktop POS License both read/write the same underlying
/// email/idToken/refreshToken this tab manages (see
/// CloudSyncService._authenticateAndStoreTokens's doc comment) - this tab
/// is just the first-class place to *see and manage* that one identity,
/// instead of it only ever surfacing as a side effect of linking a shop or
/// buying a license.
class AccountTab extends ConsumerStatefulWidget {
  const AccountTab({super.key});

  @override
  ConsumerState<AccountTab> createState() => _AccountTabState();
}

class _AccountTabState extends ConsumerState<AccountTab> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _currentPasswordCtrl = TextEditingController();
  final _newPasswordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureCurrentPassword = true;
  bool _obscureNewPassword = true;
  bool _isSigningIn = false;
  bool _isSendingReset = false;
  bool _isSavingName = false;
  bool _isChangingPassword = false;
  bool _isSigningOut = false;
  bool _isSignedIn = false;
  bool _isShopLinked = false;
  String? _signedInEmail;
  String? _photoUrl;

  bool _useDeviceCode = false;
  bool _isStartingPairing = false;
  String? _pairingCode;
  Timer? _pairingPollTimer;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _pairingPollTimer?.cancel();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _nameCtrl.dispose();
    _currentPasswordCtrl.dispose();
    _newPasswordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final service = ref.read(cloudSyncServiceProvider);
    final email = await service.getLinkedEmail();
    final shopLinked = await service.isSyncEnabled();
    final signedIn = email != null && email.isNotEmpty;
    if (!mounted) return;
    setState(() {
      _isSignedIn = signedIn;
      _signedInEmail = email;
      _isShopLinked = shopLinked;
    });
    if (signedIn) {
      final profile = await service.fetchAccountProfile();
      if (!mounted) return;
      if (profile.success) {
        _nameCtrl.text = profile.displayName ?? '';
        setState(() => _photoUrl = profile.photoUrl);
      }
    }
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
      await _load();
    } else {
      _showSnack(result.error ?? t.tr('error'), isError: true);
    }
  }

  Future<void> _forgotPassword(AppLocalizations t) async {
    final email = _isSignedIn ? (_signedInEmail ?? '') : _emailCtrl.text.trim();
    if (email.isEmpty) {
      _showSnack(t.tr('accountEnterEmailFirst'), isError: true);
      return;
    }
    setState(() => _isSendingReset = true);
    final result = await ref
        .read(cloudSyncServiceProvider)
        .sendAccountPasswordReset(email);
    if (!mounted) return;
    setState(() => _isSendingReset = false);
    if (result.success) {
      _showSnack(t.tr('accountResetEmailSent'));
    } else {
      _showSnack(result.error ?? t.tr('error'), isError: true);
    }
  }

  Future<void> _startDeviceCodeSignIn(AppLocalizations t) async {
    setState(() {
      _useDeviceCode = true;
      _isStartingPairing = true;
    });
    final result =
        await ref.read(cloudSyncServiceProvider).startDevicePairing();
    if (!mounted) return;
    setState(() => _isStartingPairing = false);

    if (!result.success || result.code == null) {
      _showSnack(result.error ?? t.tr('error'), isError: true);
      setState(() => _useDeviceCode = false);
      return;
    }

    setState(() => _pairingCode = result.code);
    _pairingPollTimer?.cancel();
    _pairingPollTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) => _pollPairing(t),
    );
  }

  Future<void> _pollPairing(AppLocalizations t) async {
    final code = _pairingCode;
    if (code == null) return;
    final result = await ref
        .read(cloudSyncServiceProvider)
        .pollDevicePairing(code);
    if (!mounted) return;

    if (result.status == 'completed') {
      _pairingPollTimer?.cancel();
      _pairingPollTimer = null;
      setState(() {
        _pairingCode = null;
        _useDeviceCode = false;
      });
      await _load();
      _showSnack(t.tr('accountDeviceCodeLinked'));
    } else if (result.status == 'expired') {
      _pairingPollTimer?.cancel();
      _pairingPollTimer = null;
      setState(() => _pairingCode = null);
      _showSnack(t.tr('accountDeviceCodeExpired'), isError: true);
    }
    // 'pending' - keep polling silently, no need to react.
  }

  void _cancelDeviceCodeSignIn() {
    _pairingPollTimer?.cancel();
    _pairingPollTimer = null;
    setState(() {
      _pairingCode = null;
      _useDeviceCode = false;
    });
  }

  Future<void> _saveName(AppLocalizations t) async {
    final name = _nameCtrl.text.trim();
    setState(() => _isSavingName = true);
    final result = await ref
        .read(cloudSyncServiceProvider)
        .updateAccountDisplayName(name);
    if (!mounted) return;
    setState(() => _isSavingName = false);
    if (result.success) {
      _showSnack(t.tr('accountNameSaved'));
    } else {
      _showSnack(result.error ?? t.tr('error'), isError: true);
    }
  }

  Future<void> _changePassword(AppLocalizations t) async {
    final current = _currentPasswordCtrl.text;
    final newPass = _newPasswordCtrl.text;
    final confirm = _confirmPasswordCtrl.text;
    if (current.isEmpty || newPass.isEmpty || confirm.isEmpty) return;
    if (newPass != confirm) {
      _showSnack(t.tr('accountPasswordMismatch'), isError: true);
      return;
    }

    setState(() => _isChangingPassword = true);
    final result = await ref
        .read(cloudSyncServiceProvider)
        .changeAccountPassword(
          email: _signedInEmail!,
          currentPassword: current,
          newPassword: newPass,
        );
    if (!mounted) return;
    setState(() => _isChangingPassword = false);

    if (result.success) {
      _currentPasswordCtrl.clear();
      _newPasswordCtrl.clear();
      _confirmPasswordCtrl.clear();
      _showSnack(t.tr('accountPasswordChanged'));
    } else {
      _showSnack(result.error ?? t.tr('error'), isError: true);
    }
  }

  Future<void> _signOut(AppLocalizations t) async {
    setState(() => _isSigningOut = true);
    await ref.read(cloudSyncServiceProvider).unlinkAccount();
    if (!mounted) return;
    setState(() {
      _isSigningOut = false;
      _isSignedIn = false;
      _signedInEmail = null;
      _isShopLinked = false;
      _photoUrl = null;
    });
    _nameCtrl.clear();
    ref.invalidate(cloudSyncLinkedEmailProvider);
    ref.invalidate(cloudSyncLinkedShopIdProvider);
    ref.invalidate(cloudSyncLinkedShopNameProvider);
    ref.invalidate(cloudSyncSyncStatusProvider);
    ref.invalidate(cloudSyncPosSyncEnabledProvider);
    ref.invalidate(cloudSyncPendingCountProvider);
    _showSnack(t.tr('accountSignedOut'));
  }

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor:
            isError ? Theme.of(context).colorScheme.error : Colors.green,
      ),
    );
  }

  Widget _buildIdentityCardChild(AppLocalizations t, ColorScheme cs) {
    if (_isSignedIn) {
      return _SignedInHeader(
        email: _signedInEmail!,
        photoUrl: _photoUrl,
        cs: cs,
      );
    }
    if (_useDeviceCode) {
      return _DeviceCodeCard(
        code: _pairingCode,
        isStarting: _isStartingPairing,
        onCancel: _cancelDeviceCodeSignIn,
        t: t,
        cs: cs,
      );
    }
    return _AccountSignInForm(
      emailCtrl: _emailCtrl,
      passwordCtrl: _passwordCtrl,
      obscurePassword: _obscurePassword,
      isSigningIn: _isSigningIn,
      isSendingReset: _isSendingReset,
      onToggleObscure:
          () => setState(() => _obscurePassword = !_obscurePassword),
      onSignIn: () => _signIn(t),
      onForgotPassword: () => _forgotPassword(t),
      onUseDeviceCode: () => _startDeviceCodeSignIn(t),
      t: t,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;

    return SingleChildScrollView(
      padding: kSettingsPagePadding,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SettingsSectionCard(
                title: t.tr('accountTitle'),
                subtitle: t.tr('accountDesc'),
                child: _buildIdentityCardChild(t, cs),
              ),

              if (_isSignedIn) ...[
                kSettingsSectionGap,
                SettingsSectionCard(
                  title: t.tr('accountProfile'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: _nameCtrl,
                        decoration: InputDecoration(
                          labelText: t.tr('accountDisplayName'),
                          prefixIcon: const Icon(Icons.badge_outlined),
                          isDense: true,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (_isSavingName)
                        const LinearProgressIndicator()
                      else
                        OutlinedButton.icon(
                          onPressed: () => _saveName(t),
                          icon: const Icon(Icons.save_outlined, size: 16),
                          label: Text(t.tr('accountSaveName')),
                        ),
                    ],
                  ),
                ),
                kSettingsSectionGap,
                SettingsSectionCard(
                  title: t.tr('accountChangePassword'),
                  child: _ChangePasswordForm(
                    currentPasswordCtrl: _currentPasswordCtrl,
                    newPasswordCtrl: _newPasswordCtrl,
                    confirmPasswordCtrl: _confirmPasswordCtrl,
                    obscureCurrent: _obscureCurrentPassword,
                    obscureNew: _obscureNewPassword,
                    isChanging: _isChangingPassword,
                    onToggleObscureCurrent:
                        () => setState(
                          () =>
                              _obscureCurrentPassword =
                                  !_obscureCurrentPassword,
                        ),
                    onToggleObscureNew:
                        () => setState(
                          () => _obscureNewPassword = !_obscureNewPassword,
                        ),
                    onSubmit: () => _changePassword(t),
                    onForgotPassword: () => _forgotPassword(t),
                    t: t,
                  ),
                ),
                kSettingsSectionGap,
                SettingsSectionCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_isShopLinked)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.info_outline,
                                size: 16,
                                color: cs.outline,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  t.tr('accountSignOutBlockedByShopLink'),
                                  style: Theme.of(context).textTheme.bodySmall
                                      ?.copyWith(color: cs.onSurfaceVariant),
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (_isSigningOut)
                        const LinearProgressIndicator()
                      else
                        OutlinedButton.icon(
                          onPressed: _isShopLinked ? null : () => _signOut(t),
                          icon: const Icon(Icons.logout, size: 16),
                          label: Text(t.tr('accountSignOut')),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: cs.error,
                            side: BorderSide(color: cs.error),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ── Sub-widgets ──────────────────────────────────────────────────────────────

class _SignedInHeader extends StatelessWidget {
  const _SignedInHeader({
    required this.email,
    required this.cs,
    this.photoUrl,
  });

  final String email;
  final ColorScheme cs;
  final String? photoUrl;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        (photoUrl != null && photoUrl!.isNotEmpty)
            ? CircleAvatar(
                radius: 11,
                backgroundColor: cs.primaryContainer,
                backgroundImage: NetworkImage(photoUrl!),
                onBackgroundImageError: (_, __) {},
              )
            : Icon(Icons.account_circle, color: cs.primary, size: 22),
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

class _AccountSignInForm extends StatelessWidget {
  const _AccountSignInForm({
    required this.emailCtrl,
    required this.passwordCtrl,
    required this.obscurePassword,
    required this.isSigningIn,
    required this.isSendingReset,
    required this.onToggleObscure,
    required this.onSignIn,
    required this.onForgotPassword,
    required this.onUseDeviceCode,
    required this.t,
  });

  final TextEditingController emailCtrl;
  final TextEditingController passwordCtrl;
  final bool obscurePassword;
  final bool isSigningIn;
  final bool isSendingReset;
  final VoidCallback onToggleObscure;
  final VoidCallback onSignIn;
  final VoidCallback onForgotPassword;
  final VoidCallback onUseDeviceCode;
  final AppLocalizations t;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: emailCtrl,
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
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerLeft,
          child:
              isSendingReset
                  ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 4),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                  : TextButton(
                    onPressed: onForgotPassword,
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      t.tr('forgotPassword'),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
        ),
        const SizedBox(height: 10),
        if (isSigningIn)
          const LinearProgressIndicator()
        else
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onSignIn,
              icon: const Icon(Icons.login, size: 18),
              label: Text(t.tr('login')),
            ),
          ),
        const SizedBox(height: 8),
        Center(
          child: TextButton.icon(
            onPressed: isSigningIn ? null : onUseDeviceCode,
            icon: const Icon(Icons.qr_code_2, size: 16),
            label: Text(t.tr('accountUseDeviceCode')),
          ),
        ),
      ],
    );
  }
}

class _DeviceCodeCard extends StatelessWidget {
  const _DeviceCodeCard({
    required this.code,
    required this.isStarting,
    required this.onCancel,
    required this.t,
    required this.cs,
  });

  final String? code;
  final bool isStarting;
  final VoidCallback onCancel;
  final AppLocalizations t;
  final ColorScheme cs;

  @override
  Widget build(BuildContext context) {
    if (isStarting || code == null) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          t.tr('accountDeviceCodeInstructions'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 18),
          decoration: BoxDecoration(
            color: cs.primaryContainer.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: cs.primary.withValues(alpha: 0.3)),
          ),
          child: Center(
            child: Text(
              code!,
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                letterSpacing: 4,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 8),
            Text(
              t.tr('accountDeviceCodeWaiting'),
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Center(
          child: TextButton(onPressed: onCancel, child: Text(t.tr('cancel'))),
        ),
      ],
    );
  }
}

class _ChangePasswordForm extends StatelessWidget {
  const _ChangePasswordForm({
    required this.currentPasswordCtrl,
    required this.newPasswordCtrl,
    required this.confirmPasswordCtrl,
    required this.obscureCurrent,
    required this.obscureNew,
    required this.isChanging,
    required this.onToggleObscureCurrent,
    required this.onToggleObscureNew,
    required this.onSubmit,
    required this.onForgotPassword,
    required this.t,
  });

  final TextEditingController currentPasswordCtrl;
  final TextEditingController newPasswordCtrl;
  final TextEditingController confirmPasswordCtrl;
  final bool obscureCurrent;
  final bool obscureNew;
  final bool isChanging;
  final VoidCallback onToggleObscureCurrent;
  final VoidCallback onToggleObscureNew;
  final VoidCallback onSubmit;
  final VoidCallback onForgotPassword;
  final AppLocalizations t;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: currentPasswordCtrl,
          decoration: InputDecoration(
            labelText: t.tr('accountCurrentPassword'),
            prefixIcon: const Icon(Icons.lock_outline),
            isDense: true,
            suffixIcon: IconButton(
              icon: Icon(
                obscureCurrent ? Icons.visibility_off : Icons.visibility,
              ),
              onPressed: onToggleObscureCurrent,
            ),
          ),
          obscureText: obscureCurrent,
        ),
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
        const SizedBox(height: 8),
        TextField(
          controller: newPasswordCtrl,
          decoration: InputDecoration(
            labelText: t.tr('accountNewPassword'),
            prefixIcon: const Icon(Icons.lock_reset_outlined),
            isDense: true,
            suffixIcon: IconButton(
              icon: Icon(obscureNew ? Icons.visibility_off : Icons.visibility),
              onPressed: onToggleObscureNew,
            ),
          ),
          obscureText: obscureNew,
        ),
        const SizedBox(height: 12),
        TextField(
          controller: confirmPasswordCtrl,
          decoration: InputDecoration(
            labelText: t.tr('accountConfirmNewPassword'),
            prefixIcon: const Icon(Icons.lock_reset_outlined),
            isDense: true,
          ),
          obscureText: obscureNew,
          onSubmitted: (_) => onSubmit(),
        ),
        const SizedBox(height: 16),
        if (isChanging)
          const LinearProgressIndicator()
        else
          OutlinedButton.icon(
            onPressed: onSubmit,
            icon: const Icon(Icons.check, size: 16),
            label: Text(t.tr('accountChangePassword')),
          ),
      ],
    );
  }
}
