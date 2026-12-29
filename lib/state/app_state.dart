import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ascpi_quest/models/category_info.dart';
import 'package:ascpi_quest/models/mascot.dart';
import 'package:ascpi_quest/models/question.dart';
import 'package:ascpi_quest/models/user_progress.dart';
import 'package:ascpi_quest/services/content_repository.dart';
import 'package:ascpi_quest/services/mascot_voice_profiles.dart';
import 'package:ascpi_quest/services/sound_service.dart';
import 'package:ascpi_quest/services/sync_service.dart';
import 'package:ascpi_quest/services/update_service.dart';
import 'package:ascpi_quest/services/voice_tutor_service.dart';
import 'package:ascpi_quest/widgets/fullscreen_mascot_overlay.dart';

class MascotAnnouncement {
  final MascotId mascotId;
  final MascotExpression expression;
  final MascotPose pose;
  final String message;
  final String? moveBadge;
  final bool showConfetti;

  const MascotAnnouncement({
    required this.mascotId,
    required this.expression,
    required this.pose,
    required this.message,
    this.moveBadge,
    this.showConfetti = false,
  });
}

class AppState extends ChangeNotifier {
  static const String _storageKey = 'ascpi_quest_progress_v1';

  final ContentRepository content = ContentRepository();
  final SoundService sound = SoundService();
  final VoiceTutorService voice = VoiceTutorService();
  final SyncService sync = SyncService();
  final UpdateService updater = UpdateService();
  final MascotOverlayController overlay = MascotOverlayController();

  UserProgress _progress = UserProgress.initial();
  bool _initialized = false;
  int _sessionCombo = 0;
  int _sisterIndex = 0;
  MascotAnnouncement _stageAnnouncement = const MascotAnnouncement(
    mascotId: MascotId.utsav,
    expression: MascotExpression.happy,
    pose: MascotPose.cheering,
    message: "Welcome back, Raveena! Ready to crush today's ASCPi quest?",
    moveBadge: 'Head Coach Ready',
  );

  bool get isInitialized => _initialized;
  UserProgress get progress => _progress;
  int get sessionCombo => _sessionCombo;
  MascotAnnouncement get announcement => _stageAnnouncement;

  bool get isFocusStreak => _sessionCombo >= 3 && _sessionCombo < 5;
  bool get isGoldenFever => _sessionCombo >= 5;

  double get comboMultiplier {
    if (_sessionCombo >= 5) return 2.0;
    if (_sessionCombo >= 3) return 1.5;
    return 1.0;
  }

  MascotId nextSister() {
    final sister = kSisterSquad[_sisterIndex % kSisterSquad.length];
    _sisterIndex++;
    return sister;
  }

  Future<void> init() async {
    await content.loadAll();
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_storageKey);
    if (saved != null && saved.isNotEmpty) {
      try {
        _progress = UserProgress.fromJsonString(saved);
      } catch (_) {
        _progress = UserProgress.initial();
      }
    }

    _refreshDailyStateAndHearts();
    sound.sfxEnabled = _progress.sfxEnabled;
    sound.hapticsEnabled = _progress.hapticsEnabled;
    voice.attachSoundService(sound);
    voice.voiceEnabled = _progress.voiceEnabled;
    voice.hydrateState(
      downloaded: _progress.voiceModelDownloaded,
      overrides: _progress.voiceOverrides,
    );

    if (!kIsWeb) {
      _progress = await sync.triggerSilentSync(_progress);
    }

    // Welcome greeting if any category is overdue
    if (_progress.overdueCategories.isNotEmpty) {
      final overdue = _progress.overdueCategories.first;
      final cat = categoryById(overdue.categoryId);
      _stageAnnouncement = MascotAnnouncement(
        mascotId: MascotId.gopi,
        expression: MascotExpression.dramatic,
        pose: MascotPose.signatureMove,
        message: '${cat.name} is due! Ready for a quick revision battle?',
        moveBadge: 'Review Due',
      );
    } else if (_progress.onboardingComplete) {
      _stageAnnouncement = const MascotAnnouncement(
        mascotId: MascotId.utsav,
        expression: MascotExpression.proud,
        pose: MascotPose.cheering,
        message: "So proud of you, Raveena—let's keep building momentum!",
        moveBadge: 'Head Coach',
      );
    }

