class Question {
  final String id;
  final String category;
  final String categoryId;
  final String subtopic;
  final int difficulty; // 1, 2, or 3
  final String question;
  final List<String> keywordHints;
  final List<String> options;
  final int correctIndex;
  final String explanation;
  final String clinicalPearl;
  final String sourceRef;
  final String? imageAsset;
  final DateTime updatedAt;

  const Question({
    required this.id,
    required this.category,
    required this.categoryId,
    required this.subtopic,
    required this.difficulty,
    required this.question,
    required this.keywordHints,
    required this.options,
    required this.correctIndex,
    required this.explanation,
    required this.clinicalPearl,
    required this.sourceRef,
    required this.imageAsset,
    required this.updatedAt,
  });

  int get baseXp {
    switch (difficulty) {
      case 1:
        return 10;
      case 2:
        return 15;
      case 3:
      default:
        return 25;
    }
  }

  factory Question.fromJson(Map<String, dynamic> json, String categoryId) {
    return Question(
      id: json['id'] as String,
      category: json['category'] as String,
      categoryId: categoryId,
      subtopic: json['subtopic'] as String,
      difficulty: (json['difficulty'] as num).toInt().clamp(1, 3),
      question: json['question'] as String,
      keywordHints: (json['keywordHints'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      options: (json['options'] as List<dynamic>)
          .map((e) => e.toString())
          .toList(),
      correctIndex: (json['correctIndex'] as num).toInt(),
      explanation: json['explanation'] as String,
      clinicalPearl: json['clinicalPearl'] as String,
      sourceRef: json['sourceRef'] as String,
      imageAsset: json['imageAsset'] as String?,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.utc(2026, 12, 28),
    );
  }
}

class Flashcard {
  final String id;
  final String categoryId;
  final String subtopic;
  final String front;
  final String back;
  final String audioScript;
  final String sourceRef;

  const Flashcard({
    required this.id,
    required this.categoryId,
    required this.subtopic,
    required this.front,
    required this.back,
    required this.audioScript,
    required this.sourceRef,
  });

  factory Flashcard.fromJson(Map<String, dynamic> json, String categoryId) {
    return Flashcard(
      id: json['id'] as String,
      categoryId: categoryId,
      subtopic: json['subtopic'] as String,
      front: json['front'] as String,
      back: json['back'] as String,
      audioScript: json['audioScript'] as String,
      sourceRef: json['sourceRef'] as String,
    );
  }
}

class CategoryBank {
  final String categoryId;
  final String categoryName;
  final List<Question> questions;
  final List<Flashcard> flashcards;

  const CategoryBank({
    required this.categoryId,
    required this.categoryName,
    required this.questions,
    required this.flashcards,
  });
}
