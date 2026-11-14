import 'dart:convert';
import 'dart:io';

import 'package:cave_pos/core/accounts/identity_build_policy.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tool/check_release_identity.dart' as preflight;

const _revision = '1111111111111111111111111111111111111111';
Map<String, dynamic> _record() => {
  'version': 1,
  'decision': 'accepted-for-customer-packaging',
  'product': 'cave-pos',
  'clientId': 'cave-pos-desktop',
  'projectId': 'cave-shops',
  'sourceRevision': _revision,
  'platform': 'macos',
  'nativeProfileContractSha256': preflight.nativeProfileContractSha256,
  'evidence': {
    for (final name in preflight.requiredEvidence)
      name: {
        'path': '$name.txt',
        'sha256': sha256.convert(utf8.encode('synthetic $name')).toString(),
      },
  },
};
List<String> _validate(
  Object? record, {
  String platform = 'macos',
  String revision = _revision,
}) => preflight.validateAcceptance(
  record,
  sourceRevision: revision,
  platform: platform,
);

void main() {
  test(
    'canonical customer flags are both mandatory; neither is enabled implicitly',
    () {
      expect(
        IdentityBuildPolicy.customerModeBlockers(
          accountsEnabled: false,
          canonicalProfileEnabled: false,
        ),
        hasLength(2),
      );
      expect(
        IdentityBuildPolicy.customerModeBlockers(
          accountsEnabled: true,
          canonicalProfileEnabled: false,
        ),
        hasLength(1),
      );
      expect(
        IdentityBuildPolicy.customerModeBlockers(
          accountsEnabled: false,
          canonicalProfileEnabled: true,
        ),
        hasLength(1),
      );
      expect(
        IdentityBuildPolicy.customerModeBlockers(
          accountsEnabled: true,
          canonicalProfileEnabled: true,
        ),
        isEmpty,
      );
    },
  );
  test('synthetic exact acceptance shape is bookkeeping, not live proof', () {
    expect(_validate(_record()), isEmpty);
  });
  test('wrong/missing/extra record fields are refused', () {
    expect(_validate(null), isNotEmpty);
    for (final name in _record().keys) {
      expect(_validate(_record()..remove(name)), isNotEmpty, reason: name);
      expect(_validate(_record()..[name] = 'wrong'), isNotEmpty, reason: name);
    }
    expect(_validate(_record()..['extra'] = true), isNotEmpty);
    expect(_validate(_record()..['version'] = 1.0), isNotEmpty);
    expect(_validate(_record(), platform: 'windows'), isNotEmpty);
    expect(
      _validate(
        _record(),
        revision: '2222222222222222222222222222222222222222',
      ),
      isNotEmpty,
    );
  });
  test(
    'all bounded evidence references required; URL, traversal and unknown fields refused',
    () {
      for (final name in preflight.requiredEvidence) {
        final record = _record();
        (record['evidence'] as Map).remove(name);
        expect(_validate(record), isNotEmpty);
      }
      for (final path in [
        '../private.txt',
        '/private.txt',
        'https://example.test/evidence.txt',
        r'..\private.txt',
        'noextension',
        'a/../private.txt',
      ]) {
        final record = _record();
        record['evidence']['nativeAccounts']['path'] = path;
        expect(_validate(record), isNotEmpty, reason: path);
      }
      final record = _record();
      record['evidence']['nativeAccounts']['extra'] = 'forbidden';
      expect(_validate(record), isNotEmpty);
    },
  );
  group('local evidence integrity', () {
    late Directory root;
    setUp(() async {
      root = await Directory.systemTemp.createTemp(
        'synthetic_pos_release_evidence_',
      );
      for (final name in preflight.requiredEvidence) {
        await File('${root.path}/$name.txt').writeAsString('synthetic $name');
      }
    });
    tearDown(() async => root.delete(recursive: true));
    test('all exact synthetic evidence hashes pass', () async {
      await preflight.verifyEvidence(_record(), root);
    });
    test('changed, empty or oversized artifacts fail', () async {
      final file = File('${root.path}/nativeAccounts.txt');
      for (final content in ['changed', '', 'x' * (2 * 1024 * 1024 + 1)]) {
        await file.writeAsString(content);
        await expectLater(
          preflight.verifyEvidence(_record(), root),
          throwsA(isA<preflight.ReleasePreflightFailure>()),
        );
      }
    });
    test('missing and symlink artifacts fail', () async {
      final file = File('${root.path}/nativeAccounts.txt');
      await file.delete();
      await expectLater(
        preflight.verifyEvidence(_record(), root),
        throwsA(isA<FileSystemException>()),
      );
      await Link(file.path).create('${root.path}/nativeProfile.txt');
      await expectLater(
        preflight.verifyEvidence(_record(), root),
        throwsA(isA<preflight.ReleasePreflightFailure>()),
      );
    });
  });
  test(
    'entrypoint and packagers cannot silently use an unqualified or reused release',
    () {
      final main = File('lib/main.dart').readAsStringSync();
      expect(
        main.indexOf('IdentityBuildPolicy.verifyEntrypoint();'),
        lessThan(main.indexOf('WidgetsFlutterBinding.ensureInitialized();')),
      );
      for (final path in [
        'tool/build-macos-release.sh',
        'tool/build-windows-release.ps1',
      ]) {
        final script = File(path).readAsStringSync();
        expect(
          script.indexOf('check_release_identity.dart'),
          lessThan(script.indexOf('flutter build')),
        );
        expect(script, contains('CAVE_POS_BUILD_PURPOSE=customer'));
        expect(script, contains('CAVE_POS_RELEASE_ACCEPTANCE_SHA256='));
        expect(
          script,
          contains('Release reuse/extra arguments are unsupported'),
        );
      }
    },
  );
  test(
    'macOS packager failure/reuse never reaches native tools or staging',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'synthetic_pos_packager_',
      );
      try {
        final tool = await Directory('${root.path}/tool').create();
        final bin = await Directory('${root.path}/bin').create();
        final log = File('${root.path}/called.txt');
        final script = await File(
          'tool/build-macos-release.sh',
        ).copy('${tool.path}/build-macos-release.sh');
        for (final command in [
          'dart',
          'flutter',
          'codesign',
          'hdiutil',
          'curl',
        ]) {
          final fake = File('${bin.path}/$command');
          await fake.writeAsString(
            '#!/bin/sh\necho $command >> "${log.path}"\nexit 1\n',
          );
          expect((await Process.run('chmod', ['+x', fake.path])).exitCode, 0);
        }
        for (final args in [
          <String>[],
          ['--website-only'],
          ['--unknown'],
        ]) {
          if (await log.exists()) await log.delete();
          final result = await Process.run(
            '/bin/bash',
            [script.path, ...args],
            environment: {
              'PATH': '${bin.path}:/usr/bin:/bin',
              'CAVE_ACCOUNTS_ENABLED': 'false',
              'CAVE_POS_CANONICAL_PROFILE_ENABLED': 'false',
              'CAVE_POS_RELEASE_ACCEPTANCE_FILE': '',
            },
          );
          expect(result.exitCode, 1);
          expect(
            await log.exists() ? (await log.readAsString()).trim() : '',
            args.isEmpty ? 'dart' : '',
          );
          expect(await Directory('${root.path}/website').exists(), false);
          expect(await Directory('${root.path}/build').exists(), false);
        }
      } finally {
        await root.delete(recursive: true);
      }
    },
    skip:
        Platform.isWindows
            ? 'Bash packager requires macOS/Linux; PowerShell is a target-host gate.'
            : false,
  );
}
