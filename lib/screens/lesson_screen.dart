import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ascpi_quest/models/category_info.dart';
import 'package:ascpi_quest/models/mascot.dart';
import 'package:ascpi_quest/models/question.dart';
import 'package:ascpi_quest/models/user_progress.dart';
import 'package:ascpi_quest/services/sound_service.dart';
import 'package:ascpi_quest/state/app_state.dart';
import 'package:ascpi_quest/theme/app_theme.dart';
import 'package:ascpi_quest/widgets/fullscreen_mascot_overlay.dart';
import 'package:ascpi_quest/widgets/mascot_widgets.dart';

enum LessonMode {
  standard, // Flash-Teach cards -> Adaptive quiz
  bossBattle, // 5-question Lord Amnesia Revision Battle with HP bar
  rapidDrill, // 3-question Quick Heart Refill or Gopi Radar Squawk
}

class LessonScreen extends StatefulWidget {
  final AppState appState;
  final String categoryId;
  final LessonMode mode;
  final String? titleOverride;
  final String? subtopicFilter;

  const LessonScreen({
    super.key,
    required this.appState,
    required this.categoryId,
    this.mode = LessonMode.standard,
    this.titleOverride,
    this.subtopicFilter,
  });

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen>
    with SingleTickerProviderStateMixin {
  late final CategoryInfo _category;
  late final List<Flashcard> _flashcards;
  late final List<Question> _pool;
  final Set<String> _answeredIds = {};
  final List<bool> _rollingResults = [];

  // Phases: 0 = Flash-Teach, 1 = Active Quiz, 2 = Victory Outro
  int _phase = 0;
  int _cardIndex = 0;
  bool _cardFlipped = false;

  // Quiz state
  Question? _currentQuestion;
  int _questionNum = 0;
  late int _totalTarget;
  int _correctCount = 0;
  int _earnedSessionXp = 0;
  int? _selectedOption;
  bool _answered = false;
  bool _lastWasCorrect = false;
  DateTime _questionStart = DateTime.now();

  // Boss Battle state (5-segment HP bar)
  int _bossHp = 5;
  bool _bossRetreating = false;

  // In-quiz character power-ups
  int _ramUsesLeft = 1;
  int _shantiUsesLeft = 1;
  int _microWebUsesLeft = 2;
  int _pocketBotUsesLeft = 1;

  bool _pearlRevealed = false;
  bool _heartMendActive = false;
  bool _keywordsHighlighted = false;
  Set<int> _eliminatedOptions = {};
  bool _comboChargeNext = false;

  // Active reaction banner
  MascotId _bannerMascot = MascotId.ram;
  MascotExpression _bannerExpr = MascotExpression.happy;
  MascotPose _bannerPose = MascotPose.encouraging;
  String _bannerText = '';
  bool _bannerConfetti = false;

  // Outro reward
  int _kaleBonusXp = 0;
  bool _kaleExtraCharge = false;
  CrownTier? _upgradedCrown;

  late final AnimationController _shakeCtrl;
  Timer? _thinkingPeekTimer;

  @override
  void initState() {
    super.initState();
    _category = categoryById(widget.categoryId);
    final allCatCards =
        widget.appState.content.flashcardsForCategory(widget.categoryId);
    if (widget.subtopicFilter != null) {
      final matching = allCatCards
          .where((c) => c.subtopic == widget.subtopicFilter)
          .toList();
      final others = allCatCards
          .where((c) => c.subtopic != widget.subtopicFilter)
          .toList()
        ..shuffle(Random());
      _flashcards = [...matching, ...others].take(3).toList();
    } else {
      final shuffled = List<Flashcard>.from(allCatCards)..shuffle(Random());
      _flashcards = shuffled.take(3).toList();
    }

    var rawPool = widget.appState.content.questionsForCategory(widget.categoryId);
    if (widget.subtopicFilter != null) {
      final filtered =
          rawPool.where((q) => q.subtopic == widget.subtopicFilter).toList();
      if (filtered.isNotEmpty) {
        // Put matching subtopic first, pad with rest of category so lesson feels rich
        final rest =
            rawPool.where((q) => q.subtopic != widget.subtopicFilter).toList();
        rawPool = [...filtered, ...rest];
      }
    }
    _pool = rawPool;

    if (widget.mode == LessonMode.rapidDrill) {
      _totalTarget = min(3, _pool.length);
      _phase = 1; // Jump straight into rapid drill
      _bannerMascot = MascotId.gopi;
      _bannerExpr = MascotExpression.hyped;
      _bannerPose = MascotPose.signatureMove;
      _bannerText = '${_category.name} is due—3 quick questions!';
    } else if (widget.mode == LessonMode.bossBattle) {
      _totalTarget = min(5, _pool.length);
      _bossHp = _totalTarget;
      _phase = 1; // Boss battle starts directly with Lord Amnesia entrance!
      _bannerMascot = MascotId.lordAmnesia;
      _bannerExpr = MascotExpression.dramatic;
      _bannerPose = MascotPose.signatureMove;
      _bannerText =
          'Your ${_category.name} is fading... prove you remember it!';
      widget.appState.sound.play(SfxType.bossRumble);
      widget.appState.voice.speak(MascotId.lordAmnesia, _bannerText);
    } else {
      _totalTarget = min(5, _pool.length);
      _phase = _flashcards.isNotEmpty ? 0 : 1;
      _bannerMascot = MascotId.ram;
      _bannerExpr = MascotExpression.happy;
      _bannerPose = MascotPose.encouraging;
      _bannerText =
          'Review these ${_flashcards.length} quick pearls first, Raveena.';
    }

    _shakeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );

    if (_phase == 1) {
      _loadNextAdaptiveQuestion();
    }
  }

