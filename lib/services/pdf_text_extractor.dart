import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:ascpi_quest/models/category_info.dart';
import 'package:ascpi_quest/services/content_repository.dart';

class ReaderSentence {
  final int index;
  final int pageNumber;
  final String text;
  final bool isHeading;

  const ReaderSentence({
    required this.index,
    required this.pageNumber,
    required this.text,
    this.isHeading = false,
  });
}

class ReaderDocument {
  final String id;
  final String title;
  final String sourceLabel;
  final List<ReaderSentence> sentences;

  const ReaderDocument({
    required this.id,
    required this.title,
    required this.sourceLabel,
    required this.sentences,
  });
}

/// Pure-Dart, 100% open-source PDF & text sentence extractor (works on Web, Windows,
/// Android, and iOS with zero native FFI issues).
class PdfTextExtractor {
  /// Builds a clean, Natural-Reader-ready study guide directly from any of the
  /// 7 verified ASCPi JSON banks so Raveena can listen right away without importing files.
  static ReaderDocument buildBuiltInStudyGuide(
    CategoryInfo cat,
    ContentRepository repo,
  ) {
    final sentences = <ReaderSentence>[];
    int idx = 0;

    void addLine(String text, {int page = 1, bool heading = false}) {
      final cleaned = text.trim();
      if (cleaned.isEmpty) return;
      sentences.add(
        ReaderSentence(
          index: idx++,
          pageNumber: page,
          text: cleaned,
          isHeading: heading,
        ),
      );
    }

    addLine(
      '${cat.name} Complete ASCPi Audio Study Guide. Exam weight: ${cat.weightLabel}.',
      page: 1,
      heading: true,
    );

    final fcs = repo.flashcardsForCategory(cat.id);
    if (fcs.isNotEmpty) {
      addLine('Part 1: High-Yield Clinical Flash-Teach Pearls (${fcs.length} concepts).',
          page: 1, heading: true);
      for (int i = 0; i < fcs.length; i++) {
        final fc = fcs[i];
        final page = (i ~/ 10) + 1;
        addLine('${fc.subtopic}: ${fc.front}', page: page, heading: true);
        for (final s in _splitSentences(fc.back)) {
          addLine(s, page: page);
        }
      }
    }

    final qs = repo.questionsForCategory(cat.id);
    if (qs.isNotEmpty) {
      final startPage = (fcs.length ~/ 10) + 2;
      addLine('Part 2: Clinical Vignettes & High-Yield Rationales (${qs.length} cases).',
          page: startPage, heading: true);
      for (int i = 0; i < qs.length; i++) {
        final q = qs[i];
        final page = startPage + (i ~/ 8);
        addLine('Case ${i + 1} — ${q.subtopic}.', page: page, heading: true);
        for (final s in _splitSentences(q.question)) {
          addLine(s, page: page);
        }
        addLine('Key Answer: ${q.options[q.correctIndex]}.', page: page);
        for (final s in _splitSentences(q.explanation)) {
          addLine(s, page: page);
        }
        addLine('Clinical Pearl: ${q.clinicalPearl}', page: page);
      }
    }

    return ReaderDocument(
      id: 'builtin_${cat.id}',
      title: '${cat.name} Study Guide',
      sourceLabel: 'Built-in Verified ASCPi Bank (${fcs.length} cards · ${qs.length} cases)',
      sentences: sentences,
    );
  }

  /// Parses a user-selected `.txt`, `.md`, or `.pdf` file into clean readable sentences,
  /// automatically stripping headers, footers, and standalone page numbers.
  static ReaderDocument fromBytes({
    required String fileName,
    required Uint8List bytes,
  }) {
    final lower = fileName.toLowerCase();
    final rawText = lower.endsWith('.pdf')
        ? _extractTextFromPdfBytes(bytes)
        : utf8.decode(bytes, allowMalformed: true);

    final sentences = _parseRawDocumentToSentences(rawText);
    if (sentences.isEmpty) {
      return ReaderDocument(
        id: 'file_${fileName.hashCode.abs()}',
        title: fileName,
        sourceLabel: 'Imported File (scanned image PDF or no extractable text)',
        sentences: const [
          ReaderSentence(
            index: 0,
            pageNumber: 1,
            text:
                'No selectable text layer was detected in this PDF (it may be a scanned image PDF or use custom font encoding). Try importing an extracted .txt chunk or one of the built-in ASCPi Study Guides above!',
          ),
        ],
      );
    }

    return ReaderDocument(
      id: 'file_${fileName.hashCode.abs()}',
      title: fileName,
      sourceLabel: 'Imported File · ${sentences.length} sentences',
      sentences: sentences,
    );
  }

