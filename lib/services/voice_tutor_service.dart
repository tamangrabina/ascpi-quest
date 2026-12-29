import 'package:flutter/foundation.dart';
import 'package:ascpi_quest/models/mascot.dart';
import 'package:ascpi_quest/services/mascot_voice_profiles.dart';
import 'package:ascpi_quest/services/sound_service.dart';
import 'package:ascpi_quest/services/voice_tutor_interface.dart';
import 'package:ascpi_quest/services/voice_tutor_stub.dart'
    if (dart.library.js_interop) 'package:ascpi_quest/services/voice_tutor_web.dart'
    if (dart.library.io) 'package:ascpi_quest/services/voice_tutor_native.dart';

class VoiceTutorService extends ChangeNotifier {
  final VoicePlatformBackend _backend = createVoiceBackend();
  SoundService? _soundService;

  bool voiceEnabled = true;
  bool isDownloading = false;
  double downloadProgress = 0.0;
  String downloadStatusText = '';
  bool isSpeaking = false;
  MascotId? activeSpeaker;
  Map<String, MascotVoiceOverride> _overrides = const {};

  String get engineLabel => _backend.engineLabel;
  String get modelName => _backend.modelName;
  bool get supportsModelDownload => _backend.supportsModelDownload;
  bool get isModelReady => kIsWeb || _backend.isModelReady;
  bool get isWarmedUp => kIsWeb || _backend.isWarmedUp;
  int get numSpeakers => _backend.numSpeakers;
  int get sampleRate => _backend.sampleRate;
  int get verifiedFileCount => _backend.verifiedFileCount;
  String get engineStatusLabel => _backend.engineStatusLabel;
  String get verificationStatus => _backend.verificationStatus;
  String? get lastError => _backend.lastError;
  String get diagnosticSummary => _backend.diagnosticSummary;

  void attachSoundService(SoundService sound) {
    _soundService = sound;
  }

  void hydrateState({
    required bool downloaded,
    required Map<String, MascotVoiceOverride> overrides,
  }) {
    _overrides = Map.unmodifiable(overrides);
    // Always verify actual files on disk (4/4 components) instead of trusting a boolean flag.
    checkInstalledModel();
  }

  Future<void> checkInstalledModel() async {
    await _backend.checkInstalledModel();
    notifyListeners();
  }

  Future<void> deleteVoiceModel() async {
    if (isDownloading) return;
    await _backend.deleteInstalledModel();
    downloadProgress = 0.0;
    downloadStatusText = '';
    notifyListeners();
  }

  MascotVoiceProfile profileFor(MascotId mascotId) {
    return effectiveVoiceProfile(mascotId, _overrides);
  }

  int resolvedSpeakerIdFor(MascotId mascotId) {
    return profileFor(mascotId).resolveSpeakerId(numSpeakers);
  }

  Future<bool> downloadVoiceTutor() async {
    if (isDownloading) return false;
    isDownloading = true;
    downloadProgress = 0.0;
    downloadStatusText = 'Connecting to k2-fsa/sherpa-onnx Releases...';
    notifyListeners();
    try {
      await _backend.downloadModel(
        onProgress: (p) {
          downloadProgress = p.fraction;
          downloadStatusText = p.formattedProgress;
          notifyListeners();
        },
      );
      downloadStatusText = _backend.diagnosticSummary;
      return _backend.isModelReady;
    } catch (_) {
      downloadStatusText = _backend.lastError ?? 'Download failed.';
      return false;
    } finally {
      isDownloading = false;
      notifyListeners();
    }
  }

  /// Speaks [text] with [mascotId]'s permanently locked `kokoro-en-v0_19` voice profile.
  /// For Kale (`soundEffectOnly`), plays authentic `kale_bark.wav` SFX ONLY without talking.
  /// For Gopi, plays `gopi_squawk.wav` followed by a brief reminder.
  Future<void> speak(
    MascotId mascotId,
    String text, {
    double? speedOverride,
    bool skipAnimalSfx = false,
  }) async {
    if (!voiceEnabled) return;
    var profile = profileFor(mascotId);
    if (speedOverride != null) {
      profile = profile.copyWith(speed: speedOverride);
    }

    if (!skipAnimalSfx) {
      if (profile.playBarkSfxFirst) {
        await _soundService?.play(SfxType.powerDogBark);
      } else if (profile.playSquawkSfxFirst) {
        await _soundService?.play(SfxType.powerParrotWhistle);
      }
    }

    // Kale plays authentic barking SFX only (no talking narrator!)
    if (profile.soundEffectOnly || text.trim().isEmpty) return;

    if (!isModelReady) return;

    isSpeaking = true;
    activeSpeaker = mascotId;
    notifyListeners();
    try {
      await _backend.speak(text, profile);
    } finally {
      isSpeaking = false;
      activeSpeaker = null;
      notifyListeners();
    }
  }

  void prefetchNextSentences(
    MascotId mascotId,
    List<String> nextSentences, {
    double? speedOverride,
  }) {
    if (!voiceEnabled || !isModelReady || nextSentences.isEmpty) return;
    var profile = profileFor(mascotId);
    if (speedOverride != null) {
      profile = profile.copyWith(speed: speedOverride);
    }
    _backend.prefetchSentences(nextSentences, profile);
  }

  void setOnBecomingNoisy(void Function()? callback) {
    _backend.setOnBecomingNoisy(callback);
  }

  Future<void> speakAsMascot(MascotId mascotId, String text) =>
      speak(mascotId, text);

  Future<void> previewMascot(MascotId mascotId) {
    final profile = profileFor(mascotId);
    return speak(mascotId, profile.sampleLine);
  }

  Future<void> testAudioOutput() async {
    await _soundService?.play(SfxType.powerSparkle);
    if (isModelReady) {
      await speak(
        MascotId.utsav,
        'Audio check complete! You are ready to crush your ASCPi study session, Raveena.',
      );
    }
  }

  Future<void> stop() async {
    await _backend.stop();
    isSpeaking = false;
    activeSpeaker = null;
    notifyListeners();
  }
}
