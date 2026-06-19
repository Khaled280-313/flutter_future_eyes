import 'package:equatable/equatable.dart';

/// نموذج بيانات المستخدم
/// User profile data model
class UserProfile extends Equatable {
  final String name;
  final String emergencyNumber;

  const UserProfile({
    required this.name,
    required this.emergencyNumber,
  });

  /// تحويل إلى Map للتخزين
  Map<String, String> toMap() {
    return {
      'name': name,
      'emergencyNumber': emergencyNumber,
    };
  }

  /// إنشاء من Map
  factory UserProfile.fromMap(Map<String, String> map) {
    return UserProfile(
      name: map['name'] ?? '',
      emergencyNumber: map['emergencyNumber'] ?? '',
    );
  }

  /// نسخة معدلة
  UserProfile copyWith({
    String? name,
    String? emergencyNumber,
  }) {
    return UserProfile(
      name: name ?? this.name,
      emergencyNumber: emergencyNumber ?? this.emergencyNumber,
    );
  }

  @override
  List<Object?> get props => [name, emergencyNumber];
}
