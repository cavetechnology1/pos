import 'dart:io';
import 'package:window_manager/window_manager.dart';

/// Windows must close the HWND after releasing the close interception. The
/// plugin's destroy implementation only posts WM_QUIT to the calling thread.
class DesktopWindowExit {
  DesktopWindowExit({
    bool? windows,
    Future<void> Function(bool)? preventClose,
    Future<void> Function()? close,
    Future<void> Function()? destroy,
  }) : windows = windows ?? Platform.isWindows,
       preventClose = preventClose ?? windowManager.setPreventClose,
       close = close ?? windowManager.close,
       destroy = destroy ?? windowManager.destroy;

  final bool windows;
  final Future<void> Function(bool) preventClose;
  final Future<void> Function() close, destroy;

  Future<void> allowExit() async {
    if (windows) await preventClose(false);
  }

  Future<void> closeWindow() async {
    await allowExit();
    if (windows) {
      await close();
    } else {
      await destroy();
    }
  }
}
