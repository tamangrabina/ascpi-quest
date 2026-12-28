import 'package:flutter/foundation.dart';
import 'package:ascpi_quest/models/mascot.dart';
import 'package:ascpi_quest/services/voice_tutor_interface.dart';
import 'package:ascpi_quest/services/voice_tutor_stub.dart'
    if (dart.library.js_interop) 'package:ascpi_quest/services/voice_tutor_web.dart'
    if (dart.library.io) 'package:ascpi_quest/services/voice_tutor_native.dart';

class VoiceTutorService extends ChangeNotifier {
  final VoicePlatformBackend _backend = createVoiceBackend();
  bool voiceEnabled = true;
  bool isDownloading = false;
  double downloadProgress = 0.0;
  bool isSpeaking = false;
  bool _cachedReady = false;

  String get engineLabel => _backend.engineLabel;
  bool get supportsModelDownload => _backend.supportsModelDownload;
  bool get isModelReady => kIsWeb || _cachedReady || _backend.isModelReady;

  void hydrateCachedState(bool downloaded) {
    _cachedReady = downloaded;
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

  Future<void> speakAsMascot(MascotId mascotId, String text) async {
    if (!voiceEnabled) return;
    final profile = kMascots[mascotId]!.voice;
    isSpeaking = true;
    notifyListeners();
    await _backend.speak(text, profile);
    isSpeaking = false;
    notifyListeners();
  }

  Future<void> speakText(String text, {MascotId speaker = MascotId.ram}) async {
    await speakAsMascot(speaker, text);
  }

  Future<void> stop() async {
    await _backend.stop();
    isSpeaking = false;
    notifyListeners();
  }
}
