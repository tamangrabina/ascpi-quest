import 'package:flutter/material.dart';
import 'package:ascpi_quest/models/category_info.dart';
import 'package:ascpi_quest/models/mascot.dart';
import 'package:ascpi_quest/models/user_progress.dart';
import 'package:ascpi_quest/screens/lesson_screen.dart';
import 'package:ascpi_quest/screens/listen_learn_screen.dart';
import 'package:ascpi_quest/services/sound_service.dart';
import 'package:ascpi_quest/state/app_state.dart';
import 'package:ascpi_quest/theme/app_theme.dart';
import 'package:ascpi_quest/widgets/fullscreen_mascot_overlay.dart';
import 'package:ascpi_quest/widgets/mascot_widgets.dart';

class LearningPathScreen extends StatelessWidget {
  final AppState appState;
  final bool showInlineCoach;

  const LearningPathScreen({
    super.key,
    required this.appState,
    this.showInlineCoach = true,
  });

  void _openLesson(
    BuildContext context,
    String categoryId, {
    LessonMode mode = LessonMode.standard,
    String? titleOverride,
    String? subtopicFilter,
  }) {
    if (appState.progress.hearts <= 0 && mode == LessonMode.standard) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Out of Hearts! Tap Hearts in the top bar for a 3-question Quick Review or Utsav\'s Second Wind.',
          ),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonScreen(
          appState: appState,
          categoryId: categoryId,
          mode: mode,
          titleOverride: titleOverride,
          subtopicFilter: subtopicFilter,
        ),
      ),
    );
  }

  void _openListenLearn(BuildContext context, String categoryId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ListenLearnScreen(
          appState: appState,
          categoryId: categoryId,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = appState.progress;
    final overdue = p.overdueCategories;
    final isFull = p.activeTrack.isFullTrack;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 740),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Rank & XP Progress Ring Header
              _RankHeaderCard(progress: p),
              const SizedBox(height: 14),

              // Compact mobile inline mascot cheer banner (desktop has persistent right panel)
              if (showInlineCoach) ...[
                _InlineMascotCoachBanner(appState: appState),
                const SizedBox(height: 14),
              ],

              // Lord Amnesia Revision Battle Alert (if any category unreviewed 3+ days)
              if (overdue.isNotEmpty) ...[
                _AmnesiaAlertBanner(
                  overdue: overdue.first,
                  onFightBoss: () => _openLesson(
                    context,
                    overdue.first.categoryId,
                    mode: LessonMode.bossBattle,
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // Quick Family Power Actions: Gopi Radar Squawk + Utsav Second Wind
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _QuickPowerTile(
                    mascotId: MascotId.gopi,
                    title: 'Gopi Radar Squawk',
                    subtitle:
                        '3-Q rapid drill on ${appState.weakestCategoryForActiveTrack().shortCode}',
                    color: const Color(0xFF16A34A),
                    onTap: () {
                      appState.sound.play(SfxType.powerParrotWhistle);
                      final weakest = appState.weakestCategoryForActiveTrack();
                      appState.overlay.trigger(
                        MascotOverlayEvent(
                          mascotId: MascotId.gopi,
                          action: MascotOverlayAction.gopiTopSwoop,
                          caption: 'Squawk! Radar drill on ${weakest.name}!',
                        ),
                      );
                      _openLesson(
                        context,
                        weakest.id,
                        mode: LessonMode.rapidDrill,
                        titleOverride: 'Gopi Radar Drill · ${weakest.name}',
                      );
                    },
                  ),
                  _QuickPowerTile(
                    mascotId: MascotId.utsav,
                    title: 'Utsav Second Wind',
                    subtitle: p.canUseSecondWindToday
                        ? 'Daily gift: +2 Hearts or +1 Freeze'
                        : 'Used today — refreshes tomorrow!',
                    color: const Color(0xFF2680EB),
                    disabled: !p.canUseSecondWindToday,
                    onTap: () => _showSecondWindDialog(context),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Winding Path Title
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isFull
                              ? 'Smart Total MLS(ASCPi) Path'
                              : '${p.activeTrack.title} Mastery Ladder',
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          isFull
                              ? 'Weighted across all 7 official ASCPi content domains'
                              : 'Deep subtopic ladder + specialized Boss Battle',
                          style: const TextStyle(
                            color: AppColors.inkMuted,
                            fontSize: 13.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              if (isFull)
                _buildFullTrackPath(context)
              else
                _buildCategoricalLadder(
                  context,
                  categoryById(p.activeTrack.focusCategoryId!),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFullTrackPath(BuildContext context) {
    final offsets = <double>[-36, 36, -24, 34, -30, 26, 0];
    return Column(
      children: List.generate(kAscpiCategories.length, (i) {
        final cat = kAscpiCategories[i];
        final cp = appState.progress.categories[cat.id] ??
            CategoryProgress.initial(cat.id);
        final shift = offsets[i % offsets.length];

        return Column(
          children: [
            Transform.translate(
              offset: Offset(
                MediaQuery.of(context).size.width > 540 ? shift : shift * 0.35,
                0,
              ),
              child: _PathDomainCard(
                category: cat,
                progress: cp,
                stepNumber: i + 1,
                onStudy: () => _openLesson(context, cat.id),
                onListen: () => _openListenLearn(context, cat.id),
                onBoss: () => _openLesson(
                  context,
                  cat.id,
                  mode: LessonMode.bossBattle,
                ),
              ),
            ),
            if (i < kAscpiCategories.length - 1)
              Container(
                width: 4,
                height: 22,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
          ],
        );
      }),
    );
  }

  Widget _buildCategoricalLadder(BuildContext context, CategoryInfo cat) {
    final qs = appState.content.questionsForCategory(cat.id);
    final subtopics = qs.map((q) => q.subtopic).toSet().toList();
    final cp = appState.progress.categories[cat.id] ??
        CategoryProgress.initial(cat.id);

    return Column(
      children: [
        // Specialty header & Listen & Learn shortcut
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cat.color.withValues(alpha: 0.11),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: cat.color.withValues(alpha: 0.45)),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: cat.color,
                child: Icon(cat.icon, color: Colors.white, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${cat.name} Mastery: ${cp.masteryScore}% · ${cp.crownTier.label}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 15.5,
                      ),
                    ),
                    Text(
                      cat.tagline,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton.filled(
                tooltip: 'Listen & Learn Hands-Free Mode',
                style: IconButton.styleFrom(backgroundColor: cat.color),
                onPressed: () => _openListenLearn(context, cat.id),
                icon: const Icon(Icons.headphones_rounded, color: Colors.white),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Subtopic rung nodes
        ...List.generate(subtopics.length, (i) {
          final sub = subtopics[i];
          final subScore = cp.subtopicMastery[sub] ?? 0;
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Card(
              child: ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                leading: CircleAvatar(
                  backgroundColor: cat.color.withValues(alpha: 0.16),
                  child: Text(
                    '${i + 1}',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      color: cat.color,
                    ),
                  ),
                ),
                title: Text(
                  sub,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text('Subtopic Mastery: $subScore%'),
                trailing: QuestButton(
                  label: 'Study',
                  color: cat.color,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  onPressed: () => _openLesson(
                    context,
                    cat.id,
                    titleOverride: '${cat.shortCode} · $sub',
                    subtopicFilter: sub,
                  ),
                ),
              ),
            ),
          );
        }),

        // Specialty Boss Battle Finale Node
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF581C87), Color(0xFF9333EA)],
            ),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Row(
            children: [
              const MascotFaceBadge(
                mascotId: MascotId.lordAmnesia,
                expression: MascotExpression.dramatic,
                size: 56,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${cat.name} Specialty Boss Battle',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                    const Text(
                      'Defeat Lord Amnesia in 5 high-yield rounds for a huge mastery surge!',
                      style: TextStyle(
                        color: Color(0xFFE9D5FF),
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              QuestButton(
                label: 'Battle!',
                color: AppColors.feverGold,
                textColor: AppColors.inkDark,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                onPressed: () => _openLesson(
                  context,
                  cat.id,
                  mode: LessonMode.bossBattle,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _showSecondWindDialog(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Row(
          children: [
            MascotFaceBadge(
              mascotId: MascotId.utsav,
              expression: MascotExpression.proud,
              size: 44,
            ),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                "Utsav's Second Wind",
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ),
        content: const Text(
          "Pick today's Head Coach boost, Raveena! You can claim this once every day:",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppColors.heartRed),
            onPressed: () {
              appState.activateUtsavSecondWind(chooseHearts: true);
              Navigator.pop(ctx);
            },
            icon: const Icon(Icons.favorite_rounded),
            label: const Text('+2 Hearts'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppColors.skyBlue),
            onPressed: () {
              appState.activateUtsavSecondWind(chooseHearts: false);
              Navigator.pop(ctx);
            },
            icon: const Icon(Icons.ac_unit_rounded),
            label: const Text('+1 Freeze'),
          ),
        ],
      ),
    );
  }
}

class _RankHeaderCard extends StatelessWidget {
  final UserProgress progress;

  const _RankHeaderCard({required this.progress});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1CB0F6), Color(0xFF3B82F6)],
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 58,
            height: 58,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: progress.levelProgress,
                  strokeWidth: 6,
                  backgroundColor: Colors.white.withValues(alpha: 0.25),
                  color: AppColors.feverGold,
                ),
                Center(
                  child: Text(
                    'Lv${progress.level}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  progress.rankTitle,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 19,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${progress.xp} XP · ${100 - (progress.xp % 100)} XP to Level ${progress.level + 1} · ${progress.powerUpCharges} Power Charges',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.92),
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineMascotCoachBanner extends StatelessWidget {
  final AppState appState;

  const _InlineMascotCoachBanner({required this.appState});

  @override
  Widget build(BuildContext context) {
    final ann = appState.announcement;
    final profile = kMascots[ann.mascotId]!;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: profile.primaryColor.withValues(alpha: 0.4),
          width: 1.6,
        ),
      ),
      child: Row(
        children: [
          MascotFaceBadge(
            mascotId: ann.mascotId,
            expression: ann.expression,
            size: 52,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${profile.displayName} · ${ann.moveBadge ?? profile.roleTitle}',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 12.5,
                    color: profile.primaryColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  ann.message,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Hear mascot cheer',
            onPressed: () =>
                appState.voice.speakAsMascot(ann.mascotId, ann.message),
            icon: Icon(Icons.volume_up_rounded, color: profile.primaryColor),
          ),
        ],
      ),
    );
  }
}

class _AmnesiaAlertBanner extends StatelessWidget {
  final CategoryProgress overdue;
  final VoidCallback onFightBoss;

  const _AmnesiaAlertBanner({
    required this.overdue,
    required this.onFightBoss,
  });

  @override
  Widget build(BuildContext context) {
    final cat = categoryById(overdue.categoryId);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF581C87), Color(0xFF9333EA)],
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          const MascotFaceBadge(
            mascotId: MascotId.lordAmnesia,
            expression: MascotExpression.dramatic,
            size: 54,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'LORD AMNESIA MEMORY SNAP!',
                  style: TextStyle(
                    color: Color(0xFFFDE047),
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${cat.name} unreviewed for ${overdue.daysSinceReview}+ days! Beat a 5-question Revision Battle to protect your crown!',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          QuestButton(
            label: 'Fight!',
            color: AppColors.feverGold,
            textColor: AppColors.inkDark,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            onPressed: onFightBoss,
          ),
        ],
      ),
    );
  }
}

