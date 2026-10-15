// Runs the tablet display server for a browser check. Not part of the suite:
//
//   LAN_COMMANDS=/tmp/lan.txt LAN_PORT=8799 flutter test tool_screens/lan_page_driver_test.dart
//
// A script (for example one driving headless Chrome) appends lines to the
// commands file: `config <json>` or `snapshot <json>` change what the page
// shows, `quit` ends the run. Pictures in a message are served by id.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cave_pos/features/customer_display/display_models.dart';
import 'package:cave_pos/features/customer_display/lan/lan_display_server.dart';

void main() {
  // Lets the server read the app logo from the bundled assets.
  TestWidgetsFlutterBinding.ensureInitialized();
  test('tablet page driver', () async {
    final commands = File(Platform.environment['LAN_COMMANDS'] ?? '/tmp/lan.txt');
    final port = int.parse(Platform.environment['LAN_PORT'] ?? '8799');
    commands.writeAsStringSync(''); // start clean: no stale commands
    final server = LanDisplayServer(
      port: port,
      code: '123456',
      status: ValueNotifier(LanDisplayStatus.off),
      bindAddress: InternetAddress.loopbackIPv4,
    );
    await server.start();
    stdout.writeln('READY http://127.0.0.1:${server.boundPort}/?code=123456');
    var done = 0;
    final deadline = DateTime.now().add(const Duration(minutes: 3));
    while (DateTime.now().isBefore(deadline)) {
      final lines = commands.readAsLinesSync();
      for (; done < lines.length; done++) {
        final line = lines[done];
        if (line == 'quit') {
          await server.stop();
          return;
        }
        final space = line.indexOf(' ');
        if (space < 0) continue;
        final kind = line.substring(0, space);
        final json = Map<String, dynamic>.from(jsonDecode(line.substring(space + 1)) as Map);
        if (kind == 'config') server.setConfig(DisplayConfig.fromJson(json));
        if (kind == 'snapshot') server.setSnapshot(DisplaySnapshot.fromJson(json));
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    await server.stop();
  }, timeout: const Timeout(Duration(minutes: 4)));
}
