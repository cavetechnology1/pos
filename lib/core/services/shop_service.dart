import 'package:pos_desktop/core/database/app_database.dart';
import 'package:pos_desktop/core/models/entities.dart';

class ShopService {
  final _db = AppDatabase.instance;

  Future<ShopProfile> getProfile() async {
    final rows = await _db.db.query('shop_profile', where: 'id = 1');
    return ShopProfile.fromMap(rows.first);
  }

  Future<void> updateProfile(ShopProfile profile) async {
    final map = profile.toMap()..remove('id');
    await _db.db.update('shop_profile', map, where: 'id = 1');
  }
}
