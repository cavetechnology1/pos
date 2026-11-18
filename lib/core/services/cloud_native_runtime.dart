import 'dart:io';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'cloud_enrollment_attempt_store.dart';
import 'cloud_commercial_intent_store.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'cloud_installation_intent_store.dart';
import 'cloud_native_accounts_broker.dart';
import 'cloud_workspace_access.dart';

/// Development-only opt-in until native registration and installer acceptance.
/// Never enabled in release binaries and never enabled by default.
abstract final class CloudNativeSetupPolicy {
  static const requested = bool.fromEnvironment(
    'CAVE_NATIVE_CLOUD_SETUP_ENABLED',
  );
  static bool get enabled => allowed(
    requested: requested,
    release: kReleaseMode,
    web: kIsWeb,
    desktop: {
      TargetPlatform.macOS,
      TargetPlatform.windows,
      TargetPlatform.linux,
    }.contains(defaultTargetPlatform),
  );
  static bool allowed({
    required bool requested,
    required bool release,
    required bool web,
    required bool desktop,
  }) => requested && !release && !web && desktop;
}

/// Owns one settings-route session/client. Construction performs no directory,
/// browser, token or network operation. Local intent IO starts only after choice.
class CloudNativeRuntime {
  CloudNativeRuntime({
    required String product,
    http.Client? httpClient,
    Future<Directory> Function()? supportDirectory,
    Future<bool> Function(Uri)? openBrowser,
  }) {
    if (!{'pos', 'restaurants'}.contains(product)) {
      throw ArgumentError('Unsupported product');
    }
    _client = httpClient ?? http.Client();
    final directory = supportDirectory ?? getApplicationSupportDirectory;
    final browser =
        openBrowser ??
        (Uri uri) => launchUrl(uri, mode: LaunchMode.externalApplication);
    openCheckout = (Uri uri) async {
      if (_closed ||
          !access.currentWorkspace ||
          access.commercial?.connected != true ||
          uri != access.commercial?.lastCheckout?.checkoutUrl ||
          uri.scheme != 'https' ||
          uri.userInfo.isNotEmpty ||
          uri.hasFragment ||
          uri.toString().length > 2048 ||
          !{
            'https://pay.whish.money',
            'https://pay.sandbox.whish.money',
          }.contains(uri.origin)) {
        return false;
      }
      return browser(uri);
    };
    Future<File> intentFile(String purpose) async => File(
      path.join(
        (await directory()).path,
        'cave-cloud-native',
        product,
        '$purpose.json',
      ),
    );
    access = CloudWorkspaceAccess(
      product: product,
      httpClient: _client,
      broker: NativeCloudAccountsBroker(
        product: product,
        httpClient: _client,
        openSystemBrowser: browser,
      ),
      commercialIntents: (scope) async {
        // The authenticated actor scopes private recovery. Bearer/session grants
        // and the mutable UI role never enter a file or filename.
        final key =
            sha256
                .convert(
                  utf8.encode(
                    jsonEncode({
                      'actor': scope.actor,
                      'organization': scope.organization,
                      'product': scope.product,
                      'instance': scope.instance,
                    }),
                  ),
                )
                .toString();
        return FileCloudCommercialIntentStore(
          await intentFile('commercial-$key'),
        );
      },
      prepareEnrollmentAttempt: (binding, plan, revision, load) async {
        final id =
            sha256
                .convert(utf8.encode(jsonEncode(binding.toQuery())))
                .toString();
        return FileCloudEnrollmentAttemptStore(
          await intentFile('enrollment-$id'),
        ).prepare(binding, plan, revision, load);
      },
      prepareIntent:
          (organization) async => FileCloudInstallationIntentStore(
            await intentFile('installation'),
            product: product,
          ).prepare(organization),
      rotateCanceledIntent:
          (binding) async => FileCloudInstallationIntentStore(
            await intentFile('installation'),
            product: product,
          ).rotateCanceledRequest(binding),
      prepareOrganizationIntent:
          (name) async => FileCloudOrganizationIntentStore(
            await intentFile('organization-create'),
            product: product,
          ).prepare(name),
    );
  }
  late final http.Client _client;
  late final CloudWorkspaceAccess access;
  late final Future<bool> Function(Uri) openCheckout;
  bool _closed = false;
  void dispose() {
    if (_closed) return;
    _closed = true;
    access.dispose();
    _client.close();
  }
}
