import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ascpi_quest/models/category_info.dart';
import 'package:ascpi_quest/models/question.dart';
import 'package:ascpi_quest/state/app_state.dart';
import 'package:ascpi_quest/theme/app_theme.dart';

/// Strict ASCPi Mock Exam Simulator:
/// - Supports Full ASCPi Mode (2.5-hr timer, official 7-domain weights, scaled pass mark 400/999)
///   and Categorical Mode (specialty-focused timed exam).
/// - NO hints and NO mascots appear during the test to build real exam poise.
/// - Outputs a detailed domain & subtopic readiness breakdown at the end.
class MockExamScreen extends StatefulWidget {
  final AppState appState;

  const MockExamScreen({super.key, required this.appState});

  @override
  State<MockExamScreen> createState() => _MockExamScreenState();
}

class _MockExamScreenState extends State<MockExamScreen> {
  // 0 = lobby/config, 1 = active exam (no hints/no mascots), 2 = breakdown report
  int _stage = 0;
  late StudyTrack _examTrack;
  List<Question> _questions = [];
  final Map<int, int> _answers = {};
  final Set<int> _flagged = {};
  int _currentIndex = 0;

  Timer? _timer;
  int _secondsRemaining = 150 * 60; // 2.5 hours for Full ASCPi

  @override
  void initState() {
    super.initState();
    _examTrack = widget.appState.progress.activeTrack;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startExam() {
    final qs = widget.appState.content.buildMockExam(
      track: _examTrack,
      maxQuestions: _examTrack.isFullTrack ? 100 : 50,
    );
    _answers.clear();
    _flagged.clear();
    _currentIndex = 0;
    _secondsRemaining = _examTrack.isFullTrack ? 150 * 60 : 75 * 60;

    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_secondsRemaining <= 1) {
        t.cancel();
        _finishExam();
      } else {
        setState(() => _secondsRemaining -= 1);
      }
    });

    setState(() {
      _questions = qs;
      _stage = 1;
    });
  }

  Future<void> _finishExam() async {
    _timer?.cancel();
    int correct = 0;
    for (int i = 0; i < _questions.length; i++) {
      if (_answers[i] == _questions[i].correctIndex) correct++;
    }
    await widget.appState.recordMockExamFinished(
      correctCount: correct,
      totalCount: _questions.length,
    );
    setState(() => _stage = 2);
  }

  String _formatClock(int totalSeconds) {
    final h = totalSeconds ~/ 3600;
    final m = (totalSeconds % 3600) ~/ 60;
    final s = totalSeconds % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    if (_stage == 1) return _buildActiveExam();
    if (_stage == 2) return _buildBreakdownReport();
    return _buildLobby();
  }

  Widget _buildLobby() {
    final totalAvailable = _examTrack.isFullTrack
        ? widget.appState.content.allQuestions().length
        : widget.appState.content
            .questionsForCategory(_examTrack.focusCategoryId!)
            .length;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'ASCPi Mock Exam Simulator',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 6),
              const Text(
                'Authentic exam-day discipline: strict countdown timer, zero hints, zero mascots during the test, and a detailed subtopic readiness breakdown afterward.',
                style: TextStyle(color: AppColors.inkMuted, fontSize: 14.5),
              ),
              const SizedBox(height: 20),

              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Select Exam Blueprint',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 16),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: StudyTrack.values.map((t) {
                          final selected = _examTrack == t;
                          return ChoiceChip(
                            label: Text(t.shortBadge),
                            selected: selected,
                            onSelected: (_) => setState(() => _examTrack = t),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.borderSoft),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _examTrack.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _examTrack.isFullTrack
                                  ? 'Official MLS(ASCPi) Full Blueprint: 2.5-hour timer · Pass mark 400/999 · Currently loaded verified sample bank: $totalAvailable questions (scales automatically to 100 Qs as you add more questions from /resources).'
                                  : 'Categorical Specialty Exam: 75-minute timer · Currently loaded verified sample bank: $totalAvailable questions (scales to 50–100 Qs as bank expands).',
                              style: const TextStyle(
                                fontSize: 13.5,
                                color: AppColors.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_examTrack.isFullTrack) ...[
                        const SizedBox(height: 16),
                        const Text(
                          'Official ASCPi Domain Weights:',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: kAscpiCategories
                              .map(
                                (c) => Chip(
                                  avatar: CircleAvatar(
                                    backgroundColor: c.color,
                                    radius: 8,
                                  ),
                                  label: Text('${c.shortCode}: ${c.weightLabel}'),
                                ),
                              )
                              .toList(),
                        ),
                      ],
                      const SizedBox(height: 20),
                      QuestButton(
                        label: 'Begin Timed Mock Exam ($totalAvailable Qs)',
                        icon: Icons.timer_rounded,
                        expanded: true,
                        color: AppColors.skyBlue,
                        onPressed: totalAvailable > 0 ? _startExam : null,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Strictly clean clinical exam UI: NO hints, NO mascots during the test!
  // Supports desktop keyboard shortcuts: 1-4 selects A-D, Enter advances.
  Widget _buildActiveExam() {
    final q = _questions[_currentIndex];
    final selected = _answers[_currentIndex];
    final isFlagged = _flagged.contains(_currentIndex);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.digit1): () =>
            setState(() => _answers[_currentIndex] = 0),
        const SingleActivator(LogicalKeyboardKey.digit2): () =>
            setState(() => _answers[_currentIndex] = 1),
        const SingleActivator(LogicalKeyboardKey.digit3): () =>
            setState(() => _answers[_currentIndex] = 2),
        const SingleActivator(LogicalKeyboardKey.digit4): () =>
            setState(() => _answers[_currentIndex] = 3),
        const SingleActivator(LogicalKeyboardKey.enter): () {
          if (_currentIndex + 1 < _questions.length) {
            setState(() => _currentIndex += 1);
          } else {
            _finishExam();
          }
        },
      },
      child: Focus(
        autofocus: true,
        child: Column(
      children: [
        // Exam header bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          color: const Color(0xFF0F172A),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${_examTrack.shortBadge} Exam · Item ${_currentIndex + 1} of ${_questions.length}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.timer_outlined,
                        color: Colors.amberAccent, size: 17),
                    const SizedBox(width: 5),
                    Text(
                      _formatClock(_secondsRemaining),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: AppColors.heartRed,
                ),
                onPressed: _finishExam,
                child: const Text('Submit Exam'),
              ),
            ],
          ),
        ),

        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${q.category} · ${q.subtopic}',
                              style: const TextStyle(
                                color: AppColors.inkMuted,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () {
                                setState(() {
                                  if (isFlagged) {
                                    _flagged.remove(_currentIndex);
                                  } else {
                                    _flagged.add(_currentIndex);
                                  }
                                });
                              },
                              icon: Icon(
                                isFlagged
                                    ? Icons.flag_rounded
                                    : Icons.outlined_flag_rounded,
                                color: isFlagged
                                    ? AppColors.streakOrange
                                    : AppColors.inkMuted,
                              ),
                              label: Text(isFlagged ? 'Flagged' : 'Flag Item'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          q.question,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 18),
                        ...List.generate(q.options.length, (i) {
                          final picked = selected == i;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: InkWell(
                              onTap: () =>
                                  setState(() => _answers[_currentIndex] = i),
                              borderRadius: BorderRadius.circular(14),
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: picked
                                      ? AppColors.skyBlue
                                          .withValues(alpha: 0.12)
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: picked
                                        ? AppColors.skyBlueDark
                                        : AppColors.borderSoft,
                                    width: picked ? 2 : 1.3,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      picked
                                          ? Icons.radio_button_checked_rounded
                                          : Icons.radio_button_off_rounded,
                                      color: picked
                                          ? AppColors.skyBlueDark
                                          : AppColors.inkMuted,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        q.options[i],
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),

        // Bottom navigation bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          color: Colors.white,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              OutlinedButton.icon(
                onPressed: _currentIndex > 0
                    ? () => setState(() => _currentIndex -= 1)
                    : null,
                icon: const Icon(Icons.chevron_left_rounded),
                label: const Text('Previous'),
              ),
              Text(
                'Answered ${_answers.length}/${_questions.length}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              QuestButton(
                label: _currentIndex + 1 < _questions.length
                    ? 'Next'
                    : 'Finish & Score',
                icon: Icons.chevron_right_rounded,
                color: AppColors.skyBlue,
                onPressed: () {
                  if (_currentIndex + 1 < _questions.length) {
                    setState(() => _currentIndex += 1);
                  } else {
                    _finishExam();
                  }
                },
              ),
            ],
          ),
        ),
      ],
        ),
      ),
    );
  }

  Widget _buildBreakdownReport() {
    int totalCorrect = 0;
    final catStats = <String, ({int correct, int total})>{};
    final subStats = <String, ({int correct, int total, String cat})>{};

    for (int i = 0; i < _questions.length; i++) {
      final q = _questions[i];
      final hit = _answers[i] == q.correctIndex;
      if (hit) totalCorrect++;

      final prevCat = catStats[q.categoryId] ?? (correct: 0, total: 0);
      catStats[q.categoryId] = (
        correct: prevCat.correct + (hit ? 1 : 0),
        total: prevCat.total + 1,
      );

      final prevSub =
          subStats[q.subtopic] ?? (correct: 0, total: 0, cat: q.category);
      subStats[q.subtopic] = (
        correct: prevSub.correct + (hit ? 1 : 0),
        total: prevSub.total + 1,
        cat: q.category,
      );
    }

    final pct =
        _questions.isEmpty ? 0.0 : totalCorrect / _questions.length;
    // ASCPi-style scaled score mapping (100 to 999, pass mark 400 at ~60% weighted competency)
    final scaledScore = (100 + pct * 899).round().clamp(100, 999);
    final passed = scaledScore >= 400 && pct >= 0.60;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: passed
                      ? const Color(0xFFECFCCB)
                      : const Color(0xFFFFF7ED),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: passed
                        ? AppColors.primaryGreen
                        : AppColors.streakOrange,
                    width: 2,
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      passed
                          ? 'PROJECTED PASS — ASCPi READY!'
                          : 'KEEP TRAINING — REVIEW BREAKDOWN BELOW',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                        letterSpacing: 0.9,
                        color: passed
                            ? AppColors.primaryGreenDark
                            : const Color(0xFFC2410C),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Scaled Score: $scaledScore / 999',
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$totalCorrect / ${_questions.length} correct (${(pct * 100).round()}%) · ASCPi Pass Mark: 400/999',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              const Text(
                'Domain Readiness Breakdown',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
              ),
              const SizedBox(height: 10),
              ...catStats.entries.map((e) {
                final cat = categoryById(e.key);
                final ratio = e.value.correct / e.value.total;
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${cat.name} (${cat.weightLabel})',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800),
                            ),
                            Text(
                              '${e.value.correct}/${e.value.total} (${(ratio * 100).round()}%)',
                              style: TextStyle(
                                fontWeight: FontWeight.w900,
                                color: ratio >= 0.7
                                    ? AppColors.primaryGreenDark
                                    : AppColors.streakOrange,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: ratio,
                            minHeight: 8,
                            color: cat.color,
                            backgroundColor: const Color(0xFFE2E8F0),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),

              const SizedBox(height: 14),
              const Text(
                'Subtopic Readiness Breakdown',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: subStats.entries.map((e) {
                  final ok = e.value.correct == e.value.total;
                  return Chip(
                    backgroundColor: ok
                        ? const Color(0xFFECFCCB)
                        : const Color(0xFFFEE2E2),
                    label: Text(
                      '${e.key}: ${e.value.correct}/${e.value.total}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 22),
              QuestButton(
                label: 'Return to Mock Exam Lobby',
                icon: Icons.replay_rounded,
                expanded: true,
                onPressed: () => setState(() => _stage = 0),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
