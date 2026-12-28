import 'package:ascpi_quest/services/mascot_voice_profiles.dart';

abstract class VoicePlatformBackend {
  String get engineLabel;
  String get modelName;
  bool get supportsModelDownload;
  bool get isModelReady;
  int get numSpeakers;

  Future<void> speak(String text, MascotVoiceProfile profile);
  Future<void> stop();
  Future<void> downloadModel({required void Function(double progress) onProgress});
}
