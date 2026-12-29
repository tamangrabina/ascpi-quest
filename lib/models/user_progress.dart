import 'dart:convert';
import 'package:ascpi_quest/models/category_info.dart';
import 'package:ascpi_quest/services/mascot_voice_profiles.dart';

enum CrownTier { none, bronze, silver, gold, royal }

extension CrownTierExt on CrownTier {
  String get label {
    switch (this) {
      case CrownTier.none:
        return 'Unranked';
      case CrownTier.bronze:
        return 'Bronze Crown';
      case CrownTier.silver:
        return 'Silver Crown';
      case CrownTier.gold:
        return 'Gold Crown';
      case CrownTier.royal:
        return 'Royal Crown';
    }
  }

  static CrownTier fromMastery(int score) {
    if (score >= 95) return CrownTier.royal;
    if (score >= 80) return CrownTier.gold;
    if (score >= 65) return CrownTier.silver;
    if (score >= 40) return CrownTier.bronze;
    return CrownTier.none;
  }
}

class CategoryProgress {
  final String categoryId;
  final int masteryScore; // 0-100
  final int questionsAnswered;
  final int questionsCorrect;
  final int lessonsCompleted;
  final DateTime lastReviewedAt;
  final DateTime updatedAt;
  final Map<String, int> subtopicMastery;

  const CategoryProgress({
    required this.categoryId,
    required this.masteryScore,
    required this.questionsAnswered,
    required this.questionsCorrect,
    required this.lessonsCompleted,
    required this.lastReviewedAt,
    required this.updatedAt,
    this.subtopicMastery = const {},
  });

  CrownTier get crownTier => CrownTierExt.fromMastery(masteryScore);

  bool get isOverdueForRevision {
    if (questionsAnswered == 0 && masteryScore == 0) return false;
    return DateTime.now().toUtc().difference(lastReviewedAt.toUtc()).inDays >= 3;
  }

  int get daysSinceReview =>
      DateTime.now().toUtc().difference(lastReviewedAt.toUtc()).inDays;

  CategoryProgress copyWith({
    int? masteryScore,
    int? questionsAnswered,
    int? questionsCorrect,
    int? lessonsCompleted,
    DateTime? lastReviewedAt,
    DateTime? updatedAt,
    Map<String, int>? subtopicMastery,
  }) {
    return CategoryProgress(
      categoryId: categoryId,
      masteryScore: (masteryScore ?? this.masteryScore).clamp(0, 100),
      questionsAnswered: questionsAnswered ?? this.questionsAnswered,
      questionsCorrect: questionsCorrect ?? this.questionsCorrect,
      lessonsCompleted: lessonsCompleted ?? this.lessonsCompleted,
      lastReviewedAt: lastReviewedAt ?? this.lastReviewedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      subtopicMastery: subtopicMastery ?? this.subtopicMastery,
    );
  }

  Map<String, dynamic> toJson() => {
        'categoryId': categoryId,
        'masteryScore': masteryScore,
        'questionsAnswered': questionsAnswered,
        'questionsCorrect': questionsCorrect,
        'lessonsCompleted': lessonsCompleted,
        'lastReviewedAt': lastReviewedAt.toUtc().toIso8601String(),
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        'subtopicMastery': subtopicMastery,
      };

  factory CategoryProgress.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now().toUtc();
    return CategoryProgress(
      categoryId: json['categoryId'] as String,
      masteryScore: (json['masteryScore'] as num? ?? 0).toInt().clamp(0, 100),
      questionsAnswered: (json['questionsAnswered'] as num? ?? 0).toInt(),
      questionsCorrect: (json['questionsCorrect'] as num? ?? 0).toInt(),
      lessonsCompleted: (json['lessonsCompleted'] as num? ?? 0).toInt(),
      lastReviewedAt:
          DateTime.tryParse(json['lastReviewedAt'] as String? ?? '') ?? now,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? now,
      subtopicMastery: (json['subtopicMastery'] as Map<String, dynamic>? ?? {})
          .map((k, v) => MapEntry(k, (v as num).toInt())),
    );
  }

  factory CategoryProgress.initial(String categoryId) {
    final now = DateTime.now().toUtc();
    return CategoryProgress(
      categoryId: categoryId,
      masteryScore: 0,
      questionsAnswered: 0,
      questionsCorrect: 0,
      lessonsCompleted: 0,
      lastReviewedAt: now,
      updatedAt: now,
    );
  }
}

