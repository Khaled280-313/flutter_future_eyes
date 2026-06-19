import 'package:shared_preferences/shared_preferences.dart';
import '../../domain/models/user_profile.dart';

/// مستودع بيانات المستخدم — التخزين المحلي
/// User data repository using SharedPreferences
class UserRepository {
  static const String _nameKey = 'user_name';
  static const String _emergencyKey = 'user_emergency_number';

  /// حفظ بيانات المستخدم
  Future<void> saveUser(UserProfile user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_nameKey, user.name);
    await prefs.setString(_emergencyKey, user.emergencyNumber);
  }

  /// تحميل بيانات المستخدم
  Future<UserProfile?> loadUser() async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString(_nameKey);
    final emergencyNumber = prefs.getString(_emergencyKey);

    if (name != null && emergencyNumber != null) {
      return UserProfile(
        name: name,
        emergencyNumber: emergencyNumber,
      );
    }
    return null;
  }

  /// التحقق مما إذا كان المستخدم مسجلاً
  Future<bool> isRegistered() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.containsKey(_nameKey);
  }

  /// حذف بيانات المستخدم
  Future<void> clearUser() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_nameKey);
    await prefs.remove(_emergencyKey);
  }
}
