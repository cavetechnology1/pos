import 'dart:convert';

import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Prevents accidental cross-product imports, not a signature/proof of origin.
/// Unmarked legacy POS databases remain supported. Explicit identity claims may
/// not contradict this product, including when a snapshot is being re-stamped.
abstract final class BackupProductIdentity {
  static const mismatch = 'BACKUP_PRODUCT_MISMATCH';
  static const _appIds = {
    'technology.cave.pos',
    'cave_pos', // Windows executable internal name.
    'com.example.pos_desktop', // Historical Android identifier.
    'com.example.posDesktop', // Historical iOS identifier.
  };

  static void requireMatching(Object? value) {
    if (value is! Map ||
        value['format'] != 'cave-pos-backup-metadata' ||
        value['version'] is! int ||
        value['version'] != 1 ||
        !{'Cave POS', 'cave_pos'}.contains(value['appName']) ||
        (value.containsKey('appId') && !_appIds.contains(value['appId']))) {
      throw const FormatException(mismatch);
    }
  }

  static Future<Map<String, dynamic>?> readEmbedded(Database db) async {
    final objects = await db.rawQuery(
      "SELECT type FROM sqlite_master WHERE name = 'backup_metadata' COLLATE NOCASE",
    );
    // Old POS backups predate metadata. Do not strand their legitimate recovery.
    if (objects.isEmpty) return null;
    if (objects.length != 1 || objects.single['type'] != 'table') {
      throw const FormatException(mismatch);
    }
    final rows = await db.query('backup_metadata', limit: 2);
    if (rows.length != 1 ||
        rows.single['id'] != 1 ||
        rows.single['metadata_json'] is! String) {
      throw const FormatException(mismatch);
    }
    Object? metadata;
    try {
      metadata = jsonDecode(rows.single['metadata_json'] as String);
    } on FormatException {
      throw const FormatException(mismatch);
    }
    requireMatching(metadata);
    return metadata as Map<String, dynamic>;
  }
}
