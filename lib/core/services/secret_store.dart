import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'preferences_service.dart';

/// The operating system's secret storage (Keychain, DPAPI, libsecret).
abstract class SecretBackend {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class _PlatformSecretBackend implements SecretBackend {
  // The file-based macOS keychain works for sandboxed apps without a keychain
  // access group; the data-protection keychain would need one.
  static const _storage = FlutterSecureStorage(
    mOptions: MacOsOptions(useDataProtectionKeyChain: false),
  );

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// Keeps sign-in tokens out of the SQLite database, which is copied into
/// backups. Tokens live in the operating system's secret storage; if that is
/// unavailable on a computer, they fall back to the settings table so cloud
/// sync keeps working there (backups strip them either way).
class SecretStore {
  SecretStore({SecretBackend? backend, PreferencesService? prefs})
    : _backend = backend ?? _PlatformSecretBackend(),
      _prefs = prefs ?? PreferencesService();

  final SecretBackend _backend;
  final PreferencesService _prefs;

  /// Settings keys that hold sign-in secrets.
  static const sessionKeys = [
    'cloud_sync_id_token',
    'cloud_sync_refresh_token',
  ];

  Future<String?> get(String key) async {
    try {
      final secret = await _backend.read(key);
      if (secret != null && secret.isNotEmpty) return secret;
    } catch (e) {
      debugPrint('[SecretStore] secure read failed for $key: $e');
    }
    // A value written by an older version, or while secure storage was
    // unavailable. Move it into secure storage when possible.
    final legacy = await _prefs.getString(key);
    if (legacy == null || legacy.isEmpty) return null;
    if (await _writeSecure(key, legacy)) await _prefs.setString(key, '');
    return legacy;
  }

  Future<void> set(String key, String value) async {
    if (value.isEmpty) return delete(key);
    if (await _writeSecure(key, value)) {
      await _prefs.setString(key, '');
    } else {
      await _prefs.setString(key, value);
    }
  }

  Future<void> delete(String key) async {
    try {
      await _backend.delete(key);
    } catch (e) {
      debugPrint('[SecretStore] secure delete failed for $key: $e');
    }
    await _prefs.setString(key, '');
  }

  /// Signs the computer out of cloud sync's stored session.
  Future<void> clearSession() async {
    for (final key in sessionKeys) {
      await delete(key);
    }
  }

  Future<bool> _writeSecure(String key, String value) async {
    try {
      await _backend.write(key, value);
      return (await _backend.read(key)) == value;
    } catch (e) {
      debugPrint('[SecretStore] secure write failed for $key: $e');
      return false;
    }
  }
}
