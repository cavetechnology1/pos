import 'dart:async';

/// Child-window-only lifecycle. Never terminate the application: on macOS the
/// window_manager destroy API terminates NSApp, including the cashier window.
class CustomerDisplayWindowCloser {
  CustomerDisplayWindowCloser({
    required this.setPreventClose,
    required this.closeChild,
  });
  final Future<void> Function(bool) setPreventClose;
  final Future<void> Function() closeChild;
  Future<void>? _pending;
  bool _closed = false;

  Future<void> request({bool fromTill = false}) {
    if (!fromTill) return Future.value();
    if (_closed) return Future.value();
    if (_pending != null) return _pending!;
    final result = Completer<void>();
    _pending = result.future;
    unawaited(_perform(result));
    return result.future;
  }

  Future<void> _perform(Completer<void> result) async {
    try {
      await setPreventClose(false);
      await closeChild();
      _closed = true;
      result.complete();
    } catch (error, stack) {
      // Restore the child guard on failure; a later authorized retry is allowed.
      try {
        await setPreventClose(true);
      } catch (_) {
        // Preserve the original error; never fall back to app-wide destruction.
      }
      result.completeError(error, stack);
    } finally {
      _pending = null;
    }
  }
}
