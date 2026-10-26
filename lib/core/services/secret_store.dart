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

/// Central mode requires the OS vault. Legacy compatibility is an explicit off-rollout option;
/// it never silently transfers or removes existing SQLite credentials.
class SecretStore {
  SecretStore({
    SecretBackend? backend,
    PreferencesService? prefs,
    this.allowLegacyFallback = false,
  }) : _backend = backend ?? _PlatformSecretBackend(),
       _prefs = prefs ?? PreferencesService();

  final SecretBackend _backend;
  final PreferencesService _prefs;
  final bool allowLegacyFallback;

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
    return allowLegacyFallback ? _prefs.getString(key) : null;
  }

  Future<void> set(String key, String value) async {
    if (value.isEmpty) return delete(key);
    if (!await _writeSecure(key, value)) {
      if (allowLegacyFallback) {
        await _prefs.setString(key, value);
        return;
      }
      throw StateError('secure_storage_unavailable');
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
