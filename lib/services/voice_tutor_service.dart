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
  bool isSpeaking = false;
  MascotId? activeSpeaker;
  bool _cachedReady = false;
  Map<String, MascotVoiceOverride> _overrides = const {};

  String get engineLabel => _backend.engineLabel;
  String get modelName => _backend.modelName;
  bool get supportsModelDownload => _backend.supportsModelDownload;
  bool get isModelReady => kIsWeb || _cachedReady || _backend.isModelReady;
  int get numSpeakers => _backend.numSpeakers;

  void attachSoundService(SoundService sound) {
    _soundService = sound;
  }

  void hydrateState({
    required bool downloaded,
    required Map<String, MascotVoiceOverride> overrides,
  }) {
    _cachedReady = downloaded;
    _overrides = Map.unmodifiable(overrides);
  }

  MascotVoiceProfile profileFor(MascotId mascotId) {
    return effectiveVoiceProfile(mascotId, _overrides);
  }

  int resolvedSpeakerIdFor(MascotId mascotId) {
    return profileFor(mascotId).resolveSpeakerId(numSpeakers);
  }

  Future<void> downloadVoiceTutor() async {
    if (isDownloading) return;
    isDownloading = true;
    downloadProgress = 0.0;
    notifyListeners();
    try {
      await _backend.downloadModel(
        onProgress: (p) {
          downloadProgress = p;
          notifyListeners();
        },
      );
      _cachedReady = true;
    } finally {
      isDownloading = false;
      notifyListeners();
    }
  }

  /// Speaks [text] with [mascotId]'s permanently locked Kokoro-82M voice profile.
  /// For Kale (soundEffectOnly), plays authentic `kale_bark.wav` SFX ONLY without talking.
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

  Future<void> speakAsMascot(MascotId mascotId, String text) =>
      speak(mascotId, text);

  Future<void> previewMascot(MascotId mascotId) {
    final profile = profileFor(mascotId);
    return speak(mascotId, profile.sampleLine);
  }

  Future<void> stop() async {
    await _backend.stop();
    isSpeaking = false;
    activeSpeaker = null;
    notifyListeners();
  }
}
