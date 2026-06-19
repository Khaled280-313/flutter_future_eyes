import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/repositories/user_repository.dart';
import '../../domain/models/user_profile.dart';
import 'registration_event.dart';
import 'registration_state.dart';

/// BLoC للتسجيل — إدارة حالة تسجيل المستخدم
/// Registration BLoC managing user registration state
class RegistrationBloc extends Bloc<RegistrationEvent, RegistrationState> {
  final UserRepository _userRepository;

  RegistrationBloc({required UserRepository userRepository})
      : _userRepository = userRepository,
        super(RegistrationInitial()) {
    on<LoadRegistration>(_onLoadRegistration);
    on<SubmitRegistration>(_onSubmitRegistration);
  }

  /// تحميل بيانات المستخدم المحفوظة
  Future<void> _onLoadRegistration(
    LoadRegistration event,
    Emitter<RegistrationState> emit,
  ) async {
    emit(RegistrationLoading());
    try {
      final user = await _userRepository.loadUser();
      if (user != null) {
        emit(RegistrationLoaded(user: user));
      } else {
        emit(RegistrationInitial());
      }
    } catch (e) {
      emit(const RegistrationError(message: 'فشل تحميل البيانات'));
    }
  }

  /// تقديم نموذج التسجيل
  Future<void> _onSubmitRegistration(
    SubmitRegistration event,
    Emitter<RegistrationState> emit,
  ) async {
    emit(RegistrationLoading());

    // Validation
    if (event.name.trim().isEmpty) {
      emit(const RegistrationError(message: 'يرجى إدخال الاسم'));
      return;
    }
    if (event.emergencyNumber.trim().isEmpty) {
      emit(const RegistrationError(message: 'يرجى إدخال رقم الطوارئ'));
      return;
    }

    try {
      final user = UserProfile(
        name: event.name.trim(),
        emergencyNumber: event.emergencyNumber.trim(),
      );
      await _userRepository.saveUser(user);
      emit(RegistrationSuccess(user: user));
    } catch (e) {
      emit(const RegistrationError(message: 'حدث خطأ أثناء التسجيل'));
    }
  }
}
