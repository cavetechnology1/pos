import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/providers/providers.dart';
import 'package:cave_pos/features/shared/cloud_error.dart';

/// "Continue with Google" for the desktop POS. Desktop has no Firebase Auth
/// SDK (Windows/Linux aren't supported by it), so instead of a native Google
/// popup this reuses the web app's Google sign-in: it starts a pairing code,
/// opens shops.cave.technology/link-device with that code pre-filled, and
/// polls until the browser session vouches for it. Works for any way the
/// account signs in on the web (Google or password).
class GoogleDeviceSignIn extends ConsumerStatefulWidget {
  const GoogleDeviceSignIn({
    super.key,
    required this.onSignedIn,
    this.enabled = true,
  });

  /// Called once the session has been stored (tokens + email).
  final Future<void> Function() onSignedIn;
  final bool enabled;

  static const linkPageBase = 'https://shops.cave.technology/link-device';

  @override
  ConsumerState<GoogleDeviceSignIn> createState() => _GoogleDeviceSignInState();
}

class _GoogleDeviceSignInState extends ConsumerState<GoogleDeviceSignIn> {
  bool _starting = false;
  String? _code;
  Timer? _pollTimer;
  bool _polling = false;

  Uri get _linkUri => Uri.parse(
    _code == null
        ? GoogleDeviceSignIn.linkPageBase
        : '${GoogleDeviceSignIn.linkPageBase}?code=$_code',
  );

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  void _snack(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor:
            error ? Theme.of(context).colorScheme.error : Colors.green,
      ),
    );
  }

  Future<void> _start(AppLocalizations t) async {
    setState(() => _starting = true);
    final result =
        await ref.read(cloudSyncServiceProvider).startDevicePairing();
    if (!mounted) return;
    setState(() => _starting = false);

    if (!result.success || result.code == null) {
      _snack(cloudErrorText(t, result.error), error: true);
      return;
    }

    setState(() => _code = result.code);
    await launchUrl(_linkUri, mode: LaunchMode.externalApplication);
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) => _poll(t));
  }

  Future<void> _poll(AppLocalizations t) async {
    final code = _code;
    if (code == null || _polling) return;
    _polling = true;
    try {
      final result = await ref
          .read(cloudSyncServiceProvider)
          .pollDevicePairing(code);
      if (!mounted) return;

      if (result.status == 'completed') {
        _reset();
        _snack(t.tr('accountDeviceCodeLinked'));
        await widget.onSignedIn();
      } else if (result.status == 'expired') {
        _reset();
        _snack(t.tr('accountDeviceCodeExpired'), error: true);
      }
    } finally {
      _polling = false;
    }
  }

  void _reset() {
    _pollTimer?.cancel();
    _pollTimer = null;
    if (mounted) setState(() => _code = null);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;

    if (_starting) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_code == null) {
      return SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: widget.enabled ? () => _start(t) : null,
          icon: Image.asset(
            'assets/images/google_g.png',
            width: 18,
            height: 18,
            filterQuality: FilterQuality.medium,
          ),
          label: Text(t.tr('continueWithGoogle')),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.primaryContainer.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.primary.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t.tr('googleSignInInstructions'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          Center(
            child: SelectableText(
              _code!,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                letterSpacing: 4,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  t.tr('googleSignInWaiting'),
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton(
                onPressed:
                    () => launchUrl(
                      _linkUri,
                      mode: LaunchMode.externalApplication,
                    ),
                child: Text(t.tr('googleSignInOpenBrowser')),
              ),
              TextButton(onPressed: _reset, child: Text(t.tr('cancel'))),
            ],
          ),
        ],
      ),
    );
  }
}
