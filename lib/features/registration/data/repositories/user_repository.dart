import '../../../../core/services/database_service.dart';
import '../../domain/models/user_profile.dart';

/// مستودع بيانات المستخدم — التخزين المحلي باستخدام SQLite
/// User data repository using SQLite via DatabaseService
class UserRepository {
  final DatabaseService _dbService = DatabaseService();

  /// حفظ بيانات المستخدم
  Future<void> saveUser(UserProfile user) async {
    await _dbService.saveUserProfile(user);
  }

  /// تحميل بيانات المستخدم
  Future<UserProfile?> loadUser() async {
    return await _dbService.getUserProfile();
  }

  /// التحقق مما إذا كان المستخدم مسجلاً
  Future<bool> isRegistered() async {
    return await _dbService.hasUserProfile();
  }

  /// حذف بيانات المستخدم
  Future<void> clearUser() async {
    await _dbService.deleteUserProfile();
  }
}
