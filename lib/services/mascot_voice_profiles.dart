import 'package:ascpi_quest/models/mascot.dart';

/// Personality-matched multi-speaker Sherpa-ONNX TTS voice profile + Web Speech fallback.
/// Uses ONE studio-clean multi-speaker English ONNX model (`vits-vctk`, 109 distinct male &
/// female speakers) so every character keeps a genuinely distinct timbre without downloading
/// 12 separate models.
class MascotVoiceProfile {
  final MascotId mascotId;
  final int speakerId; // Curated distinct speaker index in vits-vctk (0..108)
  final double lengthScale; // Sherpa-ONNX inverse speed (1.0 / speed)
  final double speed; // User-facing playback speed (0.75 - 1.75)
  final double noiseScale; // Expressiveness / intonation variance (0.3 - 1.0)
  final double noiseScaleW; // Phoneme duration expressiveness
  final String preferredGender; // 'male', 'female', or 'any' (for Web Speech matching)
  final double webPitch; // Web Speech API fallback pitch (0.5 - 2.0)
  final double webRate; // Web Speech API fallback rate (0.7 - 1.75)
  final String personalityTag;
  final String sampleLine;
  final bool playBarkSfxFirst; // True for Kale (Black Bhote Kukur bark SFX + narrator)
  final bool playSquawkSfxFirst; // True for Gopi (Emerald Parrot squawk SFX + reminder)

  const MascotVoiceProfile({
    required this.mascotId,
    required this.speakerId,
    required this.lengthScale,
    required this.speed,
    required this.noiseScale,
    this.noiseScaleW = 0.80,
    required this.preferredGender,
    required this.webPitch,
    required this.webRate,
    required this.personalityTag,
    required this.sampleLine,
    this.playBarkSfxFirst = false,
    this.playSquawkSfxFirst = false,
  });

  /// Safely maps [speakerId] into `0 .. numSpeakers - 1` at runtime so swapping
  /// multi-speaker ONNX models never causes out-of-range speaker crashes.
  int resolveSpeakerId(int numSpeakers) {
    if (numSpeakers <= 1) return 0;
    return speakerId.abs() % numSpeakers;
  }

