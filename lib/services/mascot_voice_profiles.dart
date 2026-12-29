import 'package:ascpi_quest/models/mascot.dart';

/// Permanently locked, natural Sherpa-ONNX Kokoro-82M (`kokoro-en-v0_19`, 11 English speakers)
/// voice profile per mascot with exact `voices.bin` speaker ID, speaking speed,
/// subtle pitch/tone tuning, and gender-matched Web Speech fallback.
class MascotVoiceProfile {
  final MascotId mascotId;
  final String kokoroVoiceName; // Official kokoro-en-v0_19 speaker name (e.g., am_adam, af_bella)
  final String fallbackVoiceName;
  final int speakerId; // Exact integer speaker ID inside kokoro-en-v0_19 voices.bin (0..10)
  final double lengthScale; // Inverse speed (1.0 / speed)
  final double speed; // Playback speed (0.75 - 1.75)
  final double pitch; // Subtle pitch/tone multiplier (0.80 - 1.20)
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
    required this.pitch,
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

  /// Safely clamps/maps [speakerId] into `0 .. numSpeakers - 1` so runtime never crashes.
  int resolveSpeakerId(int numSpeakers) {
    if (numSpeakers <= 1) return 0;
    return speakerId.abs() % numSpeakers;
  }

  String get lockedVoiceSummary => soundEffectOnly
      ? 'Bark SFX Only (kale_bark.wav)'
      : 'Kokoro $kokoroVoiceName · ${speed.toStringAsFixed(2)}x · pitch ${pitch.toStringAsFixed(2)}';

