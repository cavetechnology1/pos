import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final config =
      jsonDecode(File('.dart_tool/package_config.json').readAsStringSync())
          as Map;
  final sdk = Directory.fromUri(Uri.parse(config['flutterRoot'] as String));
  final dart =
      '${sdk.path}/bin/cache/dart-sdk/bin/dart${Platform.isWindows ? '.exe' : ''}';
  final canonical = [
    '-DCAVE_ACCOUNTS_ENABLED=true',
    '-DCAVE_POS_CANONICAL_PROFILE_ENABLED=true',
  ];
  final cases = <({String name, List<String> defines, bool allowed})>[
    (name: 'ordinary local debug evaluation', defines: [], allowed: true),
    (
      name: 'ordinary local profile evaluation',
      defines: ['-Ddart.vm.profile=true'],
      allowed: true,
    ),
    (
      name: 'unqualified release',
      defines: ['-Ddart.vm.product=true'],
      allowed: false,
    ),
    (
      name: 'canonical flags alone are not release purpose',
      defines: ['-Ddart.vm.product=true', ...canonical],
      allowed: false,
    ),
    (
      name: 'explicit isolated legacy validation',
      defines: [
        '-Ddart.vm.product=true',
        '-DCAVE_POS_BUILD_PURPOSE=validation',
      ],
      allowed: true,
    ),
    (
      name: 'explicit isolated canonical validation',
      defines: [
        '-Ddart.vm.product=true',
        '-DCAVE_POS_BUILD_PURPOSE=validation',
        ...canonical,
      ],
      allowed: true,
    ),
    (
      name: 'customer missing canonical flags',
      defines: [
        '-Ddart.vm.product=true',
        '-DCAVE_POS_BUILD_PURPOSE=customer',
        '-DCAVE_POS_RELEASE_ACCEPTANCE_SHA256=${'1' * 64}',
      ],
      allowed: false,
    ),
    (
      name: 'customer missing reviewed record digest',
      defines: [
        '-Ddart.vm.product=true',
        '-DCAVE_POS_BUILD_PURPOSE=customer',
        ...canonical,
      ],
      allowed: false,
    ),
    (
      name: 'customer malformed digest',
      defines: [
        '-Ddart.vm.product=true',
        '-DCAVE_POS_BUILD_PURPOSE=customer',
        ...canonical,
        '-DCAVE_POS_RELEASE_ACCEPTANCE_SHA256=${'z' * 64}',
      ],
      allowed: false,
    ),
    (
      name: 'synthetic customer input shape only, not live proof',
      defines: [
        '-Ddart.vm.product=true',
        '-DCAVE_POS_BUILD_PURPOSE=customer',
        ...canonical,
        '-DCAVE_POS_RELEASE_ACCEPTANCE_SHA256=${'1' * 64}',
      ],
      allowed: true,
    ),
    (
      name: 'synthetic offline customer shape only, not acceptance',
      defines: [
        '-Ddart.vm.product=true',
        '-DCAVE_POS_BUILD_PURPOSE=offline-customer',
        '-DCAVE_POS_OFFLINE_ACCEPTANCE_SHA256=${'1' * 64}',
      ],
      allowed: true,
    ),
    for (final forbidden in [
      'CAVE_ACCOUNTS_ENABLED',
      'CAVE_POS_CANONICAL_PROFILE_ENABLED',
      'CAVE_POS_LEGACY_SHOPS_ENABLED',
      'CAVE_POS_RESTAURANT_ENABLED',
      'CAVE_POS_QA',
    ])
      (
        name: 'offline customer rejects $forbidden',
        defines: [
          '-Ddart.vm.product=true',
          '-DCAVE_POS_BUILD_PURPOSE=offline-customer',
          '-DCAVE_POS_OFFLINE_ACCEPTANCE_SHA256=${'1' * 64}',
          '-D$forbidden=true',
        ],
        allowed: false,
      ),
    for (final digest in ['', 'short', 'z' * 64])
      (
        name: 'offline customer rejects missing/malformed digest $digest',
        defines: [
          '-Ddart.vm.product=true',
          '-DCAVE_POS_BUILD_PURPOSE=offline-customer',
          '-DCAVE_POS_OFFLINE_ACCEPTANCE_SHA256=$digest',
        ],
        allowed: false,
      ),
    (
      name: 'offline customer cannot reuse canonical acceptance',
      defines: [
        '-Ddart.vm.product=true',
        '-DCAVE_POS_BUILD_PURPOSE=offline-customer',
        '-DCAVE_POS_OFFLINE_ACCEPTANCE_SHA256=${'1' * 64}',
        '-DCAVE_POS_RELEASE_ACCEPTANCE_SHA256=${'2' * 64}',
      ],
      allowed: false,
    ),
    (
      name: 'unknown purpose',
      defines: ['-DCAVE_POS_BUILD_PURPOSE=typo'],
      allowed: false,
    ),
  ];
  for (final scenario in cases) {
    test(scenario.name, () async {
      // Dart source evaluation only, not a Flutter/native binary or live app.
      final result = await Process.run(dart, [
        ...scenario.defines,
        'test/support/identity_build_probe.dart',
      ]);
      expect(
        result.exitCode == 0,
        scenario.allowed,
        reason: '${result.stderr}',
      );
      expect(
        '${result.stdout}'.contains('Synthetic build-intent probe passed'),
        scenario.allowed,
      );
    });
  }
}
