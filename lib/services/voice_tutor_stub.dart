import 'package:ascpi_quest/models/mascot.dart';
import 'package:ascpi_quest/services/voice_tutor_interface.dart';

VoicePlatformBackend createVoiceBackend() => _StubVoiceBackend();

class _StubVoiceBackend implements VoicePlatformBackend {
  @override
  String get engineLabel => 'Offline Audio Engine';

  @override
  bool get supportsModelDownload => false;

  @override
  bool get isModelReady => true;

  @override
  Future<void> speak(String text, VoiceProfile profile) async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> downloadModel({required void Function(double progress) onProgress}) async {
    onProgress(1.0);
  }
}
