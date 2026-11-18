// Pure source evaluation only; no Flutter, native plugins, storage or network.
import 'dart:io';

// ignore: avoid_relative_lib_imports
import '../../lib/core/accounts/identity_build_policy.dart';

void main() {
  IdentityBuildPolicy.verifyEntrypoint();
  stdout.writeln('Synthetic isolated-beta intent passed; no app built or run.');
}
