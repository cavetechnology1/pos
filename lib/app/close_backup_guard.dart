import 'dart:async';
import 'dart:io';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/services/backup_service.dart';
import 'package:cave_pos/core/services/preferences_service.dart';

/// Intercepts the desktop window's close button to take a database backup
/// first (see BackupService.backupOnClose), with a "Saving a backup..."
/// overlay while it runs. The backup is capped by [timeout]: a stuck disk
/// or unreachable backup folder must never trap the app open - the window
/// closes regardless, and the backup's temp-then-rename write means a cut
/// short copy can't leave a corrupt backup file behind.
class CloseBackupGuard extends StatefulWidget {
  const CloseBackupGuard({
    super.key,
    required this.child,
    this.runBackup,
    this.closeWindow,
    this.registerWithWindowManager = true,
    this.timeout = const Duration(seconds: 15),
    this.closeTimeout = const Duration(seconds: 5),
    this.minimumOverlay = const Duration(milliseconds: 600),
  });

  final Widget child;
  final Future<void> Function()? runBackup;
  final Future<void> Function()? closeWindow;
  final bool registerWithWindowManager;
  final Duration timeout;
  final Duration closeTimeout;

  /// Keeps the overlay up long enough to read instead of a one-frame flash
  /// when the backup itself only takes a few milliseconds.
  final Duration minimumOverlay;

  @override
  State<CloseBackupGuard> createState() => CloseBackupGuardState();
}

class CloseBackupGuardState extends State<CloseBackupGuard>
    with WindowListener, WidgetsBindingObserver {
  bool _closing = false;
  bool _exitApproved = false;
  Future<void>? _backupTask;

  bool get _isDesktop =>
      !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.registerWithWindowManager && _isDesktop) {
      windowManager.addListener(this);
      unawaited(windowManager.setPreventClose(true));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (widget.registerWithWindowManager && _isDesktop) {
      windowManager.removeListener(this);
    }
    super.dispose();
  }

  /// The window's close button (and Alt+F4 / taskbar close on Windows).
  @override
  Future<void> onWindowClose() async {
    if (_closing) return;
    await _ensureBackup();
    _exitApproved = true;
    try {
      await (widget.closeWindow ?? windowManager.destroy)().timeout(
        widget.closeTimeout,
      );
    } catch (error) {
      debugPrint('[CloseBackupGuard] Window could not close: $error');
      _exitApproved = false;
      _backupTask = null;
      if (mounted) {
        setState(() => _closing = false);
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context).tr('closingWindowFailed'),
            ),
          ),
        );
      }
    }
  }

  /// Quitting the whole app (Cmd+Q / the app menu's Quit on macOS) never
  /// fires a window-close event - it arrives here instead, and went
  /// straight past the backup until this was handled (verified live).
  /// Also reached when onWindowClose's own destroy() terminates the app;
  /// by then the backup already ran, so it just lets the exit through.
  @override
  Future<AppExitResponse> didRequestAppExit() async {
    if (!_exitApproved) await _ensureBackup();
    _exitApproved = true;
    return AppExitResponse.exit;
  }

  Future<void> _ensureBackup() => _backupTask ??= _backUpWithOverlay();

  Future<void> _backUpWithOverlay() async {
    setState(() => _closing = true);
    final backup =
        widget.runBackup ??
        () => BackupService().backupOnClose(PreferencesService());
    await Future.wait([
      Future<void>.sync(() async {
        await backup();
      }).timeout(widget.timeout, onTimeout: () {}).catchError((_) {}),
      Future<void>.delayed(widget.minimumOverlay),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        if (_closing)
          Positioned.fill(
            child: AbsorbPointer(
              child: ColoredBox(
                color: Colors.black54,
                child: Center(child: _ClosingCard()),
              ),
            ),
          ),
      ],
    );
  }
}

class _ClosingCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(width: 260, child: LinearProgressIndicator()),
            const SizedBox(height: 16),
            Text(t.tr('closingBackupTitle'), style: textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(t.tr('closingBackupBody'), style: textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
