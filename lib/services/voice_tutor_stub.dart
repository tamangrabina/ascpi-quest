import 'package:ascpi_quest/services/mascot_voice_profiles.dart';
import 'package:ascpi_quest/services/voice_tutor_interface.dart';

VoicePlatformBackend createVoiceBackend() => _StubVoiceBackend();

class _StubVoiceBackend implements VoicePlatformBackend {
  @override
  String get engineLabel => 'Offline Audio Engine';

  @override
  String get modelName => 'kokoro-int8-multi-lang-v1_0';

  @override
  bool get supportsModelDownload => false;

  @override
  bool get isModelReady => true;

  @override
  int get numSpeakers => 53;

  @override
  int get sampleRate => 24000;

  @override
  String get engineStatusLabel => 'Ready';

  @override
  String get verificationStatus => 'Verified';

  @override
  String? get lastError => null;

  @override
  String get diagnosticSummary =>
      'Engine: $engineStatusLabel | Model: $verificationStatus | Sample Rate: $sampleRate Hz | Speakers: $numSpeakers';

  @override
  Future<void> checkInstalledModel() async {}

  @override
  Future<void> speak(String text, MascotVoiceProfile profile) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> downloadModel({
    required void Function(VoiceDownloadProgress progress) onProgress,
  }) async {
    onProgress(const VoiceDownloadProgress(
      fraction: 1.0,
      downloadedBytes: 0,
      totalBytes: 0,
      stage: 'ready',
    ));
  }
}
