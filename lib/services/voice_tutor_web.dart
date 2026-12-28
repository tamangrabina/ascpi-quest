import 'package:web/web.dart' as web;
import 'package:ascpi_quest/models/mascot.dart';
import 'package:ascpi_quest/services/voice_tutor_interface.dart';

VoicePlatformBackend createVoiceBackend() => _WebSpeechVoiceBackend();

/// Lightweight browser Web Speech API fallback for the no-install Flutter Web preview.
class _WebSpeechVoiceBackend implements VoicePlatformBackend {
  @override
  String get engineLabel => 'Web Speech API (Browser Preview)';

  @override
  bool get supportsModelDownload => false;

  @override
  bool get isModelReady => true;

  @override
  Future<void> speak(String text, VoiceProfile profile) async {
    try {
      final synth = web.window.speechSynthesis;
      synth.cancel();
      final utterance = web.SpeechSynthesisUtterance(text);
      utterance.pitch = profile.pitch.clamp(0.5, 2.0);
      utterance.rate = profile.rate.clamp(0.6, 1.6);
      utterance.lang = 'en-US';
      synth.speak(utterance);
    } catch (_) {
      // Ignore if browser restricts speechSynthesis
    }
  }

  @override
  Future<void> stop() async {
    try {
      web.window.speechSynthesis.cancel();
    } catch (_) {}
  }

  @override
  Future<void> downloadModel({required void Function(double progress) onProgress}) async {
    onProgress(1.0);
  }
}