  @override
  void dispose() {
    _thinkingPeekTimer?.cancel();
    widget.appState.voice.stop();
    _shakeCtrl.dispose();
    super.dispose();
  }

  double get _rollingAccuracy {
    if (_rollingResults.isEmpty) return 0.55; // Start at Level 2 or 1-2
    final window = _rollingResults.length > 4
        ? _rollingResults.sublist(_rollingResults.length - 4)
        : _rollingResults;
    final hits = window.where((e) => e).length;
    return hits / window.length;
  }

  void _loadNextAdaptiveQuestion() {
    if (_questionNum >= _totalTarget) {
      _finishLesson();
      return;
    }
    final next = _questionNum == 0 && widget.subtopicFilter != null
        ? _pool.firstWhere(
            (q) => !_answeredIds.contains(q.id),
            orElse: () => _pool.first,
          )
        : widget.appState.content.pickAdaptiveNext(
            pool: _pool,
            answeredIds: _answeredIds,
            rollingAccuracy: _rollingAccuracy,
          );
    if (next == null) {
      _finishLesson();
      return;
    }

    setState(() {
      _currentQuestion = next;
      _selectedOption = null;
      _answered = false;
      _lastWasCorrect = false;
      _pearlRevealed = false;
      _keywordsHighlighted = false;
      _eliminatedOptions = {};
      _bannerConfetti = false;
      _questionStart = DateTime.now();

      if (next.difficulty == 3 && widget.mode != LessonMode.bossBattle) {
        _bannerMascot = MascotId.ram;
        _bannerExpr = MascotExpression.thinking;
        _bannerPose = MascotPose.thinking;
        _bannerText = 'Steady pace—spot the key clinical clue first.';
      }
    });

    // Gentle edge peek if Raveena pauses 20s thinking on a question
    _thinkingPeekTimer?.cancel();
    _thinkingPeekTimer = Timer(const Duration(seconds: 20), () {
      if (!mounted || _answered) return;
      widget.appState.overlay.trigger(
        const MascotOverlayEvent(
          mascotId: MascotId.ram,
          action: MascotOverlayAction.edgePeekLeft,
          caption: 'Steady pace. You know this.',
        ),
      );
    });
  }

