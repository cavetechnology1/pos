import 'dart:io';

import 'package:flutter/material.dart';
import 'package:cave_pos/features/shared/registration_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cave_pos/app/router.dart';
import 'package:cave_pos/features/shared/ltr_text.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/models/entities.dart';
import 'package:cave_pos/core/services/auth_service.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'google_device_sign_in.dart';
import 'settings_shared.dart';
import 'shop_page.dart' show pickShopImage;
import 'package:cave_pos/features/shared/cloud_error.dart';
import 'package:cave_pos/features/shared/skeleton.dart';

/// The single shared Cave account identity: sign in, forgot password, view/
/// edit profile, change password, sign out. Cloud Sync (shop linking) and
/// the desktop POS License both read/write the same underlying
/// email/idToken/refreshToken this tab manages (see
/// CloudSyncService._authenticateAndStoreTokens's doc comment) - this tab
/// is just the first-class place to *see and manage* that one identity,
/// instead of it only ever surfacing as a side effect of linking a shop or
/// buying a license.
class AccountTab extends ConsumerStatefulWidget {
  const AccountTab({super.key, this.embedded = false});

  /// Shown inside the Account & Cloud page instead of as its own tab.
  final bool embedded;

  @override
  ConsumerState<AccountTab> createState() => _AccountTabState();
}

class _AccountTabState extends ConsumerState<AccountTab> {
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _nameArCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _currentPasswordCtrl = TextEditingController();
  final _newPasswordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureCurrentPassword = true;
  bool _obscureNewPassword = true;
  bool _isSigningIn = false;
  bool _isSendingReset = false;
  bool _isSavingProfile = false;
  bool _profileLoaded = false;
  String? _newPhotoPath;
  bool _removePhoto = false;
  bool _isChangingPassword = false;
  bool _isSigningOut = false;
  bool _isSignedIn = false;
  bool _isShopLinked = false;
  String? _signedInEmail;
  String? _photoUrl;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _nameCtrl.dispose();
    _nameArCtrl.dispose();
    _phoneCtrl.dispose();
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
      // The web's My Account profile (users/{uid}) first, then the sign-in
      // account's own name/photo for accounts that never saved one there.
      final details = await service.fetchAccountDetails();
      final profile = await service.fetchAccountProfile();
      if (!mounted) return;
      final user = details.user ?? const <String, dynamic>{};
      String? pick(dynamic a, String? b) {
        final v = a is String && a.trim().isNotEmpty ? a : b;
        return v == null || v.trim().isEmpty ? null : v;
      }

