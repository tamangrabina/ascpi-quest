import 'dart:async';
import 'dart:js_interop';
import 'package:web/web.dart' as web;
import 'package:ascpi_quest/services/mascot_voice_profiles.dart';
import 'package:ascpi_quest/services/voice_tutor_interface.dart';

VoicePlatformBackend createVoiceBackend() => _WebSpeechVoiceBackend();

@JS('AscpiSherpaWasm')
extension type _SherpaWasmBridge._(JSObject _) implements JSObject {
  external bool isAvailable();
  external bool isReady();
  external int getNumSpeakers();
  external String getModelName();
  external JSPromise<JSBoolean> initModel();
  external JSPromise<JSBoolean> speak(
    String text,
    int speakerId,
    double speed,
    double noiseScale,
  );
  external void stop();
}

@JS('AscpiSherpaWasm')
external _SherpaWasmBridge? get _sherpaWasm;

/// Flutter Web voice engine:
/// 1. Primary: Sherpa-ONNX WebAssembly (`sherpa_onnx_web` / `AscpiSherpaWasm` bridge)
///    running quantized int8 multi-speaker VITS-VCTK synthesis when loaded.
/// 2. Emergency Fallback: Gender-matched browser Web Speech API so speech ALWAYS works
///    immediately on GitHub Pages without blocking or failing.
class _WebSpeechVoiceBackend implements VoicePlatformBackend {
  Completer<void>? _activeCompleter;
  bool _wasmReady = false;
  int _numSpeakers = 109;

  static const _maleHints = [
    'david', 'mark', 'guy', 'daniel', 'andrew', 'christopher', 'alex', 'male', 'george', 'ryan', 'eric', 'steffan'
  ];
  static const _femaleHints = [
    'zira', 'aria', 'jenny', 'samantha', 'emma', 'ava', 'michelle', 'female', 'hazel', 'susan', 'victoria', 'sonia'
  ];

  @override
  String get engineLabel => _wasmReady
      ? 'Sherpa-ONNX Web WASM (vits-vctk int8)'
      : 'Sherpa-ONNX Web WASM (Web Speech Fallback Active)';

  @override
  String get modelName =>
      _wasmReady ? (_sherpaWasm?.getModelName() ?? 'vits-vctk-int8-wasm') : 'vits-vctk-int8 (WASM + Web Speech Fallback)';

  @override
  bool get supportsModelDownload => true;

  @override
  bool get isModelReady => true;

  @override
  int get numSpeakers {
    if (_wasmReady && _sherpaWasm != null) {
      return _sherpaWasm!.getNumSpeakers();
    }
    return _numSpeakers;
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

    // 1. Try Sherpa-ONNX Web WASM first if initialized
    final bridge = _sherpaWasm;
    if (_wasmReady && bridge != null) {
      try {
        final safeSid = profile.resolveSpeakerId(numSpeakers);
        final ok = (await bridge
                .speak(text, safeSid, profile.speed, profile.noiseScale)
                .toDart)
            .toDart;
        if (ok) return;
      } catch (_) {
        // Fall through cleanly to emergency Web Speech API fallback
      }
    }

    // 2. Emergency Fallback: Gender-matched Web Speech API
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

      final words = text.trim().split(RegExp(r'\s+')).length;
      final estMs =
          ((words / (2.4 * profile.webRate)) * 1000).round().clamp(1600, 35000);
      await completer.future.timeout(
        Duration(milliseconds: estMs + 2500),
        onTimeout: () {},
      );
    } catch (_) {}
  }

  @override
  Future<void> stop() async {
    try {
      _sherpaWasm?.stop();
    } catch (_) {}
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
    onProgress(0.25);
    final bridge = _sherpaWasm;
    if (bridge != null && bridge.isAvailable()) {
      try {
        onProgress(0.6);
        final ok = (await bridge.initModel().toDart).toDart;
        _wasmReady = ok;
        _numSpeakers = bridge.getNumSpeakers();
      } catch (_) {
        _wasmReady = false;
      }
    }
    onProgress(1.0);
  }
}