  static List<ReaderSentence> _parseRawDocumentToSentences(String rawText) {
    // Rejoin hyphenated line breaks and normalize line endings
    final normalized = rawText
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .replaceAll(RegExp(r'-\n([a-z])'), r'$1');

    final lines = normalized.split('\n');
    int currentPage = 1;
    final pageBuckets = <int, StringBuffer>{1: StringBuffer()};

    final pageMarkerRe = RegExp(r'^---\s*PAGE\s+(\d+)\s*---$', caseSensitive: false);
    final headerFooterRe = RegExp(
      r'^(\d+\s*[■•|]\s*CHAPTER.*|CHAPTER\s+\d+.*|\d{1,4}|[ivxlcdm]{1,6})$',
      caseSensitive: false,
    );

    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line.isEmpty) {
        pageBuckets[currentPage]!.write('\n\n');
        continue;
      }
      final pm = pageMarkerRe.firstMatch(line);
      if (pm != null) {
        currentPage = int.tryParse(pm.group(1)!) ?? (currentPage + 1);
        pageBuckets.putIfAbsent(currentPage, () => StringBuffer());
        continue;
      }
      // Skip bare page numbers and running chapter headers/footers
      if (headerFooterRe.hasMatch(line)) continue;
      pageBuckets[currentPage]!.write('$line ');
    }

    final result = <ReaderSentence>[];
    int idx = 0;
    final pages = pageBuckets.keys.toList()..sort();
    for (final p in pages) {
      final body = pageBuckets[p]!.toString();
      final paragraphs = body.split(RegExp(r'\n{2,}'));
      for (final para in paragraphs) {
        for (final s in _splitSentences(para)) {
          if (s.length < 4) continue;
          result.add(ReaderSentence(index: idx++, pageNumber: p, text: s));
        }
      }
    }
    return result;
  }

  static List<String> _splitSentences(String text) {
    final compact = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (compact.isEmpty) return const [];
    final parts = compact.split(RegExp(r'(?<=[.!?])\s+(?=[A-Z0-9"(])'));
    final out = <String>[];
    for (final p in parts) {
      final s = p.trim();
      if (s.isEmpty) continue;
      // Split overly long sentences cleanly at semicolons/clauses for smooth highlighting
      if (s.length > 260 && s.contains('; ')) {
        out.addAll(s.split('; ').map((e) => e.trim()).where((e) => e.isNotEmpty));
      } else {
        out.add(s);
      }
    }
    return out;
  }

  /// Lightweight open-source PDF content-stream extractor supporting uncompressed
  /// and FlateDecode (zlib) streams with `Tj` and `TJ` PDF text operators.
  static String _extractTextFromPdfBytes(Uint8List bytes) {
    final latin = latin1.decode(bytes, allowInvalid: true);
    final out = StringBuffer();
    final streamRe = RegExp(r'stream\r?\n([\s\S]*?)\r?\nendstream');
    int pageGuess = 1;

    for (final m in streamRe.allMatches(latin)) {
      final rawStream = m.group(1);
      if (rawStream == null || rawStream.isEmpty) continue;
      String decoded = rawStream;

      // Attempt zlib inflation (FlateDecode) cleanly using open-source `archive`
      try {
        final rawBytes = Uint8List.fromList(rawStream.codeUnits);
        final inflated = const ZLibDecoder().decodeBytes(rawBytes);
        decoded = latin1.decode(inflated, allowInvalid: true);
      } catch (_) {
        // Keep uncompressed text if not zlib-compressed
      }

      if (!decoded.contains('BT') || (!decoded.contains('Tj') && !decoded.contains('TJ'))) {
        continue;
      }

      final pageText = _extractPdfTextOperators(decoded);
      if (pageText.trim().length > 20) {
        out.writeln('--- PAGE $pageGuess ---');
        out.writeln(pageText.trim());
        pageGuess++;
      }
    }
    return out.toString();
  }

  static String _extractPdfTextOperators(String stream) {
    final buf = StringBuffer();
    final btRe = RegExp(r'BT([\s\S]*?)ET');
    final strRe = RegExp(r'\(([^()\\]*(?:\\.[^()\\]*)*)\)');

    for (final bt in btRe.allMatches(stream)) {
      final block = bt.group(1) ?? '';
      for (final sm in strRe.allMatches(block)) {
        final token = _unescapePdfString(sm.group(1) ?? '');
        if (token.isNotEmpty) {
          buf.write(token);
        }
      }
      buf.write('\n');
    }
    return buf.toString();
  }

  static String _unescapePdfString(String s) {
    return s
        .replaceAll(r'\n', '\n')
        .replaceAll(r'\r', ' ')
        .replaceAll(r'\t', ' ')
        .replaceAll(r'\(', '(')
        .replaceAll(r'\)', ')')
        .replaceAll(r'\\', r'\');
  }
}
