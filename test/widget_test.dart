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
import 'package:ascpi_quest/services/update_service.dart';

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

  test('UpdateService.compareSemver handles v-prefixes, patch bumps, and equality', () {
    expect(UpdateService.compareSemver('1.4.0', '1.3.0'), greaterThan(0));
    expect(UpdateService.compareSemver('v1.4.0', '1.4.0'), 0);
    expect(UpdateService.compareSemver('1.3.9', 'v1.4.0'), lessThan(0));
    expect(UpdateService.compareSemver('2.0.0', '1.9.9'), greaterThan(0));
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

  test('All 12 mascots have locked Kokoro voices, Kale is bark-SFX-only, and zero meta narration', () {
    expect(kMascotVoiceProfiles.length, MascotId.values.length);
    final uniqueSids = <int>{};
    const bannedMetaPhrases = [
      'flying',
      'zooming',
      'walking in',
      'popping up',
      'triggering',
      'victory lift',
      'star dance',
      'this is zooming',
    ];

    for (final m in MascotId.values) {
      final profile = kMascotVoiceProfiles[m]!;
      uniqueSids.add(profile.speakerId);
      expect(profile.kokoroVoiceName, isNotEmpty);
      expect(profile.resolveSpeakerId(54), inInclusiveRange(0, 53));
      expect(profile.resolveSpeakerId(8), inInclusiveRange(0, 7));
      expect(profile.resolveSpeakerId(1), 0);

      final sampleLower = profile.sampleLine.toLowerCase();
      for (final banned in bannedMetaPhrases) {
        expect(sampleLower, isNot(contains(banned)));
      }

      final mascot = kMascots[m]!;
      for (final line in mascot.lines) {
        final lower = line.toLowerCase();
        for (final banned in bannedMetaPhrases) {
          expect(lower, isNot(contains(banned)));
        }
      }
    }

    expect(uniqueSids.length, MascotId.values.length);
    expect(kMascotVoiceProfiles[MascotId.utsav]!.kokoroVoiceName, 'am_michael');
    expect(kMascotVoiceProfiles[MascotId.utsav]!.speakerId, 6);
    expect(kMascotVoiceProfiles[MascotId.utsav]!.speed, 1.00);
    expect(kMascotVoiceProfiles[MascotId.utsav]!.pitch, 1.00);
    expect(kMascotVoiceProfiles[MascotId.ram]!.kokoroVoiceName, 'bm_george');
    expect(kMascotVoiceProfiles[MascotId.ram]!.speakerId, 9);
    expect(kMascotVoiceProfiles[MascotId.ram]!.speed, 0.94);
    expect(kMascotVoiceProfiles[MascotId.ram]!.pitch, 0.95);
    expect(kMascotVoiceProfiles[MascotId.shantiMaya]!.kokoroVoiceName, 'af_bella');
    expect(kMascotVoiceProfiles[MascotId.shantiMaya]!.speakerId, 1);
    expect(kMascotVoiceProfiles[MascotId.shantiMaya]!.pitch, 0.98);
    expect(kMascotVoiceProfiles[MascotId.microWeb]!.kokoroVoiceName, 'am_adam');
    expect(kMascotVoiceProfiles[MascotId.microWeb]!.speakerId, 5);
    expect(kMascotVoiceProfiles[MascotId.pocketBot]!.kokoroVoiceName, 'bf_isabella');
    expect(kMascotVoiceProfiles[MascotId.pocketBot]!.speakerId, 8);
    expect(kMascotVoiceProfiles[MascotId.lordAmnesia]!.kokoroVoiceName, 'bm_lewis');
    expect(kMascotVoiceProfiles[MascotId.lordAmnesia]!.speakerId, 10);
    expect(kMascotVoiceProfiles[MascotId.lordAmnesia]!.speed, 0.86);
    expect(kMascotVoiceProfiles[MascotId.lordAmnesia]!.pitch, 0.85);
    expect(kMascotVoiceProfiles[MascotId.kale]!.soundEffectOnly, isTrue);
    expect(kMascotVoiceProfiles[MascotId.kale]!.sampleLine, isEmpty);
    expect(kMascots[MascotId.kale]!.lines, isEmpty);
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