  Future<void> _submitAnswer(int idx) async {
    if (_answered || _currentQuestion == null) return;
    final q = _currentQuestion!;
    final isCorrect = idx == q.correctIndex;
    final elapsed = DateTime.now().difference(_questionStart).inSeconds;

    // Check Shanti Maya's Heart Mend protection on wrong answer!
    if (!isCorrect && _heartMendActive) {
      setState(() {
        _heartMendActive = false;
        _eliminatedOptions = {..._eliminatedOptions, idx};
        _bannerMascot = MascotId.shantiMaya;
        _bannerExpr = MascotExpression.happy;
        _bannerPose = MascotPose.signatureMove;
        _bannerText = 'Take a breath—try that one again!';
      });
      await widget.appState.sound.play(SfxType.powerHarp);
      await widget.appState.voice.speak(
        MascotId.shantiMaya,
        'Take a breath—try that one again.',
      );
      return;
    }

    final result = await widget.appState.recordAnswer(
      question: q,
      isCorrect: isCorrect,
      elapsedSeconds: elapsed,
      comboChargeActive: _comboChargeNext,
    );

    _answeredIds.add(q.id);
    _rollingResults.add(isCorrect);
    _comboChargeNext = false;

    setState(() {
      _selectedOption = idx;
      _answered = true;
      _lastWasCorrect = isCorrect;
      _questionNum += 1;

      if (isCorrect) {
        _correctCount += 1;
        _earnedSessionXp += result.xpEarned;
        if (result.newCrown) {
          _upgradedCrown = result.tier;
        }
        if (widget.mode == LessonMode.bossBattle) {
          _bossHp = max(0, _bossHp - 1);
          _shakeCtrl.forward(from: 0);
          widget.appState.sound.play(SfxType.bossZap);
          if (_bossHp == 0) {
            _bossRetreating = true;
            _bannerMascot = MascotId.lordAmnesia;
            _bannerExpr = MascotExpression.worried;
            _bannerPose = MascotPose.signatureMove;
            _bannerText = 'Wait—you actually remembered all of that?!';
            _bannerConfetti = true;
          } else {
            _bannerMascot = result.hypedSister ?? MascotId.utsav;
            _bannerExpr = MascotExpression.hyped;
            _bannerPose = MascotPose.signatureMove;
            _bannerText = 'You nailed that! Only $_bossHp left! (+${result.xpEarned} XP)';
            _bannerConfetti = true;
          }
        } else if (result.hypedSister != null) {
          final sis = kMascots[result.hypedSister!]!;
          _comboChargeNext = true;
          _bannerMascot = result.hypedSister!;
          _bannerExpr = MascotExpression.hyped;
          _bannerPose = MascotPose.signatureMove;
          _bannerText = '${sis.lines.first} (+${result.xpEarned} XP)';
          _bannerConfetti = true;
        } else if (result.newCrown) {
          _bannerMascot = MascotId.labPrincess;
          _bannerExpr = MascotExpression.proud;
          _bannerPose = MascotPose.signatureMove;
          _bannerText = '${result.tier.label} unlocked—well earned!';
          _bannerConfetti = true;
        } else {
          _bannerMascot = MascotId.utsav;
          _bannerExpr = MascotExpression.proud;
          _bannerPose = MascotPose.cheering;
          _bannerText = 'You nailed that, Raveena! (+${result.xpEarned} XP)';
          _bannerConfetti = widget.appState.isGoldenFever;
        }
      } else {
        _shakeCtrl.forward(from: 0);
        _bannerMascot = MascotId.shantiMaya;
        _bannerExpr = MascotExpression.worried;
        _bannerPose = MascotPose.encouraging;
        _bannerText = 'Take a breath—review the rationale, you will get the next one!';
      }
    });
    widget.appState.voice.speak(_bannerMascot, _bannerText);
  }

  Future<void> _finishLesson() async {
    final reward = await widget.appState.completeLesson(
      widget.categoryId,
      isBossBattle: widget.mode == LessonMode.bossBattle && _bossHp == 0,
      isHeartRefillDrill:
          widget.mode == LessonMode.rapidDrill && widget.titleOverride?.contains('Heart') == true,
    );
    setState(() {
      _kaleBonusXp = reward.kaleBonusXp;
      _kaleExtraCharge = reward.kaleCharge;
      _phase = 2;
    });
  }

  // ---- Power-Up Handlers ----
  Future<void> _useRamPearl() async {
    if (_ramUsesLeft <= 0 || _answered || _pearlRevealed) return;
    await widget.appState.sound.play(SfxType.powerHarp);
    setState(() {
      _ramUsesLeft -= 1;
      _pearlRevealed = true;
      _bannerMascot = MascotId.ram;
      _bannerExpr = MascotExpression.wink;
      _bannerPose = MascotPose.signatureMove;
      _bannerText = _currentQuestion!.clinicalPearl;
    });
    widget.appState.overlay.trigger(
      const MascotOverlayEvent(
        mascotId: MascotId.ram,
        action: MascotOverlayAction.edgePeekLeft,
        caption: 'Look closely at this pearl.',
      ),
    );
    await widget.appState.voice.speak(MascotId.ram, _currentQuestion!.clinicalPearl);
  }

  Future<void> _useShantiHeartMend() async {
    if (_shantiUsesLeft <= 0 || _answered || _heartMendActive) return;
    await widget.appState.sound.play(SfxType.powerHarp);
    setState(() {
      _shantiUsesLeft -= 1;
      _heartMendActive = true;
      _bannerMascot = MascotId.shantiMaya;
      _bannerExpr = MascotExpression.happy;
      _bannerPose = MascotPose.signatureMove;
      _bannerText = 'Your heart is safe—take your time on this one, beta.';
    });
    widget.appState.overlay.trigger(
      const MascotOverlayEvent(
        mascotId: MascotId.shantiMaya,
        action: MascotOverlayAction.shantiWarmGlide,
        caption: 'Your heart is safe, beta.',
      ),
    );
    await widget.appState.voice.speak(MascotId.shantiMaya, _bannerText);
  }

