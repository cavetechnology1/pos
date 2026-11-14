// SOURCE-ONLY CI-style fixture. NOT AUTHORIZED TO LAUNCH in current session.
// Future dedicated fake-data two-engine QA entrypoint; never imports product main.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';
import 'package:cave_pos/features/customer_display/customer_display_window_app.dart';
import 'package:cave_pos/features/customer_display/display_models.dart';
import 'package:flutter/services.dart';
import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

int printerCalls = 0, pathCalls = 0;

class _NoNetwork extends HttpOverrides {
  int calls = 0;
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    calls++;
    throw const SocketException('QA network forbidden');
  }
}

class _NoPaths extends PathProviderPlatform with MockPlatformInterfaceMixin {
  @override
  Future<String?> getApplicationSupportPath() async {
    pathCalls++;
    throw StateError('QA product storage forbidden');
  }
}

class _Messenger implements BinaryMessenger {
  _Messenger(this.delegate);
  final BinaryMessenger delegate;
  @override
  Future<ByteData?>? send(String channel, ByteData? message) {
    if (channel == 'net.nfet.printing') {
      printerCalls++;
      throw StateError('QA printer forbidden');
    }
    return delegate.send(channel, message);
  }

  @override
  void setMessageHandler(String channel, MessageHandler? handler) =>
      delegate.setMessageHandler(channel, handler);
  @override
  Future<void> handlePlatformMessage(
    String channel,
    ByteData? data,
    PlatformMessageResponseCallback? callback,
  ) async {
    ServicesBinding.instance.channelBuffers.push(channel, data, (reply) {
      callback?.call(reply);
    });
  }
}

class _QaBinding extends WidgetsFlutterBinding {
  @override
  BinaryMessenger createBinaryMessenger() =>
      _Messenger(super.createBinaryMessenger());
}

void check(bool condition, String message) {
  if (!condition) throw StateError(message);
}

