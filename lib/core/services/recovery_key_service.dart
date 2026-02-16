import 'dart:math';

import 'package:pos_desktop/core/services/auth_service.dart';
import 'package:pos_desktop/core/services/preferences_service.dart';

class RecoveryKeyService {
  static const String recoveryKeySetting = 'owner_recovery_key';

  static const String _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final Random _random = Random.secure();

  String _generateCode() {
    String segment(int length) {
      final buffer = StringBuffer();
      for (var i = 0; i < length; i++) {
        buffer.write(_alphabet[_random.nextInt(_alphabet.length)]);
      }
      return buffer.toString();
    }

    return 'CAVE-${segment(4)}-${segment(4)}-${segment(4)}';
  }

  String _normalize(String input) {
    return input.toUpperCase().replaceAll('-', '').replaceAll(' ', '').trim();
  }

  Future<String> ensureRecoveryKey(PreferencesService prefs) async {
    final existing = await prefs.getString(recoveryKeySetting);
    if (existing != null && existing.trim().isNotEmpty) {
      return existing.trim();
    }
    final generated = _generateCode();
    await prefs.setString(recoveryKeySetting, generated);
    return generated;
  }

  Future<String> regenerateRecoveryKey(PreferencesService prefs) async {
    final generated = _generateCode();
    await prefs.setString(recoveryKeySetting, generated);
    return generated;
  }

  Future<String?> resetOwnerPasswordWithRecoveryKey({
    required PreferencesService prefs,
    required AuthService auth,
    required String providedKey,
    required String newPassword,
  }) async {
    final currentKey = await ensureRecoveryKey(prefs);
    if (_normalize(providedKey) != _normalize(currentKey)) {
      return null;
    }

    final ownerId = await auth.firstActiveOwnerId();
    if (ownerId == null) return null;

    await auth.changePassword(ownerId, newPassword);
    await auth.logAction(
      ownerId,
      'owner_password_recovered',
      'Owner password reset using offline recovery key',
    );

    final nextKey = await regenerateRecoveryKey(prefs);
    return nextKey;
  }
}
