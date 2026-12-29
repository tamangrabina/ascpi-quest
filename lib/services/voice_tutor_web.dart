import 'dart:async';
import 'dart:js_interop';
import 'package:web/web.dart' as web;
import 'package:ascpi_quest/services/mascot_voice_profiles.dart';
import 'package:ascpi_quest/services/voice_tutor_interface.dart';

VoicePlatformBackend createVoiceBackend() => _WebSpeechVoiceBackend();

/// Lightweight browser Web Speech API fallback for the no-install Flutter Web preview.
/// Matches male vs. female browser voices deterministically so every mascot sounds distinct
/// AND awaits speech completion cleanly so Natural Reader auto-advances in real time!
class _WebSpeechVoiceBackend implements VoicePlatformBackend {
  Completer<void>? _activeCompleter;

  static const _maleHints = [
    'david', 'mark', 'guy', 'daniel', 'andrew', 'christopher', 'alex', 'male', 'george', 'ryan', 'eric', 'steffan'
  ];
  static const _femaleHints = [
    'zira', 'aria', 'jenny', 'samantha', 'emma', 'ava', 'michelle', 'female', 'hazel', 'susan', 'victoria', 'sonia'
  ];

  @override
  String get engineLabel => 'Web Speech API (Gender-Matched Preview Fallback)';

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
      return voices.length > 0 ? voices.length : 109;
    } catch (_) {
      return 109;
    }
  }

  web.SpeechSynthesisVoice? _pickVoice(
    List<web.SpeechSynthesisVoice> enVoices,
    MascotVoiceProfile profile,
  ) {
    if (enVoices.isEmpty) return null;
    List<web.SpeechSynthesisVoice> filtered = enVoices;
    if (profile.preferredGender == 'male') {
      final m = enVoices
          .where((v) => _maleHints.any((h) => v.name.toLowerCase().contains(h)))
          .toList();
      if (m.isNotEmpty) filtered = m;
    } else if (profile.preferredGender == 'female') {
      final f = enVoices
          .where((v) => _femaleHints.any((h) => v.name.toLowerCase().contains(h)))
          .toList();
      if (f.isNotEmpty) filtered = f;
    }
    return filtered[profile.resolveSpeakerId(filtered.length)];
  }

  @override
  Future<void> speak(String text, MascotVoiceProfile profile) async {
    await stop();
    try {
      final synth = web.window.speechSynthesis;
      final utterance = web.SpeechSynthesisUtterance(text);
      utterance.pitch = profile.webPitch.clamp(0.5, 2.0);
      utterance.rate = profile.webRate.clamp(0.65, 1.85);
      utterance.lang = 'en-US';

      final voices = synth.getVoices();
      final enVoices = <web.SpeechSynthesisVoice>[];
      for (int i = 0; i < voices.length; i++) {
        final v = voices[i];
        if (v.lang.toLowerCase().startsWith('en')) {
          enVoices.add(v);
        }
      }
      final picked = _pickVoice(enVoices, profile);
      if (picked != null) {
        utterance.voice = picked;
      }

      final completer = Completer<void>();
      _activeCompleter = completer;

      void done(web.Event _) {
        if (!completer.isCompleted) completer.complete();
      }

      utterance.addEventListener('end', done.toJS);
      utterance.addEventListener('error', done.toJS);
      synth.speak(utterance);

      // Safety ceiling proportional to sentence length so Reader never hangs
      final words = text.trim().split(RegExp(r'\s+')).length;
      final estMs = ((words / (2.4 * profile.webRate)) * 1000).round().clamp(1600, 35000);
      await completer.future.timeout(
        Duration(milliseconds: estMs + 2500),
        onTimeout: () {},
      );
    } catch (_) {
      // Gracefully ignore browser speech blocks
    }
  }

  @override
  Future<void> stop() async {
    try {
      web.window.speechSynthesis.cancel();
    } catch (_) {}
    if (_activeCompleter != null && !_activeCompleter!.isCompleted) {
      _activeCompleter!.complete();
    }
    _activeCompleter = null;
  }

  @override
  Future<void> downloadModel({required void Function(double progress) onProgress}) async {
    onProgress(1.0);
  }
}
