import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:pos_desktop/core/database/app_database.dart';
import 'package:pos_desktop/core/models/entities.dart';

class AuthService {
  final _db = AppDatabase.instance;

  String _hashPassword(String password) =>
      sha256.convert(utf8.encode(password)).toString();

  Future<UserSession?> login(String username, String password) async {
    final hash = _hashPassword(password);
    final rows = await _db.db.query(
      'users',
      where: 'username = ? AND password_hash = ? AND is_active = 1',
      whereArgs: [username, hash],
    );
    if (rows.isEmpty) return null;
    final u = UserEntity.fromMap(rows.first);
    await _log(u.id, 'login', 'User logged in');
    return UserSession(id: u.id, username: u.username, role: u.role);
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
    String? displayName,
    String? role,
    bool? isActive,
  }) async {
    final map = <String, Object?>{};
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

  Future<void> _log(int userId, String action, String detail) async {
    await _db.db.insert('audit_log', {
      'user_id': userId,
      'action': action,
      'detail': detail,
    });
  }
}
