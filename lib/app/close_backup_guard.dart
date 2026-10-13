import 'dart:async';
import 'dart:io';
import 'dart:ui' show AppExitResponse;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import 'package:cave_pos/core/l10n/app_localizations.dart';
import 'package:cave_pos/core/services/backup_service.dart';
import 'package:cave_pos/core/services/preferences_service.dart';

/// Shares one verified backup between native close and application quit.
/// A failure stays visible until the owner chooses recovery or explicit exit.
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
  Future<bool>? _backupTask;
  BackupProgress _progress = const BackupProgress('preparing');
  String? _failure;
  String? _lastVerified;
  String? _lastVerifiedPath;
  Completer<String>? _choice;
  BackupCancellation? _cancellation;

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
    _cancellation?.cancel();
    if (_choice?.isCompleted == false) _choice!.complete('return');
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
    if (!await _ensureBackup()) return;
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
    if (!_exitApproved && !await _ensureBackup()) return AppExitResponse.cancel;
    _exitApproved = true;
    return AppExitResponse.exit;
  }

  Future<bool> _ensureBackup() => _backupTask ??= _backUpWithOverlay();

  Future<bool> _backUpWithOverlay() async {
    setState(() => _closing = true);
    String? destination;
    while (mounted) {
      _cancellation = BackupCancellation();
      setState(() {
        _failure = null;
        _progress = const BackupProgress('preparing');
      });
      try {
        await Future.wait([
          Future<void>.sync(() async {
            if (widget.runBackup != null) {
              await widget.runBackup!();
            } else {
              await BackupService().backupOnClose(
                PreferencesService(),
                throwOnFailure: true,
                destinationPath: destination,
                cancellation: _cancellation,
                onProgress: (value) {
                  if (mounted) setState(() => _progress = value);
                },
              );
            }
          }).timeout(widget.timeout),
          Future<void>.delayed(widget.minimumOverlay),
        ]);
        return true;
      } catch (error) {
        _cancellation?.cancel();
        if (!mounted) return false;
        // The guard can sit above the Navigator. Render choices in its own overlay.
        _choice = Completer<String>();
        setState(
          () =>
              _failure =
                  error is TimeoutException ? 'backupTimedOut' : 'backupFailed',
        );
        if (widget.runBackup == null) {
          _lastVerified = await PreferencesService().getString(
            BackupService.lastVerifiedBackupAtKey,
          );
          _lastVerifiedPath = await PreferencesService().getString(
            BackupService.lastVerifiedBackupPathKey,
          );
          if (mounted) setState(() {});
        }
        final choice = await _choice!.future;
        if (choice == 'exit') return true;
        if (choice == 'return') {
          _backupTask = null;
          if (mounted) setState(() => _closing = false);
          return false;
        }
        if (choice == 'destination') {
          try {
            destination = await FilePicker.platform.getDirectoryPath();
          } catch (_) {
            destination = null;
          }
          if (destination == null) {
            _backupTask = null;
            if (mounted) setState(() => _closing = false);
            return false;
          }
        }
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        if (_closing)
          Positioned.fill(
            child: ColoredBox(
              color: Colors.black54,
              child: Center(
                child: _ClosingCard(
                  progress: _progress,
                  failure: _failure,
                  lastVerified: _lastVerified,
                  lastVerifiedPath: _lastVerifiedPath,
                  onChoice: (choice) {
                    if (_choice?.isCompleted == false) {
                      _choice!.complete(choice);
                    }
                  },
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ClosingCard extends StatelessWidget {
  const _ClosingCard({
    required this.progress,
    required this.failure,
    required this.lastVerified,
    required this.lastVerifiedPath,
    required this.onChoice,
  });
  final BackupProgress progress;
  final String? failure, lastVerified, lastVerifiedPath;
  final void Function(String) onChoice;
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 540),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (failure == null)
                SizedBox(
                  width: 260,
                  child: LinearProgressIndicator(value: progress.fraction),
                ),
              const SizedBox(height: 16),
              Text(t.tr('closingBackupTitle'), style: textTheme.titleMedium),
              const SizedBox(height: 4),
              if (failure == null)
                Text(
                  t.tr('backupStage_${progress.stage}'),
                  style: textTheme.bodySmall,
                ),
              if (failure != null) ...[
                Text(t.tr(failure!), style: textTheme.bodyMedium),
                if (lastVerified != null)
                  Text(
                    '${t.tr('backupLastVerified')}: $lastVerified',
                    style: textTheme.bodySmall,
                  ),
                if (lastVerifiedPath != null)
                  SelectableText(
                    lastVerifiedPath!,
                    textDirection: TextDirection.ltr,
                    style: textTheme.bodySmall,
                  ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton(
                      onPressed: () => onChoice('retry'),
                      child: Text(t.tr('retry')),
                    ),
                    OutlinedButton(
                      onPressed: () => onChoice('destination'),
                      child: Text(t.tr('backupChooseOtherDestination')),
                    ),
                    OutlinedButton(
                      onPressed: () => onChoice('return'),
                      child: Text(t.tr('backupReturnToPos')),
                    ),
                    TextButton(
                      onPressed: () => onChoice('exit'),
                      child: Text(t.tr('backupExitWithoutNew')),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
