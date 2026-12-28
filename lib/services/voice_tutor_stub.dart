import 'package:ascpi_quest/services/mascot_voice_profiles.dart';
import 'package:ascpi_quest/services/voice_tutor_interface.dart';

VoicePlatformBackend createVoiceBackend() => _StubVoiceBackend();

class _StubVoiceBackend implements VoicePlatformBackend {
  @override
  String get engineLabel => 'Offline Audio Engine';

  @override
  String get modelName => 'Multi-Speaker Fallback';

  @override
  bool get supportsModelDownload => false;

  @override
  bool get isModelReady => true;

  @override
  int get numSpeakers => 12;

  @override
  Future<void> speak(String text, MascotVoiceProfile profile) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> downloadModel({required void Function(double progress) onProgress}) async {
    onProgress(1.0);
  }
}
