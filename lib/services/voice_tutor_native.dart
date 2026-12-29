import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:archive/archive_io.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa_onnx;
import 'package:ascpi_quest/services/mascot_voice_profiles.dart';
import 'package:ascpi_quest/services/voice_tutor_interface.dart';

VoicePlatformBackend createVoiceBackend() => _SherpaOnnxNativeBackend();

class _VerifiedModelPaths {
  final String rootDir;
  final String modelPath;
  final String voicesPath;
  final String tokensPath;
  final String dataDir;
  final String lexiconPath;

  const _VerifiedModelPaths({
    required this.rootDir,
    required this.modelPath,
    required this.voicesPath,
    required this.tokensPath,
    required this.dataDir,
    required this.lexiconPath,
  });
}

/// Writes normalized mono [-1, 1] Float32 PCM samples into a standard 16-bit PCM RIFF WAV file.
void _writePcm16WavFile({
  required String filePath,
  required Float32List samples,
  required int sampleRate,
}) {
  final numSamples = samples.length;
  final dataSize = numSamples * 2;
  final fileSize = 36 + dataSize;
  final buffer = ByteData(44 + dataSize);

  void writeAscii(int offset, String s) {
    for (int i = 0; i < s.length; i++) {
      buffer.setUint8(offset + i, s.codeUnitAt(i));
    }
  }

  // RIFF header
  writeAscii(0, 'RIFF');
  buffer.setUint32(4, fileSize, Endian.little);
  writeAscii(8, 'WAVE');

  // fmt chunk
  writeAscii(12, 'fmt ');
  buffer.setUint32(16, 16, Endian.little); // PCM fmt chunk size
  buffer.setUint16(20, 1, Endian.little); // AudioFormat = 1 (PCM)
  buffer.setUint16(22, 1, Endian.little); // Mono
  buffer.setUint32(24, sampleRate, Endian.little);
  buffer.setUint32(28, sampleRate * 2, Endian.little); // ByteRate
  buffer.setUint16(32, 2, Endian.little); // BlockAlign
  buffer.setUint16(34, 16, Endian.little); // BitsPerSample

  // data chunk
  writeAscii(36, 'data');
  buffer.setUint32(40, dataSize, Endian.little);

  int offset = 44;
  for (int i = 0; i < numSamples; i++) {
    final clamped = samples[i].clamp(-1.0, 1.0);
    final pcm16 = (clamped * 32767.0).round().clamp(-32768, 32767);
    buffer.setInt16(offset, pcm16, Endian.little);
    offset += 2;
  }

  File(filePath).writeAsBytesSync(buffer.buffer.asUint8List(), flush: true);
}

/// Pure-Dart `.tar.bz2` extraction runner executed inside a background `Isolate.run`.
Future<void> _extractTarBz2InIsolate(Map<String, String> args) async {
  final archivePath = args['archivePath']!;
  final outDir = args['outDir']!;
  await extractFileToDisk(archivePath, outDir);
}