  MascotVoiceProfile copyWith({
    int? speakerId,
    double? speed,
    double? noiseScale,
  }) {
    final nextSpeed = (speed ?? this.speed).clamp(0.7, 1.75);
    return MascotVoiceProfile(
      mascotId: mascotId,
      speakerId: speakerId ?? this.speakerId,
      lengthScale: double.parse((1.0 / nextSpeed).toStringAsFixed(3)),
      speed: nextSpeed,
      noiseScale: noiseScale ?? this.noiseScale,
      noiseScaleW: noiseScaleW,
      preferredGender: preferredGender,
      webPitch: webPitch,
      webRate: nextSpeed,
      personalityTag: personalityTag,
      sampleLine: sampleLine,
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

/// Curated studio-clean `vits-vctk` multi-speaker voice registry for all 12 characters.
/// Male & female characters are assigned clearly separated speaker IDs, speeds, and noise scales.
const Map<MascotId, MascotVoiceProfile> kMascotVoiceProfiles = {
  MascotId.utsav: MascotVoiceProfile(
    mascotId: MascotId.utsav,
    speakerId: 3, // Warm confident young male timbre in VCTK
    lengthScale: 1.000,
    speed: 1.00,
    noiseScale: 0.62,
    preferredGender: 'male',
    webPitch: 0.96,
    webRate: 1.00,
    personalityTag: 'Warm, confident, encouraging male coach',
    sampleLine: "You're the best, Raveena! I'm so proud of how hard you're crushing ASCPi!",
  ),
  MascotId.ram: MascotVoiceProfile(
    mascotId: MascotId.ram,
    speakerId: 18, // Deeper, calm baritone male timbre in VCTK
    lengthScale: 1.087,
    speed: 0.92,
    noiseScale: 0.50,
    noiseScaleW: 0.72,
    preferredGender: 'male',
    webPitch: 0.78,
    webRate: 0.92,
    personalityTag: 'Calm, steady, deeper father mentor',
    sampleLine: 'Read the clinical stem calmly, Raveena. Spot the key lab clue before choosing.',
  ),
  MascotId.shantiMaya: MascotVoiceProfile(
    mascotId: MascotId.shantiMaya,
    speakerId: 5, // Warm, gentle mature female timbre in VCTK
    lengthScale: 1.053,
    speed: 0.95,
    noiseScale: 0.54,
    noiseScaleW: 0.75,
    preferredGender: 'female',
    webPitch: 1.04,
    webRate: 0.95,
    personalityTag: 'Gentle, comforting, reassuring mother guardian',
    sampleLine: 'Take a deep breath, beta—read the pearl again, you already know this!',
  ),
  MascotId.sabina: MascotVoiceProfile(
    mascotId: MascotId.sabina,
    speakerId: 11, // Bright crisp young female voice
    lengthScale: 0.926,
    speed: 1.08,
    noiseScale: 0.68,
    preferredGender: 'female',
    webPitch: 1.18,
    webRate: 1.08,
    personalityTag: 'Bright, upbeat young female hype sister',
    sampleLine: 'YESSS Raveena! Sabina here—that combo streak is completely on fire!',
  ),
  MascotId.sunita: MascotVoiceProfile(
    mascotId: MascotId.sunita,
    speakerId: 27, // Cheerful playful young female voice
    lengthScale: 0.962,
    speed: 1.04,
    noiseScale: 0.66,
    preferredGender: 'female',
    webPitch: 1.26,
    webRate: 1.04,
    personalityTag: 'Cheerful, playful young female hype sister',
    sampleLine: 'Whoa Raveena! Sunita cheering loud—Golden Lab Fever looks amazing on you!',
  ),
  MascotId.anita: MascotVoiceProfile(
    mascotId: MascotId.anita,
    speakerId: 42, // Lively energetic young female voice
    lengthScale: 0.893,
    speed: 1.12,
    noiseScale: 0.72,
    preferredGender: 'female',
    webPitch: 1.14,
    webRate: 1.12,
    personalityTag: 'Lively, energetic young female hype sister',
    sampleLine: 'Go Raveena go! Anita throwing sparkles—the ASCPi exam has no chance!',
  ),
  MascotId.kale: MascotVoiceProfile(
    mascotId: MascotId.kale,
    speakerId: 53, // Playful cheerful narrator after Bhote Kukur bark SFX
    lengthScale: 0.926,
    speed: 1.08,
    noiseScale: 0.74,
    preferredGender: 'any',
    webPitch: 1.30,
    webRate: 1.08,
    personalityTag: 'Playful Bhote Kukur bark SFX + cheerful XP narrator',
    sampleLine: 'Kale did happy Bhote Kukur zoomies and fetched you a shiny bonus XP treat!',
    playBarkSfxFirst: true,
  ),
  MascotId.gopi: MascotVoiceProfile(
    mascotId: MascotId.gopi,
    speakerId: 64, // Quick crisp high-energy reminder voice after parrot squawk SFX
    lengthScale: 0.870,
    speed: 1.15,
    noiseScale: 0.78,
    preferredGender: 'female',
    webPitch: 1.44,
    webRate: 1.15,
    personalityTag: 'Playful parrot squawk SFX + crisp reminder voice',
    sampleLine: 'Squawk! Gopi Radar spotted a dusty subtopic—let us polish it in three fast questions!',
    playSquawkSfxFirst: true,
  ),
  MascotId.labPrincess: MascotVoiceProfile(
    mascotId: MascotId.labPrincess,
    speakerId: 71, // Clear poised celebratory female voice
    lengthScale: 1.020,
    speed: 0.98,
    noiseScale: 0.60,
    preferredGender: 'female',
    webPitch: 1.20,
    webRate: 0.98,
    personalityTag: 'Clear, poised, celebratory royal scientist',
    sampleLine: 'By royal decree of the Lab Kingdom, your mastery sparkles twice as bright!',
  ),
  MascotId.microWeb: MascotVoiceProfile(
    mascotId: MascotId.microWeb,
    speakerId: 82, // Fast snappy heroic young male voice
    lengthScale: 0.909,
    speed: 1.10,
    noiseScale: 0.68,
    preferredGender: 'male',
    webPitch: 1.08,
    webRate: 1.10,
    personalityTag: 'Fast, snappy, heroic young acrobat',
    sampleLine: 'Thwip! Swinging right across the stem—diagnostic keywords tagged and glowing!',
  ),
  MascotId.pocketBot: MascotVoiceProfile(
    mascotId: MascotId.pocketBot,
    speakerId: 91, // Crisp slightly bright quirky gadget voice
    lengthScale: 0.952,
    speed: 1.05,
    noiseScale: 0.64,
    preferredGender: 'female',
    webPitch: 1.32,
    webRate: 1.05,
    personalityTag: 'Crisp, bright, quirky robot-cat helper',
    sampleLine: 'Bling-pop! Pocket Gadget deployed—two wrong options swept cleanly off the bench!',
  ),
  MascotId.lordAmnesia: MascotVoiceProfile(
    mascotId: MascotId.lordAmnesia,
    speakerId: 103, // Slow dramatic deep male villain voice
    lengthScale: 1.176,
    speed: 0.85,
    noiseScale: 0.56,
    noiseScaleW: 0.70,
    preferredGender: 'male',
    webPitch: 0.62,
    webRate: 0.85,
    personalityTag: 'Slow, dramatic, deep cosmic villain',
    sampleLine: 'Mwahaha! Three days without reviewing? Your lab cutoffs are fading into purple mist!',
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
