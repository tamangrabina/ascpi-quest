import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:ascpi_quest/models/category_info.dart';
import 'package:ascpi_quest/models/mascot.dart';
import 'package:ascpi_quest/models/user_progress.dart';
import 'package:ascpi_quest/services/pdf_text_extractor.dart';
import 'package:ascpi_quest/services/reader_audio_handler.dart';
import 'package:ascpi_quest/state/app_state.dart';
import 'package:ascpi_quest/theme/app_theme.dart';
import 'package:ascpi_quest/widgets/mascot_widgets.dart';

/// Pro Audiobook & Structured Smart Study Notes Reader Tab:
/// - Toggle between Full Text View & Smart Summary Notes View (headings, bold key terms,
///   clinical cutoff/reference range callouts, bulleted high-yield takeaways)
/// - One-tap Bookmark Sentence + Add Personal Note saved & synced across devices
/// - Continuous screen-off background playback via `audio_service` + `just_audio` + `audio_session`
///   with lock-screen Play/Pause, Prev/Next, ±15s, Bluetooth & headphone-unplug auto-pause
/// - 2-sentence lookahead WAV ring buffer for gapless offline Sherpa-ONNX narration!
class PdfReaderScreen extends StatefulWidget {
  final AppState appState;

  const PdfReaderScreen({super.key, required this.appState});

  @override
  State<PdfReaderScreen> createState() => _PdfReaderScreenState();
}

class _PdfReaderScreenState extends State<PdfReaderScreen> {
  static const List<double> _speedOptions = [0.75, 1.0, 1.25, 1.5, 1.75];
  static const List<MascotId> _readerVoices = [
    MascotId.ram,
    MascotId.shantiMaya,
    MascotId.utsav,
    MascotId.sabina,
    MascotId.sunita,
    MascotId.anita,
    MascotId.labPrincess,
  ];

  late ReaderDocument _doc;
  int _currentIndex = 0;
  bool _isPlaying = false;
  bool _smartSummaryMode = false;
  double _speed = 1.0;
  MascotId _selectedVoice = MascotId.ram;
  bool _keepScreenAwake = true;
  int _playbackGeneration = 0;
  Set<int> _bookmarkedSentences = <int>{};
  Map<String, String> _personalNotes = <String, String>{};
  final Map<int, GlobalKey> _sentenceKeys = {};
  ReaderAudioHandler? _audioHandler;

  List<ReaderSentence> get _visibleSentences {
    if (!_smartSummaryMode) return _doc.sentences;
    return _doc.sentences.where((s) {
      return s.isHighYieldSummary ||
          _bookmarkedSentences.contains(s.index) ||
          _personalNotes.containsKey('${s.index}');
    }).toList(growable: false);
  }

  @override
  void initState() {
    super.initState();
    final savedDocId = widget.appState.progress.lastReaderDocId;
    CategoryInfo initialCat = kAscpiCategories.first;
    if (savedDocId != null && savedDocId.startsWith('builtin_')) {
      final catId = savedDocId.replaceFirst('builtin_', '');
      initialCat = categoryById(catId);
    }
    _loadDocument(
      PdfTextExtractor.buildBuiltInStudyGuide(
        initialCat,
        widget.appState.content,
      ),
      restoreBookmark: true,
    );
    widget.appState.voice.setOnBecomingNoisy(() {
      if (mounted && _isPlaying) _stopPlayback();
    });
  }

  @override
  void dispose() {
    _playbackGeneration++;
    widget.appState.voice.setOnBecomingNoisy(null);
    widget.appState.voice.stop();
    _audioHandler?.setStopped();
    _setWakelock(false);
    super.dispose();
  }

  Future<void> _ensureBackgroundHandler() async {
    final handler = await ReaderBackgroundAudioBridge.ensureInitialized();
    if (handler == null) return;
    _audioHandler = handler;
    handler.onPlayRequested = () {
      if (mounted && !_isPlaying) _startPlayback();
    };
    handler.onPauseRequested = () {
      if (mounted && _isPlaying) _stopPlayback();
    };
    handler.onSkipNextRequested = () {
      if (mounted) _stepVisibleSentence(1);
    };
    handler.onSkipPreviousRequested = () {
      if (mounted) _stepVisibleSentence(-1);
    };
    handler.onFastForwardRequested = () {
      if (mounted) _skipSeconds(15);
    };
    handler.onRewindRequested = () {
      if (mounted) _skipSeconds(-15);
    };
  }

