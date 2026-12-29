import 'dart:convert';
import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:ascpi_quest/models/category_info.dart';
import 'package:ascpi_quest/services/content_repository.dart';

enum ReaderSentenceKind { heading, cutoff, pearl, bullet, body }

class ReaderSentence {
  final int index;
  final int pageNumber;
  final String text;
  final bool isHeading;
  final ReaderSentenceKind kind;

  const ReaderSentence({
    required this.index,
    required this.pageNumber,
    required this.text,
    this.isHeading = false,
    this.kind = ReaderSentenceKind.body,
  });

  bool get isHighYieldSummary =>
      isHeading ||
      kind == ReaderSentenceKind.cutoff ||
      kind == ReaderSentenceKind.pearl ||
      kind == ReaderSentenceKind.bullet;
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

/// Top-level worker for off-thread PDF/text extraction via `compute()`.
ReaderDocument _extractDocumentInIsolate(Map<String, Object> args) {
  return PdfTextExtractor.fromBytes(
    fileName: args['fileName'] as String,
    bytes: args['bytes'] as Uint8List,
  );
}

/// Pure-Dart, 100% open-source PDF & text sentence extractor with automatic
/// Smart Study Note structuring (headings, clinical cutoffs/reference ranges, pearls, bullets).
class PdfTextExtractor {
  static final RegExp _cutoffRe = RegExp(
    r'(\d+(\.\d+)?\s*(mg/dL|g/dL|mmol/L|mEq/L|U/L|IU/L|ng/mL|pg/mL|µL|uL|mmHg|sec|seconds|%|°C|x\s*10\^)|pH\s*[<>≤≥]?\s*\d|reference range|cutoff|normal range|critical value|[<>≤≥]\s*\d+(\.\d+)?)',
    caseSensitive: false,
  );

  static ReaderSentenceKind _classifySentence(String text, {bool heading = false}) {
    if (heading) return ReaderSentenceKind.heading;
    final lower = text.toLowerCase();
    if (lower.startsWith('clinical pearl:') ||
        lower.startsWith('key answer:') ||
        lower.startsWith('high-yield:')) {
      return ReaderSentenceKind.pearl;
    }
    if (_cutoffRe.hasMatch(text)) {
      return ReaderSentenceKind.cutoff;
    }
    if (text.startsWith('•') ||
        text.startsWith('- ') ||
        text.contains(': ') && text.indexOf(': ') < 38) {
      return ReaderSentenceKind.bullet;
    }
    return ReaderSentenceKind.body;
  }

  /// Extracts a local `.pdf`, `.txt`, or `.md` file off the main UI thread via `compute()`.
  static Future<ReaderDocument> fromBytesAsync({
    required String fileName,
    required Uint8List bytes,
  }) {
    if (kIsWeb) {
      return Future<ReaderDocument>.value(
        fromBytes(fileName: fileName, bytes: bytes),
      );
    }
    return compute(_extractDocumentInIsolate, <String, Object>{
      'fileName': fileName,
      'bytes': bytes,
    });
  }

  /// Builds a clean, structured Study Notes & Natural-Reader guide directly from any
  /// of the 7 verified ASCPi JSON banks.
  static ReaderDocument buildBuiltInStudyGuide(
    CategoryInfo cat,
    ContentRepository repo,
  ) {
    final sentences = <ReaderSentence>[];
    int idx = 0;

    void addLine(
      String text, {
      int page = 1,
      bool heading = false,
      ReaderSentenceKind? kindOverride,
    }) {
      final cleaned = text.trim();
      if (cleaned.isEmpty) return;
      sentences.add(
        ReaderSentence(
          index: idx++,
          pageNumber: page,
          text: cleaned,
          isHeading: heading,
          kind: kindOverride ?? _classifySentence(cleaned, heading: heading),
        ),
      );
    }

    addLine(
      '${cat.name} Complete ASCPi Study Notes · Exam Weight ${cat.weightLabel}',
      page: 1,
      heading: true,
    );

    final fcs = repo.flashcardsForCategory(cat.id);
    if (fcs.isNotEmpty) {
      addLine(
        'Section 1: High-Yield Clinical Flash-Teach Takeaways (${fcs.length} concepts)',
        page: 1,
        heading: true,
      );
      for (int i = 0; i < fcs.length; i++) {
        final fc = fcs[i];
        final page = (i ~/ 10) + 1;
        addLine('${fc.subtopic}: ${fc.front}', page: page, heading: true);
        for (final s in _splitSentences(fc.back)) {
          final k = _cutoffRe.hasMatch(s)
              ? ReaderSentenceKind.cutoff
              : ReaderSentenceKind.bullet;
          addLine(s, page: page, kindOverride: k);
        }
      }
    }

    final qs = repo.questionsForCategory(cat.id);
    if (qs.isNotEmpty) {
      final startPage = (fcs.length ~/ 10) + 2;
      addLine(
        'Section 2: Clinical Vignettes, Cutoffs & Rationales (${qs.length} cases)',
        page: startPage,
        heading: true,
      );
      for (int i = 0; i < qs.length; i++) {
        final q = qs[i];
        final page = startPage + (i ~/ 8);
        addLine('Case ${i + 1} — ${q.subtopic}', page: page, heading: true);
        for (final s in _splitSentences(q.question)) {
          addLine(s, page: page);
        }
        addLine(
          'Key Answer: ${q.options[q.correctIndex]}.',
          page: page,
          kindOverride: ReaderSentenceKind.pearl,
        );
        for (final s in _splitSentences(q.explanation)) {
          addLine(s, page: page);
        }
        addLine(
          'Clinical Pearl: ${q.clinicalPearl}',
          page: page,
          kindOverride: ReaderSentenceKind.pearl,
        );
      }
    }

    return ReaderDocument(
      id: 'builtin_${cat.id}',
      title: '${cat.name} Study Notes',
      sourceLabel:
          'Built-in Verified ASCPi Bank (${fcs.length} cards · ${qs.length} cases)',
      sentences: sentences,
    );
  }

  /// Parses a user-selected `.txt`, `.md`, or `.pdf` file into structured readable sentences,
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
          final isShortTitle = s.length <= 72 &&
              !s.endsWith('.') &&
              !s.endsWith('?') &&
              !s.endsWith('!');
          result.add(
            ReaderSentence(
              index: idx++,
              pageNumber: p,
              text: s,
              isHeading: isShortTitle,
              kind: _classifySentence(s, heading: isShortTitle),
            ),
          );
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
      if (s.length > 260 && s.contains('; ')) {
        out.addAll(s.split('; ').map((e) => e.trim()).where((e) => e.isNotEmpty));
      } else {
        out.add(s);
      }
    }
    return out;
  }

  static String _extractTextFromPdfBytes(Uint8List bytes) {
    final latin = latin1.decode(bytes, allowInvalid: true);
    final out = StringBuffer();
    final streamRe = RegExp(r'stream\r?\n([\s\S]*?)\r?\nendstream');
    int pageGuess = 1;

    for (final m in streamRe.allMatches(latin)) {
      final rawStream = m.group(1);
      if (rawStream == null || rawStream.isEmpty) continue;
      String decoded = rawStream;

      try {
        final rawBytes = Uint8List.fromList(rawStream.codeUnits);
        final inflated = const ZLibDecoder().decodeBytes(rawBytes);
        decoded = latin1.decode(inflated, allowInvalid: true);
      } catch (_) {}

      if (!decoded.contains('BT') ||
          (!decoded.contains('Tj') && !decoded.contains('TJ'))) {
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
