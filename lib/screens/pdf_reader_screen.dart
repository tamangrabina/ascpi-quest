import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:ascpi_quest/models/category_info.dart';
import 'package:ascpi_quest/models/mascot.dart';
import 'package:ascpi_quest/models/user_progress.dart';
import 'package:ascpi_quest/services/pdf_text_extractor.dart';
import 'package:ascpi_quest/state/app_state.dart';
import 'package:ascpi_quest/theme/app_theme.dart';
import 'package:ascpi_quest/widgets/mascot_widgets.dart';

/// Dedicated "Reader" Tab (Natural Reader Voice Mode):
/// - Load any built-in 7-domain ASCPi study guide OR import any local .pdf / .txt file
/// - Real-time sentence highlighting & smooth auto-scroll
/// - Play/Pause, Prev/Next sentence, Rewind/Skip 15s, Speed 0.75x–1.75x
/// - Distinct family voice picker (Ram, Shanti Maya, Utsav, Sabina, Sunita, Anita)
/// - Keep Screen Awake toggle & cross-device synced reading position!
class PdfReaderScreen extends StatefulWidget {
  final AppState appState;

  const PdfReaderScreen({super.key, required this.appState});

  @override
  State<PdfReaderScreen> createState() => _PdfReaderScreenState();
}

class _PdfReaderScreenState extends State<PdfReaderScreen> {
  late ReaderDocument _doc;
  int _currentIndex = 0;
  bool _isPlaying = false;
  double _speed = 1.0;
  MascotId _selectedVoice = MascotId.ram;
  bool _keepScreenAwake = true;
  int _playbackGeneration = 0;

  final Map<int, GlobalKey> _sentenceKeys = {};

  static const List<MascotId> _readerVoices = [
    MascotId.ram,
    MascotId.shantiMaya,
    MascotId.utsav,
    MascotId.sabina,
    MascotId.sunita,
    MascotId.anita,
    MascotId.labPrincess,
  ];

  static const List<double> _speedOptions = [0.75, 1.0, 1.25, 1.5, 1.75];

  @override
  void initState() {
    super.initState();
    final lastId = widget.appState.progress.lastReaderDocId;
    final defaultCat = (lastId != null && lastId.startsWith('builtin_'))
        ? categoryById(lastId.replaceFirst('builtin_', ''))
        : kAscpiCategories.first;
    _loadDocument(
      PdfTextExtractor.buildBuiltInStudyGuide(
        defaultCat,
        widget.appState.content,
      ),
      restoreBookmark: true,
    );
  }

  @override
  void dispose() {
    _playbackGeneration++;
    widget.appState.voice.stop();
    _setWakelock(false);
    super.dispose();
  }

  Future<void> _setWakelock(bool enable) async {
    try {
      await WakelockPlus.toggle(enable: enable);
    } catch (_) {
      // Ignore in headless tests or restricted environments
    }
  }