class DailyQuest {
  final String id;
  final String title;
  final String type; // 'questions', 'combo', 'flashcards', 'lesson'
  final int target;
  final int progress;

  const DailyQuest({
    required this.id,
    required this.title,
    required this.type,
    required this.target,
    required this.progress,
  });

  bool get isCompleted => progress >= target;

  DailyQuest copyWith({int? progress}) {
    return DailyQuest(
      id: id,
      title: title,
      type: type,
      target: target,
      progress: (progress ?? this.progress).clamp(0, target),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'type': type,
        'target': target,
        'progress': progress,
      };

  factory DailyQuest.fromJson(Map<String, dynamic> json) => DailyQuest(
        id: json['id'] as String,
        title: json['title'] as String,
        type: json['type'] as String,
        target: (json['target'] as num).toInt(),
        progress: (json['progress'] as num).toInt(),
      );
}

class ReaderBookmark {
  final String docId;
  final String docTitle;
  final int pageNumber;
  final int sentenceIndex;
  final double speed;
  final String voiceMascotId;
  final List<int> bookmarkedSentences;
  final Map<String, String> personalNotes;
  final DateTime updatedAt;

  const ReaderBookmark({
    required this.docId,
    required this.docTitle,
    required this.pageNumber,
    required this.sentenceIndex,
    required this.speed,
    required this.voiceMascotId,
    this.bookmarkedSentences = const [],
    this.personalNotes = const {},
    required this.updatedAt,
  });

  Map<String, dynamic> toJson() => {
        'docId': docId,
        'docTitle': docTitle,
        'pageNumber': pageNumber,
        'sentenceIndex': sentenceIndex,
        'speed': speed,
        'voiceMascotId': voiceMascotId,
        'bookmarkedSentences': bookmarkedSentences,
        'personalNotes': personalNotes,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  factory ReaderBookmark.fromJson(Map<String, dynamic> json) => ReaderBookmark(
        docId: json['docId'] as String? ?? 'builtin_blood_banking',
        docTitle: json['docTitle'] as String? ?? 'Blood Banking Study Guide',
        pageNumber: (json['pageNumber'] as num? ?? 1).toInt(),
        sentenceIndex: (json['sentenceIndex'] as num? ?? 0).toInt(),
        speed: (json['speed'] as num? ?? 1.0).toDouble().clamp(0.75, 1.75),
        voiceMascotId: json['voiceMascotId'] as String? ?? 'ram',
        bookmarkedSentences:
            (json['bookmarkedSentences'] as List<dynamic>? ?? const [])
                .map((e) => (e as num).toInt())
                .toList(),
        personalNotes: (json['personalNotes'] as Map<String, dynamic>? ?? const {})
            .map((k, v) => MapEntry(k, v.toString())),
        updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
            DateTime.now().toUtc(),
      );
}

class UserProgress {
  final bool onboardingComplete;
  final StudyTrack activeTrack;
  final int xp;
  final int streakDays;
  final int streakFreezes; // max 2 earnable
  final int hearts; // max 5
  final DateTime lastHeartUpdate;
  final String lastActiveDate; // YYYY-MM-DD
  final String? lastSecondWindDate; // YYYY-MM-DD (Utsav once/day)
  final DateTime? goldenCrownBoostUntil; // Lab Princess 15-min boost
  final int powerUpCharges; // extra charges from Treasure Chest & Kale
  final Map<String, CategoryProgress> categories;
  final List<DailyQuest> dailyQuests;
  final String dailyQuestDate;
  final bool dailyChestClaimed;
  final List<String> unlockedBadges;
  final int bossesDefeated;
  final int mockExamsCompleted;
  final bool sfxEnabled;
  final bool hapticsEnabled;
  final bool voiceEnabled;
  final bool voiceModelDownloaded;
  final Map<String, MascotVoiceOverride> voiceOverrides;
  final Map<String, ReaderBookmark> readerBookmarks;
  final String? lastReaderDocId;
  final DateTime updatedAt;

