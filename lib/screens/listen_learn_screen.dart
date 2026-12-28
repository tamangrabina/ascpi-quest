import 'dart:async';
import 'dart:math';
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

/// Hands-Free "Listen & Learn" Audio Mode powered by multi-speaker Sherpa-ONNX (Native)
/// or Web Speech API (Web preview).
///
/// In Family Rotation Mode (default ON):
/// - Ram reads the clinical concept / prompt
/// - 3-second thinking pause countdown
/// - Utsav or Shanti Maya alternates reading the explanation & answer
/// - A randomly chosen sister (Sabina / Sunita / Anita) delivers an upbeat cheer!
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
  final Random _rng = Random();
  late final CategoryInfo _category;
  late final List<_AudioItem> _items;
  int _index = 0;
  bool _isPlaying = false;
  bool _showAnswer = false;
  int _thinkingCountdown = 0; // 3 -> 2 -> 1 -> 0
  bool _familyRotation = true;
  MascotId _manualSpeaker = MascotId.ram;
  MascotId _currentSpeaker = MascotId.ram;
  String _speakerRoleBanner = 'Ram · Reading clinical prompt';
  Timer? _timer;

  static const List<String> _sisterCheers = [
    'Boom! Another ASCPi pearl locked in, Raveena!',
    'You are glowing! Keep absorbing these high-yield facts!',
    'Next card coming up—you are going to ace this exam!',
  ];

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

  MascotId get _promptSpeaker =>
      _familyRotation ? MascotId.ram : _manualSpeaker;

  MascotId get _answerSpeaker {
    if (!_familyRotation) return _manualSpeaker;
    return _index.isEven ? MascotId.utsav : MascotId.shantiMaya;
  }

  void _startAutoPlay() {
    if (_items.isEmpty) return;
    _timer?.cancel();
    setState(() {
      _isPlaying = true;
      _showAnswer = false;
      _thinkingCountdown = 3;
      _currentSpeaker = _promptSpeaker;
      _speakerRoleBanner =
          '${kMascots[_promptSpeaker]!.displayName} · Reading clinical concept';
    });
    _speakCurrentPrompt();
  }

  Future<void> _speakCurrentPrompt() async {
    final item = _items[_index];
    await widget.appState.voice.speak(_promptSpeaker, item.audioPrompt);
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
        final ansSpeaker = _answerSpeaker;
        setState(() {
          _thinkingCountdown = 0;
          _showAnswer = true;
          _currentSpeaker = ansSpeaker;
          _speakerRoleBanner =
              '${kMascots[ansSpeaker]!.displayName} · Explaining answer & clinical pearl';
        });
        await widget.appState.voice.speak(ansSpeaker, item.audioAnswer);
        if (!mounted || !_isPlaying) return;

        // Sister Hype Squad victory cheer before advancing!
        _timer = Timer(const Duration(seconds: 4), () async {
          if (!mounted || !_isPlaying) return;
          if (_familyRotation) {
            final sister = kSisterSquad[_rng.nextInt(kSisterSquad.length)];
            final cheer = _sisterCheers[_rng.nextInt(_sisterCheers.length)];
            setState(() {
              _currentSpeaker = sister;
              _speakerRoleBanner =
                  '${kMascots[sister]!.displayName} · Sister Hype Cheer!';
            });
            await widget.appState.voice.speak(sister, cheer);
            if (!mounted || !_isPlaying) return;
          }
          _timer = Timer(const Duration(seconds: 2), () {
            if (!mounted || !_isPlaying) return;
            if (_index + 1 < _items.length) {
              setState(() => _index += 1);
              _startAutoPlay();
            } else {
              setState(() => _isPlaying = false);
            }
          });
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
            constraints: const BoxConstraints(maxWidth: 740),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  // Family Audio Rotation toggle + manual speaker override
                  Row(
                    children: [
                      FilterChip(
                        avatar: const Icon(Icons.groups_rounded, size: 18),
                        label: const Text('Family Rotation (Ram → Utsav/Mom → Sisters)'),
                        selected: _familyRotation,
                        onSelected: (v) => setState(() {
                          _familyRotation = v;
                          _currentSpeaker = _promptSpeaker;
                        }),
                      ),
                    ],
                  ),
                  if (!_familyRotation) ...[
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: voiceSpeakers.map((m) {
                          final selected = m == _manualSpeaker;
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
                              onSelected: (_) => setState(() {
                                _manualSpeaker = m;
                                _currentSpeaker = m;
                              }),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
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
                  const SizedBox(height: 14),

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
                              mascotId: _currentSpeaker,
                              pose: _isPlaying
                                  ? MascotPose.cheering
                                  : MascotPose.idle,
                              height: 124,
                              showConfetti:
                                  kSisterSquad.contains(_currentSpeaker),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _speakerRoleBanner,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5,
                                color: kMascots[_currentSpeaker]!.primaryColor,
                              ),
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
                                  final sp = _answerSpeaker;
                                  setState(() {
                                    _showAnswer = true;
                                    _currentSpeaker = sp;
                                    _speakerRoleBanner =
                                        '${kMascots[sp]!.displayName} · Explaining answer';
                                  });
                                  widget.appState.voice
                                      .speak(sp, item.audioAnswer);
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