  void _loadDocument(ReaderDocument doc, {bool restoreBookmark = true}) {
    _stopPlayback();
    _sentenceKeys.clear();
    final saved = restoreBookmark
        ? widget.appState.progress.readerBookmarks[doc.id]
        : null;

    int restoredIndex = 0;
    double restoredSpeed = _speed;
    MascotId restoredVoice = _selectedVoice;

    if (saved != null && doc.sentences.isNotEmpty) {
      restoredIndex = saved.sentenceIndex.clamp(0, doc.sentences.length - 1);
      restoredSpeed = saved.speed.clamp(0.75, 1.75);
      for (final m in _readerVoices) {
        if (m.folderName == saved.voiceMascotId) {
          restoredVoice = m;
          break;
        }
      }
    }

    setState(() {
      _doc = doc;
      _currentIndex = restoredIndex;
      _speed = restoredSpeed;
      _selectedVoice = restoredVoice;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToCurrent());
  }

  Future<void> _importLocalFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'txt', 'md'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final picked = result.files.first;
      final bytes = picked.bytes;
      if (bytes == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not read file bytes—please try again.')),
          );
        }
        return;
      }
      final doc = PdfTextExtractor.fromBytes(
        fileName: picked.name,
        bytes: bytes,
      );
      _loadDocument(doc, restoreBookmark: true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open file: $e')),
        );
      }
    }
  }

  void _saveCurrentPosition() {
    if (_doc.sentences.isEmpty) return;
    final sentence = _doc.sentences[_currentIndex];
    widget.appState.saveReaderBookmark(
      ReaderBookmark(
        docId: _doc.id,
        docTitle: _doc.title,
        pageNumber: sentence.pageNumber,
        sentenceIndex: _currentIndex,
        speed: _speed,
        voiceMascotId: _selectedVoice.folderName,
        updatedAt: DateTime.now().toUtc(),
      ),
    );
  }

  void _scrollToCurrent() {
    final key = _sentenceKeys[_currentIndex];
    final ctx = key?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 350),
        alignment: 0.35,
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _startPlayback() async {
    if (_doc.sentences.isEmpty) return;
    if (!widget.appState.voice.isModelReady) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Download the Offline Voice Engine in Settings first to read aloud!',
            ),
          ),
        );
      }
      return;
    }
    final gen = ++_playbackGeneration;
    setState(() => _isPlaying = true);
    if (_keepScreenAwake) {
      await _setWakelock(true);
    }

    while (mounted && _isPlaying && gen == _playbackGeneration) {
      if (_currentIndex >= _doc.sentences.length) {
        setState(() => _isPlaying = false);
        break;
      }
      _saveCurrentPosition();
      _scrollToCurrent();

      final s = _doc.sentences[_currentIndex];
      await widget.appState.voice.speak(
        _selectedVoice,
        s.text,
        speedOverride: _speed,
        skipAnimalSfx: true,
      );

      if (!mounted || !_isPlaying || gen != _playbackGeneration) break;

      if (_currentIndex + 1 < _doc.sentences.length) {
        setState(() => _currentIndex += 1);
      } else {
        setState(() => _isPlaying = false);
        break;
      }
    }

    if (gen == _playbackGeneration) {
      await _setWakelock(false);
    }
  }

  void _stopPlayback() {
    _playbackGeneration++;
    widget.appState.voice.stop();
    _setWakelock(false);
    if (mounted) {
      setState(() => _isPlaying = false);
    }
  }

  void _jumpToSentence(int newIndex, {bool resumeIfPlaying = true}) {
    if (_doc.sentences.isEmpty) return;
    final wasPlaying = _isPlaying;
    final clamped = newIndex.clamp(0, _doc.sentences.length - 1);
    _stopPlayback();
    setState(() => _currentIndex = clamped);
    _saveCurrentPosition();
    _scrollToCurrent();
    if (wasPlaying && resumeIfPlaying) {
      _startPlayback();
    }
  }

  void _skipSeconds(int deltaSeconds) {
    // Average spoken sentence ~5 seconds at 1.0x -> +/-15s ~ +/-3 sentences scaled by speed
    final sentenceJump = ((deltaSeconds / 5.0) * _speed).round();
    final step = sentenceJump == 0 ? (deltaSeconds > 0 ? 1 : -1) : sentenceJump;
    _jumpToSentence(_currentIndex + step);
  }

  @override
  Widget build(BuildContext context) {
    final total = _doc.sentences.length;
    final currentSentence = total > 0 ? _doc.sentences[_currentIndex] : null;
    final voiceProfile = widget.appState.voice.profileFor(_selectedVoice);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.space): () {
          if (_isPlaying) {
            _stopPlayback();
          } else {
            _startPlayback();
          }
        },
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () {
          if (_currentIndex > 0) _jumpToSentence(_currentIndex - 1);
        },
        const SingleActivator(LogicalKeyboardKey.arrowRight): () {
          if (_currentIndex + 1 < total) _jumpToSentence(_currentIndex + 1);
        },
      },
      child: Focus(
        autofocus: true,
        child: Column(
      children: [
        // Top Document Picker & Import Bar
        Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(
              bottom: BorderSide(color: AppColors.borderSoft, width: 1.4),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _doc.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          '${_doc.sourceLabel} · Page ${currentSentence?.pageNumber ?? 1} · Sentence ${_currentIndex + 1}/$total',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.inkMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  QuestButton(
                    label: 'Import PDF / TXT',
                    icon: Icons.upload_file_rounded,
                    color: AppColors.skyBlue,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    onPressed: _importLocalFile,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Built-in 7 ASCPi Study Guides quick strip
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: kAscpiCategories.map((cat) {
                    final selected = _doc.id == 'builtin_${cat.id}';
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        avatar: Icon(
                          cat.icon,
                          size: 16,
                          color: selected ? Colors.white : cat.color,
                        ),
                        label: Text(
                          '${cat.name} (${widget.appState.content.questionsForCategory(cat.id).length} Qs)',
                        ),
                        selected: selected,
                        selectedColor: cat.color,
                        labelStyle: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: selected ? Colors.white : AppColors.inkDark,
                        ),
                        onSelected: (_) => _loadDocument(
                          PdfTextExtractor.buildBuiltInStudyGuide(
                            cat,
                            widget.appState.content,
                          ),
                          restoreBookmark: true,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),

        // Main Scrollable Highlighted Reader Canvas
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 780),
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
                itemCount: _doc.sentences.length,
                itemBuilder: (context, i) {
                  final s = _doc.sentences[i];
                  final isCurrent = i == _currentIndex;
                  final key = _sentenceKeys.putIfAbsent(i, () => GlobalKey());

                  return Container(
                    key: key,
                    margin: const EdgeInsets.only(bottom: 8),
                    child: InkWell(
                      onTap: () => _jumpToSentence(i),
                      borderRadius: BorderRadius.circular(14),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        padding: EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: s.isHeading ? 12 : 10,
                        ),
                        decoration: BoxDecoration(
                          color: isCurrent
                              ? AppColors.skyBlue.withValues(alpha: 0.16)
                              : (s.isHeading
                                  ? const Color(0xFFF8FAFC)
                                  : Colors.white),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isCurrent
                                ? AppColors.skyBlueDark
                                : AppColors.borderSoft,
                            width: isCurrent ? 2.2 : 1.0,
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (isCurrent)
                              Padding(
                                padding: const EdgeInsets.only(right: 10, top: 2),
                                child: Icon(
                                  _isPlaying
                                      ? Icons.graphic_eq_rounded
                                      : Icons.bookmark_rounded,
                                  color: AppColors.skyBlueDark,
                                  size: 20,
                                ),
                              ),
                            Expanded(
                              child: Text(
                                s.text,
                                style: TextStyle(
                                  fontSize: s.isHeading ? 16.5 : 15.5,
                                  fontWeight: (s.isHeading || isCurrent)
                                      ? FontWeight.w800
                                      : FontWeight.w500,
                                  height: 1.5,
                                  color: AppColors.inkDark,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'p.${s.pageNumber}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.inkMuted,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),

        // Bottom Natural Reader Media Control Deck
        Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(
              top: BorderSide(color: AppColors.borderSoft, width: 1.5),
            ),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 780),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Voice picker & speed & keep awake row
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        // Voice picker dropdown button
                        PopupMenuButton<MascotId>(
                          tooltip: 'Pick Natural Reader Voice',
                          onSelected: (m) {
                            setState(() => _selectedVoice = m);
                            _saveCurrentPosition();
                            if (_isPlaying) {
                              _jumpToSentence(_currentIndex);
                            }
                          },
                          itemBuilder: (_) => _readerVoices.map((m) {
                            final prof = kMascots[m]!;
                            return PopupMenuItem<MascotId>(
                              value: m,
                              child: Row(
                                children: [
                                  MascotFaceBadge(
                                    mascotId: m,
                                    size: 28,
                                    animatePop: false,
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    prof.displayName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                MascotFaceBadge(
                                  mascotId: _selectedVoice,
                                  size: 24,
                                  animatePop: false,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  kMascots[_selectedVoice]!.displayName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12.5,
                                  ),
                                ),
                                const Icon(Icons.arrow_drop_down_rounded, size: 18),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Speed selector chips (0.75x - 1.75x)
                        ..._speedOptions.map((sp) {
                          final active = (_speed - sp).abs() < 0.01;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: Text('${sp}x'),
                              selected: active,
                              visualDensity: VisualDensity.compact,
                              onSelected: (_) {
                                setState(() => _speed = sp);
                                _saveCurrentPosition();
                                if (_isPlaying) {
                                  _jumpToSentence(_currentIndex);
                                }
                              },
                            ),
                          );
                        }),
                        const SizedBox(width: 6),

                        // Keep Screen Awake toggle
                        FilterChip(
                          avatar: Icon(
                            _keepScreenAwake
                                ? Icons.wb_sunny_rounded
                                : Icons.nightlight_round,
                            size: 16,
                          ),
                          label: const Text('Keep Awake'),
                          selected: _keepScreenAwake,
                          visualDensity: VisualDensity.compact,
                          onSelected: (v) {
                            setState(() => _keepScreenAwake = v);
                            if (_isPlaying) _setWakelock(v);
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Transport buttons: Prev, -15s, Play/Pause, +15s, Next
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton.filledTonal(
                        tooltip: 'Previous sentence',
                        onPressed: _currentIndex > 0
                            ? () => _jumpToSentence(_currentIndex - 1)
                            : null,
                        icon: const Icon(Icons.skip_previous_rounded),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () => _skipSeconds(-15),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                        ),
                        child: const Text('-15s',
                            style: TextStyle(fontWeight: FontWeight.w800)),
                      ),
                      const SizedBox(width: 12),
                      QuestButton(
                        label: _isPlaying ? 'Pause' : 'Read Aloud',
                        icon: _isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        color: _isPlaying
                            ? AppColors.streakOrange
                            : AppColors.primaryGreen,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 22,
                          vertical: 12,
                        ),
                        onPressed: _isPlaying ? _stopPlayback : _startPlayback,
                      ),
                      const SizedBox(width: 12),
                      OutlinedButton(
                        onPressed: () => _skipSeconds(15),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                        ),
                        child: const Text('+15s',
                            style: TextStyle(fontWeight: FontWeight.w800)),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filledTonal(
                        tooltip: 'Next sentence',
                        onPressed: _currentIndex + 1 < total
                            ? () => _jumpToSentence(_currentIndex + 1)
                            : null,
                        icon: const Icon(Icons.skip_next_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Voice: ${voiceProfile.lockedVoiceSummary} · Space = Play/Pause · Position synced',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
        ),
      ),
    );
  }
}
