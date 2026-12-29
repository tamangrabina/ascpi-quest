import 'dart:async';
import 'dart:collection';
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

/// Pure-Dart streaming `.tar.bz2` extraction inside a background `Isolate.run`.
Future<void> _extractTarBz2InIsolate(Map<String, String> args) async {
  final archivePath = args['archivePath']!;
  final outDir = args['outDir']!;
  await extractFileToDisk(archivePath, outDir);
}

/// Dedicated long-lived background worker `Isolate` (`SendPort`/`ReceivePort`):
/// - Calls `sherpa_onnx.initBindings()` once and keeps `OfflineTts` warm in memory
/// - Runs a silent 1-word warm-up (`"Hi"`) immediately after loading to pre-allocate
///   the ONNX runtime graph so the first real spoken clip has ZERO startup lag!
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
        final cfg = sherpa_onnx.OfflineTtsConfig(model: modelCfg);

        tts = sherpa_onnx.OfflineTts(cfg);

        // Silent 1-word warm-up synthesis to pre-allocate ONNX graph & threadpool
        bool warmed = false;
        try {
          final warmAudio = tts!.generate(text: 'Hi', sid: 0, speed: 1.0);
          warmed = warmAudio.samples.isNotEmpty;
        } catch (_) {}

        replyPort.send(<String, Object?>{
          'ok': true,
          'sampleRate': tts!.sampleRate,
          'numSpeakers': tts!.numSpeakers,
          'warmedUp': warmed,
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
        final applyHeaderPitch = raw['applyHeaderPitch'] as bool? ?? false;
        final outWavPath = raw['outWavPath'] as String;

        // On mobile/macOS, `just_audio` applies `setPitch` directly so we synthesize at exact `speed`.
        // On Windows/Linux (`audioplayers`), we bake pitch into the WAV sample rate & compensate genSpeed.
        final genSpeed = applyHeaderPitch
            ? (speed / pitch).clamp(0.65, 1.70)
            : speed;
        final audio = tts!.generate(text: text, sid: sid, speed: genSpeed);
        if (audio.samples.isEmpty || audio.sampleRate <= 0) {
          replyPort.send(<String, Object?>{
            'ok': false,
            'error': 'Sherpa-ONNX returned empty audio samples.',
          });
          return;
        }

        final wavRate = applyHeaderPitch
            ? (audio.sampleRate * pitch).round().clamp(8000, 48000)
            : audio.sampleRate;
        _writePcm16WavFile(
          filePath: outWavPath,
          samples: audio.samples,
          sampleRate: wavRate,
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

/// Zero-delay Sherpa-ONNX Kokoro-82M (`kokoro-en-v0_19`) offline TTS engine:
/// - Eager warm-up on app startup inside a persistent background Isolate (+ silent "Hi" pre-alloc)
/// - 2-sentence lookahead WAV ring buffer for gapless continuous playback
/// - Native `just_audio` (`setPitch`/`setSpeed`) + `audio_session` (`.playback` + `becomingNoisy`)
///   on Android/iOS/macOS, and `audioplayers` on Windows/Linux.
class _SherpaOnnxNativeBackend implements VoicePlatformBackend {
  static const String defaultModelId = 'kokoro-en-v0_19';
  static const String modelArchiveUrl =
      'https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/kokoro-en-v0_19.tar.bz2';

  static const int _ringBufferCapacity = 6;

  bool _engineReady = false;
  bool _warmedUp = false;
  int _numSpeakers = 11;
  int _sampleRate = 24000;
  int _verifiedFileCount = 0;
  String _engineStatus = 'Not Downloaded';
  String _verificationStatus = '0/4 files';
  String? _lastError;
  bool _cancelled = false;
  bool _audioSessionConfigured = false;
  int _wavSlot = 0;

  Isolate? _workerIsolate;
  SendPort? _workerSendPort;
  Future<void> _workerQueue = Future<void>.value();

  // Lookahead ring buffer: maps synthesis key -> Future<String?> wavPath
  final LinkedHashMap<String, Future<String?>> _lookaheadCache =
      LinkedHashMap<String, Future<String?>>();

  ja.AudioPlayer? _justAudioPlayer;
  ap.AudioPlayer? _desktopAudioPlayer;
  Completer<void>? _playbackCompleter;
  StreamSubscription<void>? _noisySub;
  void Function()? _onBecomingNoisy;

  bool get _useJustAudio =>
      Platform.isAndroid || Platform.isIOS || Platform.isMacOS;

  @override
  String get engineLabel => _engineReady
      ? 'Sherpa-ONNX Kokoro ($defaultModelId · Warm Ready)'
      : 'Sherpa-ONNX Kokoro ($_engineStatus)';

  @override
  String get modelName => defaultModelId;

  @override
  bool get supportsModelDownload => true;

  @override
  bool get isModelReady => _engineReady;

  @override
  bool get isWarmedUp => _warmedUp;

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

  @override
  void setOnBecomingNoisy(void Function()? callback) {
    _onBecomingNoisy = callback;
  }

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

  Future<({ _VerifiedModelPaths? paths, int count, String? missingReason })>
      _verifyExtractedFiles(Directory root) async {
    if (!await root.exists()) {
      return (
        paths: null,
        count: 0,
        missingReason: 'Missing model folder: sherpa_models/$defaultModelId',
      );
    }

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
        androidAudioFocusGainType: AndroidAudioFocusGainType.gain,
        androidWillPauseWhenDucked: false,
      ));
      await session.setActive(true);
      await _noisySub?.cancel();
      _noisySub = session.becomingNoisyEventStream.listen((_) {
        stop();
        _onBecomingNoisy?.call();
      });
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

  /// Serializes commands to the persistent TTS worker Isolate so lookahead synthesis
  /// and foreground requests never contend.
  Future<Map<String, Object?>> _sendWorkerCommand(
    Map<String, Object?> payload,
  ) {
    final completer = Completer<Map<String, Object?>>();
    _workerQueue = _workerQueue.then((_) async {
      try {
        final sendPort = await _ensureWorkerIsolate();
        final replyPort = ReceivePort();
        sendPort.send(<String, Object?>{
          ...payload,
          'replyPort': replyPort.sendPort,
        });
        final resp = await replyPort.first as Map<String, Object?>;
        replyPort.close();
        completer.complete(resp);
      } catch (e) {
        completer.complete(<String, Object?>{'ok': false, 'error': e.toString()});
      }
    });
    return completer.future;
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
      _warmedUp = resp['warmedUp'] == true;
      _verifiedFileCount = 4;
      _engineReady = true;
      _engineStatus = 'Ready';
      _verificationStatus = '4/4 files';
      _lastError = null;
      return true;
    }
    _engineReady = false;
    _warmedUp = false;
    _engineStatus = 'Init Failed';
    _lastError = 'Sherpa-ONNX initialization failed: ${resp['error']}';
    return false;
  }

  @override
  Future<void> checkInstalledModel() async {
    if (_engineReady && _warmedUp) return;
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
      _engineStatus = 'Warming Up...';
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
    _lookaheadCache.clear();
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
    _warmedUp = false;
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
    _warmedUp = false;
    _verifiedFileCount = 0;
    _lookaheadCache.clear();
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

      await Isolate.run<void>(
        () => _extractTarBz2InIsolate({
          'archivePath': tempArchive.path,
          'outDir': modelRoot.path,
        }),
      );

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

  String _cacheKey(String text, int sid, double speed, double pitch) =>
      '$sid|${speed.toStringAsFixed(2)}|${pitch.toStringAsFixed(2)}|${text.trim()}';

  Future<String?> _synthesizeOrGetCached(
    String text,
    MascotVoiceProfile profile,
  ) {
    final trimmed = text.trim();
    final safeSid = profile.resolveSpeakerId(_numSpeakers);
    final key = _cacheKey(trimmed, safeSid, profile.speed, profile.pitch);

    final existing = _lookaheadCache[key];
    if (existing != null) return existing;

    final future = () async {
      final tempDir = await getTemporaryDirectory();
      final slot = _wavSlot;
      _wavSlot = (_wavSlot + 1) % _ringBufferCapacity;
      final wavPath =
          '${tempDir.path}${Platform.pathSeparator}ascpi_ring_$slot.wav';

      final resp = await _sendWorkerCommand(<String, Object?>{
        'cmd': 'synthesize',
        'text': trimmed,
        'sid': safeSid,
        'speed': profile.speed,
        'pitch': profile.pitch,
        'applyHeaderPitch': !_useJustAudio,
        'outWavPath': wavPath,
      });

      if (resp['ok'] != true) {
        _lastError = 'TTS synthesis error: ${resp['error']}';
        return null;
      }
      final file = File(wavPath);
      if (!await file.exists() || await file.length() <= 44) {
        return null;
      }
      return wavPath;
    }();

    _lookaheadCache[key] = future;
    while (_lookaheadCache.length > _ringBufferCapacity) {
      _lookaheadCache.remove(_lookaheadCache.keys.first);
    }
    return future;
  }

  /// Pre-synthesizes the next 2 sentences into the temp WAV ring buffer while
  /// the current sentence is playing for gapless continuous narration.
  @override
  void prefetchSentences(List<String> texts, MascotVoiceProfile profile) {
    if (!_engineReady || profile.soundEffectOnly) return;
    for (final raw in texts.take(2)) {
      final t = raw.trim();
      if (t.isEmpty) continue;
      unawaited(_synthesizeOrGetCached(t, profile));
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

    final wavPath = await _synthesizeOrGetCached(text, profile);
    if (_cancelled || wavPath == null) return;

    if (_useJustAudio) {
      await _playWithJustAudio(wavPath, profile);
    } else {
      await _playWithDesktopAudioPlayers(wavPath);
    }
  }

  Future<void> _playWithJustAudio(
    String wavPath,
    MascotVoiceProfile profile,
  ) async {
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
      await player.setSpeed(1.0);
      try {
        await player.setPitch(profile.pitch.clamp(0.75, 1.25));
      } catch (_) {}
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