  void _syncNotificationMediaState() {
    final handler = _audioHandler;
    if (handler == null || _doc.sentences.isEmpty) return;
    final sentence = _doc.sentences[_currentIndex];
    final voiceName = kMascots[_selectedVoice]!.displayName;
    handler.updateNowPlaying(
      docId: _doc.id,
      docTitle: _doc.title,
      chapterSubtitle:
          'Page ${sentence.pageNumber} · Sentence ${_currentIndex + 1}/${_doc.sentences.length}',
      voiceLabel: voiceName,
      playing: _isPlaying,
    );
  }

  Future<void> _setWakelock(bool enable) async {
    if (kIsWeb) return;
    try {
      if (enable) {
        await WakelockPlus.enable();
      } else {
        await WakelockPlus.disable();
      }
    } catch (_) {}
  }

  void _loadDocument(ReaderDocument doc, {bool restoreBookmark = false}) {
    _stopPlayback();
    _sentenceKeys.clear();
    _doc = doc;
    _currentIndex = 0;
    _bookmarkedSentences = <int>{};
    _personalNotes = <String, String>{};

    if (restoreBookmark) {
      final bm = widget.appState.progress.readerBookmarks[doc.id];
      if (bm != null) {
        _currentIndex = bm.sentenceIndex.clamp(
          0,
          (doc.sentences.length - 1).clamp(0, 999999),
        );
        _speed = bm.speed;
        _selectedVoice = MascotId.values.firstWhere(
          (m) => m.folderName == bm.voiceMascotId,
          orElse: () => MascotId.ram,
        );
        _bookmarkedSentences = bm.bookmarkedSentences.toSet();
        _personalNotes = Map<String, String>.from(bm.personalNotes);
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> _importLocalFile() async {
    try {
      final res = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'txt', 'md'],
        withData: true,
      );
      if (res == null || res.files.isEmpty) return;
      final file = res.files.first;
      final bytes = file.bytes;
      if (bytes == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not read file bytes—try selecting a local PDF or TXT file.'),
          ),
        );
        return;
      }

      // Off-thread PDF/text extraction via compute() to keep UI at 60fps
      final doc = await PdfTextExtractor.fromBytesAsync(
        fileName: file.name,
        bytes: bytes,
      );
      _loadDocument(doc, restoreBookmark: true);
      _saveCurrentPosition();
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
    final sortedBookmarks = _bookmarkedSentences.toList()..sort();
    widget.appState.saveReaderBookmark(
      ReaderBookmark(
        docId: _doc.id,
        docTitle: _doc.title,
        pageNumber: sentence.pageNumber,
        sentenceIndex: _currentIndex,
        speed: _speed,
        voiceMascotId: _selectedVoice.folderName,
        bookmarkedSentences: sortedBookmarks,
        personalNotes: Map<String, String>.from(_personalNotes),
        updatedAt: DateTime.now().toUtc(),
      ),
    );
  }

  void _toggleBookmarkSentence(int sentenceIndex) {
    setState(() {
      if (_bookmarkedSentences.contains(sentenceIndex)) {
        _bookmarkedSentences.remove(sentenceIndex);
      } else {
        _bookmarkedSentences.add(sentenceIndex);
      }
    });
    _saveCurrentPosition();
  }