  Future<void> _useMicroWebHint() async {
    if (_microWebUsesLeft <= 0 || _answered || _keywordsHighlighted) return;
    await widget.appState.sound.play(SfxType.powerWebThwip);
    setState(() {
      _microWebUsesLeft -= 1;
      _keywordsHighlighted = true;
      _bannerMascot = MascotId.microWeb;
      _bannerExpr = MascotExpression.hyped;
      _bannerPose = MascotPose.signatureMove;
      _bannerText = 'Key diagnostic clues are highlighted!';
    });
    widget.appState.overlay.trigger(
      const MascotOverlayEvent(
        mascotId: MascotId.microWeb,
        action: MascotOverlayAction.microWebSwing,
        caption: 'Check the highlighted clues!',
      ),
    );
    await widget.appState.voice.speak(MascotId.microWeb, _bannerText);
  }

  Future<void> _usePocketBot5050() async {
    if (_pocketBotUsesLeft <= 0 || _answered || _currentQuestion == null) return;
    final q = _currentQuestion!;
    final wrongIndices = <int>[];
    for (int i = 0; i < q.options.length; i++) {
      if (i != q.correctIndex && !_eliminatedOptions.contains(i)) {
        wrongIndices.add(i);
      }
    }
    wrongIndices.shuffle(Random());
    final toRemove = wrongIndices.take(2).toSet();
    await widget.appState.sound.play(SfxType.powerGadgetPop);
    setState(() {
      _pocketBotUsesLeft -= 1;
      _eliminatedOptions = {..._eliminatedOptions, ...toRemove};
      _bannerMascot = MascotId.pocketBot;
      _bannerExpr = MascotExpression.happy;
      _bannerPose = MascotPose.signatureMove;
      _bannerText = 'Two distractors cleared—down to two choices!';
    });
    widget.appState.overlay.trigger(
      const MascotOverlayEvent(
        mascotId: MascotId.pocketBot,
        action: MascotOverlayAction.pocketBotPop,
        caption: 'Down to two choices!',
      ),
    );
    await widget.appState.voice.speak(MascotId.pocketBot, _bannerText);
  }