/// Long-lived background Isolate worker that keeps `sherpa_onnx.OfflineTts` warm in memory
/// so every sentence synthesizes quickly without blocking the 60fps UI thread.
void _ttsWorkerIsolateMain(SendPort mainSendPort) {
  final workerReceive = ReceivePort();
  mainSendPort.send(workerReceive.sendPort);

  sherpa_onnx.OfflineTts? tts;

  workerReceive.listen((dynamic raw) {
    if (raw is! Map<String, Object?>) return;
    final replyPort = raw['replyPort'] as SendPort;
    final cmd = raw['cmd'] as String;

    if (cmd == 'init') {
      try {
        tts?.free();
        tts = null;

        sherpa_onnx.initBindings();

        final kokoro = sherpa_onnx.OfflineTtsKokoroModelConfig(
          model: raw['modelPath'] as String,
          voices: raw['voicesPath'] as String,
          tokens: raw['tokensPath'] as String,
          // ignore: deprecated_member_use
          dataDir: raw['dataDir'] as String,
          lexicon: raw['lexiconPath'] as String,
          lang: 'en',
          lengthScale: 1.0,
        );
        final modelCfg = sherpa_onnx.OfflineTtsModelConfig(
          kokoro: kokoro,
          numThreads: 2,
          debug: false,
          provider: 'cpu',
        );
        final cfg = sherpa_onnx.OfflineTtsConfig(
          model: modelCfg,
          maxNumSentences: 1,
        );

        tts = sherpa_onnx.OfflineTts(cfg);
        replyPort.send(<String, Object?>{
          'ok': true,
          'sampleRate': tts!.sampleRate,
          'numSpeakers': tts!.numSpeakers,
        });
      } catch (e) {
        replyPort.send(<String, Object?>{
          'ok': false,
          'error': e.toString(),
        });
      }
      return;
    }

    if (cmd == 'synthesize') {
      if (tts == null) {
        replyPort.send(<String, Object?>{
          'ok': false,
          'error': 'OfflineTts engine is not initialized.',
        });
        return;
      }
      try {
        final text = raw['text'] as String;
        final sid = raw['sid'] as int;
        final speed = (raw['speed'] as double).clamp(0.70, 1.75);
        final pitch = (raw['pitch'] as double).clamp(0.75, 1.25);
        final outWavPath = raw['outWavPath'] as String;

        // Compensate generation speed by pitch so net speaking rate stays accurate
        // while the RIFF WAV sample rate shifts pitch naturally with zero artifacts.
        final genSpeed = (speed / pitch).clamp(0.65, 1.70);
        final audio = tts!.generate(text: text, sid: sid, speed: genSpeed);
        if (audio.samples.isEmpty || audio.sampleRate <= 0) {
          replyPort.send(<String, Object?>{
            'ok': false,
            'error': 'Sherpa-ONNX returned empty audio samples.',
          });
          return;
        }

        final effectiveRate =
            (audio.sampleRate * pitch).round().clamp(8000, 48000);
        _writePcm16WavFile(
          filePath: outWavPath,
          samples: audio.samples,
          sampleRate: effectiveRate,
        );

        replyPort.send(<String, Object?>{
          'ok': true,
          'wavPath': outWavPath,
          'sampleRate': audio.sampleRate,
          'sampleCount': audio.samples.length,
        });
      } catch (e) {
        replyPort.send(<String, Object?>{
          'ok': false,
          'error': e.toString(),
        });
      }
      return;
    }

    if (cmd == 'dispose') {
      try {
        tts?.free();
      } catch (_) {}
      tts = null;
      replyPort.send(<String, Object?>{'ok': true});
      workerReceive.close();
    }
  });
}

/// Real Sherpa-ONNX Kokoro-82M (`kokoro-int8-multi-lang-v1_0`) multi-speaker offline TTS engine
/// for Windows x64, Windows ARM64, macOS, Linux, Android, and iOS.
class _SherpaOnnxNativeBackend implements VoicePlatformBackend {
  static const String defaultModelId = 'kokoro-int8-multi-lang-v1_0';
  static const String modelArchiveUrl =
      'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/kokoro-int8-multi-lang-v1_0.tar.bz2';

  bool _engineReady = false;
  int _numSpeakers = 53;
  int _sampleRate = 24000;
  String _engineStatus = 'Not Downloaded';
  String _verificationStatus = 'Not Installed';
  String? _lastError;
  bool _cancelled = false;
  int _wavCounter = 0;

  Isolate? _workerIsolate;
  SendPort? _workerSendPort;
  AudioPlayer? _audioPlayer;
  Completer<void>? _playbackCompleter;

  @override
  String get engineLabel => _engineReady
      ? 'Sherpa-ONNX Kokoro-82M int8 (Native Offline)'
      : 'Sherpa-ONNX Kokoro-82M int8 ($_engineStatus)';

  @override
  String get modelName => defaultModelId;

  @override
  bool get supportsModelDownload => true;

  @override
  bool get isModelReady => _engineReady;

  @override
  int get numSpeakers => _numSpeakers;

  @override
  int get sampleRate => _sampleRate;

  @override
  String get engineStatusLabel => _engineStatus;

  @override
  String get verificationStatus => _verificationStatus;

  @override
  String? get lastError => _lastError;

  @override
  String get diagnosticSummary =>
      'Engine: $_engineStatus | Model: $_verificationStatus | Sample Rate: $_sampleRate Hz | Speakers: $_numSpeakers';

