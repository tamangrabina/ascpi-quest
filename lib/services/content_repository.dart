import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:ascpi_quest/models/category_info.dart';
import 'package:ascpi_quest/models/question.dart';

/// Top-level isolate worker for off-thread JSON parsing of verified ASCPi banks.
CategoryBank _parseCategoryBankInIsolate(Map<String, String> payload) {
  final raw = payload['raw']!;
  final categoryId = payload['categoryId']!;
  final categoryName = payload['categoryName']!;
  final map = jsonDecode(raw) as Map<String, dynamic>;
  final questions = (map['questions'] as List<dynamic>)
      .map((e) => Question.fromJson(e as Map<String, dynamic>, categoryId))
      .toList(growable: false);
  final flashcards = (map['flashcards'] as List<dynamic>)
      .map((e) => Flashcard.fromJson(e as Map<String, dynamic>, categoryId))
      .toList(growable: false);
  return CategoryBank(
    categoryId: categoryId,
    categoryName: categoryName,
    questions: questions,
    flashcards: flashcards,
  );
}

class ContentRepository {
  final Map<String, CategoryBank> _banks = {};
  bool _loaded = false;

  bool get isLoaded => _loaded;
  Map<String, CategoryBank> get banks => Map.unmodifiable(_banks);

  Future<void> loadAll() async {
    if (_loaded) return;
    final loadedBanks = await Future.wait(
      kAscpiCategories.map((cat) async {
        final raw = await rootBundle.loadString(cat.assetPath);
        final payload = {
          'raw': raw,
          'categoryId': cat.id,
          'categoryName': cat.name,
        };
        // Parse large JSON banks off the main UI thread via compute() for 60fps boot
        if (kIsWeb) {
          return _parseCategoryBankInIsolate(payload);
        }
        return compute(_parseCategoryBankInIsolate, payload);
      }),
    );
    for (final bank in loadedBanks) {
      _banks[bank.categoryId] = bank;
    }
    _loaded = true;
  }

  List<Question> questionsForCategory(String categoryId) =>
      List<Question>.from(_banks[categoryId]?.questions ?? const []);

  List<Flashcard> flashcardsForCategory(String categoryId) =>
      List<Flashcard>.from(_banks[categoryId]?.flashcards ?? const []);

  List<Question> allQuestions() =>
      _banks.values.expand((b) => b.questions).toList();

  List<Flashcard> allFlashcards() =>
      _banks.values.expand((b) => b.flashcards).toList();

  /// Adaptive CAT-style ordering: picks next question difficulty (1-3)
  /// dynamically based on rolling accuracy.
  Question? pickAdaptiveNext({
    required List<Question> pool,
    required Set<String> answeredIds,
    required double rollingAccuracy,
  }) {
    final remaining = pool.where((q) => !answeredIds.contains(q.id)).toList();
    if (remaining.isEmpty) return null;

    int targetDiff;
    if (rollingAccuracy >= 0.80) {
      targetDiff = 3;
    } else if (rollingAccuracy >= 0.50) {
      targetDiff = 2;
    } else {
      targetDiff = 1;
    }

    remaining.sort((a, b) {
      final da = (a.difficulty - targetDiff).abs();
      final db = (b.difficulty - targetDiff).abs();
      return da.compareTo(db);
    });
    return remaining.first;
  }

  /// Generates a Full ASCPi Mock Exam weighted according to the official
  /// MLS(ASCPi) blueprint (17-22% major four, 5-10% minor three).
  List<Question> buildMockExam({
    required StudyTrack track,
    int maxQuestions = 35,
  }) {
    final rng = Random();
    if (!track.isFullTrack && track.focusCategoryId != null) {
      final list = questionsForCategory(track.focusCategoryId!);
      list.shuffle(rng);
      return list.take(maxQuestions).toList();
    }

    final selected = <Question>[];
    final availableTotal = allQuestions().length;
    final targetCount = min(maxQuestions, availableTotal);

    for (final cat in kAscpiCategories) {
      final catQs = questionsForCategory(cat.id)..shuffle(rng);
      final quota = max(1, (targetCount * cat.targetMockWeight).round());
      selected.addAll(catQs.take(min(quota, catQs.length)));
    }

    final usedIds = selected.map((q) => q.id).toSet();
    final leftovers = allQuestions()
        .where((q) => !usedIds.contains(q.id))
        .toList()
      ..shuffle(rng);

    for (final q in leftovers) {
      if (selected.length >= targetCount) break;
      selected.add(q);
    }

    selected.shuffle(rng);
    return selected.take(targetCount).toList();
  }

  /// Builds a 3-question rapid drill (for Quick Heart Review or Gopi's Radar Squawk).
  List<Question> buildRapidDrill({String? categoryId, int count = 3}) {
    final rng = Random();
    final source = categoryId != null
        ? questionsForCategory(categoryId)
        : allQuestions();
    source.shuffle(rng);
    return source.take(min(count, source.length)).toList();
  }
}
