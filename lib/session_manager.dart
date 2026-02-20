import 'package:shared_preferences/shared_preferences.dart';

class SessionManager {
  static const _keyAmbId = 'amb_id';
  static const _keyAmbDbId = 'amb_db_id';
  static const _keyAmbName = 'amb_name';

  // Save session after login
  static Future<void> saveSession({
    required String ambId,
    required String ambDbId,
    required String name,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyAmbId, ambId);
    await prefs.setString(_keyAmbDbId, ambDbId);
    await prefs.setString(_keyAmbName, name);
  }

  // Retrieve full session map (null if not logged in)
  static Future<Map<String, String>?> getSession() async {
    final prefs = await SharedPreferences.getInstance();
    final ambId = prefs.getString(_keyAmbId);
    if (ambId == null) return null;
    return {
      'amb_id': ambId,
      'id': prefs.getString(_keyAmbDbId) ?? '',
      'name': prefs.getString(_keyAmbName) ?? '',
    };
  }

  // Clear session on logout
  static Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyAmbId);
    await prefs.remove(_keyAmbDbId);
    await prefs.remove(_keyAmbName);
  }
}