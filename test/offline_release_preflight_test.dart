import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import '../tool/check_offline_release.dart' as preflight;

const revision = '1111111111111111111111111111111111111111';
Map<String, dynamic> record() => {
  'version': 1,
  'decision': 'accepted-for-offline-customer-packaging',
  'product': 'cave-pos',
  'lane': 'offline-customer',
  'sourceRevision': revision,
  'platform': 'macos',
  'evidence': {
    for (final name in preflight.requiredEvidence)
      name: {
        'path': '$name.txt',
        'sha256': sha256.convert(utf8.encode('synthetic $name')).toString(),
      },
  },
};
List<String> validate(
  Object? value, {
  String sha = revision,
  String platform = 'macos',
}) => preflight.validateAcceptance(
  value,
  sourceRevision: sha,
  platform: platform,
);

void main() {
  test('CLI requires exact disabled flags and exact argument order', () {
    final args = [
      '--accounts-enabled=false',
      '--canonical-profile-enabled=false',
      '--legacy-shops-enabled=false',
      '--restaurant-enabled=false',
      '--qa-enabled=false',
      '--platform=macos',
      '--acceptance-file=synthetic.json',
    ];
    expect(preflight.parseOptions(args)['platform'], 'macos');
    for (var i = 0; i < 5; i++) {
      for (final invalid in ['true', 'FALSE', '0', '']) {
        final bad = [...args];
        bad[i] = '${args[i].split('=').first}=$invalid';
        expect(
          () => preflight.parseOptions(bad),
          throwsA(isA<preflight.ReleasePreflightFailure>()),
        );
      }
    }
    expect(
      () => preflight.parseOptions(args.reversed.toList()),
      throwsA(isA<preflight.ReleasePreflightFailure>()),
    );
    expect(
      () => preflight.parseOptions(args.take(6).toList()),
      throwsA(isA<preflight.ReleasePreflightFailure>()),
    );
    expect(
      () => preflight.parseOptions([...args, '--extra=false']),
      throwsA(isA<preflight.ReleasePreflightFailure>()),
    );
    expect(
      () => preflight.parseOptions([...args.take(6), '--acceptance-file=']),
      throwsA(isA<preflight.ReleasePreflightFailure>()),
    );
  });
  test('synthetic exact offline shape is not an acceptance decision', () {
    expect(validate(record()), isEmpty);
  });
  test('missing, malformed and additional fields fail closed', () {
    expect(validate(null), isNotEmpty);
    for (final key in record().keys) {
      expect(validate(record()..remove(key)), isNotEmpty, reason: key);
      expect(validate(record()..[key] = 'wrong'), isNotEmpty, reason: key);
    }
    expect(validate(record()..['version'] = 1.0), isNotEmpty);
    expect(validate(record()..['extra'] = true), isNotEmpty);
    expect(validate(record()..['clientId'] = 'cave-pos-desktop'), isNotEmpty);
    expect(
      validate(record()..['decision'] = 'accepted-for-customer-packaging'),
      isNotEmpty,
    );
  });
  test('exact source and supported target required', () {
    expect(
      validate(record(), sha: '2222222222222222222222222222222222222222'),
      isNotEmpty,
    );
    expect(validate(record(), sha: 'HEAD'), isNotEmpty);
    expect(validate(record(), platform: 'windows'), isNotEmpty);
    expect(
      validate(record()..['platform'] = 'android', platform: 'android'),
      isNotEmpty,
    );
  });
  test('all evidence required with bounded local reference shapes', () {
    for (final name in preflight.requiredEvidence) {
      final r = record();
      (r['evidence'] as Map).remove(name);
      expect(validate(r), isNotEmpty);
    }
    for (final path in [
      '../escape.txt',
      '/absolute.txt',
      'https://example.test/a',
      'dir/../escape.txt',
      'a\\b.txt',
      '',
    ]) {
      final r = record();
      ((r['evidence'] as Map)['offlineCore'] as Map)['path'] = path;
      expect(validate(r), isNotEmpty, reason: path);
    }
    final r = record();
    ((r['evidence'] as Map)['offlineCore'] as Map)['sha256'] = 'a';
    expect(validate(r), isNotEmpty);
  });
  group('isolated synthetic evidence files', () {
    late Directory root;
    setUp(() async {
      root = await Directory.systemTemp.createTemp(
        'pos_offline_preflight_test_',
      );
      for (final name in preflight.requiredEvidence) {
        await File('${root.path}/$name.txt').writeAsString('synthetic $name');
      }
    });
    tearDown(() async {
      await root.delete(recursive: true);
    });
    test(
      'matching bytes validate; no customer acceptance is generated',
      () async {
        await preflight.verifyEvidence(record(), root);
      },
    );
    test('changed bytes rejected', () async {
      await File('${root.path}/offlineCore.txt').writeAsString('changed');
      await expectLater(
        preflight.verifyEvidence(record(), root),
        throwsA(isA<preflight.ReleasePreflightFailure>()),
      );
    });
    test(
      'empty or oversized evidence rejected even with matching digest',
      () async {
        for (final bytes in [
          <int>[],
          List<int>.filled(2 * 1024 * 1024 + 1, 65),
        ]) {
          await File('${root.path}/offlineCore.txt').writeAsBytes(bytes);
          final r = record();
          ((r['evidence'] as Map)['offlineCore'] as Map)['sha256'] =
              sha256.convert(bytes).toString();
          await expectLater(
            preflight.verifyEvidence(r, root),
            throwsA(isA<preflight.ReleasePreflightFailure>()),
          );
        }
      },
    );
    test('symlink artifact rejected even if content matches', () async {
      await File(
        '${root.path}/offlineCore.txt',
      ).rename('${root.path}/copy.txt');
      await Link(
        '${root.path}/offlineCore.txt',
      ).create('${root.path}/copy.txt');
      await expectLater(
        preflight.verifyEvidence(record(), root),
        throwsA(isA<preflight.ReleasePreflightFailure>()),
      );
    });
    test('missing evidence rejected', () async {
      await File('${root.path}/offlineCore.txt').delete();
      await expectLater(
        preflight.verifyEvidence(record(), root),
        throwsA(isA<FileSystemException>()),
      );
    });
  });
}
