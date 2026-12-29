import 'package:flutter/material.dart';

enum MascotId {
  utsav,
  ram,
  shantiMaya,
  sabina,
  sunita,
  anita,
  kale,
  gopi,
  labPrincess,
  microWeb,
  pocketBot,
  lordAmnesia,
}

enum MascotExpression {
  happy,
  proud,
  wink,
  thinking,
  worried,
  hyped,
  dramatic,
}

enum MascotPose {
  idle,
  walking,
  cheering,
  thinking,
  encouraging,
  victory,
  signatureMove,
}

extension MascotIdExt on MascotId {
  String get folderName {
    switch (this) {
      case MascotId.utsav:
        return 'utsav';
      case MascotId.ram:
        return 'ram';
      case MascotId.shantiMaya:
        return 'shanti_maya';
      case MascotId.sabina:
        return 'sabina';
      case MascotId.sunita:
        return 'sunita';
      case MascotId.anita:
        return 'anita';
      case MascotId.kale:
        return 'kale';
      case MascotId.gopi:
        return 'gopi';
      case MascotId.labPrincess:
        return 'lab_princess';
      case MascotId.microWeb:
        return 'micro_web';
      case MascotId.pocketBot:
        return 'pocket_bot';
      case MascotId.lordAmnesia:
        return 'lord_amnesia';
    }
  }
}

extension MascotExpressionExt on MascotExpression {
  String get fileName => name;
}

extension MascotPoseExt on MascotPose {
  String get fileName {
    switch (this) {
      case MascotPose.signatureMove:
        return 'signature_move';
      default:
        return name;
    }
  }
}

class VoiceProfile {
  final double pitch;
  final double rate;
  final int sherpaSpeakerId;
  final String label;

  const VoiceProfile({
    required this.pitch,
    required this.rate,
    required this.sherpaSpeakerId,
    required this.label,
  });
}

class MascotProfile {
  final MascotId id;
  final String displayName;
  final String roleTitle;
  final String signatureMove;
  final String powerName;
  final String powerDescription;
  final String triggerSummary;
  final Color primaryColor;
  final Color accentColor;
  final List<String> lines;
  final VoiceProfile voice;
  final bool isVillain;

  const MascotProfile({
    required this.id,
    required this.displayName,
    required this.roleTitle,
    required this.signatureMove,
    required this.powerName,
    required this.powerDescription,
    required this.triggerSummary,
    required this.primaryColor,
    required this.accentColor,
    required this.lines,
    required this.voice,
    this.isVillain = false,
  });

  String faceAsset(MascotExpression expression) =>
      'assets/mascots/${id.folderName}/face/${expression.fileName}.png';

  String bodyAsset(MascotPose pose) =>
      'assets/mascots/${id.folderName}/body/${pose.fileName}.png';
}