  Future<Directory> _getKokoroRootDir() async {
    final base = await getApplicationSupportDirectory();
    final dir = Directory(
      '${base.path}${Platform.pathSeparator}sherpa_models${Platform.pathSeparator}kokoro',
    );
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Explicitly checks that ALL 4 required Kokoro model components exist and are non-empty:
  /// 1. `model.int8.onnx` (or `model.onnx`)
  /// 2. `voices.bin`
  /// 3. `tokens.txt`
  /// 4. `espeak-ng-data/` directory (non-empty)
  /// Plus resolves `lexicon-us-en.txt` / `lexicon-gb-en.txt` for sherpa_onnx v2.0 phonemization.
  Future<({ _VerifiedModelPaths? paths, String? missingReason })>
      _verifyExtractedFiles(Directory root) async {
    if (!await root.exists()) {
      return (paths: null, missingReason: 'Missing model directory: sherpa_models/kokoro');
    }

    // Archive extracts into either root/ directly or root/kokoro-int8-multi-lang-v1_0/
    final candidates = <Directory>[root];
    await for (final entity in root.list(followLinks: false)) {
      if (entity is Directory && !entity.path.endsWith('espeak-ng-data')) {
        candidates.add(entity);
      }
    }

    Directory? modelDir;
    File? modelFile;
    for (final dir in candidates) {
      final int8 = File('${dir.path}${Platform.pathSeparator}model.int8.onnx');
      final fp32 = File('${dir.path}${Platform.pathSeparator}model.onnx');
      if (await int8.exists() && await int8.length() > 1024 * 1024) {
        modelDir = dir;
        modelFile = int8;
        break;
      }
      if (await fp32.exists() && await fp32.length() > 1024 * 1024) {
        modelDir = dir;
        modelFile = fp32;
        break;
      }
    }

    if (modelDir == null || modelFile == null) {
      return (
        paths: null,
        missingReason: 'Missing required file: model.int8.onnx (or model.onnx)',
      );
    }

    final voicesFile = File('${modelDir.path}${Platform.pathSeparator}voices.bin');
    if (!await voicesFile.exists() || await voicesFile.length() < 1024) {
      return (paths: null, missingReason: 'Missing required file: voices.bin');
    }

    final tokensFile = File('${modelDir.path}${Platform.pathSeparator}tokens.txt');
    if (!await tokensFile.exists() || await tokensFile.length() < 64) {
      return (paths: null, missingReason: 'Missing required file: tokens.txt');
    }

    final espeakDir = Directory('${modelDir.path}${Platform.pathSeparator}espeak-ng-data');
    if (!await espeakDir.exists() || (await espeakDir.list().isEmpty)) {
      return (
        paths: null,
        missingReason: 'Missing required directory: espeak-ng-data/',
      );
    }

    // Collect English lexicon files bundled inside kokoro-int8-multi-lang-v1_0
    final lexicons = <String>[];
    for (final name in const ['lexicon-us-en.txt', 'lexicon-gb-en.txt']) {
      final lf = File('${modelDir.path}${Platform.pathSeparator}$name');
      if (await lf.exists() && await lf.length() > 64) {
        lexicons.add(lf.path);
      }
    }

    return (
      paths: _VerifiedModelPaths(
        rootDir: modelDir.path,
        modelPath: modelFile.path,
        voicesPath: voicesFile.path,
        tokensPath: tokensFile.path,
        dataDir: espeakDir.path,
        lexiconPath: lexicons.join(','),
      ),
      missingReason: null,
    );
  }

  Future<SendPort> _ensureWorkerIsolate() async {
    if (_workerSendPort != null) return _workerSendPort!;
    final readyPort = ReceivePort();
    _workerIsolate = await Isolate.spawn(_ttsWorkerIsolateMain, readyPort.sendPort);
    _workerSendPort = await readyPort.first as SendPort;
    readyPort.close();
    return _workerSendPort!;
  }

  Future<Map<String, Object?>> _sendWorkerCommand(
    Map<String, Object?> payload,
  ) async {
    final sendPort = await _ensureWorkerIsolate();
    final replyPort = ReceivePort();
    sendPort.send(<String, Object?>{
      ...payload,
      'replyPort': replyPort.sendPort,
    });
    final resp = await replyPort.first as Map<String, Object?>;
    replyPort.close();
    return resp;
  }

  Future<bool> _initNativeEngine(_VerifiedModelPaths paths) async {
    final resp = await _sendWorkerCommand(<String, Object?>{
      'cmd': 'init',
      'modelPath': paths.modelPath,
      'voicesPath': paths.voicesPath,
      'tokensPath': paths.tokensPath,
      'dataDir': paths.dataDir,
      'lexiconPath': paths.lexiconPath,
    });
    if (resp['ok'] == true) {
      _sampleRate = (resp['sampleRate'] as int? ?? 24000).clamp(8000, 48000);
      _numSpeakers = (resp['numSpeakers'] as int? ?? 53).clamp(1, 1000);
      _engineReady = true;
      _engineStatus = 'Ready';
      _verificationStatus = 'Verified';
      _lastError = null;
      return true;
    }
    _engineReady = false;
    _engineStatus = 'Init Failed';
    _verificationStatus = 'Engine Error';
    _lastError = 'Sherpa-ONNX initialization failed: ${resp['error']}';
    return false;
  }

  @override
  Future<void> checkInstalledModel() async {
    try {
      final root = await _getKokoroRootDir();
      final check = await _verifyExtractedFiles(root);
      if (check.paths == null) {
        _engineReady = false;
        _engineStatus = 'Not Downloaded';
        _verificationStatus = 'Not Installed';
        return;
      }
      _verificationStatus = 'Verified';
      _engineStatus = 'Initializing...';
      await _initNativeEngine(check.paths!);
    } catch (e) {
      _engineReady = false;
      _engineStatus = 'Error';
      _lastError = e.toString();
    }
  }

  Future<bool> _trySystemTarExtract(String archivePath, String outDir) async {
    if (!Platform.isWindows && !Platform.isMacOS && !Platform.isLinux) {
      return false;
    }
    try {
      final res = await Process.run(
        'tar',
        ['-xjf', archivePath, '-C', outDir],
      );
      return res.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> downloadModel({
    required void Function(VoiceDownloadProgress progress) onProgress,
  }) async {
    _lastError = null;
    _engineReady = false;
    _engineStatus = 'Downloading';
    _verificationStatus = 'Pending';

    final kokoroDir = await _getKokoroRootDir();
    final tempArchive = File(
      '${kokoroDir.parent.path}${Platform.pathSeparator}kokoro_model.tar.bz2',
    );

    final client = http.Client();
    try {
      onProgress(const VoiceDownloadProgress(
        fraction: 0.0,
        downloadedBytes: 0,
        totalBytes: 0,
        stage: 'downloading',
      ));

      final request = http.Request('GET', Uri.parse(modelArchiveUrl));
      final response = await client.send(request);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException(
          'Failed to download Kokoro archive (HTTP ${response.statusCode})',
        );
      }

      final totalBytes = response.contentLength ?? 0;
      final sink = tempArchive.openWrite();
      int received = 0;
      DateTime lastEmit = DateTime.now();

      await for (final chunk in response.stream) {
        sink.add(chunk);
        received += chunk.length;
        final now = DateTime.now();
        if (now.difference(lastEmit).inMilliseconds >= 120 ||
            (totalBytes > 0 && received >= totalBytes)) {
          lastEmit = now;
          final frac = totalBytes > 0
              ? ((received / totalBytes) * 0.80).clamp(0.0, 0.80)
              : 0.40;
          onProgress(VoiceDownloadProgress(
            fraction: frac,
            downloadedBytes: received,
            totalBytes: totalBytes,
            stage: 'downloading',
          ));
        }
      }
      await sink.flush();
      await sink.close();

      if (!await tempArchive.exists() || await tempArchive.length() < 10 * 1024 * 1024) {
        throw const FileSystemException(
          'Downloaded archive is incomplete or corrupted (under 10 MB).',
        );
      }

      // Clean target folder before extraction so stale partial files never interfere
      if (await kokoroDir.exists()) {
        await kokoroDir.delete(recursive: true);
      }
      await kokoroDir.create(recursive: true);

      _engineStatus = 'Extracting';
      onProgress(VoiceDownloadProgress(
        fraction: 0.84,
        downloadedBytes: received,
        totalBytes: totalBytes,
        stage: 'extracting',
      ));

      final extractedByTar =
          await _trySystemTarExtract(tempArchive.path, kokoroDir.path);
      if (!extractedByTar) {
        await Isolate.run<void>(
          () => _extractTarBz2InIsolate({
            'archivePath': tempArchive.path,
            'outDir': kokoroDir.path,
          }),
        );
      }

      // Remove compressed archive to reclaim ~126 MB disk space
      try {
        if (await tempArchive.exists()) {
          await tempArchive.delete();
        }
      } catch (_) {}

      _engineStatus = 'Verifying';
      onProgress(VoiceDownloadProgress(
        fraction: 0.94,
        downloadedBytes: received,
        totalBytes: totalBytes,
        stage: 'verifying',
      ));

      // Explicitly verify every required component exists and is non-empty on disk
      final verified = await _verifyExtractedFiles(kokoroDir);
      if (verified.paths == null) {
        _verificationStatus = verified.missingReason ?? 'Verification Failed';
        _engineStatus = 'Error';
        _lastError = verified.missingReason;
        throw StateError(verified.missingReason ?? 'Model files missing after extraction.');
      }

      // Initialize real sherpa_onnx.OfflineTts inside the background worker Isolate
      final ok = await _initNativeEngine(verified.paths!);
      if (!ok) {
        throw StateError(_lastError ?? 'Sherpa-ONNX failed to initialize.');
      }

      onProgress(VoiceDownloadProgress(
        fraction: 1.0,
        downloadedBytes: received,
        totalBytes: totalBytes,
        stage: 'ready',
      ));
    } catch (e) {
      _engineReady = false;
      _engineStatus = 'Error';
      _lastError = e.toString().replaceFirst('Bad state: ', '');
      rethrow;
    } finally {
      client.close();
    }
  }

  AudioPlayer _getOrCreatePlayer() {
    _audioPlayer ??= AudioPlayer();
    return _audioPlayer!;
  }

  @override
  Future<void> speak(String text, MascotVoiceProfile profile) async {
    if (profile.soundEffectOnly || text.trim().isEmpty) return;
    _cancelled = false;

    if (!_engineReady) {
      await checkInstalledModel();
      if (!_engineReady) return;
    }

    await stop();
    _cancelled = false;

    final safeSid = profile.resolveSpeakerId(_numSpeakers);
    final tempDir = await getTemporaryDirectory();
    _wavCounter = (_wavCounter + 1) % 8;
    final wavPath =
        '${tempDir.path}${Platform.pathSeparator}ascpi_tts_$_wavCounter.wav';

    final resp = await _sendWorkerCommand(<String, Object?>{
      'cmd': 'synthesize',
      'text': text.trim(),
      'sid': safeSid,
      'speed': profile.speed,
      'pitch': profile.pitch,
      'outWavPath': wavPath,
    });

    if (_cancelled) return;

    if (resp['ok'] != true) {
      _lastError = 'TTS synthesis error: ${resp['error']}';
      return;
    }

    final file = File(wavPath);
    if (!await file.exists() || await file.length() <= 44) {
      _lastError = 'Synthesized WAV file was empty.';
      return;
    }

    final player = _getOrCreatePlayer();
    final completer = Completer<void>();
    _playbackCompleter = completer;

    late final StreamSubscription<void> sub;
    sub = player.onPlayerComplete.listen((_) {
      if (!completer.isCompleted) completer.complete();
    });

    try {
      await player.setReleaseMode(ReleaseMode.stop);
      await player.play(DeviceFileSource(wavPath));
      await completer.future.timeout(
        const Duration(seconds: 45),
        onTimeout: () {},
      );
    } finally {
      await sub.cancel();
      if (_playbackCompleter == completer) {
        _playbackCompleter = null;
      }
    }
  }

  @override
  Future<void> stop() async {
    _cancelled = true;
    try {
      await _audioPlayer?.stop();
    } catch (_) {}
    if (_playbackCompleter != null && !_playbackCompleter!.isCompleted) {
      _playbackCompleter!.complete();
    }
    _playbackCompleter = null;
  }

  void dispose() {
    _workerIsolate?.kill(priority: Isolate.immediate);
    _workerIsolate = null;
    _workerSendPort = null;
  }
}
