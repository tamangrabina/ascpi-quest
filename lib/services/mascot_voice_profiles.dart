import 'package:ascpi_quest/models/mascot.dart';

/// Permanently locked, natural Sherpa-ONNX Kokoro-82M (`int8`) voice profile per mascot,
/// with automatic multi-speaker Piper fallback & gender-matched Web Speech fallback.
class MascotVoiceProfile {
  final MascotId mascotId;
  final String kokoroVoiceName; // Permanent Kokoro-82M speaker name (e.g., am_adam, af_heart)
  final String fallbackVoiceName; // Alternate Kokoro / Piper speaker label
  final int speakerId; // Mapped integer speaker ID inside Kokoro-82M speaker table
  final double lengthScale; // Inverse speed (1.0 / speed)
  final double speed; // Playback speed (0.75 - 1.75)
  final double noiseScale; // Natural intonation variance
  final String preferredGender; // 'male', 'female', or 'none'
  final double webPitch;
  final double webRate;
  final String personalityTag;
  final String sampleLine;
  final bool soundEffectOnly; // True for Kale (barking SFX only — no talking voice!)
  final bool playBarkSfxFirst;
  final bool playSquawkSfxFirst;

  const MascotVoiceProfile({
    required this.mascotId,
    required this.kokoroVoiceName,
    required this.fallbackVoiceName,
    required this.speakerId,
    required this.lengthScale,
    required this.speed,
    required this.noiseScale,
    required this.preferredGender,
    required this.webPitch,
    required this.webRate,
    required this.personalityTag,
    required this.sampleLine,
    this.soundEffectOnly = false,
    this.playBarkSfxFirst = false,
    this.playSquawkSfxFirst = false,
  });

  /// Safely maps [speakerId] into `0 .. numSpeakers - 1` so swapping models never crashes.
  int resolveSpeakerId(int numSpeakers) {
    if (numSpeakers <= 1) return 0;
    return speakerId.abs() % numSpeakers;
  }

  String get lockedVoiceSummary => soundEffectOnly
      ? 'Bark SFX Only (kale_bark.wav)'
      : 'Kokoro $kokoroVoiceName · ${speed.toStringAsFixed(2)}x';

  MascotVoiceProfile copyWith({
    int? speakerId,
    double? speed,
    double? noiseScale,
  }) {
    final nextSpeed = (speed ?? this.speed).clamp(0.7, 1.75);
    return MascotVoiceProfile(
      mascotId: mascotId,
      kokoroVoiceName: kokoroVoiceName,
      fallbackVoiceName: fallbackVoiceName,
      speakerId: speakerId ?? this.speakerId,
      lengthScale: double.parse((1.0 / nextSpeed).toStringAsFixed(3)),
      speed: nextSpeed,
      noiseScale: noiseScale ?? this.noiseScale,
      preferredGender: preferredGender,
      webPitch: webPitch,
      webRate: nextSpeed,
      personalityTag: personalityTag,
      sampleLine: sampleLine,
      soundEffectOnly: soundEffectOnly,
      playBarkSfxFirst: playBarkSfxFirst,
      playSquawkSfxFirst: playSquawkSfxFirst,
    );
  }
}

class MascotVoiceOverride {
  final int? speakerId;
  final double? speed;

  const MascotVoiceOverride({this.speakerId, this.speed});

  Map<String, dynamic> toJson() => {
        if (speakerId != null) 'speakerId': speakerId,
        if (speed != null) 'speed': speed,
      };

  factory MascotVoiceOverride.fromJson(Map<String, dynamic> json) =>
      MascotVoiceOverride(
        speakerId: (json['speakerId'] as num?)?.toInt(),
        speed: (json['speed'] as num?)?.toDouble(),
      );
}

