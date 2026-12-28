import 'package:web/web.dart' as web;
import 'package:ascpi_quest/services/mascot_voice_profiles.dart';
import 'package:ascpi_quest/services/voice_tutor_interface.dart';

VoicePlatformBackend createVoiceBackend() => _WebSpeechVoiceBackend();

/// Lightweight browser Web Speech API fallback for the no-install Flutter Web preview.
/// Applies each mascot's personality-matched pitch & rate and selects a distinct
/// browser English voice when multiple voices are available.
class _WebSpeechVoiceBackend implements VoicePlatformBackend {
  @override
  String get engineLabel => 'Web Speech API (Browser Preview Fallback)';

  @override
  String get modelName => 'Browser Multi-Voice SpeechSynthesis';

  @override
  bool get supportsModelDownload => false;

  @override
  bool get isModelReady => true;

  @override
  int get numSpeakers {
    try {
      final voices = web.window.speechSynthesis.getVoices();
      return voices.length > 0 ? voices.length : 12;
    } catch (_) {
      return 12;
    }
  }

  @override
  Future<void> speak(String text, MascotVoiceProfile profile) async {
    try {
      final synth = web.window.speechSynthesis;
      synth.cancel();
      final utterance = web.SpeechSynthesisUtterance(text);
      utterance.pitch = profile.webPitch.clamp(0.5, 2.0);
      utterance.rate = profile.webRate.clamp(0.65, 1.5);
      utterance.lang = 'en-US';

      // Pick a deterministic English browser voice if multiple voices exist
      final voices = synth.getVoices();
      final enVoices = <web.SpeechSynthesisVoice>[];
      for (int i = 0; i < voices.length; i++) {
        final v = voices[i];
        if (v.lang.toLowerCase().startsWith('en')) {
          enVoices.add(v);
        }
      }
      if (enVoices.isNotEmpty) {
        final idx = profile.resolveSpeakerId(enVoices.length);
        utterance.voice = enVoices[idx];
      }
      synth.speak(utterance);
    } catch (_) {
      // Gracefully ignore if browser blocks speechSynthesis before first gesture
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
