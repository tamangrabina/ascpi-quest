import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:archive/archive_io.dart';
import 'package:audio_session/audio_session.dart';
import 'package:audioplayers/audioplayers.dart' as ap;
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart' as ja;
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

  const _VerifiedModelPaths({
    required this.rootDir,
    required this.modelPath,
    required this.voicesPath,
    required this.tokensPath,
    required this.dataDir,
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

  writeAscii(0, 'RIFF');
  buffer.setUint32(4, fileSize, Endian.little);
  writeAscii(8, 'WAVE');

  writeAscii(12, 'fmt ');
  buffer.setUint32(16, 16, Endian.little);
  buffer.setUint16(20, 1, Endian.little); // PCM
  buffer.setUint16(22, 1, Endian.little); // Mono
  buffer.setUint32(24, sampleRate, Endian.little);
  buffer.setUint32(28, sampleRate * 2, Endian.little);
  buffer.setUint16(32, 2, Endian.little);
  buffer.setUint16(34, 16, Endian.little);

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

/// Pure-Dart streaming `.tar.bz2` extraction inside a background `Isolate.run`
/// (works on Android, iOS, Windows, macOS, and Linux with zero external CLI tools).
Future<void> _extractTarBz2InIsolate(Map<String, String> args) async {
  final archivePath = args['archivePath']!;
  final outDir = args['outDir']!;
  await extractFileToDisk(archivePath, outDir);
}

/// Dedicated long-lived background worker `Isolate` (`SendPort`/`ReceivePort`) that calls
/// `sherpa_onnx.initBindings()` once and keeps `OfflineTts` warm in memory so mobile & desktop
/// UI stays at a steady 60fps with zero jank.
void _ttsWorkerIsolateMain(SendPort mainSendPort) {
  final workerReceive = ReceivePort();
  mainSendPort.send(workerReceive.sendPort);

  bool bindingsReady = false;
  sherpa_onnx.OfflineTts? tts;

  workerReceive.listen((dynamic raw) {
    if (raw is! Map<String, Object?>) return;
    final replyPort = raw['replyPort'] as SendPort;
    final cmd = raw['cmd'] as String;

    if (cmd == 'init') {
      try {
        tts?.free();
        tts = null;

        if (!bindingsReady) {
          sherpa_onnx.initBindings();
          bindingsReady = true;
        }

        final kokoro = sherpa_onnx.OfflineTtsKokoroModelConfig(
          model: raw['modelPath'] as String,
          voices: raw['voicesPath'] as String,
          tokens: raw['tokensPath'] as String,
          dataDir: raw['dataDir'] as String,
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

        // Compensate generation speed by pitch so speaking cadence matches profile.speed
        // while the RIFF WAV sample rate shifts pitch cleanly with zero artifacts.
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

/// Real Sherpa-ONNX Kokoro-82M (`kokoro-en-v0_19`) multi-speaker offline TTS engine
/// for Android, iOS, Windows (x64 & ARM64), macOS, and Linux.
/// Uses `just_audio` + `audio_session` (`.playback` for iOS Silent-switch override & Android focus)
/// on mobile/macOS, and `audioplayers` on Windows/Linux for 100% native OS audio output.
class _SherpaOnnxNativeBackend implements VoicePlatformBackend {
  static const String defaultModelId = 'kokoro-en-v0_19';
  static const String modelArchiveUrl =
      'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/kokoro-en-v0_19.tar.bz2';

  bool _engineReady = false;
  int _numSpeakers = 11;
  int _sampleRate = 24000;
  int _verifiedFileCount = 0;
  String _engineStatus = 'Not Downloaded';
  String _verificationStatus = '0/4 files';
  String? _lastError;
  bool _cancelled = false;
  bool _audioSessionConfigured = false;
  int _wavCounter = 0;

  Isolate? _workerIsolate;
  SendPort? _workerSendPort;

  // Mobile & macOS player (`just_audio` + `audio_session`)
  ja.AudioPlayer? _justAudioPlayer;
  // Windows & Linux desktop player (`audioplayers`)
  ap.AudioPlayer? _desktopAudioPlayer;
  Completer<void>? _playbackCompleter;

  bool get _useJustAudio =>
      Platform.isAndroid || Platform.isIOS || Platform.isMacOS;

  @override
  String get engineLabel => _engineReady
      ? 'Sherpa-ONNX Kokoro ($defaultModelId · Offline)'
      : 'Sherpa-ONNX Kokoro ($_engineStatus)';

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
  int get verifiedFileCount => _verifiedFileCount;

  @override
  String get engineStatusLabel => _engineStatus;

  @override
  String get verificationStatus => _verificationStatus;

  @override
  String? get lastError => _lastError;

  @override
  String get diagnosticSummary =>
      'Status: $_engineStatus | Model: $defaultModelId | Verified: $_verifiedFileCount/4 files | Sample Rate: $_sampleRate Hz | Speakers: $_numSpeakers';

  Future<Directory> _getModelRootDir() async {
    final base = await getApplicationSupportDirectory();
    final dir = Directory(
      '${base.path}${Platform.pathSeparator}sherpa_models${Platform.pathSeparator}$defaultModelId',
    );
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// Explicitly verifies all 4 required components exist and are non-empty on disk:
  /// 1. `model.onnx`
  /// 2. `voices.bin`
  /// 3. `tokens.txt`
  /// 4. `espeak-ng-data/` directory (non-empty)
  Future<({ _VerifiedModelPaths? paths, int count, String? missingReason })>
      _verifyExtractedFiles(Directory root) async {
    if (!await root.exists()) {
      return (
        paths: null,
        count: 0,
        missingReason: 'Missing model folder: sherpa_models/$defaultModelId',
      );
    }

    // Archive extracts into root/ directly OR root/kokoro-en-v0_19/
    final candidates = <Directory>[root];
    await for (final entity in root.list(followLinks: false)) {
      if (entity is Directory && !entity.path.endsWith('espeak-ng-data')) {
        candidates.add(entity);
      }
    }

    Directory bestDir = root;
    int bestCount = -1;
    for (final dir in candidates) {
      int c = 0;
      if (await File('${dir.path}${Platform.pathSeparator}model.onnx').exists()) c++;
      if (await File('${dir.path}${Platform.pathSeparator}voices.bin').exists()) c++;
      if (await File('${dir.path}${Platform.pathSeparator}tokens.txt').exists()) c++;
      if (await Directory('${dir.path}${Platform.pathSeparator}espeak-ng-data').exists()) c++;
      if (c > bestCount) {
        bestCount = c;
        bestDir = dir;
      }
    }

    int verified = 0;
    final missing = <String>[];

    final modelFile = File('${bestDir.path}${Platform.pathSeparator}model.onnx');
    if (await modelFile.exists() && await modelFile.length() > 1024 * 1024) {
      verified++;
    } else {
      missing.add('model.onnx');
    }

    final voicesFile = File('${bestDir.path}${Platform.pathSeparator}voices.bin');
    if (await voicesFile.exists() && await voicesFile.length() > 1024) {
      verified++;
    } else {
      missing.add('voices.bin');
    }

    final tokensFile = File('${bestDir.path}${Platform.pathSeparator}tokens.txt');
    if (await tokensFile.exists() && await tokensFile.length() > 64) {
      verified++;
    } else {
      missing.add('tokens.txt');
    }

    final espeakDir = Directory('${bestDir.path}${Platform.pathSeparator}espeak-ng-data');
    if (await espeakDir.exists() && !(await espeakDir.list().isEmpty)) {
      verified++;
    } else {
      missing.add('espeak-ng-data/');
    }

    if (missing.isNotEmpty) {
      return (
        paths: null,
        count: verified,
        missingReason: 'Missing required files: ${missing.join(', ')}',
      );
    }

    return (
      paths: _VerifiedModelPaths(
        rootDir: bestDir.path,
        modelPath: modelFile.path,
        voicesPath: voicesFile.path,
        tokensPath: tokensFile.path,
        dataDir: espeakDir.path,
      ),
      count: 4,
      missingReason: null,
    );
  }

  Future<void> _configureMobileAudioSession() async {
    if (_audioSessionConfigured || !_useJustAudio) return;
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration(
        avAudioSessionCategory: AVAudioSessionCategory.playback,
        avAudioSessionCategoryOptions: AVAudioSessionCategoryOptions.duckOthers,
        avAudioSessionMode: AVAudioSessionMode.spokenAudio,
        avAudioSessionRouteSharingPolicy:
            AVAudioSessionRouteSharingPolicy.defaultPolicy,
        avAudioSessionSetActiveOptions: AVAudioSessionSetActiveOptions.none,
        androidAudioAttributes: AndroidAudioAttributes(
          contentType: AndroidAudioContentType.speech,
          flags: AndroidAudioFlags.none,
          usage: AndroidAudioUsage.media,
        ),
        androidAudioFocusGainType: AndroidAudioFocusGainType.gainTransientMayDuck,
        androidWillPauseWhenDucked: false,
      ));
      await session.setActive(true);
      _audioSessionConfigured = true;
    } catch (_) {}
  }

  Future<SendPort> _ensureWorkerIsolate() async {
    if (_workerSendPort != null) return _workerSendPort!;
    final readyPort = ReceivePort();
    _workerIsolate =
        await Isolate.spawn(_ttsWorkerIsolateMain, readyPort.sendPort);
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
    });
    if (resp['ok'] == true) {
      _sampleRate = (resp['sampleRate'] as int? ?? 24000).clamp(8000, 48000);
      _numSpeakers = (resp['numSpeakers'] as int? ?? 11).clamp(1, 1000);
      _verifiedFileCount = 4;
      _engineReady = true;
      _engineStatus = 'Ready';
      _verificationStatus = '4/4 files';
      _lastError = null;
      return true;
    }
    _engineReady = false;
    _engineStatus = 'Init Failed';
    _lastError = 'Sherpa-ONNX initialization failed: ${resp['error']}';
    return false;
  }

  @override
  Future<void> checkInstalledModel() async {
    try {
      final root = await _getModelRootDir();
      final check = await _verifyExtractedFiles(root);
      _verifiedFileCount = check.count;
      _verificationStatus = '${check.count}/4 files';
      if (check.paths == null) {
        _engineReady = false;
        _engineStatus = 'Not Downloaded';
        return;
      }
      _engineStatus = 'Initializing...';
      await _initNativeEngine(check.paths!);
    } catch (e) {
      _engineReady = false;
      _engineStatus = 'Error';
      _lastError = e.toString();
    }
  }

  @override
  Future<void> deleteInstalledModel() async {
    await stop();
    if (_workerSendPort != null) {
      try {
        await _sendWorkerCommand(<String, Object?>{'cmd': 'dispose'})
            .timeout(const Duration(seconds: 2));
      } catch (_) {}
    }
    _workerIsolate?.kill(priority: Isolate.immediate);
    _workerIsolate = null;
    _workerSendPort = null;

    try {
      final root = await _getModelRootDir();
      if (await root.exists()) {
        await root.delete(recursive: true);
      }
    } catch (_) {}

    _engineReady = false;
    _verifiedFileCount = 0;
    _verificationStatus = '0/4 files';
    _engineStatus = 'Not Downloaded';
    _lastError = null;
  }

  @override
  Future<void> downloadModel({
    required void Function(VoiceDownloadProgress progress) onProgress,
  }) async {
    _lastError = null;
    _engineReady = false;
    _verifiedFileCount = 0;
    _engineStatus = 'Downloading';
    _verificationStatus = '0/4 files';

    final modelRoot = await _getModelRootDir();
    final tempArchive = File(
      '${modelRoot.parent.path}${Platform.pathSeparator}$defaultModelId.tar.bz2',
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
          'Download failed (HTTP ${response.statusCode}) from GitHub Releases.',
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
        if (now.difference(lastEmit).inMilliseconds >= 140 ||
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

      if (!await tempArchive.exists() ||
          await tempArchive.length() < 10 * 1024 * 1024) {
        throw const FileSystemException(
          'Downloaded archive is incomplete or corrupted (under 10 MB).',
        );
      }

      // Clean target directory before extracting fresh files
      if (await modelRoot.exists()) {
        await modelRoot.delete(recursive: true);
      }
      await modelRoot.create(recursive: true);

      _engineStatus = 'Extracting';
      onProgress(VoiceDownloadProgress(
        fraction: 0.84,
        downloadedBytes: received,
        totalBytes: totalBytes,
        stage: 'extracting',
      ));

      // Pure-Dart streaming extraction inside background Isolate — works identically
      // on Android, iOS, Windows, macOS, and Linux with zero external CLI tools!
      await Isolate.run<void>(
        () => _extractTarBz2InIsolate({
          'archivePath': tempArchive.path,
          'outDir': modelRoot.path,
        }),
      );

      // Reclaim archive disk space immediately after extraction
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

      final verified = await _verifyExtractedFiles(modelRoot);
      _verifiedFileCount = verified.count;
      _verificationStatus = '${verified.count}/4 files';
      if (verified.paths == null) {
        _engineStatus = 'Error';
        _lastError = verified.missingReason;
        throw StateError(
          verified.missingReason ?? 'Model files missing after extraction.',
        );
      }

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

    if (_useJustAudio) {
      await _playWithJustAudio(wavPath);
    } else {
      await _playWithDesktopAudioPlayers(wavPath);
    }
  }

  Future<void> _playWithJustAudio(String wavPath) async {
    await _configureMobileAudioSession();
    _justAudioPlayer ??= ja.AudioPlayer();
    final player = _justAudioPlayer!;
    final completer = Completer<void>();
    _playbackCompleter = completer;

    late final StreamSubscription<ja.PlayerState> sub;
    sub = player.playerStateStream.listen((state) {
      if (state.processingState == ja.ProcessingState.completed &&
          !completer.isCompleted) {
        completer.complete();
      }
    });

    try {
      await player.setFilePath(wavPath);
      await player.setVolume(1.0);
      unawaited(player.play());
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

  Future<void> _playWithDesktopAudioPlayers(String wavPath) async {
    _desktopAudioPlayer ??= ap.AudioPlayer();
    final player = _desktopAudioPlayer!;
    final completer = Completer<void>();
    _playbackCompleter = completer;

    late final StreamSubscription<void> sub;
    sub = player.onPlayerComplete.listen((_) {
      if (!completer.isCompleted) completer.complete();
    });

    try {
      await player.setReleaseMode(ap.ReleaseMode.stop);
      await player.play(ap.DeviceFileSource(wavPath));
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
      await _justAudioPlayer?.stop();
    } catch (_) {}
    try {
      await _desktopAudioPlayer?.stop();
    } catch (_) {}
    if (_playbackCompleter != null && !_playbackCompleter!.isCompleted) {
      _playbackCompleter!.complete();
    }
    _playbackCompleter = null;
  }
}
