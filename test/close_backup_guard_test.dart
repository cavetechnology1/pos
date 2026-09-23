import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cave_pos/app/close_backup_guard.dart';
import 'package:cave_pos/core/l10n/app_localizations.dart';

Future<CloseBackupGuardState> _pump(
  WidgetTester tester, {
  required Future<void> Function() runBackup,
  required Future<void> Function() closeWindow,
  Duration timeout = const Duration(seconds: 15),
}) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: const [AppLocalizations.delegate],
      supportedLocales: supportedLocales,
      builder:
          (context, child) => CloseBackupGuard(
            registerWithWindowManager: false,
            runBackup: runBackup,
            closeWindow: closeWindow,
            timeout: timeout,
            minimumOverlay: Duration.zero,
            child: child!,
          ),
      home: const Scaffold(body: Text('till')),
    ),
  );
  await tester.pump();
  return tester.state<CloseBackupGuardState>(find.byType(CloseBackupGuard));
}

void main() {
  testWidgets('closing shows the backup overlay, backs up, then closes - in that order', (
    tester,
  ) async {
    final events = <String>[];
    final backupGate = Completer<void>();
    final state = await _pump(
      tester,
      runBackup: () async {
        events.add('backup-start');
        await backupGate.future;
        events.add('backup-done');
      },
      closeWindow: () async => events.add('closed'),
    );

    final closing = state.onWindowClose();
    await tester.pump();

    expect(find.text('Saving a backup...'), findsOneWidget);
    expect(events, ['backup-start'], reason: 'must not close before the backup finishes');

    backupGate.complete();
    await tester.pump(const Duration(milliseconds: 10));
    await closing;
    expect(events, ['backup-start', 'backup-done', 'closed']);
  });

  testWidgets('a backup that fails still lets the app close', (tester) async {
    var closed = false;
    final state = await _pump(
      tester,
      runBackup: () async => throw Exception('disk full'),
      closeWindow: () async => closed = true,
    );

    final closing = state.onWindowClose();
    await tester.pump(const Duration(milliseconds: 10));
    await closing;
    expect(closed, isTrue);
  });

  testWidgets('a backup that hangs is cut off by the timeout - the app never gets stuck open', (
    tester,
  ) async {
    var closed = false;
    final state = await _pump(
      tester,
      runBackup: () => Completer<void>().future, // never completes
      closeWindow: () async => closed = true,
      timeout: const Duration(milliseconds: 50),
    );

    final closing = state.onWindowClose();
    await tester.pump(const Duration(milliseconds: 20));
    expect(closed, isFalse, reason: 'still inside the timeout window');
    await tester.pump(const Duration(milliseconds: 100));
    await closing;
    expect(closed, isTrue);
  });

  testWidgets('quitting the app (Cmd+Q) backs up before allowing the exit', (tester) async {
    final events = <String>[];
    final gate = Completer<void>();
    final state = await _pump(
      tester,
      runBackup: () async {
        events.add('backup-start');
        await gate.future;
        events.add('backup-done');
      },
      closeWindow: () async => events.add('window-destroyed'),
    );

    final exit = state.didRequestAppExit();
    await tester.pump();
    expect(find.text('Saving a backup...'), findsOneWidget);
    expect(events, ['backup-start']);

    gate.complete();
    await tester.pump(const Duration(milliseconds: 10));
    expect(await exit, AppExitResponse.exit);
    expect(events, ['backup-start', 'backup-done'],
        reason: 'the OS finishes the quit itself - no extra destroy call');
  });

  testWidgets('the exit request that follows a window close does not back up twice', (
    tester,
  ) async {
    var backups = 0;
    final state = await _pump(
      tester,
      runBackup: () async => backups++,
      closeWindow: () async {},
    );

    final closing = state.onWindowClose();
    await tester.pump(const Duration(milliseconds: 10));
    await closing;
    // On macOS, destroy() terminates the app, which then asks to exit.
    expect(await state.didRequestAppExit(), AppExitResponse.exit);
    expect(backups, 1);
  });

  testWidgets('clicking close again while backing up does not start a second backup', (
    tester,
  ) async {
    var backups = 0;
    var closes = 0;
    final gate = Completer<void>();
    final state = await _pump(
      tester,
      runBackup: () async {
        backups++;
        await gate.future;
      },
      closeWindow: () async => closes++,
    );

    final first = state.onWindowClose();
    await tester.pump();
    await state.onWindowClose();
    gate.complete();
    await tester.pump(const Duration(milliseconds: 10));
    await first;

    expect(backups, 1);
    expect(closes, 1);
  });
}
