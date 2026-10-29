import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/app/router.dart';
import 'package:cave_pos/core/services/api_route.dart';
import 'package:cave_pos/core/services/app_info_service.dart';
import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:cave_pos/features/shared/profile_ui.dart';
import 'package:cave_pos/features/shared/registration_card.dart';
import 'google_device_sign_in.dart';
import 'settings_shared.dart';
import 'package:cave_pos/features/shared/cave_ui.dart';

class AccountTab extends ConsumerStatefulWidget {
  const AccountTab({super.key, this.embedded = false});
  final bool embedded;
  @override
  ConsumerState<AccountTab> createState() => _AccountTabState();
}

class _AccountTabState extends ConsumerState<AccountTab>
    with WidgetsBindingObserver {
  String? _email, _name, _nameAr, _phone, _photo, _appVersion;
  AccountIdentity? _identity;
  bool _refreshing = false, _refreshAgain = false, _signingOut = false;
  Future<void>? _refreshTask;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
    AppInfoService.versionLabel().then((v) {
      if (mounted) setState(() => _appVersion = v);
    }, onError: (_) {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() {
    if (!mounted || _signingOut) return Future<void>.value();
    if (_refreshTask != null) {
      _refreshAgain = true;
      return _refreshTask!;
    }
    final task = _refreshLoop();
    _refreshTask = task;
    return task.whenComplete(() => _refreshTask = null);
  }

  Future<void> _refreshLoop() async {
    do {
      _refreshAgain = false;
      await _performRefresh();
    } while (_refreshAgain && mounted && !_signingOut);
  }

  Future<void> _performRefresh() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    try {
      final cloud = ref.read(cloudSyncServiceProvider);
      final email = await cloud.getLinkedEmail();
      if (mounted) setState(() => _email = email);
      if (email?.isNotEmpty == true &&
          (ref.read(isOnlineProvider).valueOrNull ?? true)) {
        // Activation must not depend on an optional profile lookup succeeding.
        if (await cloud.refreshRegistration() && mounted) {
          ref.invalidate(localCapacityProvider);
        }
        try {
          await cloud.ensureUserProfile();
          final profile = await cloud.fetchAccountProfile();
          if (mounted) {
            setState(() {
              _name = profile.displayName;
              _photo = profile.photoUrl;
            });
          }
        } catch (_) {
          /* The account profile is optional; activation has already run. */
        }
        // The rest of the profile: also optional, never blocks activation.
        try {
          final identity = await cloud.fetchAccountIdentity();
          final details = await cloud.fetchAccountDetails();
          final user = details.user;
          if (mounted) {
            setState(() {
              _identity = identity ?? _identity;
              if (user != null) {
                String? text(Object? v) =>
                    v is String && v.trim().isNotEmpty ? v.trim() : null;
                _nameAr = text(user['displayNameAr']);
                _phone = text(user['phoneNumber']);
                _photo = text(user['photoURL']) ?? _photo;
                _name = text(user['displayName']) ?? _name;
              }
            });
          }
        } catch (_) {
          /* Offline: what was last shown stays. */
        }
      }
    } catch (_) {
      /* Cached identity and verified activation stay available offline. */
    } finally {
      if (mounted) {
        ref.invalidate(cloudSyncLinkedEmailProvider);
        ref.invalidate(cloudSyncLinkedShopIdProvider);
        ref.invalidate(cloudSyncLinkedShopNameProvider);
        ref.invalidate(cloudSyncEnabledProvider);
        ref.invalidate(cloudSyncPosSyncEnabledProvider);
        ref.invalidate(cloudSyncSyncStatusProvider);
        ref.invalidate(posLicenseProvider);
        ref.invalidate(localCapacityProvider);
        setState(() => _refreshing = false);
      }
    }
  }

  Future<void> _openAccount() async {
    try {
      final opened = await launchUrl(
        CloudSyncService.useCentralAccounts
            ? Uri.https('accounts.cave.technology', '/account')
            : Uri.https('shops.cave.technology', '/account'),
        mode: LaunchMode.externalApplication,
      );
      if (!opened) throw StateError('browser');
    } catch (_) {
      if (mounted) {
        CaveToast.show(
          context,
          AppLocalizations.of(context).tr('browserOpenFailed'),
        );
      }
    }
  }

  Future<void> _signOut() async {
    final t = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.tr('accountSignOut')),
        content: Text(t.tr('caveSignOutBody')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(t.tr('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(t.tr('confirm')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _signingOut = true);
    try {
      await _refreshTask;
      if (!mounted) return;
      await ref.read(cloudSyncServiceProvider).unlinkAccount();
    } finally {
      if (mounted) setState(() => _signingOut = false);
    }
    if (!mounted) return;
    setState(() {
      _email = null;
      _name = null;
      _nameAr = null;
      _phone = null;
      _photo = null;
      _identity = null;
    });
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final online = ref.watch(isOnlineProvider).valueOrNull ?? true;
    ref.listen(isOnlineProvider, (previous, next) {
      if (next.valueOrNull == true && previous?.valueOrNull != true) {
        _refresh();
      }
    });
    final unlimited =
        ref.watch(localCapacityProvider).valueOrNull?['products'] == 0;
    final signedIn = _email?.isNotEmpty == true;
    final license = ref.watch(licenseStatusProvider).valueOrNull;
    final activeLicense =
        license != null && !license.softLocked ? license.license : null;
    String when(DateTime? d) => d == null ? '' : _date(d);
    final identity = _identity;
    return SingleChildScrollView(
      padding: kSettingsPagePadding,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RegistrationCard(
                signedIn: signedIn,
                activating: _refreshing,
                onRetry: online && !_refreshing ? _refresh : null,
              ),
              if (signedIn) ...[
                ProfileHeader(
                  busy: _refreshing,
                  avatar: ProfileAvatar(
                    image:
                        _photo == null || _photo!.isEmpty
                            ? null
                            : NetworkImage(ApiRoute.image(_photo!)),
                    initials: initialsOf(_name ?? _email),
                  ),
                  title: _name?.isNotEmpty == true ? _name! : _email!,
                  secondary: _nameAr,
                  subtitle: _name?.isNotEmpty == true ? _email : null,
                  subtitleLtr: true,
                  chips: [
                    CaveBadge(
                      t.tr(unlimited ? 'accRegistered' : 'accGuest'),
                      kind:
                          unlimited
                              ? CaveToneKind.success
                              : CaveToneKind.neutral,
                    ),
                    if (identity?.usesGoogle == true)
                      CaveBadge(
                        t.tr('accProviderGoogle'),
                        kind: CaveToneKind.info,
                      ),
                    if (identity?.usesPassword == true)
                      CaveBadge(
                        t.tr('accProviderPassword'),
                        kind: CaveToneKind.info,
                      ),
                    if (identity != null)
                      CaveBadge(
                        t.tr(
                          identity.emailVerified
                              ? 'accEmailVerified'
                              : 'accEmailNotVerified',
                        ),
                        kind:
                            identity.emailVerified
                                ? CaveToneKind.success
                                : CaveToneKind.warning,
                      ),
                  ],
                  actions: [
                    FilledButton.icon(
                      onPressed: online ? _openAccount : null,
                      icon: const Icon(Icons.open_in_browser),
                      label: Text(t.tr('manageCaveAccount')),
                    ),
                    OutlinedButton.icon(
                      onPressed: _refreshing ? null : _refresh,
                      icon: const Icon(Icons.refresh),
                      label: Text(t.tr('refresh')),
                    ),
                    TextButton(
                      onPressed: _signingOut ? null : _signOut,
                      child: Text(t.tr('accountSignOut')),
                    ),
                  ],
                ),
                if (!online) ...[
                  const SizedBox(height: 8),
                  SettingsOfflineNote(text: t.tr('accOffline')),
                ],
                kSettingsSectionGap,
                ProfileFacts(
                  icon: Icons.person_outline,
                  title: t.tr('accountDetails'),
                  copiedLabel: t.tr('shopCopied'),
                  facts: [
                    ProfileFact(Icons.badge_outlined, t.tr('accName'), _name),
                    ProfileFact(Icons.translate, t.tr('accNameAr'), _nameAr),
                    ProfileFact(
                      Icons.alternate_email,
                      t.tr('accEmail'),
                      _email,
                      ltr: true,
                      copy: true,
                    ),
                    ProfileFact(
                      Icons.phone_outlined,
                      t.tr('accPhone'),
                      _phone,
                      ltr: true,
                    ),
                    ProfileFact(
                      Icons.login,
                      t.tr('accSignInWith'),
                      identity == null || identity.providers.isEmpty
                          ? null
                          : [
                            if (identity.usesGoogle) t.tr('accProviderGoogle'),
                            if (identity.usesPassword)
                              t.tr('accProviderPassword'),
                          ].join(' · '),
                    ),
                    ProfileFact(
                      Icons.event_outlined,
                      t.tr('accMemberSince'),
                      when(identity?.createdAt),
                    ),
                    ProfileFact(
                      Icons.history,
                      t.tr('accLastSignIn'),
                      when(identity?.lastLoginAt),
                    ),
                  ],
                ),
                kSettingsSectionGap,
                if (CloudSyncService.useCentralAccounts) ...[
                  CaveBrowserSignIn(onSignedIn: _refresh, enabled: online),
                  kSettingsSectionGap,
                ],
                const _ConnectedShopCard(),
                kSettingsSectionGap,
                ProfileFacts(
                  icon: Icons.computer_outlined,
                  title: t.tr('accThisComputer'),
                  facts: [
                    ProfileFact(
                      Icons.verified_user_outlined,
                      t.tr('accRegistered'),
                      t.tr(
                        unlimited ? 'caveLocalRecordsActivated' : 'accGuest',
                      ),
                    ),
                    ProfileFact(
                      Icons.workspace_premium_outlined,
                      t.tr('accLicense'),
                      activeLicense == null
                          ? t.tr('accNoLicense')
                          : t
                              .tr('accLicenseValid')
                              .replaceAll('{plan}', activeLicense.planName)
                              .replaceAll(
                                '{date}',
                                when(activeLicense.expiresAt),
                              ),
                    ),
                    ProfileFact(
                      Icons.info_outline,
                      t.tr('accAppVersion'),
                      _appVersion,
                      ltr: true,
                    ),
                  ],
                ),
              ] else
                SettingsSectionCard(
                  icon: Icons.cloud_outlined,
                  title: t.tr('caveAccount'),
                  subtitle: t.tr('caveAccountBrowserBody'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_refreshing) const LinearProgressIndicator(),
                      CaveBrowserSignIn(onSignedIn: _refresh, enabled: online),
                      if (!online)
                        SettingsOfflineNote(text: t.tr('accountNeedsInternet')),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

String _date(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// The shop this computer is connected to, with its plan and the way into
/// the Shop and Subscription pages.
class _ConnectedShopCard extends ConsumerWidget {
  const _ConnectedShopCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final shopId = ref.watch(cloudSyncLinkedShopIdProvider).valueOrNull;
    final linked = shopId != null && shopId.isNotEmpty;
    final profile = ref.watch(shopProfileProvider).valueOrNull;
    final cloudName = ref.watch(cloudSyncLinkedShopNameProvider).valueOrNull;
    final status = ref.watch(licenseStatusProvider).valueOrNull;
    final license =
        status != null && !status.softLocked ? status.license : null;
    final logo = profile?.logoPath;
    ImageProvider? image;
    if (logo != null && logo.isNotEmpty && File(logo).existsSync()) {
      image = FileImage(File(logo));
    } else if (profile?.cloudLogoUrl != null &&
        profile!.cloudLogoUrl!.isNotEmpty) {
      image = NetworkImage(ApiRoute.image(profile.cloudLogoUrl!));
    }
    final name =
        (cloudName?.isNotEmpty == true ? cloudName : profile?.name) ?? '';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.storefront_outlined, size: 20, color: cs.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    t.tr('accConnectedShop'),
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (!linked)
              Text(t.tr('accNoShopConnected'))
            else
              Row(
                children: [
                  ProfileAvatar(
                    image: image,
                    initials: initialsOf(name),
                    size: 56,
                    square: true,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          children: [
                            if (license != null && license.planName.isNotEmpty)
                              CaveBadge(
                                license.planName,
                                kind: CaveToneKind.info,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.storefront_outlined),
                  label: Text(t.tr('accOpenShopPage')),
                  onPressed: () => Navigator.of(context)
                      .pushReplacementNamed(Routes.settings, arguments: 'shop'),
                ),
                if (linked)
                  OutlinedButton.icon(
                    icon: const Icon(Icons.workspace_premium_outlined),
                    label: Text(t.tr('accOpenPlanPage')),
                    onPressed:
                        () => Navigator.of(context).pushReplacementNamed(
                          Routes.settings,
                          arguments: 'subscription',
                        ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