  MascotVoiceProfile copyWith({
    int? speakerId,
    double? speed,
    double? pitch,
    double? noiseScale,
  }) {
    final nextSpeed = (speed ?? this.speed).clamp(0.70, 1.75);
    final nextPitch = (pitch ?? this.pitch).clamp(0.75, 1.25);
    return MascotVoiceProfile(
      mascotId: mascotId,
      kokoroVoiceName: kokoroVoiceName,
      fallbackVoiceName: fallbackVoiceName,
      speakerId: speakerId ?? this.speakerId,
      lengthScale: double.parse((1.0 / nextSpeed).toStringAsFixed(3)),
      speed: nextSpeed,
      pitch: nextPitch,
      noiseScale: noiseScale ?? this.noiseScale,
      preferredGender: preferredGender,
      webPitch: nextPitch,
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

/// Permanently locked `kokoro-en-v0_19` (11 English speakers) voice mapping.
/// Exact `voices.bin` table in `kokoro-en-v0_19`:
/// 0=af, 1=af_bella, 2=af_nicole, 3=af_sarah, 4=af_sky,
/// 5=am_adam, 6=am_michael, 7=bf_emma, 8=bf_isabella, 9=bm_george, 10=bm_lewis.
/// Every speaking character maps to a distinct voice; Kale is bark-SFX-only.
const Map<MascotId, MascotVoiceProfile> kMascotVoiceProfiles = {
  MascotId.utsav: MascotVoiceProfile(
    mascotId: MascotId.utsav,
    kokoroVoiceName: 'am_adam',
    fallbackVoiceName: 'am_michael',
    speakerId: 5,
    lengthScale: 1.000,
    speed: 1.00,
    pitch: 1.00,
    noiseScale: 0.62,
    preferredGender: 'male',
    webPitch: 1.00,
    webRate: 1.00,
    personalityTag: 'Natural warm male voice',
    sampleLine: "You nailed that, Raveena! So proud of you—keep going!",
  ),
  MascotId.ram: MascotVoiceProfile(
    mascotId: MascotId.ram,
    kokoroVoiceName: 'bm_george',
    fallbackVoiceName: 'am_adam',
    speakerId: 9,
    lengthScale: 1.075,
    speed: 0.93,
    pitch: 0.94,
    noiseScale: 0.50,
    preferredGender: 'male',
    webPitch: 0.94,
    webRate: 0.93,
    personalityTag: 'Calm, steady, deeper male voice',
    sampleLine: 'Steady pace, Raveena. Look closely at the key lab clue.',
  ),
  MascotId.shantiMaya: MascotVoiceProfile(
    mascotId: MascotId.shantiMaya,
    kokoroVoiceName: 'af_bella',
    fallbackVoiceName: 'af',
    speakerId: 1,
    lengthScale: 1.053,
    speed: 0.95,
    pitch: 0.98,
    noiseScale: 0.54,
    preferredGender: 'female',
    webPitch: 0.98,
    webRate: 0.95,
    personalityTag: 'Gentle, warm, reassuring female voice',
    sampleLine: 'Take a breath—try that one again. I knew you had it!',
  ),
  MascotId.sabina: MascotVoiceProfile(
    mascotId: MascotId.sabina,
    kokoroVoiceName: 'af_sarah',
    fallbackVoiceName: 'af_bella',
    speakerId: 3,
    lengthScale: 0.952,
    speed: 1.05,
    pitch: 1.04,
    noiseScale: 0.66,
    preferredGender: 'female',
    webPitch: 1.04,
    webRate: 1.05,
    personalityTag: 'Bright, natural young female voice',
    sampleLine: "Three in a row! Let's go, Raveena!",
  ),
  MascotId.sunita: MascotVoiceProfile(
    mascotId: MascotId.sunita,
    kokoroVoiceName: 'af_nicole',
    fallbackVoiceName: 'af_sarah',
    speakerId: 2,
    lengthScale: 0.971,
    speed: 1.03,
    pitch: 1.02,
    noiseScale: 0.64,
    preferredGender: 'female',
    webPitch: 1.02,
    webRate: 1.03,
    personalityTag: 'Cheerful, warm young female voice',
    sampleLine: "Five in a row! You're crushing this!",
  ),
  MascotId.anita: MascotVoiceProfile(
    mascotId: MascotId.anita,
    kokoroVoiceName: 'af_sky',
    fallbackVoiceName: 'af_nicole',
    speakerId: 4,
    lengthScale: 0.926,
    speed: 1.08,
    pitch: 1.06,
    noiseScale: 0.70,
    preferredGender: 'female',
    webPitch: 1.06,
    webRate: 1.08,
    personalityTag: 'Lively, expressive young female voice',
    sampleLine: "Unstoppable! You've got ASCPi locked down!",
  ),
  MascotId.kale: MascotVoiceProfile(
    mascotId: MascotId.kale,
    kokoroVoiceName: 'kale_bark.wav',
    fallbackVoiceName: 'sfx_bark',
    speakerId: 11,
    lengthScale: 1.000,
    speed: 1.00,
    pitch: 1.00,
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
    kokoroVoiceName: 'gopi_squawk.wav + af',
    fallbackVoiceName: 'sfx_squawk',
    speakerId: 0,
    lengthScale: 0.893,
    speed: 1.12,
    pitch: 1.10,
    noiseScale: 0.72,
    preferredGender: 'female',
    webPitch: 1.10,
    webRate: 1.12,
    personalityTag: 'Parrot squawk SFX + crisp short reminder',
    sampleLine: 'Blood Banking is due for a quick review!',
    playSquawkSfxFirst: true,
  ),
  MascotId.labPrincess: MascotVoiceProfile(
    mascotId: MascotId.labPrincess,
    kokoroVoiceName: 'bf_emma',
    fallbackVoiceName: 'bf_isabella',
    speakerId: 7,
    lengthScale: 1.020,
    speed: 0.98,
    pitch: 1.01,
    noiseScale: 0.58,
    preferredGender: 'female',
    webPitch: 1.01,
    webRate: 0.98,
    personalityTag: 'Poised, clear female voice',
    sampleLine: 'New mastery crown unlocked—well earned!',
  ),
  MascotId.microWeb: MascotVoiceProfile(
    mascotId: MascotId.microWeb,
    kokoroVoiceName: 'am_michael',
    fallbackVoiceName: 'am_adam',
    speakerId: 6,
    lengthScale: 0.926,
    speed: 1.08,
    pitch: 1.05,
    noiseScale: 0.68,
    preferredGender: 'male',
    webPitch: 1.05,
    webRate: 1.08,
    personalityTag: 'Crisp, energetic young voice',
    sampleLine: 'Key diagnostic clues are highlighted!',
  ),
  MascotId.pocketBot: MascotVoiceProfile(
    mascotId: MascotId.pocketBot,
    kokoroVoiceName: 'bf_isabella',
    fallbackVoiceName: 'bf_emma',
    speakerId: 8,
    lengthScale: 0.952,
    speed: 1.05,
    pitch: 1.08,
    noiseScale: 0.62,
    preferredGender: 'female',
    webPitch: 1.08,
    webRate: 1.05,
    personalityTag: 'Bright, playful helper voice',
    sampleLine: 'Two distractors cleared—down to two choices!',
  ),
  MascotId.lordAmnesia: MascotVoiceProfile(
    mascotId: MascotId.lordAmnesia,
    kokoroVoiceName: 'bm_lewis',
    fallbackVoiceName: 'bm_george',
    speakerId: 10,
    lengthScale: 1.176,
    speed: 0.85,
    pitch: 0.84,
    noiseScale: 0.54,
    preferredGender: 'male',
    webPitch: 0.84,
    webRate: 0.85,
    personalityTag: 'Deep, slow dramatic villain voice',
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