class _QuickPowerTile extends StatelessWidget {
  final MascotId mascotId;
  final String title;
  final String subtitle;
  final Color color;
  final bool disabled;
  final VoidCallback onTap;

  const _QuickPowerTile({
    required this.mascotId,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
    this.disabled = false,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: disabled ? 0.55 : 1,
      child: InkWell(
        onTap: disabled ? null : onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          width: 340,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: color.withValues(alpha: 0.4), width: 1.5),
          ),
          child: Row(
            children: [
              MascotFaceBadge(mascotId: mascotId, size: 42),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        color: color,
                        fontSize: 13.5,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: color),
            ],
          ),
        ),
      ),
    );
  }
}

class _PathDomainCard extends StatelessWidget {
  final CategoryInfo category;
  final CategoryProgress progress;
  final int stepNumber;
  final VoidCallback onStudy;
  final VoidCallback onListen;
  final VoidCallback onBoss;

  const _PathDomainCard({
    required this.category,
    required this.progress,
    required this.stepNumber,
    required this.onStudy,
    required this.onListen,
    required this.onBoss,
  });

  String _crownEmoji(CrownTier tier) {
    switch (tier) {
      case CrownTier.royal:
        return '👑 Royal';
      case CrownTier.gold:
        return '🥇 Gold';
      case CrownTier.silver:
        return '🥈 Silver';
      case CrownTier.bronze:
        return '🥉 Bronze';
      case CrownTier.none:
        return 'Start';
    }
  }

