import 'dart:convert';
import 'package:bcrypt/bcrypt.dart';
import 'package:crypto/crypto.dart';
import 'package:cave_pos/core/database/app_database.dart';
import 'package:cave_pos/core/models/entities.dart';

class AuthService {
  final _db = AppDatabase.instance;

  /// Hashes a password with bcrypt (salted, 10 rounds).
  String _hashPassword(String password) =>
      BCrypt.hashpw(password, BCrypt.gensalt());

  /// Verifies a password against a stored hash.
  /// Supports both bcrypt hashes (start with '$2') and legacy SHA256 hashes.
  bool _verifyPassword(String password, String storedHash) {
    if (storedHash.startsWith(r'$2')) {
      return BCrypt.checkpw(password, storedHash);
    }
    // Legacy SHA256 fallback for existing users
    final sha256Hash = sha256.convert(utf8.encode(password)).toString();
    return sha256Hash == storedHash;
  }

  /// Upgrades a legacy SHA256 hash to bcrypt after successful login.
  Future<void> _upgradeHashIfNeeded(int userId, String password, String storedHash) async {
    if (!storedHash.startsWith(r'$2')) {
      await _db.db.update(
        'users',
        {'password_hash': _hashPassword(password)},
        where: 'id = ?',
        whereArgs: [userId],
      );
    }
  }

  Future<UserSession?> login(String username, String password) async {
    final rows = await _db.db.query(
      'users',
      where: 'username = ? AND is_active = 1',
      whereArgs: [username],
    );
    if (rows.isEmpty) return null;

    final u = UserEntity.fromMap(rows.first);
    if (!_verifyPassword(password, u.passwordHash)) return null;

    // Auto-upgrade legacy SHA256 hashes to bcrypt on successful login
    await _upgradeHashIfNeeded(u.id, password, u.passwordHash);

    await _log(u.id, 'login', 'User logged in');
    return UserSession(
      id: u.id,
      username: u.username,
      displayName: u.displayName,
      role: u.role,
    );
  }

  Future<int?> firstActiveOwnerId() async {
    final owners = await _db.db.query(
      'users',
      where: 'role = ? AND is_active = 1',
      whereArgs: ['owner'],
      orderBy: 'id ASC',
      limit: 1,
    );
    if (owners.isNotEmpty) {
      return owners.first['id'] as int;
    }

    final activeUsers = await _db.db.query(
      'users',
      where: 'is_active = 1',
      orderBy: 'id ASC',
      limit: 1,
    );
    if (activeUsers.isEmpty) return null;
    return activeUsers.first['id'] as int;
  }

  Future<UserSession?> loginWithoutAuthentication() async {
    final ownerRows = await _db.db.query(
      'users',
      where: 'role = ? AND is_active = 1',
      whereArgs: ['owner'],
      orderBy: 'id ASC',
      limit: 1,
    );

    final rows =
        ownerRows.isNotEmpty
            ? ownerRows
            : await _db.db.query(
              'users',
              where: 'is_active = 1',
              orderBy: 'id ASC',
              limit: 1,
            );

    if (rows.isEmpty) return null;
    final user = UserEntity.fromMap(rows.first);
    await _log(
      user.id,
      'login_bypass',
      'User session opened with authentication bypass setting enabled',
    );
    return UserSession(
      id: user.id,
      username: user.username,
      displayName: user.displayName,
      role: user.role,
    );
  }

  Future<void> logAction(int userId, String action, String detail) {
    return _log(userId, action, detail);
  }

  Future<List<UserEntity>> listUsers() async {
    final rows = await _db.db.query('users', orderBy: 'id');
    return rows.map(UserEntity.fromMap).toList();
  }

  Future<void> createUser({
    required String username,
    required String displayName,
    required String role,
    required String password,
  }) async {
    await _db.db.insert('users', {
      'username': username,
      'display_name': displayName,
      'role': role,
      'password_hash': _hashPassword(password),
      'is_active': 1,
    });
  }

  Future<void> updateUser(
    int id, {
    String? username,
    String? displayName,
    String? role,
    bool? isActive,
  }) async {
    final map = <String, Object?>{};
    if (username != null) map['username'] = username;
    if (displayName != null) map['display_name'] = displayName;
    if (role != null) map['role'] = role;
    if (isActive != null) map['is_active'] = isActive ? 1 : 0;
    if (map.isNotEmpty) {
      await _db.db.update('users', map, where: 'id = ?', whereArgs: [id]);
    }
  }

  Future<void> changePassword(int userId, String newPassword) async {
    await _db.db.update(
      'users',
      {'password_hash': _hashPassword(newPassword)},
      where: 'id = ?',
      whereArgs: [userId],
    );
  }

  Future<DeleteUserResult> deleteUser(int userId) async {
    final rows = await _db.db.query(
      'users',
      where: 'id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (rows.isEmpty) return DeleteUserResult.deleted;
    final role = rows.first['role'] as String? ?? 'cashier';

    if (role == 'owner') {
      final owners = await _db.db.rawQuery(
        "SELECT COUNT(*) AS c FROM users WHERE role = 'owner' AND is_active = 1",
      );
      final ownerCount = (owners.first['c'] as int?) ?? 0;
      if (ownerCount <= 1) {
        return DeleteUserResult.blockedLastOwner;
      }
    }

    final hasRefs = await _hasUserReferences(userId);
    if (hasRefs) {
      await updateUser(userId, isActive: false);
      return DeleteUserResult.deactivated;
    }

    await _db.db.delete('users', where: 'id = ?', whereArgs: [userId]);
    return DeleteUserResult.deleted;
  }

  Future<bool> _hasUserReferences(int userId) async {
    final tables = ['sales', 'due_payments', 'shift_sessions', 'audit_log'];
    for (final table in tables) {
      final result = await _db.db.rawQuery(
        'SELECT COUNT(*) AS c FROM $table WHERE user_id = ?',
        [userId],
      );
      final count = (result.first['c'] as int?) ?? 0;
      if (count > 0) return true;
    }
    return false;
  }

  Future<void> _log(int userId, String action, String detail) async {
    await _db.db.insert('audit_log', {
      'user_id': userId,
      'action': action,
      'detail': detail,
    });
  }
}

enum DeleteUserResult { deleted, deactivated, blockedLastOwner }
