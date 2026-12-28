import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ascpi_quest/main.dart';
import 'package:ascpi_quest/models/category_info.dart';
import 'package:ascpi_quest/models/user_progress.dart';

void main() {
  test('UserProgress conflict-free merge preserves highest XP and latest category timestamp', () {
    final base = UserProgress.initial();
    final older = base.copyWith(
      xp: 120,
      streakDays: 3,
      updatedAt: DateTime.utc(2026, 12, 28, 10, 0),
    );
    final newer = base.copyWith(
      xp: 90,
      streakDays: 5,
      bossesDefeated: 2,
      updatedAt: DateTime.utc(2026, 12, 28, 12, 0),
    );

    final merged = older.merge(newer);
    expect(merged.xp, 120);
    expect(merged.streakDays, 5);
    expect(merged.bossesDefeated, 2);
  });

  test('All 7 ASCPi categories are registered with official weights', () {
    expect(kAscpiCategories.length, 7);
    final majorFour = kAscpiCategories.take(4).toList();
    for (final c in majorFour) {
      expect(c.examWeightMin, 17);
      expect(c.examWeightMax, 22);
    }
    final minorThree = kAscpiCategories.skip(4).toList();
    for (final c in minorThree) {
      expect(c.examWeightMin, 5);
      expect(c.examWeightMax, 10);
    }
  });

  testWidgets('ASCPi Quest boots cleanly to Onboarding Track Selector',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const AscpiQuestApp());
    // Allow async asset loading + initial animation frames (idle loops repeat continuously)
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }

    expect(find.text('Welcome to ASCPi Quest!'), findsOneWidget);
    expect(find.text('Full ASCPi Generalist'), findsOneWidget);
    expect(find.text('Start My ASCPi Quest!'), findsOneWidget);
  });
}
