import 'package:cave_pos/core/services/cloud_sync_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';

/// Cloud sign-in is separate from the till's local staff/PIN session.
class CentralBrowserSignIn extends ConsumerStatefulWidget {
  const CentralBrowserSignIn({
    super.key,
    required this.onSignedIn,
    this.enabled = true,
  });
  final Future<void> Function() onSignedIn;
  final bool enabled;
  @override
  ConsumerState<CentralBrowserSignIn> createState() =>
      _CentralBrowserSignInState();
}

class _CentralBrowserSignInState extends ConsumerState<CentralBrowserSignIn> {
  bool _busy = false;
  int _attempt = 0;
  late final CloudSyncService _cloud;
  @override
  void initState() {
    super.initState();
    _cloud = ref.read(cloudSyncServiceProvider);
  }

  String? _error;
  @override
  void dispose() {
    _attempt++;
    if (_busy) _cloud.cancelAccountsSignIn();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final attempt = ++_attempt;
    final result = await _cloud.signInWithAccounts();
    if (!mounted || attempt != _attempt) return;
    setState(() {
      _busy = false;
      if (!result.success) _error = result.error;
    });
    if (result.success) await widget.onSignedIn();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: widget.enabled && !_busy ? _start : null,
          icon: const Icon(Icons.open_in_browser),
          label: Text(t.tr('accountContinueWithCave')),
        ),
        if (_busy)
          TextButton(
            onPressed: () async {
              _attempt++;
              await _cloud.cancelAccountsSignIn();
              if (mounted) {
                setState(() {
                  _busy = false;
                });
              }
            },
            child: Text(t.tr('cancel')),
          ),
        if (_error != null)
          Text(
            t.tr('centralAccountSignInFailed'),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    );
  }
}
