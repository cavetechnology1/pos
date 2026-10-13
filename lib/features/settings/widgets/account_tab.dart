import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/features/shared/registration_card.dart';
import 'google_device_sign_in.dart';
import 'settings_shared.dart';

class AccountTab extends ConsumerStatefulWidget {
  const AccountTab({super.key, this.embedded = false});
  final bool embedded;
  @override
  ConsumerState<AccountTab> createState() => _AccountTabState();
}

class _AccountTabState extends ConsumerState<AccountTab>
    with WidgetsBindingObserver {
  String? _email, _name;
  bool _refreshing = false, _refreshAgain = false, _signingOut = false;
  Future<void>? _refreshTask;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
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
          if (mounted) setState(() => _name = profile.displayName);
        } catch (_) {
          /* The account profile is optional; activation has already run. */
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
        Uri.https('shops.cave.technology', '/account'),
        mode: LaunchMode.externalApplication,
      );
      if (!opened) throw StateError('browser');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).tr('browserOpenFailed')),
          ),
        );
      }
    }
  }

  Future<void> _signOut() async {
    final t = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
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
    return SingleChildScrollView(
      padding: kSettingsPagePadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RegistrationCard(
            signedIn: _email?.isNotEmpty == true,
            activating: _refreshing,
            onRetry: online && !_refreshing ? _refresh : null,
          ),
          SettingsSectionCard(
            icon: Icons.cloud_outlined,
            title: t.tr('caveAccount'),
            subtitle: t.tr('caveAccountBrowserBody'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_refreshing) const LinearProgressIndicator(),
                if (_email?.isNotEmpty == true) ...[
                  if (_name?.isNotEmpty == true)
                    Text(
                      _name!,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  SelectableText(_email!, textDirection: TextDirection.ltr),
                  if (unlimited) ...[
                    const SizedBox(height: 8),
                    Text(t.tr('caveLocalRecordsActivated')),
                  ],
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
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
                ] else
                  CaveBrowserSignIn(onSignedIn: _refresh, enabled: online),
                if (!online)
                  SettingsOfflineNote(text: t.tr('accountNeedsInternet')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