  @override
  Widget build(BuildContext context) {
    final overdue = progress.isOverdueForRevision;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: overdue
              ? AppColors.bossPurple
              : category.color.withValues(alpha: 0.45),
          width: overdue ? 2.4 : 1.8,
        ),
        boxShadow: [
          BoxShadow(
            color: category.color.withValues(alpha: 0.10),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              // Circular progress node
              SizedBox(
                width: 60,
                height: 60,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: progress.masteryScore / 100.0,
                      strokeWidth: 5.5,
                      backgroundColor: category.color.withValues(alpha: 0.15),
                      color: category.color,
                    ),
                    Center(
                      child: CircleAvatar(
                        radius: 22,
                        backgroundColor: category.color,
                        child: Icon(category.icon, color: Colors.white, size: 22),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '$stepNumber. ${category.name}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 16.5,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: category.color.withValues(alpha: 0.13),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Exam ${category.weightLabel}',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: category.color,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      category.tagline,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Mastery ${progress.masteryScore}% · ${_crownEmoji(progress.crownTier)}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: overdue
                            ? AppColors.bossPurple
                            : AppColors.inkDark,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: QuestButton(
                  label: overdue ? 'Revision Boss!' : 'Flash-Teach + Quiz',
                  icon: overdue
                      ? Icons.shield_rounded
                      : Icons.play_arrow_rounded,
                  color: overdue ? AppColors.bossPurple : category.color,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  onPressed: overdue ? onBoss : onStudy,
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: onListen,
                icon: const Icon(Icons.headphones_rounded, size: 18),
                label: const Text('Listen'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
