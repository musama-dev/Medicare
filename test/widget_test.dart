import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medicarereminderapp/models/medicine_models.dart';
import 'package:medicarereminderapp/models/user_model.dart';
import 'package:medicarereminderapp/screens/welcome_screen.dart';

void main() {
  testWidgets('WelcomeScreen renders branding and Get Started button',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: WelcomeScreen(),
      ),
    );

    expect(find.text('MediCare'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);
    expect(find.text('Smart Medicine Reminder'), findsOneWidget);
  });

  test('UserModel serializes and deserializes cleanly', () {
    final user = UserModel(
      uid: 'uid-123',
      fullName: 'Test User',
      email: 'test@example.com',
    );

    final restored = UserModel.fromMap(user.toMap());
    expect(restored.uid, 'uid-123');
    expect(restored.fullName, 'Test User');
    expect(restored.email, 'test@example.com');
  });

  test('MedicineReminder.generateSchedule creates expected daily doses', () {
    final start = DateTime(2026, 1, 1);
    final end = DateTime(2026, 1, 3);
    final doses = MedicineReminder.generateSchedule(
      medicineId: 'med-1',
      startDate: start,
      endDate: end,
      frequency: 'Daily',
      dosage: '1 Tablet',
      reminderTimes: const ['08:00 AM', '08:00 PM'],
      selectedWeekdays: const [1, 2, 3, 4, 5, 6, 7],
      customDaySchedules: const {},
    );

    expect(doses.length, 6);
    expect(doses.first.time, '08:00 AM');
    expect(doses.last.time, '08:00 PM');
  });
}
