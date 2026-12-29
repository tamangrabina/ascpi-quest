import 'dart:math';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

enum SfxType {
  correctCombo1,
  correctCombo2,
  correctCombo3,
  correctCombo4,
  correctCombo5,
  wrongBoop,
  powerWebThwip,
  powerGadgetPop,
  powerHarp,
  powerDogBark,
  powerParrotWhistle,
  powerSparkle,
  comboFlourish,
  bossRumble,
  bossZap,
  bossVictory,
  chestUnlock,
}

class SoundService {
  static const List<String> _kaleBarkVariations = [
    'audio/sfx/kale_bark.wav',
    'audio/sfx/kale_bark_2.wav',
    'audio/sfx/kale_bark_3.wav',
  ];

  final Random _rng = Random();
  AudioPlayer? _player;
  bool sfxEnabled = true;
  bool hapticsEnabled = true;

  String _assetName(SfxType type) {
    switch (type) {
      case SfxType.correctCombo1:
        return 'audio/sfx/correct_1.wav';
      case SfxType.correctCombo2:
        return 'audio/sfx/correct_2.wav';
      case SfxType.correctCombo3:
        return 'audio/sfx/correct_3.wav';
      case SfxType.correctCombo4:
        return 'audio/sfx/correct_4.wav';
      case SfxType.correctCombo5:
        return 'audio/sfx/correct_5.wav';
      case SfxType.wrongBoop:
        return 'audio/sfx/wrong_boop.wav';
      case SfxType.powerWebThwip:
        return 'audio/sfx/power_web_thwip.wav';
      case SfxType.powerGadgetPop:
        return 'audio/sfx/power_gadget_pop.wav';
      case SfxType.powerHarp:
        return 'audio/sfx/power_harp.wav';
      case SfxType.powerDogBark:
        return _kaleBarkVariations[_rng.nextInt(_kaleBarkVariations.length)];
      case SfxType.powerParrotWhistle:
        return 'audio/sfx/gopi_squawk.wav';
      case SfxType.powerSparkle:
        return 'audio/sfx/power_sparkle.wav';
      case SfxType.comboFlourish:
        return 'audio/sfx/combo_flourish.wav';
      case SfxType.bossRumble:
        return 'audio/sfx/boss_rumble.wav';
      case SfxType.bossZap:
        return 'audio/sfx/boss_zap.wav';
      case SfxType.bossVictory:
        return 'audio/sfx/boss_victory.wav';
      case SfxType.chestUnlock:
        return 'audio/sfx/chest_unlock.wav';
    }
  }

  Future<void> play(SfxType type) async {
    if (hapticsEnabled && !kIsWeb) {
      try {
        if (type == SfxType.wrongBoop || type == SfxType.bossRumble) {
          await HapticFeedback.mediumImpact();
        } else {
          await HapticFeedback.lightImpact();
        }
      } catch (_) {}
    }

    if (!sfxEnabled) return;
    try {
      final player = _player ??= AudioPlayer();
      await player.stop();
      await player.play(AssetSource(_assetName(type)));
    } catch (_) {
      // Gracefully ignore browser autoplay lock before first gesture
    }
  }

  Future<void> playCorrectForCombo(int combo) async {
    final clamped = combo.clamp(1, 5);
    switch (clamped) {
      case 1:
        await play(SfxType.correctCombo1);
      case 2:
        await play(SfxType.correctCombo2);
      case 3:
        await play(SfxType.correctCombo3);
      case 4:
        await play(SfxType.correctCombo4);
      default:
        await play(SfxType.correctCombo5);
    }
  }

  void dispose() {
    _player?.dispose();
  }
}