Future<void> until(Future<bool> Function() predicate, String message) async {
  final end = DateTime.now().add(const Duration(seconds: 20));
  while (DateTime.now().isBefore(end)) {
    if (await predicate()) return;
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  throw StateError(message);
}

bool rendered(String value) {
  var found = false;
  void visit(Element e) {
    final w = e.widget;
    if (w is Text && (w.data ?? '').contains(value)) found = true;
    e.visitChildren(visit);
  }

  final root = WidgetsBinding.instance.rootElement;
  if (root != null) visit(root);
  return found;
}

Future<void> main() async {
  const source = String.fromEnvironment('CAVE_QA_SOURCE_SHA');
  final expected = Platform.environment['CAVE_NATIVE_QA_EXECUTABLE'];
  final root = Platform.environment['CAVE_POS_DISPLAY_QA_ROOT'];
  final token = Platform.environment['CAVE_POS_DISPLAY_QA_TOKEN'];
  check(
    const bool.fromEnvironment('CAVE_NATIVE_POS_DISPLAY_QA') &&
        Platform.isMacOS &&
        RegExp(r'^[a-f0-9]{64}$').hasMatch(source) &&
        Platform.environment['CAVE_QA_SOURCE_SHA'] == source,
    'Explicit matching QA build required',
  );
  check(
    expected != null &&
        expected.startsWith('/') &&
        !expected.split('/').contains('..') &&
        File(expected).resolveSymbolicLinksSync() == expected &&
        File(Platform.resolvedExecutable).resolveSymbolicLinksSync() ==
            expected,
    'Exact QA executable required',
  );
  final parts = expected!.split('/');
  check(
    parts.length > 4 &&
        parts[parts.length - 2] == 'MacOS' &&
        parts[parts.length - 3] == 'Contents' &&
        parts[parts.length - 4].endsWith('QA.app'),
    'Separate QA bundle required',
  );
  final temp = Directory.systemTemp.resolveSymbolicLinksSync();
  check(
    root != null &&
        token != null &&
        RegExp(r'^[a-f0-9]{32}$').hasMatch(token) &&
        temp.endsWith('/Library/Containers/technology.cave.pos.qa/Data/tmp') &&
        root.startsWith('$temp/pos-customer-window-qa-') &&
        !root.substring(temp.length + 1).contains('/') &&
        Directory(root).resolveSymbolicLinksSync() == root &&
        !FileSystemEntity.isLinkSync('$root/qa-only') &&
        File('$root/qa-only').readAsStringSync() == token,
    'Owned QA root required',
  );
  void marker(String name, Map<String, Object?> values) {
    File('$root/$name.tmp').writeAsStringSync(
      jsonEncode({
        'token': token,
        'sourceSha': source,
        'pid': pid,
        'executable': expected,
        ...values,
      }),
      flush: true,
    );
    File('$root/$name.tmp').renameSync('$root/$name.json');
  }

  final network = _NoNetwork();
  HttpOverrides.global = network;
  PathProviderPlatform.instance = _NoPaths();
  _QaBinding();
  try {
    final window = await WindowController.fromCurrentEngine();
    final previewMode = Platform.environment['CAVE_CUSTOMER_PREVIEW_QA'];
    if (previewMode != null) {
      check(['ipc', 'native'].contains(previewMode), 'Unknown preview QA mode');
      check(
        Platform.environment['CAVE_DISPLAY_DEMO_SHOTS'] == null,
        'No screenshot output allowed',
      );
      final control = WindowMethodChannel(
        'qa/customer-preview/$token',
        mode: ChannelMode.bidirectional,
      );
      if (window.arguments.isNotEmpty) {
        final args = CustomerDisplayWindowArgs.tryParse(window.arguments);
        check(
          args != null &&
              args.preview &&
              args.bounds == null &&
              args.config.shopName == 'QA preview only' &&
              args.config.logoPath == null &&
              args.config.promoImages.isEmpty &&
              args.config.shopUrl == null,
          'Only fake preview args accepted',
        );
        await runCustomerDisplayWindow(args!);
        await control.setMethodCallHandler((call) async {
          check(
            call.method == 'native-close' && call.arguments == token,
            'Unknown QA control',
          );
          marker('customer-native-close', {'windowId': window.windowId});
          // Exercises native windowShouldClose; preview has no recursive close listener.
          await windowManager.close();
          return null;
        });
        await until(
          () async => rendered('QA preview only'),
          'Preview not rendered',
        );
        check(
          network.calls == 0 && printerCalls == 0 && pathCalls == 0,
          'Child forbidden effect',
        );
        marker('customer-ready', {
          'windowId': window.windowId,
          'databaseOpened': false,
          'renderedPreview': true,
          'networkCalls': 0,
          'printerCalls': 0,
          'productPathCalls': 0,
        });
        return;
      }
      runApp(const MaterialApp(home: Scaffold(body: Text('QA parent alive'))));
      final child = await WindowController.create(
        WindowConfiguration(
          hiddenAtLaunch: true,
          arguments:
              CustomerDisplayWindowArgs(
                preview: true,
                bounds: null,
                config: const DisplayConfig(shopName: 'QA preview only'),
              ).encode(),
        ),
      );
      await until(
        () async => File('$root/customer-ready.json').existsSync(),
        'Preview did not become ready',
      );
      final ready =
          jsonDecode(File('$root/customer-ready.json').readAsStringSync())
              as Map;
      check(
        ready['token'] == token &&
            ready['sourceSha'] == source &&
            ready['windowId'] == child.windowId &&
            child.windowId != window.windowId,
        'Foreign preview engine',
      );
      final channel = WindowMethodChannel(
        '$customerDisplayChannelName/preview',
        mode: ChannelMode.unidirectional,
      );
      check(
        await channel
                .invokeMethod('ping')
                .timeout(const Duration(seconds: 5)) ==
            'pong',
        'Preview IPC not ready',
      );
      try {
        if (previewMode == 'ipc') {
          await channel
              .invokeMethod('close')
              .timeout(const Duration(seconds: 3));
        } else {
          await control
              .invokeMethod('native-close', token)
              .timeout(const Duration(seconds: 3));
        }
      } on TimeoutException {
        // Closing destroys the receiving engine; the actual removal below is required.
      }
      await until(
        () async =>
            !(await WindowController.getAll()).any(
              (w) => w.windowId == child.windowId,
            ),
        'Preview did not close',
      );
      final windows = await WindowController.getAll();
      check(
        windows.any((w) => w.windowId == window.windowId) &&
            rendered('QA parent alive'),
        'Parent did not survive preview closure',
      );
      check(
        network.calls == 0 && printerCalls == 0 && pathCalls == 0,
        'Main forbidden effect',
      );
      if (previewMode == 'native') {
        final native =
            jsonDecode(
                  File('$root/customer-native-close.json').readAsStringSync(),
                )
                as Map;
        check(
          native['token'] == token &&
              native['sourceSha'] == source &&
              native['windowId'] == child.windowId,
          'Native close not observed',
        );
      }
      marker('done', {
        'status': 'passed',
        'mode': previewMode,
        'mainWindowId': window.windowId,
        'childWindowId': child.windowId,
        'childClosed': true,
        'parentRendered': true,
        'databaseOpened': false,
        'networkCalls': 0,
        'printerCalls': 0,
        'productPathCalls': 0,
        'child': ready,
      });
      return;
    }
    throw StateError('Explicit customer preview QA mode required');
  } catch (error) {
    marker('failed', {
      'status': 'failed',
      'errorType': error.runtimeType.toString(),
    });
    rethrow;
  }
}