      _nameCtrl.text = pick(user['displayName'], profile.displayName) ?? '';
      _nameArCtrl.text = pick(user['displayNameAr'], null) ?? '';
      _phoneCtrl.text = pick(user['phoneNumber'], null) ?? '';
      setState(() {
        _photoUrl = pick(user['photoURL'], profile.photoUrl);
        _newPhotoPath = null;
        _removePhoto = false;
        _profileLoaded = details.user != null || profile.success;
      });
    }
  }

  /// The main owner on this computer is the Cave account holder: their
  /// local name follows the account's name.
  Future<void> _syncOwnerName(String name) async {
    if (name.trim().isEmpty) return;
    final auth = ref.read(authServiceProvider);
    final owner = await auth.mainOwner();
    if (owner == null || owner.displayName == name.trim()) return;
    await auth.updateUser(owner.id, displayName: name.trim());
    final current = ref.read(currentUserProvider);
    if (current != null && current.id == owner.id) {
      ref.read(currentUserProvider.notifier).state = UserSession(
        id: current.id,
        username: current.username,
        displayName: name.trim(),
        role: current.role,
      );
    }
  }

  Future<void> _afterSignIn() async {
    await _load();
    await _syncOwnerName(_nameCtrl.text);
    ref.invalidate(cloudSyncLinkedEmailProvider);
    ref.invalidate(posLicenseProvider);
  }

  Future<void> _signIn(AppLocalizations t) async {
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;
    if (email.isEmpty || password.isEmpty) return;

    setState(() => _isSigningIn = true);
    final result = await ref
        .read(cloudSyncServiceProvider)
        .signIn(email, password);
    if (!mounted) return;
    setState(() => _isSigningIn = false);

    if (result.success) {
      _passwordCtrl.clear();
      await _afterSignIn();
    } else {
      _showSnack(cloudErrorText(t, result.error), isError: true);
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
      _showSnack(cloudErrorText(t, result.error), isError: true);
    }
  }

  Future<void> _saveProfile(AppLocalizations t) async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    String? clean(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    setState(() => _isSavingProfile = true);
    final result = await ref
        .read(cloudSyncServiceProvider)
        .saveAccountDetails(
          displayName: name,
          displayNameAr: clean(_nameArCtrl),
          phoneNumber: clean(_phoneCtrl),
          newPhotoPath: _newPhotoPath,
          removePhoto: _removePhoto,
        );
    if (!mounted) return;
    setState(() => _isSavingProfile = false);
    if (result.success) {
      await _syncOwnerName(name);
      _showSnack(t.tr('accountProfileSaved'));
      await _load();
    } else {
      _showSnack(cloudErrorText(t, result.error), isError: true);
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
      _showSnack(cloudErrorText(t, result.error), isError: true);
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
      _profileLoaded = false;
    });
    _nameCtrl.clear();
    _nameArCtrl.clear();
    _phoneCtrl.clear();
    ref.invalidate(cloudSyncLinkedEmailProvider);
    ref.invalidate(cloudSyncLinkedShopIdProvider);
    ref.invalidate(cloudSyncLinkedShopNameProvider);
    ref.invalidate(cloudSyncSyncStatusProvider);
    ref.invalidate(cloudSyncPosSyncEnabledProvider);
    ref.invalidate(cloudSyncPendingCountProvider);
    ref.invalidate(cloudSyncEnabledProvider);
    ref.invalidate(posLicenseProvider);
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
        name: _nameCtrl.text,
        photo: _photoImage(),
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
      onGoogleSignedIn: _afterSignIn,
      t: t,
    );
  }

  ImageProvider? _photoImage() {
    if (_newPhotoPath != null) return FileImage(File(_newPhotoPath!));
    if (_removePhoto || _photoUrl == null) return null;
    return NetworkImage(_photoUrl!);
  }

  Widget _profileCard(AppLocalizations t, bool online) {
    if (!online) {
      return SettingsSectionCard(
        icon: Icons.person_outline,
        title: t.tr('accountProfile'),
        child: SettingsOfflineNote(text: t.tr('accountNeedsInternet')),
      );
    }
    if (!_profileLoaded) {
      return SettingsSectionCard(
        icon: Icons.person_outline,
        title: t.tr('accountProfile'),
        child: const SkeletonForm(fields: 2),
      );
    }
    final photo = _photoImage();
    return SettingsSectionCard(
      icon: Icons.person_outline,
      title: t.tr('accountProfile'),
      subtitle: t.tr('accountProfileBody'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 36,
                backgroundImage: photo,
                onBackgroundImageError: photo == null ? null : (_, _) {},
                child:
                    photo == null ? const Icon(Icons.person, size: 36) : null,
              ),
              const SizedBox(width: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.upload_outlined, size: 18),
                    label: Text(t.tr('accountChangePhoto')),
                    onPressed: () async {
                      final path = await pickShopImage();
                      if (path != null) {
                        setState(() {
                          _newPhotoPath = path;
                          _removePhoto = false;
                        });
                      }
                    },
                  ),
                  if (photo != null)
                    TextButton.icon(
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: Text(t.tr('accountRemovePhoto')),
                      onPressed:
                          () => setState(() {
                            _newPhotoPath = null;
                            _removePhoto = true;
                          }),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 20),
          SettingsFieldPair(
            first: TextField(
              controller: _nameCtrl,
              decoration: InputDecoration(
                labelText: t.tr('accountDisplayName'),
                prefixIcon: const Icon(Icons.badge_outlined, size: 20),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
            second: TextField(
              controller: _nameArCtrl,
              textDirection: TextDirection.rtl,
              decoration: InputDecoration(
                labelText: t.tr('accountDisplayNameAr'),
                prefixIcon: const Icon(Icons.badge_outlined, size: 20),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          const SizedBox(height: 12),
          SettingsFieldPair(
            first: TextField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              textAlign: ltrValueAlign(context),
              decoration: InputDecoration(
                labelText: t.tr('accountPhone'),
                prefixIcon: const Icon(Icons.phone_outlined, size: 20),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
            second: InputDecorator(
              decoration: InputDecoration(
                labelText: t.tr('email'),
                prefixIcon: const Icon(Icons.email_outlined, size: 20),
                border: const OutlineInputBorder(),
                isDense: true,
                enabled: false,
              ),
              child: LtrText(_signedInEmail ?? ''),
            ),
          ),
          const SizedBox(height: 16),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FilledButton.icon(
              onPressed: _isSavingProfile ? null : () => _saveProfile(t),
              icon:
                  _isSavingProfile
                      ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                      : const Icon(Icons.save_outlined, size: 18),
              label: Text(t.tr('accountSaveProfile')),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final online = ref.watch(isOnlineProvider).valueOrNull ?? true;
    final shopName = ref.watch(cloudSyncLinkedShopNameProvider).valueOrNull;

    return settingsTabBody(
      embedded: widget.embedded,
      maxWidth: 760,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
              const RegistrationCard(),
          SettingsSectionCard(
            icon: Icons.cloud_outlined,
            title: t.tr('accountTitle'),
            subtitle: t.tr('accountDesc'),
            child: _buildIdentityCardChild(t, cs),
          ),

          if (_isSignedIn) ...[
            kSettingsSectionGap,
            _profileCard(t, online),
            kSettingsSectionGap,
            SettingsSectionCard(
              icon: Icons.storefront_outlined,
              title: t.tr('accountShopTitle'),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      shopName == null || shopName.isEmpty
                          ? t.tr('accountShopNone')
                          : shopName,
                      style:
                          shopName == null || shopName.isEmpty
                              ? null
                              : Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.arrow_forward, size: 18),
                    label: Text(t.tr('accountOpenShop')),
                    onPressed:
                        () => Navigator.of(context).pushReplacementNamed(
                          Routes.settings,
                          arguments: 'shop',
                        ),
                  ),
                ],
              ),
            ),
            kSettingsSectionGap,
            SettingsSectionCard(
              icon: Icons.lock_outline,
              title: t.tr('accountChangePassword'),
              subtitle: t.tr('accountSecurityBody'),
              child:
                  !online
                      ? SettingsOfflineNote(text: t.tr('accountNeedsInternet'))
                      : _ChangePasswordForm(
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
          ],
          kSettingsSectionGap,
          LocalSignInCard(cloudName: _isSignedIn ? _nameCtrl.text : null),
          // Signing out is the last thing on the page.
          if (_isSignedIn) ...[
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
                          Icon(Icons.info_outline, size: 16, color: cs.outline),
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
    );
  }
}

// ── Sub-widgets ──────────────────────────────────────────────────────────────

class _SignedInHeader extends StatelessWidget {
  const _SignedInHeader({
    required this.email,
    required this.name,
    required this.cs,
    this.photo,
  });

  final String email;
  final String name;
  final ColorScheme cs;
  final ImageProvider? photo;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Row(
      children: [
        CircleAvatar(
          radius: 24,
          backgroundColor: cs.primaryContainer,
          backgroundImage: photo,
          onBackgroundImageError: photo == null ? null : (_, _) {},
          child:
              photo == null
                  ? Icon(Icons.person, color: cs.onPrimaryContainer)
                  : null,
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (name.isNotEmpty)
                Text(
                  name,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              LtrText(email, style: TextStyle(color: cs.onSurfaceVariant)),
            ],
          ),
        ),
        SettingsStatusChip(
          label: t.tr('accountSignedInChip'),
          icon: Icons.verified_user_outlined,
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
    required this.onGoogleSignedIn,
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
  final Future<void> Function() onGoogleSignedIn;
  final AppLocalizations t;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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

/// The main owner's username and password for opening this app - offline,
/// separate from the Cave account password. The name follows the Cave
/// account when signed in ([cloudName]); otherwise it's edited here.
class LocalSignInCard extends ConsumerStatefulWidget {
  const LocalSignInCard({super.key, this.cloudName});
  final String? cloudName;

  @override
  ConsumerState<LocalSignInCard> createState() => _LocalSignInCardState();
}

class _LocalSignInCardState extends ConsumerState<LocalSignInCard> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  UserEntity? _owner;
  bool _saving = false;
  bool _obscure = true;
  String? _usernameError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final owner = await ref.read(authServiceProvider).mainOwner();
    if (!mounted || owner == null) return;
    _name.text = owner.displayName;
    _username.text = owner.username;
    setState(() => _owner = owner);
  }

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final t = AppLocalizations.of(context);
    setState(() => _usernameError = null);
    if (!_formKey.currentState!.validate()) return;
    final auth = ref.read(authServiceProvider);
    final owner = _owner!;
    final username = _username.text.trim();
    setState(() => _saving = true);
    if (await auth.usernameTaken(username, exceptId: owner.id)) {
      setState(() {
        _saving = false;
        _usernameError = t.tr('usernameAlreadyExists');
      });
      return;
    }
    final name = widget.cloudName == null ? _name.text.trim() : null;
    await auth.updateUser(owner.id, username: username, displayName: name);
    if (_password.text.isNotEmpty) {
      await auth.changePassword(owner.id, _password.text);
    }
    final current = ref.read(currentUserProvider);
    if (current != null && current.id == owner.id) {
      ref.read(currentUserProvider.notifier).state = UserSession(
        id: current.id,
        username: username,
        displayName: name ?? current.displayName,
        role: current.role,
      );
    }
    _password.clear();
    _confirm.clear();
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(t.tr('localSignInSaved')),
        backgroundColor: Colors.green,
      ),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    if (_owner == null) return const SizedBox.shrink();
    final minLength = AuthService.minPasswordLength('owner');
    InputDecoration deco(
      String label,
      IconData icon, {
      String? error,
      String? helper,
    }) => InputDecoration(
      labelText: label,
      errorText: error,
      helperText: helper,
      prefixIcon: Icon(icon, size: 20),
      border: const OutlineInputBorder(),
      isDense: true,
    );
    return SettingsSectionCard(
      icon: Icons.computer_outlined,
      title: t.tr('localSignInTitle'),
      subtitle: t.tr('localSignInBody'),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SettingsFieldPair(
              first:
                  widget.cloudName == null
                      ? TextFormField(
                        controller: _name,
                        decoration: deco(
                          t.tr('fullName'),
                          Icons.badge_outlined,
                        ),
                        validator:
                            (v) =>
                                (v ?? '').trim().isEmpty
                                    ? t.tr('fieldRequired')
                                    : null,
                      )
                      : InputDecorator(
                        decoration: deco(
                          t.tr('fullName'),
                          Icons.badge_outlined,
                          helper: t.tr('localNameFromCave'),
                        ).copyWith(enabled: false),
                        child: Text(_owner!.displayName),
                      ),
              second: TextFormField(
                controller: _username,
                textDirection: TextDirection.ltr,
                textAlign: ltrValueAlign(context),
                decoration: deco(
                  t.tr('username'),
                  Icons.alternate_email,
                  error: _usernameError,
                ),
                validator: (v) {
                  final value = (v ?? '').trim();
                  if (value.isEmpty) return t.tr('fieldRequired');
                  if (value.contains(' ')) return t.tr('usernameNoSpaces');
                  return null;
                },
              ),
            ),
            const SizedBox(height: 12),
            SettingsFieldPair(
              first: TextFormField(
                controller: _password,
                obscureText: _obscure,
                decoration: deco(
                  t.tr('newPasswordOptional'),
                  Icons.lock_outline,
                  helper: t
                      .tr('passwordMinChars')
                      .replaceAll('{n}', '$minLength'),
                ).copyWith(
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscure ? Icons.visibility_off : Icons.visibility,
                    ),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
                validator: (v) {
                  final value = v ?? '';
                  if (value.isEmpty) return null;
                  return value.length < minLength
                      ? t.tr('passwordMinChars').replaceAll('{n}', '$minLength')
                      : null;
                },
              ),
              second: TextFormField(
                controller: _confirm,
                obscureText: _obscure,
                decoration: deco(
                  t.tr('confirmPassword'),
                  Icons.lock_reset_outlined,
                ),
                validator:
                    (v) =>
                        (v ?? '') != _password.text
                            ? t.tr('accountPasswordsMismatch')
                            : null,
              ),
            ),
            const SizedBox(height: 16),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon:
                    _saving
                        ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                        : const Icon(Icons.save_outlined, size: 18),
                label: Text(t.tr('save')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
