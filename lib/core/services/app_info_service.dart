import 'package:package_info_plus/package_info_plus.dart';

class AppInfoService {
  AppInfoService._();

  static Future<String> versionLabel() async {
    final info = await PackageInfo.fromPlatform();
    final version = info.version.trim();
    final build = info.buildNumber.trim();
    if (build.isEmpty) return 'v$version';
    return 'v$version+$build';
  }
}
