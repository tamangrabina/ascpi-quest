import 'package:ascpi_quest/models/mascot.dart';

abstract class VoicePlatformBackend {
  String get engineLabel;
  bool get supportsModelDownload;
  bool get isModelReady;

  Future<void> speak(String text, VoiceProfile profile);
  Future<void> stop();
  Future<void> downloadModel({required void Function(double progress) onProgress});
}
