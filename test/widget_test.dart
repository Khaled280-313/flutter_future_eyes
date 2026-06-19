import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_future_eyes/app.dart';
import 'package:flutter_future_eyes/features/registration/data/repositories/user_repository.dart';

import 'package:flutter_future_eyes/core/constants/app_strings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Registration screen smoke test', (WidgetTester tester) async {
    final userRepository = UserRepository();
    // Build our app and trigger a frame.
    await tester.pumpWidget(
      FutureEyesApp(
        userRepository: userRepository,
      ),
    );

    // Verify registration screen shows welcome text
    expect(find.text(AppStrings.registrationTitle), findsAny);
    expect(find.text(AppStrings.nameLabel), findsOneWidget);
    expect(find.text(AppStrings.emergencyNumberLabel), findsOneWidget);
  });
}
