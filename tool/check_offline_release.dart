// Local packaging preflight only. No network, provider or application startup.
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

const requiredEvidence = <String>{
  'offlineCore',
  'productIsolation',
  'powerCutRecovery',
  'targetPlatform',
  'upgradeOffline',
};

/// Integrity/shape checks cannot decide whether evidence is sufficient or true.
/// Review and authorization remain independent of this local record.
List<String> validateAcceptance(
  Object? value, {
  required String sourceRevision,
  required String platform,
}) {
  if (value is! Map<String, dynamic>) {
    return ['Acceptance record must be an object.'];
  }
  const keys = {
    'version',
    'decision',
    'product',
    'lane',
    'sourceRevision',
    'platform',
    'evidence',
  };
  final errors = <String>[];
  if (value.keys.toSet().difference(keys).isNotEmpty ||
      value.length != keys.length) {
    errors.add(
      'Acceptance record must contain only the documented exact fields.',
    );
  }
  if (value['version'] is! int ||
      value['version'] != 1 ||
      value['decision'] != 'accepted-for-offline-customer-packaging' ||
      value['product'] != 'cave-pos' ||
      value['lane'] != 'offline-customer') {
    errors.add(
      'Acceptance record must name the exact offline-only POS lane and decision.',
    );
  }
  if (!RegExp(r'^[0-9a-f]{40}$').hasMatch(sourceRevision) ||
      value['sourceRevision'] != sourceRevision) {
    errors.add('Acceptance record must match this exact source revision.');
  }
  if (!const {'macos', 'windows', 'linux'}.contains(platform) ||
      value['platform'] != platform) {
    errors.add('Acceptance record must match the intended target platform.');
  }
  final evidence = value['evidence'];
  if (evidence is! Map<String, dynamic> ||
      evidence.length != requiredEvidence.length ||
      evidence.keys.toSet().difference(requiredEvidence).isNotEmpty) {
    errors.add(
      'Offline core, product isolation, power-cut recovery, target-platform and upgrade/offline evidence are all required.',
    );
  } else {
    for (final name in requiredEvidence) {
      final ref = evidence[name];
      if (ref is! Map<String, dynamic> ||
          ref.length != 2 ||
          !ref.containsKey('path') ||
          !ref.containsKey('sha256') ||
          ref['path'] is! String ||
          !RegExp(
            r'^[a-zA-Z0-9_-]+(?:/[a-zA-Z0-9_-]+)*\.[a-zA-Z0-9]+$',
          ).hasMatch(ref['path']) ||
          ref['sha256'] is! String ||
          !RegExp(r'^[0-9a-f]{64}$').hasMatch(ref['sha256'])) {
        errors.add('Invalid evidence reference: $name.');
      }
    }
  }
  return errors;
}

class ReleasePreflightFailure implements Exception {
  const ReleasePreflightFailure(this.message);
  final String message;
}

Future<void> verifyEvidence(Object? record, Directory directory) async {
  final root = await directory.resolveSymbolicLinks();
  for (final name in requiredEvidence) {
    final reference = ((record as Map)['evidence'] as Map)[name] as Map;
    final file = File('$root/${reference['path']}');
    final resolved = await file.resolveSymbolicLinks();
    if (!resolved.startsWith('$root${Platform.pathSeparator}') ||
        await FileSystemEntity.type(file.path, followLinks: false) !=
            FileSystemEntityType.file ||
        await file.length() == 0 ||
        await file.length() > 2 * 1024 * 1024 ||
        sha256.convert(await file.readAsBytes()).toString() !=
            reference['sha256']) {
      throw ReleasePreflightFailure(
        'Missing, changed or invalid evidence artifact: $name.',
      );
    }
  }
}

Map<String, String> parseOptions(List<String> arguments) {
  const names = [
    'accounts-enabled',
    'canonical-profile-enabled',
    'legacy-shops-enabled',
    'restaurant-enabled',
    'qa-enabled',
    'platform',
    'acceptance-file',
  ];
  if (arguments.length != names.length) {
    throw const ReleasePreflightFailure(
      'Seven exact offline preflight arguments required.',
    );
  }
  final options = <String, String>{};
  for (var i = 0; i < names.length; i++) {
    final prefix = '--${names[i]}=';
    if (!arguments[i].startsWith(prefix)) {
      throw const ReleasePreflightFailure('Unexpected preflight argument.');
    }
    options[names[i]] = arguments[i].substring(prefix.length);
  }
  for (final name in names.take(5)) {
    if (options[name] != 'false') {
      throw const ReleasePreflightFailure(
        'All five offline release capability flags must be exactly false.',
      );
    }
  }
  if (options['acceptance-file']!.isEmpty) {
    throw const ReleasePreflightFailure(
      'Missing independently reviewed offline-only acceptance record.',
    );
  }
  return options;
}

Future<void> main(List<String> arguments) async {
  try {
    final options = parseOptions(arguments);
    final sourceRoot =
        await File.fromUri(
          Platform.script,
        ).parent.parent.resolveSymbolicLinks();
    if (await Directory.current.resolveSymbolicLinks() != sourceRoot) {
      throw const ReleasePreflightFailure(
        'Run the checked-in preflight from its own repository root.',
      );
    }
    final top = await Process.run('git', ['rev-parse', '--show-toplevel']);
    if (top.exitCode != 0 ||
        await Directory((top.stdout as String).trim()).resolveSymbolicLinks() !=
            sourceRoot) {
      throw const ReleasePreflightFailure(
        'Preflight must belong to the exact release repository.',
      );
    }
    final head = await Process.run('git', ['rev-parse', 'HEAD']);
    final status = await Process.run('git', [
      'status',
      '--porcelain',
      '--untracked-files=normal',
    ]);
    if (head.exitCode != 0 ||
        status.exitCode != 0 ||
        (status.stdout as String).trim().isNotEmpty) {
      throw const ReleasePreflightFailure(
        'Customer packaging requires a clean committed source tree.',
      );
    }
    final recordFile = File(options['acceptance-file']!);
    if (await FileSystemEntity.type(recordFile.path, followLinks: false) !=
            FileSystemEntityType.file ||
        await recordFile.length() > 65536) {
      throw const ReleasePreflightFailure(
        'Acceptance record must be a bounded regular local file.',
      );
    }
    final bytes = await recordFile.readAsBytes();
    final record = jsonDecode(utf8.decode(bytes));
    final errors = validateAcceptance(
      record,
      sourceRevision: (head.stdout as String).trim(),
      platform: options['platform']!,
    );
    if (errors.isNotEmpty) throw ReleasePreflightFailure(errors.join('\n'));
    await verifyEvidence(record, recordFile.parent);
    // Only this digest goes into the binary. Never log private evidence bytes.
    stdout.writeln(sha256.convert(bytes));
  } catch (error) {
    // No raw paths/content from evidence or environment in error output.
    if (error is ReleasePreflightFailure) stderr.writeln(error.message);
    stderr.writeln(
      'POS offline customer packaging blocked: disabled online/restaurant/QA flags, clean exact source and independently reviewed offline evidence are required.',
    );
    stderr.writeln(
      'See docs/pos-offline-release.md. This does not approve any build or deployment.',
    );
    exitCode = 1;
  }
}