  @override
  Widget build(BuildContext context) {
    final isBoss = widget.mode == LessonMode.bossBattle;
    return Scaffold(
      backgroundColor: isBoss ? const Color(0xFFF6F0FF) : AppColors.bg,
      appBar: AppBar(
        backgroundColor: isBoss ? AppColors.bossPurpleDark : Colors.white,
        foregroundColor: isBoss ? Colors.white : AppColors.inkDark,
        elevation: 0,
        title: Text(
          widget.titleOverride ??
              (isBoss
                  ? 'Boss Battle · ${_category.name}'
                  : '${_category.name} Quest'),
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Row(
              children: [
                const Icon(Icons.favorite_rounded,
                    color: AppColors.heartRed, size: 20),
                const SizedBox(width: 4),
                Text(
                  '${widget.appState.progress.hearts}',
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
              ],
            ),
          ),
        ],
      ),
      body: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.digit1): () {
            if (_phase == 1 && !_answered && !_eliminatedOptions.contains(0)) {
              _submitAnswer(0);
            }
          },
          const SingleActivator(LogicalKeyboardKey.digit2): () {
            if (_phase == 1 && !_answered && !_eliminatedOptions.contains(1)) {
              _submitAnswer(1);
            }
          },
          const SingleActivator(LogicalKeyboardKey.digit3): () {
            if (_phase == 1 && !_answered && !_eliminatedOptions.contains(2)) {
              _submitAnswer(2);
            }
          },
          const SingleActivator(LogicalKeyboardKey.digit4): () {
            if (_phase == 1 && !_answered && !_eliminatedOptions.contains(3)) {
              _submitAnswer(3);
            }
          },
          const SingleActivator(LogicalKeyboardKey.enter): () {
            if (_phase == 1 && _answered) {
              _loadNextAdaptiveQuestion();
            } else if (_phase == 0) {
              widget.appState.recordFlashcardStudied();
              if (_cardIndex + 1 < _flashcards.length) {
                setState(() {
                  _cardIndex += 1;
                  _cardFlipped = false;
                });
              } else {
                setState(() => _phase = 1);
                _loadNextAdaptiveQuestion();
              }
            }
          },
          const SingleActivator(LogicalKeyboardKey.escape): () =>
              widget.appState.overlay.clear(),
        },
        child: Focus(
          autofocus: true,
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 740),
                child: _phase == 0
                    ? _buildFlashTeachPhase()
                    : _phase == 1
                        ? _buildQuizPhase()
                        : _buildVictoryOutro(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------- PHASE 1: FLASH-TEACH CARDS ----------
  Widget _buildFlashTeachPhase() {
    final fc = _flashcards[_cardIndex];
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          // Progress indicator
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: (_cardIndex + 1) / _flashcards.length,
                    minHeight: 10,
                    backgroundColor: const Color(0xFFE2E8F0),
                    color: _category.color,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'Card ${_cardIndex + 1}/${_flashcards.length}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: () {
                  setState(() => _phase = 1);
                  _loadNextAdaptiveQuestion();
                },
                child: const Text('Skip to Quiz'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              MascotFaceBadge(
                mascotId: MascotId.ram,
                expression: MascotExpression.happy,
                size: 46,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.borderSoft),
                  ),
                  child: const Text(
                    'Flash-Teach Warmup! Tap the card to flip and absorb the high-yield clinical takeaway before testing.',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Expanded(
            child: GestureDetector(
              onTap: () {
                setState(() => _cardFlipped = !_cardFlipped);
                widget.appState.sound.play(SfxType.powerSparkle);
                if (_cardFlipped) {
                  widget.appState.recordFlashcardStudied();
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 280),
                width: double.infinity,
                padding: const EdgeInsets.all(26),
                decoration: BoxDecoration(
                  color: _cardFlipped
                      ? _category.color.withValues(alpha: 0.08)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(
                    color: _cardFlipped ? _category.color : AppColors.borderSoft,
                    width: 2.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: _category.color.withValues(alpha: 0.12),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: _category.color.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _cardFlipped
                            ? 'HIGH-YIELD TAKEAWAY · ${fc.subtopic}'
                            : 'CONCEPT PROMPT · ${fc.subtopic}',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                          color: _category.color,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      _cardFlipped ? fc.back : fc.front,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: _cardFlipped ? 18 : 22,
                        fontWeight:
                            _cardFlipped ? FontWeight.w700 : FontWeight.w900,
                        height: 1.4,
                        color: AppColors.inkDark,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      _cardFlipped
                          ? 'Source: ${fc.sourceRef}'
                          : 'Tap anywhere on card to flip',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.inkMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: () => widget.appState.voice
                          .speakAsMascot(MascotId.ram, fc.audioScript),
                      icon: const Icon(Icons.volume_up_rounded),
                      label: const Text('Read Aloud'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              if (_cardIndex > 0)
                Expanded(
                  child: QuestButton(
                    label: 'Previous',
                    color: const Color(0xFF64748B),
                    onPressed: () => setState(() {
                      _cardIndex -= 1;
                      _cardFlipped = false;
                    }),
                  ),
                ),
              if (_cardIndex > 0) const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: QuestButton(
                  label: _cardIndex + 1 < _flashcards.length
                      ? 'Next Flash-Teach Card'
                      : 'Start Adaptive Quiz!',
                  icon: _cardIndex + 1 < _flashcards.length
                      ? Icons.arrow_forward_rounded
                      : Icons.play_arrow_rounded,
                  expanded: true,
                  onPressed: () {
                    widget.appState.recordFlashcardStudied();
                    if (_cardIndex + 1 < _flashcards.length) {
                      setState(() {
                        _cardIndex += 1;
                        _cardFlipped = false;
                      });
                    } else {
                      setState(() => _phase = 1);
                      _loadNextAdaptiveQuestion();
                    }
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---------- PHASE 2: QUIZ / BOSS BATTLE ----------
  Widget _buildQuizPhase() {
    final q = _currentQuestion;
    if (q == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final isBoss = widget.mode == LessonMode.bossBattle;
    final combo = widget.appState.sessionCombo;

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
            child: ShakeWidget(
              animation: _shakeCtrl,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Progress bar OR Lord Amnesia 5-Segment Boss HP Bar!
                  if (isBoss)
                    _buildBossHpBar()
                  else
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: LinearProgressIndicator(
                              value: (_questionNum + (_answered ? 0 : 0.2)) /
                                  max(1, _totalTarget),
                              minHeight: 11,
                              backgroundColor: const Color(0xFFE2E8F0),
                              color: combo >= 5
                                  ? AppColors.feverGold
                                  : _category.color,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Q${min(_questionNum + (_answered ? 0 : 1), _totalTarget)}/$_totalTarget',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  const SizedBox(height: 12),

                  // Mascot coach reaction strip
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: kMascots[_bannerMascot]!
                          .primaryColor
                          .withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: kMascots[_bannerMascot]!
                            .primaryColor
                            .withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      children: [
                        if (_bannerPose == MascotPose.signatureMove ||
                            _bannerConfetti)
                          MascotStage(
                            mascotId: _bannerMascot,
                            pose: _bannerPose,
                            height: 62,
                            showConfetti: _bannerConfetti,
                            showAura: false,
                          )
                        else
                          MascotFaceBadge(
                            mascotId: _bannerMascot,
                            expression: _bannerExpr,
                            size: 46,
                          ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    kMascots[_bannerMascot]!.displayName,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 13,
                                      color:
                                          kMascots[_bannerMascot]!.primaryColor,
                                    ),
                                  ),
                                  if (combo >= 3) ...[
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: combo >= 5
                                            ? AppColors.feverGold
                                            : AppColors.streakOrange,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        combo >= 5
                                            ? 'GOLDEN LAB FEVER · 2x XP!'
                                            : 'FOCUS STREAK · 1.5x XP!',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w900,
                                          fontSize: 10.5,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                _bannerText.isEmpty
                                    ? 'Choose the best clinical answer below!'
                                    : _bannerText,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Question Card wrapped in FeverBorderWrapper
                  FeverBorderWrapper(
                    combo: combo,
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(21),
                        border: Border.all(
                          color: AppColors.borderSoft,
                          width: 1.5,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              _MetaChip(
                                label: q.subtopic,
                                color: _category.color,
                              ),
                              _MetaChip(
                                label: 'Level ${q.difficulty} · ${q.baseXp} XP',
                                color: q.difficulty == 3
                                    ? AppColors.bossPurple
                                    : q.difficulty == 2
                                        ? AppColors.skyBlueDark
                                        : AppColors.primaryGreenDark,
                              ),
                              if (_heartMendActive)
                                const _MetaChip(
                                  label: '❤️ Heart Mend Shield ON',
                                  color: Color(0xFFE15282),
                                ),
                              if (_comboChargeNext)
                                const _MetaChip(
                                  label: '⚡ 2x Sister Combo Charge',
                                  color: AppColors.streakOrange,
                                ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          _buildHighlightedQuestionText(q),
                          if (q.imageAsset != null) ...[
                            const SizedBox(height: 12),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Image.asset(
                                q.imageAsset!,
                                height: 180,
                                fit: BoxFit.contain,
                              ),
                            ),
                          ],
                          if (_pearlRevealed) ...[
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFECFDF5),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: const Color(0xFF10B981),
                                ),
                              ),
                              child: Row(
                                children: [
                                  const MascotFaceBadge(
                                    mascotId: MascotId.ram,
                                    expression: MascotExpression.wink,
                                    size: 34,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Ram\'s Clinical Pearl: ${q.clinicalPearl}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF065F46),
                                        fontSize: 13.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),

                          // Options
                          ...List.generate(q.options.length, (i) {
                            final eliminated = _eliminatedOptions.contains(i);
                            final isSelected = _selectedOption == i;
                            final isCorrectOption = i == q.correctIndex;

                            Color borderColor = AppColors.borderSoft;
                            Color bgColor = Colors.white;
                            if (eliminated) {
                              bgColor = const Color(0xFFF1F5F9);
                              borderColor = const Color(0xFFE2E8F0);
                            } else if (_answered) {
                              if (isCorrectOption) {
                                bgColor = const Color(0xFFECFCCB);
                                borderColor = AppColors.primaryGreen;
                              } else if (isSelected && !isCorrectOption) {
                                bgColor = const Color(0xFFFEE2E2);
                                borderColor = AppColors.heartRed;
                              }
                            }

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: InkWell(
                                onTap: (_answered || eliminated)
                                    ? null
                                    : () => _submitAnswer(i),
                                borderRadius: BorderRadius.circular(16),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 220),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 14,
                                  ),
                                  decoration: BoxDecoration(
                                    color: bgColor,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: borderColor,
                                      width: (isSelected ||
                                              (_answered && isCorrectOption))
                                          ? 2.2
                                          : 1.5,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 14,
                                        backgroundColor: eliminated
                                            ? const Color(0xFFCBD5E1)
                                            : (_answered && isCorrectOption)
                                                ? AppColors.primaryGreen
                                                : const Color(0xFFE2E8F0),
                                        child: Text(
                                          String.fromCharCode(65 + i),
                                          style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13,
                                            color: (_answered && isCorrectOption)
                                                ? Colors.white
                                                : AppColors.inkDark,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          q.options[i],
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                            color: eliminated
                                                ? const Color(0xFF94A3B8)
                                                : AppColors.inkDark,
                                            decoration: eliminated
                                                ? TextDecoration.lineThrough
                                                : null,
                                          ),
                                        ),
                                      ),
                                      if (_answered && isCorrectOption)
                                        const Icon(
                                          Icons.check_circle_rounded,
                                          color: AppColors.primaryGreenDark,
                                        ),
                                      if (_answered &&
                                          isSelected &&
                                          !isCorrectOption)
                                        const Icon(
                                          Icons.cancel_rounded,
                                          color: AppColors.heartRed,
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }),

                          // Clinical explanation + verified sourceRef after answering
                          if (_answered) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: _lastWasCorrect
                                    ? const Color(0xFFF0FDF4)
                                    : const Color(0xFFFFF7ED),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: _lastWasCorrect
                                      ? AppColors.primaryGreen
                                      : AppColors.streakOrange,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          _lastWasCorrect
                                              ? 'Clinical Rationale'
                                              : 'Review & Lock It In',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w900,
                                            color: _lastWasCorrect
                                                ? AppColors.primaryGreenDark
                                                : const Color(0xFFC2410C),
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Read explanation aloud',
                                        icon: const Icon(
                                            Icons.volume_up_rounded,
                                            size: 20),
                                        onPressed: () => widget.appState.voice
                                            .speakAsMascot(
                                          MascotId.ram,
                                          q.explanation,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    q.explanation,
                                    style: const TextStyle(fontSize: 14),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Verified Source: ${q.sourceRef}',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.inkMuted,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        // Bottom Bar: In-Quiz Power-Ups OR Next Question CTA
        Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(
              top: BorderSide(color: AppColors.borderSoft, width: 1.5),
            ),
          ),
          child: _answered
              ? QuestButton(
                  label: _questionNum >= _totalTarget
                      ? (isBoss
                          ? 'Claim Boss Victory!'
                          : 'See Lesson Rewards!')
                      : 'Next Clinical Case',
                  icon: Icons.arrow_forward_rounded,
                  expanded: true,
                  color: _lastWasCorrect
                      ? AppColors.primaryGreen
                      : AppColors.skyBlue,
                  onPressed: _loadNextAdaptiveQuestion,
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _PowerUpButton(
                      mascotId: MascotId.ram,
                      label: 'Pearl',
                      usesLeft: _ramUsesLeft,
                      active: _pearlRevealed,
                      onTap: _useRamPearl,
                    ),
                    _PowerUpButton(
                      mascotId: MascotId.shantiMaya,
                      label: 'Mend',
                      usesLeft: _shantiUsesLeft,
                      active: _heartMendActive,
                      onTap: _useShantiHeartMend,
                    ),
                    _PowerUpButton(
                      mascotId: MascotId.microWeb,
                      label: 'Keywords',
                      usesLeft: _microWebUsesLeft,
                      active: _keywordsHighlighted,
                      onTap: _useMicroWebHint,
                    ),
                    _PowerUpButton(
                      mascotId: MascotId.pocketBot,
                      label: '50/50',
                      usesLeft: _pocketBotUsesLeft,
                      active: _eliminatedOptions.isNotEmpty,
                      onTap: _usePocketBot5050,
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildBossHpBar() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF4C1D95), Color(0xFF7E22CE)],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          AnimatedOpacity(
            duration: const Duration(milliseconds: 500),
            opacity: _bossRetreating ? 0.25 : 1.0,
            child: MascotStage(
              mascotId: MascotId.lordAmnesia,
              pose: _bossRetreating
                  ? MascotPose.thinking
                  : MascotPose.signatureMove,
              height: 82,
              showConfetti: _bossRetreating,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'LORD AMNESIA · REVISION BOSS',
                  style: TextStyle(
                    color: Color(0xFFE9D5FF),
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                    letterSpacing: 0.9,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: List.generate(_totalTarget, (i) {
                    final intact = i < _bossHp;
                    return Expanded(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        height: 14,
                        margin: const EdgeInsets.only(right: 5),
                        decoration: BoxDecoration(
                          color: intact
                              ? const Color(0xFFEF4444)
                              : Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.5),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 5),
                Text(
                  _bossHp == 0
                      ? 'DEFEATED! Purple mist cleared!'
                      : 'Boss HP: $_bossHp / $_totalTarget segments remaining',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHighlightedQuestionText(Question q) {
    if (!_keywordsHighlighted || q.keywordHints.isEmpty) {
      return Text(
        q.question,
        style: const TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          height: 1.45,
          color: AppColors.inkDark,
        ),
      );
    }

    // Highlight every matching keywordHint phrase (case-insensitive)
    final text = q.question;
    final lower = text.toLowerCase();
    final spans = <TextSpan>[];
    int cursor = 0;

    while (cursor < text.length) {
      int bestStart = -1;
      int bestLen = 0;
      for (final kw in q.keywordHints) {
        if (kw.trim().isEmpty) continue;
        final idx = lower.indexOf(kw.toLowerCase(), cursor);
        if (idx != -1 && (bestStart == -1 || idx < bestStart)) {
          bestStart = idx;
          bestLen = kw.length;
        }
      }
      if (bestStart == -1) {
        spans.add(TextSpan(text: text.substring(cursor)));
        break;
      }
      if (bestStart > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, bestStart)));
      }
      spans.add(
        TextSpan(
          text: text.substring(bestStart, bestStart + bestLen),
          style: const TextStyle(
            backgroundColor: Color(0xFFFEF08A),
            color: Color(0xFFB91C1C),
            fontWeight: FontWeight.w900,
          ),
        ),
      );
      cursor = bestStart + bestLen;
    }

    return RichText(
      text: TextSpan(
        style: const TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          height: 1.45,
          color: AppColors.inkDark,
        ),
        children: spans,
      ),
    );
  }

  // ---------- PHASE 3: VICTORY OUTRO ----------
  Widget _buildVictoryOutro() {
    final isBoss = widget.mode == LessonMode.bossBattle;
    final accuracy =
        _totalTarget > 0 ? ((_correctCount / _totalTarget) * 100).round() : 100;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              MascotStage(
                mascotId: isBoss
                    ? MascotId.utsav
                    : (_upgradedCrown != null
                        ? MascotId.labPrincess
                        : MascotId.kale),
                pose: MascotPose.victory,
                height: 165,
                showConfetti: true,
              ),
              const SizedBox(width: 12),
              const MascotStage(
                mascotId: MascotId.kale,
                pose: MascotPose.signatureMove,
                height: 130,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            isBoss ? 'Lord Amnesia Defeated!' : 'Lesson Complete, Raveena!',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w900,
              color: AppColors.inkDark,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            isBoss
                ? '${_category.name} mastery restored!'
                : 'Great work—bonus XP earned!',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, color: AppColors.inkMuted),
          ),
          const SizedBox(height: 22),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.center,
            children: [
              _RewardStatCard(
                label: 'Accuracy',
                value: '$accuracy%',
                sub: '$_correctCount / $_totalTarget correct',
                color: AppColors.primaryGreen,
              ),
              _RewardStatCard(
                label: 'Lesson XP',
                value: '+$_earnedSessionXp',
                sub: 'Adaptive CAT bonus',
                color: AppColors.skyBlue,
              ),
              _RewardStatCard(
                label: 'Kale Treat Fetch',
                value: '+$_kaleBonusXp XP',
                sub: _kaleExtraCharge ? '+1 Power-Up Charge!' : 'Good boy Kale!',
                color: AppColors.streakOrange,
              ),
            ],
          ),
          if (_upgradedCrown != null) ...[
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.feverGold, width: 2),
              ),
              child: Row(
                children: [
                  const MascotFaceBadge(
                    mascotId: MascotId.labPrincess,
                    expression: MascotExpression.proud,
                    size: 46,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'New Mastery Tier: ${_upgradedCrown!.label}! Lab Princess activated Golden Crown Boost (2x mastery for 15 min)!',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF92400E),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 26),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: QuestButton(
              label: 'Back to Learning Path',
              icon: Icons.check_rounded,
              expanded: true,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  final String label;
  final Color color;

  const _MetaChip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class _PowerUpButton extends StatelessWidget {
  final MascotId mascotId;
  final String label;
  final int usesLeft;
  final bool active;
  final VoidCallback onTap;

  const _PowerUpButton({
    required this.mascotId,
    required this.label,
    required this.usesLeft,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final profile = kMascots[mascotId]!;
    final disabled = usesLeft <= 0 && !active;

    return Opacity(
      opacity: disabled ? 0.42 : 1.0,
      child: InkWell(
        onTap: disabled ? null : onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: active
                ? profile.primaryColor.withValues(alpha: 0.18)
                : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: active ? profile.primaryColor : AppColors.borderSoft,
              width: active ? 2 : 1.3,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  MascotFaceBadge(
                    mascotId: mascotId,
                    expression: active
                        ? MascotExpression.hyped
                        : MascotExpression.happy,
                    size: 36,
                    animatePop: false,
                  ),
                  Positioned(
                    right: -4,
                    top: -4,
                    child: CircleAvatar(
                      radius: 9,
                      backgroundColor: profile.primaryColor,
                      child: Text(
                        '$usesLeft',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RewardStatCard extends StatelessWidget {
  final String label;
  final String value;
  final String sub;
  final Color color;

  const _RewardStatCard({
    required this.label,
    required this.value,
    required this.sub,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 165,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.45), width: 2),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: AppColors.inkDark,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11.5, color: AppColors.inkMuted),
          ),
        ],
      ),
    );
  }
}
