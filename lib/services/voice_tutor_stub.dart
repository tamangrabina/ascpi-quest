import 'package:ascpi_quest/services/mascot_voice_profiles.dart';
import 'package:ascpi_quest/services/voice_tutor_interface.dart';

VoicePlatformBackend createVoiceBackend() => _StubVoiceBackend();

class _StubVoiceBackend implements VoicePlatformBackend {
  @override
  String get engineLabel => 'Offline Audio Engine';

  @override
  String get modelName => 'kokoro-en-v0_19';

  @override
  bool get supportsModelDownload => false;

  @override
  bool get isModelReady => true;

  @override
  bool get isWarmedUp => true;

  @override
  int get numSpeakers => 11;

  @override
  int get sampleRate => 24000;

  @override
  int get verifiedFileCount => 4;

  @override
  String get engineStatusLabel => 'Ready';

  @override
  String get verificationStatus => 'Verified';

  @override
  String? get lastError => null;

  @override
  String get diagnosticSummary =>
      'Status: $engineStatusLabel | Model: $modelName | Verified: $verifiedFileCount/4 files | Sample Rate: $sampleRate Hz | Speakers: $numSpeakers';

  @override
  Future<void> checkInstalledModel() async {}

  @override
  Future<void> deleteInstalledModel() async {}

  @override
  void prefetchSentences(List<String> texts, MascotVoiceProfile profile) {}

  @override
  void setOnBecomingNoisy(void Function()? callback) {}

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
