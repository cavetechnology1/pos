import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import '../tool/check_release_identity.dart' as preflight;

void main() {
  final source = Directory.current.path;
  final config =
      jsonDecode(File('.dart_tool/package_config.json').readAsStringSync())
          as Map;
  final sdk = Directory.fromUri(Uri.parse(config['flutterRoot'] as String));
  final dart =
      '${sdk.path}/bin/cache/dart-sdk/bin/dart${Platform.isWindows ? '.exe' : ''}';
  late Directory root, repo;
  late File recordFile;
  late Map<String, dynamic> record;

  Future<ProcessResult> run({List<String>? args, String? cwd}) =>
      Process.run(dart, [
        '${repo.path}/tool/check_release_identity.dart',
        ...args ??
            [
              '--accounts-enabled=true',
              '--canonical-profile-enabled=true',
              '--platform=macos',
              '--acceptance-file=${recordFile.path}',
            ],
      ], workingDirectory: cwd ?? repo.path);
  Future<void> saveRecord() async =>
      recordFile.writeAsString(jsonEncode(record));

  setUp(() async {
    root = await Directory.systemTemp.createTemp('synthetic_pos_release_cli_');
    repo = await Directory('${root.path}/repo').create();
    for (final relative in [
      'tool/check_release_identity.dart',
      'lib/core/accounts/identity_build_policy.dart',
      'lib/core/services/pos_product_boundary.dart',
      'lib/core/services/cloud_native_profile.dart',
      'lib/core/services/cloud_paid_configuration.dart',
      'lib/core/services/cloud_paid_lease_v3.dart',
      '.dart_tool/package_config.json',
    ]) {
      final target = File('${repo.path}/$relative');
      await target.parent.create(recursive: true);
      await File('$source/$relative').copy(target.path);
    }
    await File('${repo.path}/.gitignore').writeAsString('.dart_tool/\n');
    for (final args in [
      ['init', '-q'],
      ['add', '.'],
      [
        '-c',
        'user.name=Synthetic Test',
        '-c',
        'user.email=synthetic@example.invalid',
        '-c',
        'commit.gpgsign=false',
        'commit',
        '-qm',
        'Synthetic preflight fixture',
      ],
    ]) {
      final result = await Process.run(
        'git',
        args,
        workingDirectory: repo.path,
      );
      expect(result.exitCode, 0, reason: '${result.stderr}');
    }
    final head = await Process.run('git', [
      'rev-parse',
      'HEAD',
    ], workingDirectory: repo.path);
    record = {
      'version': 1,
      'decision': 'accepted-for-customer-packaging',
      'product': 'cave-pos',
      'clientId': 'cave-pos-desktop',
      'projectId': 'cave-shops',
      'sourceRevision': '${head.stdout}'.trim(),
      'platform': 'macos',
      'nativeProfileContractSha256': preflight.nativeProfileContractSha256,
      'evidence': <String, dynamic>{},
    };
    for (final name in preflight.requiredEvidence) {
      final bytes = utf8.encode('SYNTHETIC TEST ONLY: $name');
      await File('${root.path}/$name.txt').writeAsBytes(bytes);
      record['evidence'][name] = {
        'path': '$name.txt',
        'sha256': sha256.convert(bytes).toString(),
      };
    }
    recordFile = File('${root.path}/synthetic-record.json');
    await saveRecord();
  });
  tearDown(() async => root.delete(recursive: true));

  test(
    'clean synthetic revision with all hash-pinned evidence yields only digest',
    () async {
      final result = await run();
      expect(result.exitCode, 0, reason: '${result.stderr}');
      expect(
        '${result.stdout}'.trim(),
        sha256.convert(await recordFile.readAsBytes()).toString(),
      );
      expect(result.stderr, isEmpty);
    },
  );
  test(
    'dirty source and changed evidence are refused without leaking artifact bytes',
    () async {
      final file = File('${repo.path}/unreviewed.txt');
      await file.writeAsString('synthetic');
      expect((await run()).exitCode, 1);
      await file.delete();
      await File(
        '${root.path}/nativeAccounts.txt',
      ).writeAsString('PRIVATE SYNTHETIC BODY');
      final result = await run();
      expect(result.exitCode, 1);
      expect(result.stdout, isEmpty);
      expect('${result.stderr}', isNot(contains('PRIVATE SYNTHETIC BODY')));
    },
  );
  test(
    'wrong revision/platform, missing evidence and malformed record are refused',
    () async {
      final original = record['sourceRevision'];
      record['sourceRevision'] = '0' * 40;
      await saveRecord();
      expect((await run()).exitCode, 1);
      record['sourceRevision'] = original;
      record['platform'] = 'windows';
      await saveRecord();
      expect((await run()).exitCode, 1);
      record['platform'] = 'macos';
      await saveRecord();
      await File('${root.path}/retirement.txt').delete();
      expect((await run()).exitCode, 1);
      await recordFile.writeAsString('PRIVATE MALFORMED JSON');
      final result = await run();
      expect(result.exitCode, 1);
      expect('${result.stderr}', isNot(contains('PRIVATE MALFORMED JSON')));
    },
  );
  test('no flags/record and another checkout cannot pass', () async {
    expect(
      (await run(
        args: [
          '--accounts-enabled=false',
          '--canonical-profile-enabled=false',
          '--platform=macos',
          '--acceptance-file=',
        ],
      )).exitCode,
      1,
    );
    expect((await run(cwd: source)).exitCode, 1);
  });
}
