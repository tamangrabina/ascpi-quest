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
    if (stage == 'extracting') return 'Extracting Kokoro model files...';
    if (stage == 'verifying') return 'Verifying model files & initializing Sherpa-ONNX...';
    if (totalBytes > 0) {
      final dlMb = (downloadedBytes / (1024 * 1024)).toStringAsFixed(1);
      final totMb = (totalBytes / (1024 * 1024)).toStringAsFixed(1);
      return 'Downloading Kokoro-82M int8: $dlMb MB / $totMb MB';
    }
    if (downloadedBytes > 0) {
      final dlMb = (downloadedBytes / (1024 * 1024)).toStringAsFixed(1);
      return 'Downloading Kokoro-82M int8: $dlMb MB...';
    }
    return 'Connecting to k2-fsa/sherpa-onnx Releases...';
  }
}

abstract class VoicePlatformBackend {
  String get engineLabel;
  String get modelName;
  bool get supportsModelDownload;
  bool get isModelReady;
  int get numSpeakers;
  int get sampleRate;
  String get engineStatusLabel;
  String get verificationStatus;
  String? get lastError;

  String get diagnosticSummary =>
      'Engine: $engineStatusLabel | Model: $verificationStatus | Sample Rate: $sampleRate Hz | Speakers: $numSpeakers';

  Future<void> checkInstalledModel();
  Future<void> speak(String text, MascotVoiceProfile profile);
  Future<void> stop();
  Future<void> downloadModel({
    required void Function(VoiceDownloadProgress progress) onProgress,
  });
}
