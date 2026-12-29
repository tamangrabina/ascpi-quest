import 'package:ascpi_quest/services/mascot_voice_profiles.dart';

class VoiceDownloadProgress {
  final double fraction;
  final int downloadedBytes;
  final int totalBytes;
  final String stage;

  const VoiceDownloadProgress({
    required this.fraction,
    required this.downloadedBytes,
    required this.totalBytes,
    required this.stage,
  });

  String get formattedProgress {
    if (stage == 'extracting') return 'Extracting voice engine...';
    if (stage == 'verifying') {
      return 'Verifying 4/4 model files & warming up Sherpa-ONNX...';
    }
    if (totalBytes > 0) {
      final dlMb = (downloadedBytes / (1024 * 1024)).toStringAsFixed(1);
      final totMb = (totalBytes / (1024 * 1024)).toStringAsFixed(1);
      final pct = ((downloadedBytes / totalBytes) * 100).clamp(0, 100).round();
      return 'Downloading kokoro-en-v0_19: $dlMb MB / $totMb MB ($pct%)';
    }
    if (downloadedBytes > 0) {
      final dlMb = (downloadedBytes / (1024 * 1024)).toStringAsFixed(1);
      return 'Downloading kokoro-en-v0_19: $dlMb MB...';
    }
    return 'Connecting to k2-fsa/sherpa-onnx Releases...';
  }
}

abstract class VoicePlatformBackend {
  String get engineLabel;
  String get modelName;
  bool get supportsModelDownload;
  bool get isModelReady;
  bool get isWarmedUp;
  int get numSpeakers;
  int get sampleRate;
  int get verifiedFileCount;
  String get engineStatusLabel;
  String get verificationStatus;
  String? get lastError;

  String get diagnosticSummary =>
      'Status: $engineStatusLabel | Model: $modelName | Verified: $verifiedFileCount/4 files | Sample Rate: $sampleRate Hz | Speakers: $numSpeakers';

  Future<void> checkInstalledModel();
  Future<void> deleteInstalledModel();
  void prefetchSentences(List<String> texts, MascotVoiceProfile profile);
  void setOnBecomingNoisy(void Function()? callback);
  Future<void> speak(String text, MascotVoiceProfile profile);
  Future<void> stop();
  Future<void> downloadModel({
    required void Function(VoiceDownloadProgress progress) onProgress,
  });
}