  const UserProgress({
    required this.onboardingComplete,
    required this.activeTrack,
    required this.xp,
    required this.streakDays,
    required this.streakFreezes,
    required this.hearts,
    required this.lastHeartUpdate,
    required this.lastActiveDate,
    required this.lastSecondWindDate,
    required this.goldenCrownBoostUntil,
    required this.powerUpCharges,
    required this.categories,
    required this.dailyQuests,
    required this.dailyQuestDate,
    required this.dailyChestClaimed,
    required this.unlockedBadges,
    required this.bossesDefeated,
    required this.mockExamsCompleted,
    required this.sfxEnabled,
    required this.hapticsEnabled,
    required this.voiceEnabled,
    required this.voiceModelDownloaded,
    this.voiceOverrides = const {},
    this.readerBookmarks = const {},
    this.lastReaderDocId,
    required this.updatedAt,
  });

  static String todayKey() {
    final now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  static List<DailyQuest> defaultQuestsForDate(String dateKey) {
    final daySeed = dateKey.hashCode.abs() % 3;
    if (daySeed == 0) {
      return const [
        DailyQuest(
          id: 'q_ans',
          title: 'Answer 5 ASCPi questions',
          type: 'questions',
          target: 5,
          progress: 0,
        ),
        DailyQuest(
          id: 'q_combo',
          title: 'Hit a 3x Focus Streak combo',
          type: 'combo',
          target: 3,
          progress: 0,
        ),
        DailyQuest(
          id: 'q_fc',
          title: 'Study 3 Flash-Teach cards',
          type: 'flashcards',
          target: 3,
          progress: 0,
        ),
      ];
    } else if (daySeed == 1) {
      return const [
        DailyQuest(
          id: 'q_lesson',
          title: 'Complete 1 study lesson',
          type: 'lesson',
          target: 1,
          progress: 0,
        ),
        DailyQuest(
          id: 'q_ans2',
          title: 'Answer 6 clinical vignettes',
          type: 'questions',
          target: 6,
          progress: 0,
        ),
        DailyQuest(
          id: 'q_fc2',
          title: 'Review 3 Flash-Teach cards',
          type: 'flashcards',
          target: 3,
          progress: 0,
        ),
      ];
    }
    return const [
      DailyQuest(
        id: 'q_combo2',
        title: 'Reach a 3x combo streak',
        type: 'combo',
        target: 3,
        progress: 0,
      ),
      DailyQuest(
        id: 'q_lesson2',
        title: 'Finish 1 category lesson',
        type: 'lesson',
        target: 1,
        progress: 0,
      ),
      DailyQuest(
        id: 'q_ans3',
        title: 'Answer 5 verified questions',
        type: 'questions',
        target: 5,
        progress: 0,
      ),
    ];
  }

  factory UserProgress.initial() {
    final now = DateTime.now().toUtc();
    final today = todayKey();
    final cats = <String, CategoryProgress>{
      for (final c in kAscpiCategories) c.id: CategoryProgress.initial(c.id),
    };
    return UserProgress(
      onboardingComplete: false,
      activeTrack: StudyTrack.fullAscpi,
      xp: 0,
      streakDays: 1,
      streakFreezes: 1,
      hearts: 5,
      lastHeartUpdate: now,
      lastActiveDate: today,
      lastSecondWindDate: null,
      goldenCrownBoostUntil: null,
      powerUpCharges: 2,
      categories: cats,
      dailyQuests: defaultQuestsForDate(today),
      dailyQuestDate: today,
      dailyChestClaimed: false,
      unlockedBadges: const ['first_step'],
      bossesDefeated: 0,
      mockExamsCompleted: 0,
      sfxEnabled: true,
      hapticsEnabled: true,
      voiceEnabled: true,
      voiceModelDownloaded: false,
      voiceOverrides: const {},
      readerBookmarks: const {},
      lastReaderDocId: null,
      updatedAt: now,
    );
  }

  String get rankTitle {
    if (xp >= 1500) return 'ASCPi Master';
    if (xp >= 750) return 'Senior Technologist';
    if (xp >= 250) return 'Bench Specialist';
    return 'Lab Intern';
  }

  int get level => (xp ~/ 100) + 1;

  double get levelProgress => (xp % 100) / 100.0;

  bool get canUseSecondWindToday => lastSecondWindDate != todayKey();

  bool get hasGoldenCrownBoost =>
      goldenCrownBoostUntil != null &&
      DateTime.now().toUtc().isBefore(goldenCrownBoostUntil!.toUtc());

  bool get allDailyQuestsDone =>
      dailyQuests.isNotEmpty && dailyQuests.every((q) => q.isCompleted);

  List<CategoryProgress> get overdueCategories =>
      categories.values.where((c) => c.isOverdueForRevision).toList();

  UserProgress copyWith({
    bool? onboardingComplete,
    StudyTrack? activeTrack,
    int? xp,
    int? streakDays,
    int? streakFreezes,
    int? hearts,
    DateTime? lastHeartUpdate,
    String? lastActiveDate,
    String? lastSecondWindDate,
    DateTime? goldenCrownBoostUntil,
    int? powerUpCharges,
    Map<String, CategoryProgress>? categories,
    List<DailyQuest>? dailyQuests,
    String? dailyQuestDate,
    bool? dailyChestClaimed,
    List<String>? unlockedBadges,
    int? bossesDefeated,
    int? mockExamsCompleted,
    bool? sfxEnabled,
    bool? hapticsEnabled,
    bool? voiceEnabled,
    bool? voiceModelDownloaded,
    Map<String, MascotVoiceOverride>? voiceOverrides,
    Map<String, ReaderBookmark>? readerBookmarks,
    String? lastReaderDocId,
    DateTime? updatedAt,
  }) {
    return UserProgress(
      onboardingComplete: onboardingComplete ?? this.onboardingComplete,
      activeTrack: activeTrack ?? this.activeTrack,
      xp: xp ?? this.xp,
      streakDays: streakDays ?? this.streakDays,
      streakFreezes: (streakFreezes ?? this.streakFreezes).clamp(0, 2),
      hearts: (hearts ?? this.hearts).clamp(0, 5),
      lastHeartUpdate: lastHeartUpdate ?? this.lastHeartUpdate,
      lastActiveDate: lastActiveDate ?? this.lastActiveDate,
      lastSecondWindDate: lastSecondWindDate ?? this.lastSecondWindDate,
      goldenCrownBoostUntil:
          goldenCrownBoostUntil ?? this.goldenCrownBoostUntil,
      powerUpCharges: (powerUpCharges ?? this.powerUpCharges).clamp(0, 99),
      categories: categories ?? this.categories,
      dailyQuests: dailyQuests ?? this.dailyQuests,
      dailyQuestDate: dailyQuestDate ?? this.dailyQuestDate,
      dailyChestClaimed: dailyChestClaimed ?? this.dailyChestClaimed,
      unlockedBadges: unlockedBadges ?? this.unlockedBadges,
      bossesDefeated: bossesDefeated ?? this.bossesDefeated,
      mockExamsCompleted: mockExamsCompleted ?? this.mockExamsCompleted,
      sfxEnabled: sfxEnabled ?? this.sfxEnabled,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      voiceEnabled: voiceEnabled ?? this.voiceEnabled,
      voiceModelDownloaded: voiceModelDownloaded ?? this.voiceModelDownloaded,
      voiceOverrides: voiceOverrides ?? this.voiceOverrides,
      readerBookmarks: readerBookmarks ?? this.readerBookmarks,
      lastReaderDocId: lastReaderDocId ?? this.lastReaderDocId,
      updatedAt: updatedAt ?? DateTime.now().toUtc(),
    );
  }

  /// Conflict-free merge across devices (latest updatedAt wins per category;
  /// XP, streaks, badges, and charges merge without data loss).
  UserProgress merge(UserProgress other) {
    final newer = other.updatedAt.isAfter(updatedAt) ? other : this;
    final mergedCats = <String, CategoryProgress>{};
    final allIds = {...categories.keys, ...other.categories.keys};
    for (final id in allIds) {
      final a = categories[id];
      final b = other.categories[id];
      if (a == null && b != null) {
        mergedCats[id] = b;
      } else if (b == null && a != null) {
        mergedCats[id] = a;
      } else if (a != null && b != null) {
        mergedCats[id] = b.updatedAt.isAfter(a.updatedAt) ? b : a;
      }
    }

    final mergedBadges = <String>{...unlockedBadges, ...other.unlockedBadges}
        .toList();

    final mergedBookmarks = <String, ReaderBookmark>{...readerBookmarks};
    for (final entry in other.readerBookmarks.entries) {
      final existing = mergedBookmarks[entry.key];
      if (existing == null || entry.value.updatedAt.isAfter(existing.updatedAt)) {
        mergedBookmarks[entry.key] = entry.value;
      }
    }

    return newer.copyWith(
      xp: xp > other.xp ? xp : other.xp,
      streakDays: streakDays > other.streakDays ? streakDays : other.streakDays,
      streakFreezes: streakFreezes > other.streakFreezes
          ? streakFreezes
          : other.streakFreezes,
      powerUpCharges: powerUpCharges > other.powerUpCharges
          ? powerUpCharges
          : other.powerUpCharges,
      bossesDefeated: bossesDefeated > other.bossesDefeated
          ? bossesDefeated
          : other.bossesDefeated,
      mockExamsCompleted: mockExamsCompleted > other.mockExamsCompleted
          ? mockExamsCompleted
          : other.mockExamsCompleted,
      categories: mergedCats,
      unlockedBadges: mergedBadges,
      readerBookmarks: mergedBookmarks,
      updatedAt: DateTime.now().toUtc(),
    );
  }

  Map<String, dynamic> toJson() => {
        'schemaVersion': 1,
        'app': 'ascpi_quest',
        'onboardingComplete': onboardingComplete,
        'activeTrack': activeTrack.id,
        'xp': xp,
        'streakDays': streakDays,
        'streakFreezes': streakFreezes,
        'hearts': hearts,
        'lastHeartUpdate': lastHeartUpdate.toUtc().toIso8601String(),
        'lastActiveDate': lastActiveDate,
        'lastSecondWindDate': lastSecondWindDate,
        'goldenCrownBoostUntil':
            goldenCrownBoostUntil?.toUtc().toIso8601String(),
        'powerUpCharges': powerUpCharges,
        'categories': categories.map((k, v) => MapEntry(k, v.toJson())),
        'dailyQuests': dailyQuests.map((q) => q.toJson()).toList(),
        'dailyQuestDate': dailyQuestDate,
        'dailyChestClaimed': dailyChestClaimed,
        'unlockedBadges': unlockedBadges,
        'bossesDefeated': bossesDefeated,
        'mockExamsCompleted': mockExamsCompleted,
        'sfxEnabled': sfxEnabled,
        'hapticsEnabled': hapticsEnabled,
        'voiceEnabled': voiceEnabled,
        'voiceModelDownloaded': voiceModelDownloaded,
        'voiceOverrides':
            voiceOverrides.map((k, v) => MapEntry(k, v.toJson())),
        'readerBookmarks':
            readerBookmarks.map((k, v) => MapEntry(k, v.toJson())),
        'lastReaderDocId': lastReaderDocId,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  String toJsonString() => const JsonEncoder.withIndent('  ').convert(toJson());

  factory UserProgress.fromJson(Map<String, dynamic> json) {
    final fallback = UserProgress.initial();
    final rawCats = json['categories'] as Map<String, dynamic>? ?? {};
    final cats = <String, CategoryProgress>{
      for (final c in kAscpiCategories)
        c.id: rawCats[c.id] != null
            ? CategoryProgress.fromJson(rawCats[c.id] as Map<String, dynamic>)
            : CategoryProgress.initial(c.id),
    };
    final rawQuests = json['dailyQuests'] as List<dynamic>?;
    final questDate = json['dailyQuestDate'] as String? ?? todayKey();
    final quests = rawQuests != null
        ? rawQuests
            .map((e) => DailyQuest.fromJson(e as Map<String, dynamic>))
            .toList()
        : defaultQuestsForDate(questDate);

    return UserProgress(
      onboardingComplete: json['onboardingComplete'] as bool? ?? false,
      activeTrack: StudyTrackExt.fromId(json['activeTrack'] as String?),
      xp: (json['xp'] as num? ?? 0).toInt(),
      streakDays: (json['streakDays'] as num? ?? 1).toInt(),
      streakFreezes: (json['streakFreezes'] as num? ?? 1).toInt().clamp(0, 2),
      hearts: (json['hearts'] as num? ?? 5).toInt().clamp(0, 5),
      lastHeartUpdate:
          DateTime.tryParse(json['lastHeartUpdate'] as String? ?? '') ??
              fallback.lastHeartUpdate,
      lastActiveDate: json['lastActiveDate'] as String? ?? todayKey(),
      lastSecondWindDate: json['lastSecondWindDate'] as String?,
      goldenCrownBoostUntil:
          DateTime.tryParse(json['goldenCrownBoostUntil'] as String? ?? ''),
      powerUpCharges: (json['powerUpCharges'] as num? ?? 2).toInt(),
      categories: cats,
      dailyQuests: quests,
      dailyQuestDate: questDate,
      dailyChestClaimed: json['dailyChestClaimed'] as bool? ?? false,
      unlockedBadges: (json['unlockedBadges'] as List<dynamic>? ?? ['first_step'])
          .map((e) => e.toString())
          .toList(),
      bossesDefeated: (json['bossesDefeated'] as num? ?? 0).toInt(),
      mockExamsCompleted: (json['mockExamsCompleted'] as num? ?? 0).toInt(),
      sfxEnabled: json['sfxEnabled'] as bool? ?? true,
      hapticsEnabled: json['hapticsEnabled'] as bool? ?? true,
      voiceEnabled: json['voiceEnabled'] as bool? ?? true,
      voiceModelDownloaded: json['voiceModelDownloaded'] as bool? ?? false,
      voiceOverrides:
          (json['voiceOverrides'] as Map<String, dynamic>? ?? const {}).map(
        (k, v) => MapEntry(
          k,
          MascotVoiceOverride.fromJson(v as Map<String, dynamic>),
        ),
      ),
      readerBookmarks:
          (json['readerBookmarks'] as Map<String, dynamic>? ?? const {}).map(
        (k, v) => MapEntry(
          k,
          ReaderBookmark.fromJson(v as Map<String, dynamic>),
        ),
      ),
      lastReaderDocId: json['lastReaderDocId'] as String?,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          fallback.updatedAt,
    );
  }

  static UserProgress fromJsonString(String raw) {
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return UserProgress.fromJson(decoded);
  }
}

class SkillBadgeInfo {
  final String id;
  final String title;
  final String description;
  final String emoji;

  const SkillBadgeInfo({
    required this.id,
    required this.title,
    required this.description,
    required this.emoji,
  });
}

const List<SkillBadgeInfo> kSkillBadges = [
  SkillBadgeInfo(
    id: 'first_step',
    title: 'Lab Coat On!',
    description: 'Joined ASCPi Quest with the whole family cheering.',
    emoji: '🥼',
  ),
  SkillBadgeInfo(
    id: 'fever_master',
    title: 'Golden Lab Fever',
    description: 'Triggered a 5x combo streak with the Sister Hype Squad!',
    emoji: '⚡',
  ),
  SkillBadgeInfo(
    id: 'amnesia_slayer',
    title: 'Amnesia Slayer',
    description: 'Defeated Lord Amnesia in a 5-question Revision Battle.',
    emoji: '🛡️',
  ),
  SkillBadgeInfo(
    id: 'crown_collector',
    title: 'Royal Bench Scholar',
    description: 'Earned your first Gold or Royal Mastery Crown.',
    emoji: '👑',
  ),
  SkillBadgeInfo(
    id: 'mock_challenger',
    title: 'Mock Exam Ready',
    description: 'Completed a timed ASCPi Mock Exam simulation.',
    emoji: '📋',
  ),
  SkillBadgeInfo(
    id: 'chest_hunter',
    title: 'Treasure Seeker',
    description: 'Completed all 3 Daily Quests and opened a Treasure Chest.',
    emoji: '🎁',
  ),
];
