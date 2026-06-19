import 'package:equatable/equatable.dart';
import '../../domain/models/user_profile.dart';

/// حالات شاشة التسجيل
/// Registration screen states
abstract class RegistrationState extends Equatable {
  const RegistrationState();

  @override
  List<Object?> get props => [];
}

/// الحالة الأولية
class RegistrationInitial extends RegistrationState {}

/// جاري التحميل
class RegistrationLoading extends RegistrationState {}

/// تم التسجيل بنجاح
class RegistrationSuccess extends RegistrationState {
  final UserProfile user;

  const RegistrationSuccess({required this.user});

  @override
  List<Object?> get props => [user];
}

/// تم تحميل البيانات المحفوظة
class RegistrationLoaded extends RegistrationState {
  final UserProfile user;

  const RegistrationLoaded({required this.user});

  @override
  List<Object?> get props => [user];
}

/// حدث خطأ
class RegistrationError extends RegistrationState {
  final String message;

  const RegistrationError({required this.message});

  @override
  List<Object?> get props => [message];
}