    _initialized = true;
    await _persist();
    notifyListeners();

    // Quiet non-blocking background version check on startup
    updater.checkForUpdates(silent: true);
  }

  void _refreshDailyStateAndHearts() {
    final today = UserProgress.todayKey();
    var p = _progress;

    // Regenerate 1 heart every 30 minutes
    final now = DateTime.now().toUtc();
    if (p.hearts < 5) {
      final mins = now.difference(p.lastHeartUpdate.toUtc()).inMinutes;
      final gained = mins ~/ 30;
      if (gained > 0) {
        p = p.copyWith(
          hearts: (p.hearts + gained).clamp(0, 5),
          lastHeartUpdate: now,
        );
      }
    }

    // Daily quests reset
    if (p.dailyQuestDate != today) {
      // Streak calculation with Streak Freeze protection
      int nextStreak = p.streakDays;
      int nextFreezes = p.streakFreezes;
      final prevDate = DateTime.tryParse(p.lastActiveDate);
      final curDate = DateTime.tryParse(today);
      if (prevDate != null && curDate != null) {
        final gap = curDate.difference(prevDate).inDays;
        if (gap == 1) {
          nextStreak += 1;
        } else if (gap > 1) {
          if (nextFreezes > 0) {
            nextFreezes -= 1;
          } else {
            nextStreak = 1;
          }
        }
      }
      p = p.copyWith(
        dailyQuests: UserProgress.defaultQuestsForDate(today),
        dailyQuestDate: today,
        dailyChestClaimed: false,
        lastActiveDate: today,
        streakDays: nextStreak,
        streakFreezes: nextFreezes,
      );
    }

    _progress = p;
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, _progress.toJsonString());
  }

  void setAnnouncement(MascotAnnouncement ann, {bool speak = false}) {
    _stageAnnouncement = ann;
    notifyListeners();
    if (speak && _progress.voiceEnabled) {
      voice.speakAsMascot(ann.mascotId, ann.message);
    }
  }

  Future<void> completeOnboarding(StudyTrack track) async {
    _progress = _progress.copyWith(
      onboardingComplete: true,
      activeTrack: track,
    );
    sound.play(SfxType.powerSparkle);
    overlay.trigger(
      const MascotOverlayEvent(
        mascotId: MascotId.utsav,
        action: MascotOverlayAction.utsavSprintCelebrate,
        caption: "You're the best, Raveena! Let's ace ASCPi!",
      ),
    );
    setAnnouncement(
      MascotAnnouncement(
        mascotId: MascotId.utsav,
        expression: MascotExpression.proud,
        pose: MascotPose.victory,
        message: "You've got this, Raveena! Let's ace ${track.shortBadge}!",
        moveBadge: 'Head Coach',
        showConfetti: true,
      ),
      speak: true,
    );
    await _persist();
  }

  Future<void> setTrack(StudyTrack track) async {
    _progress = _progress.copyWith(activeTrack: track);
    setAnnouncement(
      MascotAnnouncement(
        mascotId: MascotId.ram,
        expression: MascotExpression.happy,
        pose: MascotPose.encouraging,
        message: 'Switched study path to ${track.title}. Let us focus with precision!',
        moveBadge: 'Strategy Mentor',
      ),
    );
    await _persist();
  }

  Future<void> recordFlashcardStudied() async {
    _advanceQuests(type: 'flashcards', delta: 1);
    await _persist();
    notifyListeners();
  }

  /// Records a single quiz answer, returns XP earned + sister/fever trigger info.
  Future<({int xpEarned, MascotId? hypedSister, bool newCrown, CrownTier tier})>
      recordAnswer({
    required Question question,
    required bool isCorrect,
    required int elapsedSeconds,
    bool comboChargeActive = false,
    bool heartMendProtected = false,
  }) async {
    final catId = question.categoryId;
    final currentCat =
        _progress.categories[catId] ?? CategoryProgress.initial(catId);
    final oldCrown = currentCat.crownTier;
    final now = DateTime.now().toUtc();

    int xpEarned = 0;
    MascotId? hypedSister;

    if (isCorrect) {
      _sessionCombo += 1;
      await sound.playCorrectForCombo(_sessionCombo);

      final speedBonus = elapsedSeconds <= 15 ? 5 : 0;
      final mult = comboChargeActive ? 2.0 : comboMultiplier;
      xpEarned = ((question.baseXp + speedBonus) * mult).round();

      if (_sessionCombo == 3 || _sessionCombo == 5 || (_sessionCombo > 5 && _sessionCombo % 3 == 0)) {
        hypedSister = nextSister();
        await sound.play(SfxType.comboFlourish);
        overlay.trigger(
          MascotOverlayEvent(
            mascotId: hypedSister,
            action: MascotOverlayAction.sisterStarDance,
            caption: _sessionCombo >= 5
                ? "Five in a row! Let's go!"
                : "Three in a row! You're crushing this!",
          ),
        );
        if (_sessionCombo >= 5) {
          _unlockBadge('fever_master');
        }
      }

      final masteryBoost = _progress.hasGoldenCrownBoost ? 2 : 1;
      final masteryDelta = (6 + question.difficulty * 2) * masteryBoost;
      final updatedSub = Map<String, int>.from(currentCat.subtopicMastery);
      updatedSub[question.subtopic] =
          ((updatedSub[question.subtopic] ?? 20) + masteryDelta).clamp(0, 100);

      final updatedCat = currentCat.copyWith(
        masteryScore: (currentCat.masteryScore + masteryDelta).clamp(0, 100),
        questionsAnswered: currentCat.questionsAnswered + 1,
        questionsCorrect: currentCat.questionsCorrect + 1,
        lastReviewedAt: now,
        updatedAt: now,
        subtopicMastery: updatedSub,
      );

      final cats = Map<String, CategoryProgress>.from(_progress.categories);
      cats[catId] = updatedCat;

      _progress = _progress.copyWith(
        xp: _progress.xp + xpEarned,
        categories: cats,
      );
      _advanceQuests(type: 'questions', delta: 1);
      _advanceQuests(type: 'combo', setAtLeast: _sessionCombo);

      final newCrown = updatedCat.crownTier.index > oldCrown.index;
      if (newCrown) {
        if (updatedCat.crownTier == CrownTier.gold ||
            updatedCat.crownTier == CrownTier.royal) {
          _unlockBadge('crown_collector');
        }
        await sound.play(SfxType.powerSparkle);
        overlay.trigger(
          MascotOverlayEvent(
            mascotId: MascotId.labPrincess,
            action: MascotOverlayAction.labPrincessCrownDrop,
            caption: '${updatedCat.crownTier.label} unlocked!',
          ),
        );
        _progress = _progress.copyWith(
          goldenCrownBoostUntil:
              DateTime.now().toUtc().add(const Duration(minutes: 15)),
        );
      }

      await _persist();
      notifyListeners();
      return (
        xpEarned: xpEarned,
        hypedSister: hypedSister,
        newCrown: newCrown,
        tier: updatedCat.crownTier,
      );
    } else {
      _sessionCombo = 0;
      await sound.play(SfxType.wrongBoop);

      final updatedCat = currentCat.copyWith(
        masteryScore: (currentCat.masteryScore - 2).clamp(0, 100),
        questionsAnswered: currentCat.questionsAnswered + 1,
        lastReviewedAt: now,
        updatedAt: now,
      );
      final cats = Map<String, CategoryProgress>.from(_progress.categories);
      cats[catId] = updatedCat;

      _progress = _progress.copyWith(
        hearts: heartMendProtected ? _progress.hearts : _progress.hearts - 1,
        lastHeartUpdate: now,
        categories: cats,
      );
      await _persist();
      notifyListeners();
      return (
        xpEarned: 0,
        hypedSister: null,
        newCrown: false,
        tier: updatedCat.crownTier,
      );
    }
  }

  /// Called at lesson completion: Kale fetches bonus XP or a Power-Up Charge!
  Future<({int kaleBonusXp, bool kaleCharge})> completeLesson(
    String categoryId, {
    bool isBossBattle = false,
    bool isHeartRefillDrill = false,
  }) async {
    final rng = Random();
    final kaleBonusXp = 10 + rng.nextInt(16); // +10 to +25 XP
    final kaleCharge = rng.nextBool();
    final now = DateTime.now().toUtc();

    final curCat =
        _progress.categories[categoryId] ?? CategoryProgress.initial(categoryId);
    final updatedCat = curCat.copyWith(
      lessonsCompleted: curCat.lessonsCompleted + 1,
      masteryScore: isBossBattle
          ? (curCat.masteryScore + 18).clamp(0, 100)
          : curCat.masteryScore,
      lastReviewedAt: now,
      updatedAt: now,
    );
    final cats = Map<String, CategoryProgress>.from(_progress.categories);
    cats[categoryId] = updatedCat;

    _progress = _progress.copyWith(
      xp: _progress.xp + kaleBonusXp,
      powerUpCharges: _progress.powerUpCharges + (kaleCharge ? 1 : 0),
      hearts: isHeartRefillDrill ? 5 : _progress.hearts,
      bossesDefeated:
          isBossBattle ? _progress.bossesDefeated + 1 : _progress.bossesDefeated,
      categories: cats,
    );
    if (isBossBattle) {
      _unlockBadge('amnesia_slayer');
      await sound.play(SfxType.bossVictory);
      overlay.trigger(
        const MascotOverlayEvent(
          mascotId: MascotId.utsav,
          action: MascotOverlayAction.utsavSprintCelebrate,
          caption: 'You nailed that revision, Raveena!',
        ),
      );
    } else {
      await sound.play(SfxType.powerDogBark);
      overlay.trigger(
        MascotOverlayEvent(
          mascotId: MascotId.kale,
          action: MascotOverlayAction.kaleZoomies,
          caption: '+$kaleBonusXp Bonus XP!',
        ),
      );
    }
    _advanceQuests(type: 'lesson', delta: 1);

    setAnnouncement(
      MascotAnnouncement(
        mascotId: isBossBattle ? MascotId.utsav : MascotId.kale,
        expression: MascotExpression.hyped,
        pose: MascotPose.signatureMove,
        message: isBossBattle
            ? 'You nailed that revision, Raveena! So proud of you!'
            : '+$kaleBonusXp Bonus XP${kaleCharge ? " & +1 Power Charge!" : "!"}',
        moveBadge: isBossBattle ? 'Revision Complete' : 'Bonus Treat',
        showConfetti: true,
      ),
      speak: isBossBattle,
    );

    await _persist();
    notifyListeners();
    return (kaleBonusXp: kaleBonusXp, kaleCharge: kaleCharge);
  }

  /// Utsav's once-per-day Second Wind power: restore 2 hearts OR gain 1 Streak Freeze.
  Future<bool> activateUtsavSecondWind({required bool chooseHearts}) async {
    if (!_progress.canUseSecondWindToday) return false;
    final today = UserProgress.todayKey();
    _progress = _progress.copyWith(
      lastSecondWindDate: today,
      hearts: chooseHearts ? (_progress.hearts + 2).clamp(0, 5) : _progress.hearts,
      streakFreezes: chooseHearts
          ? _progress.streakFreezes
          : (_progress.streakFreezes + 1).clamp(0, 2),
    );
    await sound.play(SfxType.powerSparkle);
    setAnnouncement(
      MascotAnnouncement(
        mascotId: MascotId.utsav,
        expression: MascotExpression.proud,
        pose: MascotPose.signatureMove,
        message: chooseHearts
            ? '+2 Hearts restored—keep going, Raveena!'
            : '+1 Streak Freeze added so your streak stays safe!',
        moveBadge: 'Second Wind',
        showConfetti: true,
      ),
      speak: true,
    );
    await _persist();
    return true;
  }

  /// Lab Princess Golden Crown Boost: doubles mastery gain for 15 minutes.
  Future<void> activateGoldenCrownBoost() async {
    _progress = _progress.copyWith(
      goldenCrownBoostUntil:
          DateTime.now().toUtc().add(const Duration(minutes: 15)),
    );
    await sound.play(SfxType.powerSparkle);
    setAnnouncement(
      const MascotAnnouncement(
        mascotId: MascotId.labPrincess,
        expression: MascotExpression.proud,
        pose: MascotPose.signatureMove,
        message: 'Double mastery active for the next 15 minutes!',
        moveBadge: '2x Mastery Boost',
        showConfetti: true,
      ),
    );
    await _persist();
  }

  /// Claims the Daily Quest Treasure Chest once all 3 daily quests are complete.
  Future<bool> claimDailyTreasureChest() async {
    if (!_progress.allDailyQuestsDone || _progress.dailyChestClaimed) {
      return false;
    }
    _progress = _progress.copyWith(
      dailyChestClaimed: true,
      xp: _progress.xp + 75,
      powerUpCharges: _progress.powerUpCharges + 2,
      goldenCrownBoostUntil:
          DateTime.now().toUtc().add(const Duration(minutes: 15)),
    );
    _unlockBadge('chest_hunter');
    await sound.play(SfxType.chestUnlock);
    setAnnouncement(
      const MascotAnnouncement(
        mascotId: MascotId.labPrincess,
        expression: MascotExpression.hyped,
        pose: MascotPose.victory,
        message:
            'Treasure Chest unlocked! +75 Bonus XP, +2 Power-Up Charges & 15-min Golden Crown Boost!',
        moveBadge: 'Royal Treasure Chest',
        showConfetti: true,
      ),
      speak: true,
    );
    await _persist();
    return true;
  }

  Future<void> recordMockExamFinished({
    required int correctCount,
    required int totalCount,
  }) async {
    final xpGain = correctCount * 12;
    _progress = _progress.copyWith(
      xp: _progress.xp + xpGain,
      mockExamsCompleted: _progress.mockExamsCompleted + 1,
    );
    _unlockBadge('mock_challenger');
    await sound.play(SfxType.chestUnlock);
    await _persist();
    notifyListeners();
  }

  /// Finds the weakest category for Gopi's Radar Squawk power.
  CategoryInfo weakestCategoryForActiveTrack() {
    if (!_progress.activeTrack.isFullTrack &&
        _progress.activeTrack.focusCategoryId != null) {
      return categoryById(_progress.activeTrack.focusCategoryId!);
    }
    CategoryInfo weakest = kAscpiCategories.first;
    int lowest = 999;
    for (final cat in kAscpiCategories) {
      final score = _progress.categories[cat.id]?.masteryScore ?? 0;
      if (score < lowest) {
        lowest = score;
        weakest = cat;
      }
    }
    return weakest;
  }

  /// Simulates 4 days of inactivity on a category so Raveena/Utsav can immediately
  /// preview Lord Amnesia's Memory Decay Snap & 5-question Revision Battle!
  Future<void> simulateAmnesiaAttack(String categoryId) async {
    final cur =
        _progress.categories[categoryId] ?? CategoryProgress.initial(categoryId);
    final oldDate = DateTime.now().toUtc().subtract(const Duration(days: 4));
    final cats = Map<String, CategoryProgress>.from(_progress.categories);
    cats[categoryId] = cur.copyWith(
      masteryScore: cur.masteryScore == 0 ? 45 : cur.masteryScore,
      questionsAnswered: cur.questionsAnswered == 0 ? 5 : cur.questionsAnswered,
      lastReviewedAt: oldDate,
    );
    _progress = _progress.copyWith(categories: cats);
    await sound.play(SfxType.bossRumble);
    overlay.trigger(
      MascotOverlayEvent(
        mascotId: MascotId.lordAmnesia,
        action: MascotOverlayAction.lordAmnesiaMist,
        caption: 'Your ${categoryById(categoryId).name} is fading... prove you remember it!',
      ),
    );
    final catName = categoryById(categoryId).name;
    setAnnouncement(
      MascotAnnouncement(
        mascotId: MascotId.lordAmnesia,
        expression: MascotExpression.dramatic,
        pose: MascotPose.signatureMove,
        message: 'Your $catName is fading... prove you still remember it!',
        moveBadge: 'Revision Challenge',
      ),
      speak: true,
    );
    await _persist();
  }

  Future<void> toggleSfx(bool enabled) async {
    sound.sfxEnabled = enabled;
    _progress = _progress.copyWith(sfxEnabled: enabled);
    await _persist();
    notifyListeners();
  }

  Future<void> toggleHaptics(bool enabled) async {
    sound.hapticsEnabled = enabled;
    _progress = _progress.copyWith(hapticsEnabled: enabled);
    await _persist();
    notifyListeners();
  }

  Future<void> toggleVoice(bool enabled) async {
    voice.voiceEnabled = enabled;
    if (!enabled) await voice.stop();
    _progress = _progress.copyWith(voiceEnabled: enabled);
    await _persist();
    notifyListeners();
  }

  Future<bool> downloadVoiceTutorModel() async {
    final ok = await voice.downloadVoiceTutor();
    if (!ok) {
      _progress = _progress.copyWith(voiceModelDownloaded: false);
      await _persist();
      notifyListeners();
      return false;
    }
    // Permanently lock verified Kokoro v1.0 speakerId + speed across all 12 mascots
    // against runtime numSpeakers so Raveena needs zero manual setup!
    final autoTagged = <String, MascotVoiceOverride>{
      for (final m in MascotId.values)
        m.folderName: MascotVoiceOverride(
          speakerId: kMascotVoiceProfiles[m]!.resolveSpeakerId(voice.numSpeakers),
          speed: kMascotVoiceProfiles[m]!.speed,
        ),
    };
    _progress = _progress.copyWith(
      voiceModelDownloaded: true,
      voiceOverrides: autoTagged,
    );
    voice.hydrateState(
      downloaded: true,
      overrides: autoTagged,
    );
    await _persist();
    notifyListeners();
    return true;
  }

  Future<void> deleteAndRedownloadVoiceModel({bool redownload = false}) async {
    await voice.deleteVoiceModel();
    _progress = _progress.copyWith(voiceModelDownloaded: false);
    await _persist();
    notifyListeners();
    if (redownload) {
      await downloadVoiceTutorModel();
    }
  }

  Future<void> updateMascotVoiceOverride(
    MascotId id, {
    int? speakerId,
    double? speed,
  }) async {
    final next = Map<String, MascotVoiceOverride>.from(_progress.voiceOverrides);
    final prev = next[id.folderName];
    next[id.folderName] = MascotVoiceOverride(
      speakerId: speakerId ?? prev?.speakerId,
      speed: speed ?? prev?.speed,
    );
    _progress = _progress.copyWith(voiceOverrides: next);
    voice.hydrateState(
      downloaded: _progress.voiceModelDownloaded,
      overrides: next,
    );
    await _persist();
    notifyListeners();
  }

  Future<void> resetMascotVoiceOverride(MascotId id) async {
    final next = Map<String, MascotVoiceOverride>.from(_progress.voiceOverrides)
      ..remove(id.folderName);
    _progress = _progress.copyWith(voiceOverrides: next);
    voice.hydrateState(
      downloaded: _progress.voiceModelDownloaded,
      overrides: next,
    );
    await _persist();
    notifyListeners();
  }

  Future<void> saveReaderBookmark(ReaderBookmark bookmark) async {
    final next = Map<String, ReaderBookmark>.from(_progress.readerBookmarks);
    next[bookmark.docId] = bookmark;
    _progress = _progress.copyWith(
      readerBookmarks: next,
      lastReaderDocId: bookmark.docId,
    );
    await _persist();
    notifyListeners();
  }

  Future<void> triggerManualSync() async {
    if (kIsWeb) return;
    _progress = await sync.triggerSilentSync(_progress);
    await _persist();
    notifyListeners();
  }

  Future<void> importProgressJson(String rawJson) async {
    _progress = sync.importAndMergeJson(_progress, rawJson);
    await _persist();
    notifyListeners();
  }

  void resetSessionCombo() {
    _sessionCombo = 0;
  }

  void _advanceQuests({required String type, int delta = 0, int? setAtLeast}) {
    final nextQuests = _progress.dailyQuests.map((q) {
      if (q.type != type) return q;
      if (setAtLeast != null) {
        return q.copyWith(progress: max(q.progress, setAtLeast));
      }
      return q.copyWith(progress: q.progress + delta);
    }).toList();
    _progress = _progress.copyWith(dailyQuests: nextQuests);
  }

  void _unlockBadge(String badgeId) {
    if (_progress.unlockedBadges.contains(badgeId)) return;
    _progress = _progress.copyWith(
      unlockedBadges: [..._progress.unlockedBadges, badgeId],
    );
  }
}
