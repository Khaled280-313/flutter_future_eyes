import 'package:equatable/equatable.dart';

/// أحداث شاشة التسجيل
/// Registration screen events
abstract class RegistrationEvent extends Equatable {
  const RegistrationEvent();

  @override
  List<Object?> get props => [];
}

/// تحميل بيانات المستخدم المحفوظة
class LoadRegistration extends RegistrationEvent {}

/// تقديم نموذج التسجيل
class SubmitRegistration extends RegistrationEvent {
  final String name;
  final String emergencyNumber;

  const SubmitRegistration({
    required this.name,
    required this.emergencyNumber,
  });

  @override
  List<Object?> get props => [name, emergencyNumber];
}
