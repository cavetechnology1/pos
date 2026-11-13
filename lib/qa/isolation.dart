import 'dart:io';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

const qaBuild = bool.fromEnvironment('CAVE_POS_QA', defaultValue: false);
const qaBundleId = 'technology.cave.pos.qa';

/// No caller-selected data root. Each QA launch creates an empty private root.
Future<Directory> createQaRoot(String bundleId) async {
  if (!qaBuild || bundleId != qaBundleId) {
    throw StateError(
      'QA requires its dedicated build and application identity',
    );
  }
  return Directory.systemTemp.createTemp('cave_pos_qa_');
}

class QaPaths extends PathProviderPlatform {
  QaPaths(this.root);
  final String root;
  @override
  Future<String?> getApplicationSupportPath() async => root;
  @override
  Future<String?> getTemporaryPath() async => root;
  @override
  Future<String?> getApplicationDocumentsPath() async => root;
  @override
  Future<String?> getDownloadsPath() async => root;
  @override
  Future<String?> getLibraryPath() async => root;
  @override
  Future<String?> getApplicationCachePath() async => root;
}

class QaNoNetwork extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      throw StateError('QA external network disabled');
}
