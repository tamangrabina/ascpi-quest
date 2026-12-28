import 'dart:async';
import 'package:flutter/material.dart';
import 'package:ascpi_quest/models/category_info.dart';
import 'package:ascpi_quest/models/mascot.dart';
import 'package:ascpi_quest/state/app_state.dart';
import 'package:ascpi_quest/theme/app_theme.dart';
import 'package:ascpi_quest/widgets/mascot_widgets.dart';

class _AudioItem {
  final String label;
  final String prompt;
  final String answer;
  final String audioPrompt;
  final String audioAnswer;
  final String sourceRef;

  const _AudioItem({
    required this.label,
    required this.prompt,
    required this.answer,
    required this.audioPrompt,
    required this.audioAnswer,
    required this.sourceRef,
  });
}

/// Hands-Free "Listen & Learn" Audio Mode powered by Sherpa-ONNX (Native)
/// or Web Speech API (Web preview). Reads facts & Q&A pairs aloud with a
/// 3-second thinking countdown before revealing the answer.
class ListenLearnScreen extends StatefulWidget {
  final AppState appState;
  final String categoryId;

  const ListenLearnScreen({
    super.key,
    required this.appState,
    required this.categoryId,
  });

  @override
  State<ListenLearnScreen> createState() => _ListenLearnScreenState();
}

class _ListenLearnScreenState extends State<ListenLearnScreen> {
  late final CategoryInfo _category;
  late final List<_AudioItem> _items;
  int _index = 0;
  bool _isPlaying = false;
  bool _showAnswer = false;
  int _thinkingCountdown = 0; // 3 -> 2 -> 1 -> 0
  MascotId _speaker = MascotId.ram;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _category = categoryById(widget.categoryId);
    final fcs = widget.appState.content.flashcardsForCategory(widget.categoryId);
    final qs = widget.appState.content.questionsForCategory(widget.categoryId);
    _items = [
      ...fcs.map(
        (f) => _AudioItem(
          label: 'Flashcard · ${f.subtopic}',
          prompt: f.front,
          answer: f.back,
          audioPrompt: f.front,
          audioAnswer: f.audioScript,
          sourceRef: f.sourceRef,
        ),
      ),
      ...qs.map(
        (q) => _AudioItem(
          label: 'Q&A · ${q.subtopic}',
          prompt: q.question,
          answer: '${q.options[q.correctIndex]}\n\n${q.clinicalPearl}',
          audioPrompt: q.question,
          audioAnswer:
              'The answer is ${q.options[q.correctIndex]}. ${q.clinicalPearl}',
          sourceRef: q.sourceRef,
        ),
      ),
    ];
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.appState.voice.stop();
    super.dispose();
  }

  void _startAutoPlay() {
    if (_items.isEmpty) return;
    _timer?.cancel();
    setState(() {
      _isPlaying = true;
      _showAnswer = false;
      _thinkingCountdown = 3;
    });
    _speakCurrentPrompt();
  }

  Future<void> _speakCurrentPrompt() async {
    final item = _items[_index];
    await widget.appState.voice.speakAsMascot(_speaker, item.audioPrompt);
    if (!mounted || !_isPlaying) return;

    // 3-second thinking pause countdown before revealing answer
    setState(() => _thinkingCountdown = 3);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) async {
      if (!mounted || !_isPlaying) {
        t.cancel();
        return;
      }
      if (_thinkingCountdown > 1) {
        setState(() => _thinkingCountdown -= 1);
      } else {
        t.cancel();
        setState(() {
          _thinkingCountdown = 0;
          _showAnswer = true;
        });
        await widget.appState.voice.speakAsMascot(_speaker, item.audioAnswer);
        if (!mounted || !_isPlaying) return;
        _timer = Timer(const Duration(seconds: 5), () {
          if (!mounted || !_isPlaying) return;
          if (_index + 1 < _items.length) {
            setState(() => _index += 1);
            _startAutoPlay();
          } else {
            setState(() => _isPlaying = false);
          }
        });
      }
    });
  }

  void _stopPlay() {
    _timer?.cancel();
    widget.appState.voice.stop();
    setState(() {
      _isPlaying = false;
      _thinkingCountdown = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final item = _items[_index];
    final voiceSpeakers = const [
      MascotId.ram,
      MascotId.utsav,
      MascotId.shantiMaya,
      MascotId.sabina,
      MascotId.sunita,
      MascotId.anita,
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: Text(
          'Listen & Learn · ${_category.name}',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  // Voice profile selector
                  Row(
                    children: [
                      const Text(
                        'Tutor Voice:',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: voiceSpeakers.map((m) {
                              final selected = m == _speaker;
                              final profile = kMascots[m]!;
                              return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  avatar: MascotFaceBadge(
                                    mascotId: m,
                                    size: 24,
                                    showBorder: false,
                                    animatePop: false,
                                  ),
                                  label: Text(profile.displayName),
                                  selected: selected,
                                  onSelected: (_) =>
                                      setState(() => _speaker = m),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Engine: ${widget.appState.voice.engineLabel} · Track ${_index + 1}/${_items.length}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.inkMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Audio card
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(
                          color: _category.color.withValues(alpha: 0.4),
                          width: 2,
                        ),
                      ),
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            MascotStage(
                              mascotId: _speaker,
                              pose: _isPlaying
                                  ? MascotPose.cheering
                                  : MascotPose.idle,
                              height: 120,
                            ),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: _category.color.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                item.label,
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: _category.color,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              item.prompt,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 20),

                            if (_thinkingCountdown > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.feverGold
                                      .withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: Text(
                                  'Thinking pause... revealing answer in $_thinkingCountdown s',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFF92400E),
                                  ),
                                ),
                              )
                            else if (_showAnswer)
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF0FDF4),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: AppColors.primaryGreen,
                                  ),
                                ),
                                child: Column(
                                  children: [
                                    Text(
                                      item.answer,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w700,
                                        height: 1.4,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Source: ${item.sourceRef}',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: AppColors.inkMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else
                              OutlinedButton.icon(
                                onPressed: () {
                                  setState(() => _showAnswer = true);
                                  widget.appState.voice
                                      .speakAsMascot(_speaker, item.audioAnswer);
                                },
                                icon: const Icon(Icons.visibility_rounded),
                                label: const Text('Reveal & Speak Answer Now'),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Playback controls
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton.filledTonal(
                        onPressed: _index > 0
                            ? () {
                                _stopPlay();
                                setState(() {
                                  _index -= 1;
                                  _showAnswer = false;
                                });
                              }
                            : null,
                        icon: const Icon(Icons.skip_previous_rounded),
                      ),
                      const SizedBox(width: 14),
                      QuestButton(
                        label: _isPlaying
                            ? 'Pause Hands-Free'
                            : 'Start Hands-Free Loop',
                        icon: _isPlaying
                            ? Icons.pause_rounded
                            : Icons.headphones_rounded,
                        color: _isPlaying
                            ? AppColors.streakOrange
                            : AppColors.primaryGreen,
                        onPressed: _isPlaying ? _stopPlay : _startAutoPlay,
                      ),
                      const SizedBox(width: 14),
                      IconButton.filledTonal(
                        onPressed: _index + 1 < _items.length
                            ? () {
                                _stopPlay();
                                setState(() {
                                  _index += 1;
                                  _showAnswer = false;
                                });
                              }
                            : null,
                        icon: const Icon(Icons.skip_next_rounded),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