const Map<MascotId, MascotProfile> kMascots = {
  MascotId.utsav: MascotProfile(
    id: MascotId.utsav,
    displayName: 'Utsav',
    roleTitle: 'Husband · Head Coach',
    signatureMove: 'Victory Lift & Confetti Cannon',
    powerName: 'Second Wind',
    powerDescription: 'Once per day, restores 2 Hearts OR grants a Streak Freeze.',
    triggerSummary: 'Daily goals, level-ups & milestones',
    primaryColor: Color(0xFF0D9488),
    accentColor: Color(0xFFF59E0B),
    lines: [
      "You're the best, Raveena! I'm so proud of you.",
      'Every single question brings you closer to MLS(ASCPi)!',
      'Victory Lift activated! Keep shining, my brilliant scientist!',
    ],
    voice: VoiceProfile(pitch: 0.92, rate: 1.0, sherpaSpeakerId: 3, label: 'Warm Coach'),
  ),
  MascotId.ram: MascotProfile(
    id: MascotId.ram,
    displayName: 'Ram',
    roleTitle: 'Father · Strategy Mentor (Tamang Attire)',
    signatureMove: 'Waistcoat Adjust & Clinical Pearl Glow',
    powerName: 'Clinical Pearl Shield',
    powerDescription: 'Once per quiz, reveals a high-yield rule or reference range clue.',
    triggerSummary: 'Pre-quiz briefings, Level 3 vignettes & Boss Battles',
    primaryColor: Color(0xFF1E294E),
    accentColor: Color(0xFFEAB308),
    lines: [
      'Read the stem calmly, Raveena—spot the key lab clue first.',
      'Strategy beats speed: eliminate two distractors and trust your principles.',
      'Here is a Clinical Pearl from the bench—lock it in!',
    ],
    voice: VoiceProfile(pitch: 0.80, rate: 0.92, sherpaSpeakerId: 18, label: 'Calm Father Mentor'),
  ),
  MascotId.shantiMaya: MascotProfile(
    id: MascotId.shantiMaya,
    displayName: 'Shanti Maya',
    roleTitle: 'Mother · Warmth Guardian (Tamang Attire)',
    signatureMove: 'Warm Hug Aura',
    powerName: 'Heart Mend',
    powerDescription: 'Once per lesson, negates Heart loss on one wrong answer and lets you retry.',
    triggerSummary: 'Wrong answers & low-heart warnings',
    primaryColor: Color(0xFF9F1239),
    accentColor: Color(0xFF0D9488),
    lines: [
      'Take a breath, read the clue again—you know this!',
      'Mistakes are just warmups for exam day. I protected your heart!',
      'Drink some water and smile—you are doing wonderfully, beta.',
    ],
    voice: VoiceProfile(pitch: 1.08, rate: 0.95, sherpaSpeakerId: 5, label: 'Gentle Mother'),
  ),
  MascotId.sabina: MascotProfile(
    id: MascotId.sabina,
    displayName: 'Sabina',
    roleTitle: 'Sister Hype Squad · Coral Ponytail',
    signatureMove: 'Synchronized Star Dance',
    powerName: 'Combo Charge',
    powerDescription: 'On 3x/5x streaks, doubles XP on the next question with a hype burst!',
    triggerSummary: '3x and 5x+ combo streaks (rotating sister)',
    primaryColor: Color(0xFFEC4899),
    accentColor: Color(0xFFFB7185),
    lines: [
      'YESSS Raveena! Sabina here—that combo is on FIRE!',
      'Star Dance activated! Next question is DOUBLE XP!',
    ],
    voice: VoiceProfile(pitch: 1.18, rate: 1.08, sherpaSpeakerId: 11, label: 'Bright Sister'),
  ),
  MascotId.sunita: MascotProfile(
    id: MascotId.sunita,
    displayName: 'Sunita',
    roleTitle: 'Sister Hype Squad · Sunny Wavy Hair',
    signatureMove: 'Synchronized Star Dance',
    powerName: 'Combo Charge',
    powerDescription: 'On 3x/5x streaks, doubles XP on the next question with a hype burst!',
    triggerSummary: '3x and 5x+ combo streaks (rotating sister)',
    primaryColor: Color(0xFFD9960A),
    accentColor: Color(0xFFFACC15),
    lines: [
      'WHOA Raveena! Sunita jumping in—unstoppable Golden Lab Fever!',
      'Rainbow sparkle boost! You are crushing these clinical cases!',
    ],
    voice: VoiceProfile(pitch: 1.24, rate: 1.04, sherpaSpeakerId: 27, label: 'Cheerful Sister'),
  ),
  MascotId.anita: MascotProfile(
    id: MascotId.anita,
    displayName: 'Anita',
    roleTitle: 'Sister Hype Squad · Turquoise Braid',
    signatureMove: 'Synchronized Star Dance',
    powerName: 'Combo Charge',
    powerDescription: 'On 3x/5x streaks, doubles XP on the next question with a hype burst!',
    triggerSummary: '3x and 5x+ combo streaks (rotating sister)',
    primaryColor: Color(0xFF0EA5E9),
    accentColor: Color(0xFF14B8A6),
    lines: [
      'GO RAVEENA GO! Anita throwing confetti—ASCPi has no chance!',
      'Combo Charge locked in! Keep that streak soaring!',
    ],
    voice: VoiceProfile(pitch: 1.15, rate: 1.12, sherpaSpeakerId: 42, label: 'Lively Sister'),
  ),
  MascotId.kale: MascotProfile(
    id: MascotId.kale,
    displayName: 'Kale',
    roleTitle: 'Black Bhote Kukur · XP Buddy',
    signatureMove: 'Happy Zoomies & Tail Wag Dash',
    powerName: 'Bonus Treat Fetch',
    powerDescription: 'Randomly fetches +10 to +25 bonus XP or a Power-Up Charge after lessons.',
    triggerSummary: 'Lesson completions & daily login',
    primaryColor: Color(0xFF18181B),
    accentColor: Color(0xFFDC2626),
    lines: [
      'Woof! Kale did fluffy Bhote Kukur zoomies and fetched you bonus XP treats!',
      'Bushy tail wagging at maximum speed—what a great session, Raveena!',
    ],
    voice: VoiceProfile(pitch: 1.30, rate: 1.08, sherpaSpeakerId: 53, label: 'Playful Bark + Narrator'),
  ),
  MascotId.gopi: MascotProfile(
    id: MascotId.gopi,
    displayName: 'Gopi',
    roleTitle: 'Emerald Parrot · Reminder Bird',
    signatureMove: 'Flutter Swoop & Wing Flap',
    powerName: 'Radar Squawk',
    powerDescription: 'Highlights your weakest subtopic and queues a 3-question rapid drill.',
    triggerSummary: 'Spaced-repetition reminders & overdue categories',
    primaryColor: Color(0xFF16A34A),
    accentColor: Color(0xFFDC2626),
    lines: [
      'Squawk! Gopi Radar spotted a dusty topic—let us polish it in 3 quick questions!',
      'Flutter swoop! Time for a fresh review before Lord Amnesia sneaks in!',
    ],
    voice: VoiceProfile(pitch: 1.42, rate: 1.15, sherpaSpeakerId: 64, label: 'Crisp Parrot Reminder'),
  ),
  MascotId.labPrincess: MascotProfile(
    id: MascotId.labPrincess,
    displayName: 'Lab Princess',
    roleTitle: 'Royal Scientist',
    signatureMove: 'Royal Wand Wave & Crown Drop',
    powerName: 'Golden Crown Boost',
    powerDescription: 'Doubles category mastery gain for 15 minutes!',
    triggerSummary: 'Category mastery upgrades & Treasure Chest openings',
    primaryColor: Color(0xFFF472B6),
    accentColor: Color(0xFFFACC15),
    lines: [
      'By royal decree of the Lab Kingdom, your mastery sparkles twice as bright!',
      'Crown dropped! Golden Crown Boost doubles your mastery for 15 minutes!',
    ],
    voice: VoiceProfile(pitch: 1.24, rate: 1.0, sherpaSpeakerId: 8, label: 'Royal Sparkle'),
  ),
  MascotId.microWeb: MascotProfile(
    id: MascotId.microWeb,
    displayName: 'Micro-Web',
    roleTitle: 'Lab-Suit Acrobat',
    signatureMove: 'Lab-Web Swing & Keyword Zap',
    powerName: 'Keyword Web',
    powerDescription: '1–2 uses per quiz: highlights the diagnostic keywords right in the stem!',
    triggerSummary: 'On-demand Power-Up tap during quizzes',
    primaryColor: Color(0xFFDC2626),
    accentColor: Color(0xFF2563EB),
    lines: [
      'Thwip! Spotted the diagnostic clues for you—check the highlighted words!',
      'Swinging through the clinical stem—key hints tagged!',
    ],
    voice: VoiceProfile(pitch: 1.05, rate: 1.12, sherpaSpeakerId: 9, label: 'Agile Hero'),
  ),
  MascotId.pocketBot: MascotProfile(
    id: MascotId.pocketBot,
    displayName: 'Pocket-Bot',
    roleTitle: 'Helper Robot-Cat',
    signatureMove: 'Pocket Pop & Gadget Reveal',
    powerName: '50/50 Lab Gadget',
    powerDescription: '1 use per quiz: sweeps away two wrong answer choices!',
    triggerSummary: 'On-demand Power-Up tap during quizzes',
    primaryColor: Color(0xFF0EA5E9),
    accentColor: Color(0xFFFACC15),
    lines: [
      'Bling-pop! Two distractors swept cleanly out of the lab!',
      'Pocket Gadget deployed! Only two choices remain—you got this!',
    ],
    voice: VoiceProfile(pitch: 1.28, rate: 1.05, sherpaSpeakerId: 10, label: 'Cute Bot'),
  ),
  MascotId.lordAmnesia: MascotProfile(
    id: MascotId.lordAmnesia,
    displayName: 'Lord Amnesia',
    roleTitle: 'Cosmic Memory Villain',
    signatureMove: 'Purple Snap & Mist Pulse',
    powerName: 'Memory Decay Snap',
    powerDescription: 'Appears on categories unreviewed for 3+ days until defeated in a 5-question Revision Battle.',
    triggerSummary: 'Categories unreviewed for 3+ days',
    primaryColor: Color(0xFF9333EA),
    accentColor: Color(0xFFD8B4FE),
    lines: [
      'Mwahaha! Three days without reviewing? Your lab cutoffs are fading into purple mist!',
      'Nooo! That clinical rationale burned right through my memory shield! *Poof!*',
    ],
    voice: VoiceProfile(pitch: 0.68, rate: 0.9, sherpaSpeakerId: 11, label: 'Dramatic Villain'),
    isVillain: true,
  ),
};

const List<MascotId> kSisterSquad = [
  MascotId.sabina,
  MascotId.sunita,
  MascotId.anita,
];