  Future<void> _editPersonalNote(ReaderSentence sentence) async {
    final key = '${sentence.index}';
    final ctrl = TextEditingController(text: _personalNotes[key] ?? '');
    final saved = await showDialog<String?>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Personal Study Note · p.${sentence.pageNumber}',
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
        ),
        content: SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                sentence.text,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.inkMuted,
                  fontStyle: FontStyle.italic,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                maxLines: 4,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Write a mnemonic, lab cutoff, or personal reminder...',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          if (_personalNotes.containsKey(key))
            TextButton(
              onPressed: () => Navigator.pop(ctx, ''),
              child: const Text(
                'Delete Note',
                style: TextStyle(color: AppColors.heartRed),
              ),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Save Note'),
          ),
        ],
      ),
    );
    ctrl.dispose();

    if (saved == null || !mounted) return;
    setState(() {
      if (saved.isEmpty) {
        _personalNotes.remove(key);
      } else {
        _personalNotes[key] = saved;
        _bookmarkedSentences.add(sentence.index);
      }
    });
    _saveCurrentPosition();
  }

  void _scrollToCurrent() {
    final key = _sentenceKeys[_currentIndex];
    final ctx = key?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 300),
        alignment: 0.35,
        curve: Curves.easeOutCubic,
      );
    }
  }

  List<int> _activeSequenceIndices() {
    final vis = _visibleSentences;
    if (vis.isEmpty) return const [];
    return vis.map((s) => s.index).toList(growable: false);
  }

  void _stepVisibleSentence(int delta) {
    final seq = _activeSequenceIndices();
    if (seq.isEmpty) return;
    int pos = seq.indexOf(_currentIndex);
    if (pos == -1) {
      pos = seq.indexWhere((idx) => idx >= _currentIndex);
      if (pos == -1) pos = seq.length - 1;
    }
    final nextPos = (pos + delta).clamp(0, seq.length - 1);
    _jumpToSentence(seq[nextPos]);
  }

  Future<void> _startPlayback() async {
    final seq = _activeSequenceIndices();
    if (seq.isEmpty) return;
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

    await _ensureBackgroundHandler();
    final gen = ++_playbackGeneration;
    setState(() => _isPlaying = true);
    if (_keepScreenAwake) {
      await _setWakelock(true);
    }

    int pos = seq.indexOf(_currentIndex);
    if (pos == -1) {
      pos = seq.indexWhere((idx) => idx >= _currentIndex);
      if (pos == -1) pos = 0;
      if (mounted) setState(() => _currentIndex = seq[pos]);
    }

    while (mounted && _isPlaying && gen == _playbackGeneration) {
      if (pos >= seq.length) {
        setState(() => _isPlaying = false);
        break;
      }
      final docIdx = seq[pos];
      if (_currentIndex != docIdx && mounted) {
        setState(() => _currentIndex = docIdx);
      }
      _saveCurrentPosition();
      _syncNotificationMediaState();
      _scrollToCurrent();

      // Pre-synthesize the next 2 sentences into the WAV ring buffer for zero-gap transitions!
      final lookaheadTexts = <String>[];
      for (int k = 1; k <= 2; k++) {
        if (pos + k < seq.length) {
          lookaheadTexts.add(_doc.sentences[seq[pos + k]].text);
        }
      }
      widget.appState.voice.prefetchNextSentences(
        _selectedVoice,
        lookaheadTexts,
        speedOverride: _speed,
      );

      final s = _doc.sentences[docIdx];
      await widget.appState.voice.speak(
        _selectedVoice,
        s.text,
        speedOverride: _speed,
        skipAnimalSfx: true,
      );

      if (!mounted || !_isPlaying || gen != _playbackGeneration) break;
      pos += 1;
    }

    if (gen == _playbackGeneration) {
      _syncNotificationMediaState();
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
    _syncNotificationMediaState();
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
    final sentenceJump = ((deltaSeconds / 5.0) * _speed).round();
    final step = sentenceJump == 0 ? (deltaSeconds > 0 ? 1 : -1) : sentenceJump;
    _stepVisibleSentence(step);
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visibleSentences;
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
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            _stepVisibleSentence(-1),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            _stepVisibleSentence(1),
      },
      child: Focus(
        autofocus: true,
        child: Column(
          children: [
            // Top Document Picker, View Mode Toggle & Import Bar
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
                  const SizedBox(height: 8),
                  // View Mode Toggle: Full Text vs Smart Summary Notes
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      ChoiceChip(
                        avatar: const Icon(Icons.article_rounded, size: 16),
                        label: Text('Full Text ($total)'),
                        selected: !_smartSummaryMode,
                        selectedColor: AppColors.primaryGreen,
                        labelStyle: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                          color: !_smartSummaryMode
                              ? Colors.white
                              : AppColors.inkDark,
                        ),
                        onSelected: (_) =>
                            setState(() => _smartSummaryMode = false),
                      ),
                      ChoiceChip(
                        avatar: const Icon(Icons.auto_awesome_rounded, size: 16),
                        label: Text(
                          'Smart Summary Notes (${_doc.sentences.where((s) => s.isHighYieldSummary || _bookmarkedSentences.contains(s.index) || _personalNotes.containsKey('${s.index}')).length})',
                        ),
                        selected: _smartSummaryMode,
                        selectedColor: AppColors.bossPurple,
                        labelStyle: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                          color: _smartSummaryMode
                              ? Colors.white
                              : AppColors.inkDark,
                        ),
                        onSelected: (_) =>
                            setState(() => _smartSummaryMode = true),
                      ),
                      if (_bookmarkedSentences.isNotEmpty)
                        Chip(
                          avatar: const Icon(
                            Icons.bookmark_rounded,
                            size: 15,
                            color: Color(0xFFD97706),
                          ),
                          label: Text(
                            '${_bookmarkedSentences.length} Saved',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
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
                              color:
                                  selected ? Colors.white : AppColors.inkDark,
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

            // Main Lazy-Built Structured Study Notes & Highlighted Reader Canvas
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 780),
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
                    itemCount: visible.length,
                    itemBuilder: (context, listIdx) {
                      final s = visible[listIdx];
                      final isCurrent = s.index == _currentIndex;
                      final isBookmarked =
                          _bookmarkedSentences.contains(s.index);
                      final noteText = _personalNotes['${s.index}'];
                      final key =
                          _sentenceKeys.putIfAbsent(s.index, () => GlobalKey());

                      return RepaintBoundary(
                        child: _StructuredNoteCard(
                          key: key,
                          sentence: s,
                          isCurrent: isCurrent,
                          isPlaying: _isPlaying,
                          isBookmarked: isBookmarked,
                          personalNote: noteText,
                          onTap: () => _jumpToSentence(s.index),
                          onToggleBookmark: () =>
                              _toggleBookmarkSentence(s.index),
                          onEditNote: () => _editPersonalNote(s),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),

            // Bottom Audiobook & Lock-Screen Media Control Deck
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
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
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
                                    const Icon(
                                      Icons.arrow_drop_down_rounded,
                                      size: 18,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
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
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton.filledTonal(
                            tooltip: 'Previous sentence',
                            onPressed: _currentIndex > 0
                                ? () => _stepVisibleSentence(-1)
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
                            child: const Text(
                              '-15s',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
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
                            onPressed:
                                _isPlaying ? _stopPlayback : _startPlayback,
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
                            child: const Text(
                              '+15s',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filledTonal(
                            tooltip: 'Next sentence',
                            onPressed: _currentIndex + 1 < total
                                ? () => _stepVisibleSentence(1)
                                : null,
                            icon: const Icon(Icons.skip_next_rounded),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Voice: ${voiceProfile.lockedVoiceSummary} · Background Audio & Lock-Screen Ready',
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

class _StructuredNoteCard extends StatelessWidget {
  final ReaderSentence sentence;
  final bool isCurrent;
  final bool isPlaying;
  final bool isBookmarked;
  final String? personalNote;
  final VoidCallback onTap;
  final VoidCallback onToggleBookmark;
  final VoidCallback onEditNote;

  const _StructuredNoteCard({
    super.key,
    required this.sentence,
    required this.isCurrent,
    required this.isPlaying,
    required this.isBookmarked,
    required this.personalNote,
    required this.onTap,
    required this.onToggleBookmark,
    required this.onEditNote,
  });

  static final RegExp _keyTermRe = RegExp(
    r'(\b(?:Clinical Pearl|Key Answer|ABO|Rh|IgG|IgM|DAT|IAT|CBC|MCV|MCH|MCHC|RDW|PT|aPTT|INR|DIC|vWD|Hemophilia|Albumin|Bilirubin|Creatinine|BUN|Troponin|LDH|ALP|AST|ALT|GGT|HbA1c|TSH|Free T4|Staphylococcus|Streptococcus|Enterococcus|Escherichia|Klebsiella|Pseudomonas|Mycobacterium|Candida|Aspergillus|Plasmodium|Giardia|CLSI|Westgard|Levey-Jennings|ELISA|PCR)\b|\d+(?:\.\d+)?\s*(?:mg/dL|g/dL|mmol/L|mEq/L|U/L|IU/L|ng/mL|pg/mL|µL|uL|mmHg|sec|%|°C))',
  );

  List<InlineSpan> _buildStyledSpans(String text, TextStyle baseStyle) {
    final colonIdx = text.indexOf(': ');
    final spans = <InlineSpan>[];
    String body = text;

    if (colonIdx > 0 && colonIdx <= 42) {
      spans.add(
        TextSpan(
          text: text.substring(0, colonIdx + 2),
          style: baseStyle.copyWith(fontWeight: FontWeight.w900),
        ),
      );
      body = text.substring(colonIdx + 2);
    }

    int last = 0;
    for (final m in _keyTermRe.allMatches(body)) {
      if (m.start > last) {
        spans.add(TextSpan(text: body.substring(last, m.start)));
      }
      spans.add(
        TextSpan(
          text: m.group(0),
          style: baseStyle.copyWith(
            fontWeight: FontWeight.w900,
            color: const Color(0xFF0F766E),
          ),
        ),
      );
      last = m.end;
    }
    if (last < body.length) {
      spans.add(TextSpan(text: body.substring(last)));
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final kind = sentence.kind;
    final isCutoff = kind == ReaderSentenceKind.cutoff;
    final isPearl = kind == ReaderSentenceKind.pearl;
    final isHeading = sentence.isHeading || kind == ReaderSentenceKind.heading;
    final isBullet = kind == ReaderSentenceKind.bullet;

    Color bg = Colors.white;
    Color border = AppColors.borderSoft;
    if (isCurrent) {
      bg = AppColors.skyBlue.withValues(alpha: 0.16);
      border = AppColors.skyBlueDark;
    } else if (isCutoff) {
      bg = const Color(0xFFFFFBEB);
      border = const Color(0xFFF59E0B);
    } else if (isPearl) {
      bg = const Color(0xFFF0FDF4);
      border = AppColors.primaryGreen;
    } else if (isHeading) {
      bg = const Color(0xFFF1F5F9);
      border = const Color(0xFFCBD5E1);
    }

    final baseStyle = TextStyle(
      fontSize: isHeading ? 16.0 : 14.8,
      fontWeight: (isHeading || isCurrent) ? FontWeight.w800 : FontWeight.w500,
      height: 1.48,
      color: AppColors.inkDark,
    );

    return Container(
      margin: EdgeInsets.only(bottom: 8, top: isHeading ? 6 : 0),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: EdgeInsets.symmetric(
            horizontal: 14,
            vertical: isHeading ? 12 : 10,
          ),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: border,
              width: isCurrent ? 2.2 : (isCutoff || isPearl ? 1.5 : 1.0),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isCutoff || isPearl)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    children: [
                      Icon(
                        isCutoff
                            ? Icons.straighten_rounded
                            : Icons.lightbulb_rounded,
                        size: 14,
                        color: isCutoff
                            ? const Color(0xFFB45309)
                            : AppColors.primaryGreenDark,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isCutoff
                            ? 'CLINICAL CUTOFF / REFERENCE RANGE'
                            : 'HIGH-YIELD TAKEAWAY',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.6,
                          color: isCutoff
                              ? const Color(0xFFB45309)
                              : AppColors.primaryGreenDark,
                        ),
                      ),
                    ],
                  ),
                ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isCurrent)
                    Padding(
                      padding: const EdgeInsets.only(right: 8, top: 2),
                      child: Icon(
                        isPlaying
                            ? Icons.graphic_eq_rounded
                            : Icons.play_circle_fill_rounded,
                        color: AppColors.skyBlueDark,
                        size: 19,
                      ),
                    )
                  else if (isBullet)
                    const Padding(
                      padding: EdgeInsets.only(right: 8, top: 1),
                      child: Text(
                        '•',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                          color: AppColors.primaryGreenDark,
                        ),
                      ),
                    ),
                  Expanded(
                    child: RichText(
                      text: TextSpan(
                        style: baseStyle,
                        children: _buildStyledSpans(sentence.text, baseStyle),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'p.${sentence.pageNumber}',
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: AppColors.inkMuted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          InkWell(
                            onTap: onToggleBookmark,
                            borderRadius: BorderRadius.circular(8),
                            child: Padding(
                              padding: const EdgeInsets.all(3),
                              child: Icon(
                                isBookmarked
                                    ? Icons.bookmark_rounded
                                    : Icons.bookmark_border_rounded,
                                size: 18,
                                color: isBookmarked
                                    ? const Color(0xFFD97706)
                                    : AppColors.inkMuted,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: onEditNote,
                            borderRadius: BorderRadius.circular(8),
                            child: Padding(
                              padding: const EdgeInsets.all(3),
                              child: Icon(
                                personalNote != null
                                    ? Icons.sticky_note_2_rounded
                                    : Icons.note_add_outlined,
                                size: 17,
                                color: personalNote != null
                                    ? AppColors.bossPurple
                                    : AppColors.inkMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
              if (personalNote != null && personalNote!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.bossPurple.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppColors.bossPurple.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    'My Note: $personalNote',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.bossPurple,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
