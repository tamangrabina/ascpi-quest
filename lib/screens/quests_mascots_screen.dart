import 'package:flutter/material.dart';
import 'package:ascpi_quest/models/category_info.dart';
import 'package:ascpi_quest/models/mascot.dart';
import 'package:ascpi_quest/models/user_progress.dart';
import 'package:ascpi_quest/services/sound_service.dart';
import 'package:ascpi_quest/state/app_state.dart';
import 'package:ascpi_quest/theme/app_theme.dart';
import 'package:ascpi_quest/widgets/fullscreen_mascot_overlay.dart';
import 'package:ascpi_quest/widgets/mascot_widgets.dart';

/// Daily Quests + Treasure Chest + Full 12-Character Mascot Stage & Signature Move Showcase
/// + Category Crowns & Skill Badges.
class QuestsMascotsScreen extends StatefulWidget {
  final AppState appState;

  const QuestsMascotsScreen({super.key, required this.appState});

  @override
  State<QuestsMascotsScreen> createState() => _QuestsMascotsScreenState();
}

class _QuestsMascotsScreenState extends State<QuestsMascotsScreen> {
  MascotId _selectedMascot = MascotId.utsav;
  MascotPose _previewPose = MascotPose.cheering;
  bool _previewConfetti = false;

  void _triggerMascotSignature(MascotId id) {
    final profile = kMascots[id]!;
    setState(() {
      _selectedMascot = id;
      _previewPose = MascotPose.signatureMove;
      _previewConfetti = !profile.isVillain;
    });

    // Play signature SFX matching character
    switch (id) {
      case MascotId.microWeb:
        widget.appState.sound.play(SfxType.powerWebThwip);
      case MascotId.pocketBot:
        widget.appState.sound.play(SfxType.powerGadgetPop);
      case MascotId.shantiMaya:
      case MascotId.ram:
        widget.appState.sound.play(SfxType.powerHarp);
      case MascotId.kale:
        widget.appState.sound.play(SfxType.powerDogBark);
      case MascotId.gopi:
        widget.appState.sound.play(SfxType.powerParrotWhistle);
      case MascotId.lordAmnesia:
        widget.appState.sound.play(SfxType.bossRumble);
      case MascotId.sabina:
      case MascotId.sunita:
      case MascotId.anita:
        widget.appState.sound.play(SfxType.comboFlourish);
      default:
        widget.appState.sound.play(SfxType.powerSparkle);
    }

    final spokenLine = profile.lines.isNotEmpty ? profile.lines.first : '';
    widget.appState.voice.speak(id, spokenLine);
    widget.appState.overlay.trigger(
      MascotOverlayEvent(
        mascotId: id,
        action: _overlayActionFor(id),
        caption: spokenLine.isEmpty ? null : spokenLine,
      ),
    );
    widget.appState.setAnnouncement(
      MascotAnnouncement(
        mascotId: id,
        expression:
            profile.isVillain ? MascotExpression.dramatic : MascotExpression.hyped,
        pose: MascotPose.signatureMove,
        message: spokenLine.isEmpty ? 'Bonus XP ready!' : spokenLine,
        moveBadge: profile.roleTitle,
        showConfetti: !profile.isVillain,
      ),
    );
  }

