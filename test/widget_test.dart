import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ascpi_quest/main.dart';
import 'package:ascpi_quest/models/category_info.dart';
import 'package:ascpi_quest/models/mascot.dart';
import 'package:ascpi_quest/models/user_progress.dart';
import 'package:ascpi_quest/services/mascot_voice_profiles.dart';
import 'package:ascpi_quest/services/pdf_text_extractor.dart';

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

  test('All 12 mascots have distinct voice profiles and safe speakerId bounds', () {
    expect(kMascotVoiceProfiles.length, MascotId.values.length);
    final uniqueSids = <int>{};
    for (final m in MascotId.values) {
      final profile = kMascotVoiceProfiles[m]!;
      uniqueSids.add(profile.speakerId);
      // Verify safe runtime mapping against any multi-speaker model size
      expect(profile.resolveSpeakerId(904), inInclusiveRange(0, 903));
      expect(profile.resolveSpeakerId(8), inInclusiveRange(0, 7));
      expect(profile.resolveSpeakerId(1), 0);
    }
    expect(uniqueSids.length, MascotId.values.length);
  });

  test('PdfTextExtractor strips headers/page markers and splits clean sentences', () {
    const sample = '''
--- PAGE 4 ---
4 ■ CHAPTER 1: CLINICAL CHEMISTRY
Albumin migrates fastest toward the anode at pH 8.6. It maintains colloidal osmotic pressure!
5
Prealbumin is a negative acute-phase reactant.
''';
    final doc = PdfTextExtractor.fromBytes(
      fileName: 'chemistry_notes.txt',
      bytes: Uint8List.fromList(utf8.encode(sample)),
    );
    expect(doc.sentences.length, 3);
    expect(doc.sentences.first.pageNumber, 4);
    expect(doc.sentences.first.text, contains('Albumin migrates fastest'));
  });

  testWidgets('ASCPi Quest boots cleanly to Onboarding Track Selector',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const AscpiQuestApp());
    // Allow real async loading of all 7 verified JSON banks (1,300+ MCQs & 700+ flashcards)
    for (int i = 0; i < 20; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 100));
      if (find.text('Welcome to ASCPi Quest!').evaluate().isNotEmpty) {
        break;
      }
    }

    expect(find.text('Welcome to ASCPi Quest!'), findsOneWidget);
    expect(find.text('Full ASCPi Generalist'), findsOneWidget);
    expect(find.text('Start My ASCPi Quest!'), findsOneWidget);
  });
}