/// Permanently locked Kokoro-82M (`int8`) voice mapping for all 12 characters.
/// Every sample line is strictly natural, short, in-character family dialogue.
const Map<MascotId, MascotVoiceProfile> kMascotVoiceProfiles = {
  MascotId.utsav: MascotVoiceProfile(
    mascotId: MascotId.utsav,
    kokoroVoiceName: 'am_adam',
    fallbackVoiceName: 'am_michael',
    speakerId: 11,
    lengthScale: 1.000,
    speed: 1.00,
    noiseScale: 0.62,
    preferredGender: 'male',
    webPitch: 0.96,
    webRate: 1.00,
    personalityTag: 'Warm, natural male voice',
    sampleLine: "You nailed that, Raveena! So proud of you—keep going!",
  ),
  MascotId.ram: MascotVoiceProfile(
    mascotId: MascotId.ram,
    kokoroVoiceName: 'am_onyx',
    fallbackVoiceName: 'bm_george',
    speakerId: 16,
    lengthScale: 1.064,
    speed: 0.94,
    noiseScale: 0.50,
    preferredGender: 'male',
    webPitch: 0.80,
    webRate: 0.94,
    personalityTag: 'Calm, steady, deeper male voice',
    sampleLine: 'Steady pace, Raveena. Look closely at the key lab clue.',
  ),
  MascotId.shantiMaya: MascotVoiceProfile(
    mascotId: MascotId.shantiMaya,
    kokoroVoiceName: 'af_heart',
    fallbackVoiceName: 'af_bella',
    speakerId: 0,
    lengthScale: 1.053,
    speed: 0.95,
    noiseScale: 0.54,
    preferredGender: 'female',
    webPitch: 1.04,
    webRate: 0.95,
    personalityTag: 'Warm, gentle, reassuring female voice',
    sampleLine: 'Take a breath—try that one again. I knew you had it!',
  ),
  MascotId.sabina: MascotVoiceProfile(
    mascotId: MascotId.sabina,
    kokoroVoiceName: 'af_sarah',
    fallbackVoiceName: 'af_jessica',
    speakerId: 9,
    lengthScale: 0.952,
    speed: 1.05,
    noiseScale: 0.66,
    preferredGender: 'female',
    webPitch: 1.16,
    webRate: 1.05,
    personalityTag: 'Bright, natural young female voice',
    sampleLine: "Three in a row! Let's go, Raveena!",
  ),
  MascotId.sunita: MascotVoiceProfile(
    mascotId: MascotId.sunita,
    kokoroVoiceName: 'af_nicole',
    fallbackVoiceName: 'af_nova',
    speakerId: 6,
    lengthScale: 0.971,
    speed: 1.03,
    noiseScale: 0.64,
    preferredGender: 'female',
    webPitch: 1.22,
    webRate: 1.03,
    personalityTag: 'Cheerful, warm young female voice',
    sampleLine: "Five in a row! You're crushing this!",
  ),
  MascotId.anita: MascotVoiceProfile(
    mascotId: MascotId.anita,
    kokoroVoiceName: 'af_sky',
    fallbackVoiceName: 'af_river',
    speakerId: 10,
    lengthScale: 0.935,
    speed: 1.07,
    noiseScale: 0.70,
    preferredGender: 'female',
    webPitch: 1.14,
    webRate: 1.07,
    personalityTag: 'Lively, expressive young female voice',
    sampleLine: "Unstoppable! You've got ASCPi locked down!",
  ),
  MascotId.kale: MascotVoiceProfile(
    mascotId: MascotId.kale,
    kokoroVoiceName: 'kale_bark.wav',
    fallbackVoiceName: 'sfx_bark',
    speakerId: 27,
    lengthScale: 1.000,
    speed: 1.00,
    noiseScale: 0.60,
    preferredGender: 'none',
    webPitch: 1.00,
    webRate: 1.00,
    personalityTag: 'Playful Black Bhote Kukur bark SFX only',
    sampleLine: '',
    soundEffectOnly: true,
    playBarkSfxFirst: true,
  ),
  MascotId.gopi: MascotVoiceProfile(
    mascotId: MascotId.gopi,
    kokoroVoiceName: 'gopi_squawk.wav + af_nova',
    fallbackVoiceName: 'sfx_squawk',
    speakerId: 7,
    lengthScale: 0.893,
    speed: 1.12,
    noiseScale: 0.72,
    preferredGender: 'female',
    webPitch: 1.38,
    webRate: 1.12,
    personalityTag: 'Parrot squawk SFX + crisp short reminder',
    sampleLine: 'Blood Banking is due for a quick review!',
    playSquawkSfxFirst: true,
  ),
  MascotId.labPrincess: MascotVoiceProfile(
    mascotId: MascotId.labPrincess,
    kokoroVoiceName: 'bf_emma',
    fallbackVoiceName: 'bf_alice',
    speakerId: 21,
    lengthScale: 1.020,
    speed: 0.98,
    noiseScale: 0.58,
    preferredGender: 'female',
    webPitch: 1.18,
    webRate: 0.98,
    personalityTag: 'Clear, poised female voice',
    sampleLine: 'New mastery crown unlocked—well earned!',
  ),
  MascotId.microWeb: MascotVoiceProfile(
    mascotId: MascotId.microWeb,
    kokoroVoiceName: 'am_puck',
    fallbackVoiceName: 'am_fenrir',
    speakerId: 17,
    lengthScale: 0.926,
    speed: 1.08,
    noiseScale: 0.68,
    preferredGender: 'male',
    webPitch: 1.06,
    webRate: 1.08,
    personalityTag: 'Crisp, energetic young male voice',
    sampleLine: 'Key diagnostic clues are highlighted!',
  ),
  MascotId.pocketBot: MascotVoiceProfile(
    mascotId: MascotId.pocketBot,
    kokoroVoiceName: 'af_aoede',
    fallbackVoiceName: 'af_alloy',
    speakerId: 2,
    lengthScale: 0.962,
    speed: 1.04,
    noiseScale: 0.62,
    preferredGender: 'female',
    webPitch: 1.26,
    webRate: 1.04,
    personalityTag: 'Clear, bright helper voice',
    sampleLine: 'Two distractors cleared—down to two choices!',
  ),
  MascotId.lordAmnesia: MascotVoiceProfile(
    mascotId: MascotId.lordAmnesia,
    kokoroVoiceName: 'bm_lewis',
    fallbackVoiceName: 'am_onyx',
    speakerId: 26,
    lengthScale: 1.163,
    speed: 0.86,
    noiseScale: 0.54,
    preferredGender: 'male',
    webPitch: 0.64,
    webRate: 0.86,
    personalityTag: 'Deep, dramatic slow villain voice',
    sampleLine: 'Your Chemistry is fading... prove you still remember it!',
  ),
};

MascotVoiceProfile effectiveVoiceProfile(
  MascotId id,
  Map<String, MascotVoiceOverride> overrides,
) {
  final base = kMascotVoiceProfiles[id]!;
  final ov = overrides[id.folderName];
  if (ov == null) return base;
  return base.copyWith(speakerId: ov.speakerId, speed: ov.speed);
}
