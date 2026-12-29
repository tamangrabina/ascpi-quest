import 'dart:async';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';

/// Lock-screen & notification media controller powered by `audio_service` so the
/// Reader tab plays continuously when the phone/tablet screen is locked or minimized,
/// with full Play/Pause, Prev/Next Sentence, Skip ±15s, and Bluetooth headset support.
class ReaderAudioHandler extends BaseAudioHandler {
  VoidCallback? onPlayRequested;
  VoidCallback? onPauseRequested;
  VoidCallback? onSkipNextRequested;
  VoidCallback? onSkipPreviousRequested;
  VoidCallback? onFastForwardRequested;
  VoidCallback? onRewindRequested;

  void updateNowPlaying({
    required String docId,
    required String docTitle,
    required String chapterSubtitle,
    required String voiceLabel,
    required bool playing,
  }) {
    mediaItem.add(
      MediaItem(
        id: docId,
        title: docTitle,
        album: chapterSubtitle,
        artist: 'ASCPi Quest · $voiceLabel',
      ),
    );
    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          MediaControl.rewind,
          playing ? MediaControl.pause : MediaControl.play,
          MediaControl.fastForward,
          MediaControl.skipToNext,
        ],
        systemActions: const {
          MediaAction.play,
          MediaAction.pause,
          MediaAction.playPause,
          MediaAction.skipToPrevious,
          MediaAction.skipToNext,
          MediaAction.rewind,
          MediaAction.fastForward,
          MediaAction.stop,
        },
        androidCompactActionIndices: const [0, 2, 4],
        processingState: AudioProcessingState.ready,
        playing: playing,
      ),
    );
  }

  void setStopped() {
    playbackState.add(
      PlaybackState(
        controls: const [MediaControl.play],
        processingState: AudioProcessingState.idle,
        playing: false,
      ),
    );
  }

  @override
  Future<void> play() async => onPlayRequested?.call();

  @override
  Future<void> pause() async => onPauseRequested?.call();

  @override
  Future<void> stop() async {
    onPauseRequested?.call();
    setStopped();
  }

  @override
  Future<void> skipToNext() async => onSkipNextRequested?.call();

  @override
  Future<void> skipToPrevious() async => onSkipPreviousRequested?.call();

  @override
  Future<void> fastForward() async => onFastForwardRequested?.call();

  @override
  Future<void> rewind() async => onRewindRequested?.call();
}

/// Singleton lazy initializer so `AudioService.init` runs only on supported mobile/desktop
/// platforms and never crashes inside widget tests or unsupported targets.
class ReaderBackgroundAudioBridge {
  static ReaderAudioHandler? _handler;
  static bool _initAttempted = false;

  static Future<ReaderAudioHandler?> ensureInitialized() async {
    if (_handler != null) return _handler;
    if (_initAttempted || kIsWeb) return null;
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS &&
        defaultTargetPlatform != TargetPlatform.macOS) {
      return null;
    }
    _initAttempted = true;
    try {
      _handler = await AudioService.init(
        builder: () => ReaderAudioHandler(),
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'com.raveena.ascpiquest.reader.audio',
          androidNotificationChannelName: 'ASCPi Quest Audio Reader',
          androidNotificationChannelDescription:
              'Lock-screen playback controls for ASCPi study notes & PDFs',
          androidNotificationIcon: 'mipmap/ic_launcher',
          androidNotificationOngoing: true,
          androidStopForegroundOnPause: true,
        ),
      );
      return _handler;
    } catch (_) {
      return null;
    }
  }
}