  MascotOverlayAction _overlayActionFor(MascotId id) {
    switch (id) {
      case MascotId.utsav:
        return MascotOverlayAction.utsavSprintCelebrate;
      case MascotId.ram:
        return MascotOverlayAction.edgePeekLeft;
      case MascotId.shantiMaya:
        return MascotOverlayAction.shantiWarmGlide;
      case MascotId.sabina:
      case MascotId.sunita:
      case MascotId.anita:
        return MascotOverlayAction.sisterStarDance;
      case MascotId.kale:
        return MascotOverlayAction.kaleZoomies;
      case MascotId.gopi:
        return MascotOverlayAction.gopiTopSwoop;
      case MascotId.labPrincess:
        return MascotOverlayAction.labPrincessCrownDrop;
      case MascotId.microWeb:
        return MascotOverlayAction.microWebSwing;
      case MascotId.pocketBot:
        return MascotOverlayAction.pocketBotPop;
      case MascotId.lordAmnesia:
        return MascotOverlayAction.lordAmnesiaMist;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.appState.progress;
    final profile = kMascots[_selectedMascot]!;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Daily Quests & Treasure Chest
              const Text(
                'Daily Quests & Treasure Chest',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      ...p.dailyQuests.map((q) {
                        final ratio = q.progress / q.target;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        q.isCompleted
                                            ? Icons.check_circle_rounded
                                            : Icons.radio_button_unchecked_rounded,
                                        color: q.isCompleted
                                            ? AppColors.primaryGreen
                                            : AppColors.inkMuted,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        q.title,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    '${q.progress}/${q.target}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: LinearProgressIndicator(
                                  value: ratio,
                                  minHeight: 8,
                                  color: q.isCompleted
                                      ? AppColors.primaryGreen
                                      : AppColors.skyBlue,
                                  backgroundColor: const Color(0xFFE2E8F0),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                      const SizedBox(height: 6),
                      QuestButton(
                        label: p.dailyChestClaimed
                            ? 'Today\'s Treasure Chest Opened!'
                            : (p.allDailyQuestsDone
                                ? 'Open Treasure Chest (+75 XP & 2x Boost!)'
                                : 'Complete All 3 Quests to Unlock Chest'),
                        icon: Icons.card_giftcard_rounded,
                        expanded: true,
                        color: p.allDailyQuestsDone && !p.dailyChestClaimed
                            ? AppColors.feverGold
                            : const Color(0xFF94A3B8),
                        textColor: p.allDailyQuestsDone && !p.dailyChestClaimed
                            ? AppColors.inkDark
                            : Colors.white,
                        onPressed: p.allDailyQuestsDone && !p.dailyChestClaimed
                            ? () => widget.appState.claimDailyTreasureChest()
                            : null,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),

              // 2. Interactive Mascot Stage & Signature Moves
              const Text(
                'Family & Mascot Squad Stage',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 4),
              const Text(
                'Tap any teammate to perform their signature move, hear their SFX, and test their voice profile!',
                style: TextStyle(color: AppColors.inkMuted, fontSize: 13.5),
              ),
              const SizedBox(height: 12),

              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: profile.primaryColor.withValues(alpha: 0.45),
                    width: 2,
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        MascotStage(
                          mascotId: _selectedMascot,
                          pose: _previewPose,
                          height: 150,
                          showConfetti: _previewConfetti,
                          onTap: () => _triggerMascotSignature(_selectedMascot),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                profile.displayName,
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  color: profile.primaryColor,
                                ),
                              ),
                              Text(
                                profile.roleTitle,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.inkMuted,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Move: ${profile.signatureMove}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Power (${profile.powerName}): ${profile.powerDescription}',
                                style: const TextStyle(fontSize: 13),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  QuestButton(
                                    label: 'Perform Signature Move!',
                                    icon: Icons.auto_awesome_rounded,
                                    color: profile.primaryColor,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 9,
                                    ),
                                    onPressed: () =>
                                        _triggerMascotSignature(_selectedMascot),
                                  ),
                                  if (_selectedMascot == MascotId.labPrincess)
                                    OutlinedButton.icon(
                                      onPressed: () => widget.appState
                                          .activateGoldenCrownBoost(),
                                      icon: const Icon(
                                          Icons.workspace_premium_rounded),
                                      label: const Text('Activate 2x Boost'),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      alignment: WrapAlignment.center,
                      children: MascotId.values.map((id) {
                        final m = kMascots[id]!;
                        final selected = id == _selectedMascot;
                        return InkWell(
                          onTap: () => _triggerMascotSignature(id),
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            width: 84,
                            padding: const EdgeInsets.symmetric(
                              vertical: 8,
                              horizontal: 4,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? m.primaryColor.withValues(alpha: 0.14)
                                  : const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: selected
                                    ? m.primaryColor
                                    : AppColors.borderSoft,
                                width: selected ? 2 : 1.2,
                              ),
                            ),
                            child: Column(
                              children: [
                                MascotFaceBadge(
                                  mascotId: id,
                                  expression: selected
                                      ? MascotExpression.hyped
                                      : MascotExpression.happy,
                                  size: 42,
                                  animatePop: false,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  m.displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),

              // 3. Mastery Crowns & Skill Badges
              const Text(
                'Category Mastery Crowns & Skill Badges',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: kAscpiCategories.map((c) {
                  final cp = p.categories[c.id] ?? CategoryProgress.initial(c.id);
                  return Chip(
                    avatar: CircleAvatar(
                      backgroundColor: c.color,
                      child: Icon(c.icon, size: 14, color: Colors.white),
                    ),
                    label: Text(
                      '${c.shortCode}: ${cp.masteryScore}% (${cp.crownTier.label})',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: kSkillBadges.map((b) {
                  final unlocked = p.unlockedBadges.contains(b.id);
                  return Opacity(
                    opacity: unlocked ? 1.0 : 0.45,
                    child: Container(
                      width: 245,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: unlocked
                              ? AppColors.feverGold
                              : AppColors.borderSoft,
                          width: unlocked ? 2 : 1.2,
                        ),
                      ),
                      child: Row(
                        children: [
                          Text(b.emoji, style: const TextStyle(fontSize: 26)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  b.title,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                  ),
                                ),
                                Text(
                                  b.description,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.inkMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
