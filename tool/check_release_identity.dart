// Local packaging preflight only. No network, provider or application startup.
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

// Bind this preflight to its own checkout, including isolated synthetic fixtures.
// ignore: avoid_relative_lib_imports
import '../lib/core/accounts/identity_build_policy.dart';

const nativeProfileContractSha256 =
    '8915985661d2b62c70b2f0aeed8de66ce2425d9cc5fa698dfa4232f02670088a';
const requiredEvidence = <String>{
  'nativeAccounts',
  'nativeProfile',
  'retirement',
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
    'clientId',
    'projectId',
    'sourceRevision',
    'platform',
    'nativeProfileContractSha256',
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
      value['decision'] != 'accepted-for-customer-packaging' ||
      value['product'] != 'cave-pos' ||
      value['clientId'] != 'cave-pos-desktop' ||
      value['projectId'] != 'cave-shops' ||
      value['nativeProfileContractSha256'] != nativeProfileContractSha256) {
    errors.add(
      'Acceptance record must name the exact native POS contract and decision.',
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
      'Native Accounts/profile, retirement, target-platform and upgrade/offline evidence are all required.',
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

Future<void> main(List<String> arguments) async {
  try {
    const names = [
      'accounts-enabled',
      'canonical-profile-enabled',
      'platform',
      'acceptance-file',
    ];
    if (arguments.length != names.length) {
      throw const ReleasePreflightFailure(
        'Four exact preflight arguments required.',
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
    for (final name in names.take(2)) {
      if (options[name] != 'true' && options[name] != 'false') {
        throw const ReleasePreflightFailure(
          'Release mode inputs must be exactly true or false.',
        );
      }
    }
    final blockers = IdentityBuildPolicy.customerModeBlockers(
      accountsEnabled: options['accounts-enabled'] == 'true',
      canonicalProfileEnabled: options['canonical-profile-enabled'] == 'true',
    );
    if (options['acceptance-file']!.isEmpty) {
      blockers.add(
        'Missing independently reviewed acceptance record for native Accounts, profile-purpose grants, retirement, target platform and upgrade/offline behavior.',
      );
    }
    if (blockers.isNotEmpty) throw ReleasePreflightFailure(blockers.join('\n'));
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
      'POS customer packaging blocked: canonical flags, a clean exact source revision and all reviewed acceptance artifacts are required.',
    );
    stderr.writeln(
      'See docs/pos-release-identity.md. Local release-mode validation is separate and must not be distributed.',
    );
    exitCode = 1;
  }
}
