import 'dart:math';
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

enum _SkillNodeKind { lesson, chest, boss }

enum _SkillNodeState { locked, active, completed, crowned }

class _SkillNodeSpec {
  final String label;
  final String subtitle;
  final _SkillNodeKind kind;
  final _SkillNodeState state;
  final Color color;
  final IconData icon;
  final CrownTier crownTier;
  final VoidCallback onTap;

  const _SkillNodeSpec({
    required this.label,
    required this.subtitle,
    required this.kind,
    required this.state,
    required this.color,
    required this.icon,
    this.crownTier = CrownTier.none,
    required this.onTap,
  });
}

/// Complete Duolingo-Style Redesign:
/// - Daily XP Goal Ring & RPG Status Header
/// - Vibrant Colored Unit Header Banners with Guidebook/Audio shortcut
/// - Curved Vertical S-Shaped Winding Skill Tree with 3D pressable circular nodes
///   (Locked / Active Pulsing with bouncing START bubble / Completed Gold / Crowned),
///   Milestone Treasure Chests, and Lord Amnesia Boss Battle Nodes!
class LearningPathScreen extends StatefulWidget {
  final AppState appState;
  final bool showInlineCoach;

  const LearningPathScreen({
    super.key,
    required this.appState,
    this.showInlineCoach = true,
  });

  @override
  State<LearningPathScreen> createState() => _LearningPathScreenState();
}

class _LearningPathScreenState extends State<LearningPathScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  void _openLesson(
    BuildContext context,
    String categoryId, {
    LessonMode mode = LessonMode.standard,
    String? titleOverride,
    String? subtopicFilter,
  }) {
    if (widget.appState.progress.hearts <= 0 && mode == LessonMode.standard) {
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
          appState: widget.appState,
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
          appState: widget.appState,
          categoryId: categoryId,
        ),
      ),
    );
  }

  Future<void> _openMilestoneChest(BuildContext context, CategoryInfo cat) async {
    await widget.appState.sound.play(SfxType.chestUnlock);
    widget.appState.overlay.trigger(
      const MascotOverlayEvent(
        mascotId: MascotId.labPrincess,
        action: MascotOverlayAction.labPrincessCrownDrop,
        caption: 'Double mastery active for 15 minutes!',
      ),
    );
    await widget.appState.activateGoldenCrownBoost();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${cat.name} Milestone Chest opened! Lab Princess activated 15-min 2x Golden Crown Boost!',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.appState.progress;
    final overdue = p.overdueCategories;
    final isFull = p.activeTrack.isFullTrack;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 40),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 740),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Daily XP Goal Ring & Rank RPG Card
              _DailyGoalAndRankCard(
                progress: p,
                onClaimChest: p.allDailyQuestsDone && !p.dailyChestClaimed
                    ? () => widget.appState.claimDailyTreasureChest()
                    : null,
              ),
              const SizedBox(height: 12),

              // Compact mobile inline mascot cheer banner
              if (widget.showInlineCoach) ...[
                _InlineMascotCoachBanner(appState: widget.appState),
                const SizedBox(height: 12),
              ],

              // Lord Amnesia Overdue Alert Banner
              if (overdue.isNotEmpty) ...[
                _AmnesiaAlertBanner(
                  overdue: overdue.first,
                  onFightBoss: () => _openLesson(
                    context,
                    overdue.first.categoryId,
                    mode: LessonMode.bossBattle,
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // Quick Family Powers Row (Gopi Radar + Utsav Second Wind)
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _QuickPowerTile(
                    mascotId: MascotId.gopi,
                    title: 'Gopi Radar Squawk',
                    subtitle:
                        '3-Q rapid drill on ${widget.appState.weakestCategoryForActiveTrack().shortCode}',
                    color: const Color(0xFF16A34A),
                    onTap: () {
                      widget.appState.sound.play(SfxType.powerParrotWhistle);
                      final weakest =
                          widget.appState.weakestCategoryForActiveTrack();
                      widget.appState.overlay.trigger(
                        MascotOverlayEvent(
                          mascotId: MascotId.gopi,
                          action: MascotOverlayAction.gopiTopSwoop,
                          caption: '${weakest.name} is due!',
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
                        : 'Claimed today — refreshes tomorrow!',
                    color: const Color(0xFF0D9488),
                    disabled: !p.canUseSecondWindToday,
                    onTap: () => _showSecondWindDialog(context),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // 2. Winding Duolingo-Style S-Curve Skill Tree Units!
              if (isFull)
                ...List.generate(kAscpiCategories.length, (uIdx) {
                  final cat = kAscpiCategories[uIdx];
                  return _buildUnitSkillTree(
                    context,
                    unitIndex: uIdx + 1,
                    cat: cat,
                    deepCategorical: false,
                  );
                })
              else
                _buildUnitSkillTree(
                  context,
                  unitIndex: 1,
                  cat: categoryById(p.activeTrack.focusCategoryId!),
                  deepCategorical: true,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUnitSkillTree(
    BuildContext context, {
    required int unitIndex,
    required CategoryInfo cat,
    required bool deepCategorical,
  }) {
    final cp = widget.appState.progress.categories[cat.id] ??
        CategoryProgress.initial(cat.id);
    final qs = widget.appState.content.questionsForCategory(cat.id);
    final uniqueSubtopics = qs.map((q) => q.subtopic).toSet().toList();
    final lessonSubtopics = deepCategorical
        ? uniqueSubtopics.take(6).toList()
        : uniqueSubtopics.take(3).toList();

    final nodes = <_SkillNodeSpec>[];
    final lessonsDone = cp.lessonsCompleted;
    bool activeAssigned = false;

    for (int i = 0; i < lessonSubtopics.length; i++) {
      final sub = lessonSubtopics[i];
      final subMastery = cp.subtopicMastery[sub] ?? 0;
      _SkillNodeState st;
      if (subMastery >= 80 || cp.crownTier.index >= CrownTier.gold.index) {
        st = _SkillNodeState.crowned;
      } else if (i < lessonsDone || subMastery >= 40) {
        st = _SkillNodeState.completed;
      } else if (!activeAssigned) {
        st = _SkillNodeState.active;
        activeAssigned = true;
      } else {
        st = _SkillNodeState.locked;
      }

      nodes.add(
        _SkillNodeSpec(
          label: sub,
          subtitle: 'Flash-Teach + Adaptive Quiz',
          kind: _SkillNodeKind.lesson,
          state: st,
          color: cat.color,
          icon: i == 0 ? cat.icon : Icons.auto_stories_rounded,
          crownTier: cp.crownTier,
          onTap: () => _openLesson(
            context,
            cat.id,
            titleOverride: '${cat.shortCode} · $sub',
            subtopicFilter: sub,
          ),
        ),
      );

      // Insert a Milestone Treasure Chest halfway through each unit!
      if (i == (lessonSubtopics.length ~/ 2) - 1 ||
          (lessonSubtopics.length <= 2 && i == 0)) {
        nodes.add(
          _SkillNodeSpec(
            label: '${cat.shortCode} Milestone Chest',
            subtitle: 'Tap for 2x Golden Crown Boost!',
            kind: _SkillNodeKind.chest,
            state: lessonsDone > i
                ? _SkillNodeState.completed
                : _SkillNodeState.active,
            color: AppColors.feverGold,
            icon: Icons.card_giftcard_rounded,
            onTap: () => _openMilestoneChest(context, cat),
          ),
        );
      }
    }

    // End every unit with a Lord Amnesia Unit Boss Battle node!
    nodes.add(
      _SkillNodeSpec(
        label: '${cat.shortCode} Unit Boss Battle',
        subtitle: cp.isOverdueForRevision
            ? 'OVERDUE! Defeat Lord Amnesia (5 HP)'
            : '5-HP Revision Challenge',
        kind: _SkillNodeKind.boss,
        state: cp.isOverdueForRevision
            ? _SkillNodeState.active
            : (lessonsDone >= lessonSubtopics.length
                ? _SkillNodeState.completed
                : _SkillNodeState.locked),
        color: AppColors.bossPurple,
        icon: Icons.shield_rounded,
        onTap: () => _openLesson(
          context,
          cat.id,
          mode: LessonMode.bossBattle,
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 26),
      child: Column(
        children: [
          // Duolingo-style Unit Header Banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              color: cat.color,
              borderRadius: BorderRadius.circular(20),
              border: Border(
                bottom: BorderSide(
                  color: HSLColor.fromColor(cat.color)
                      .withLightness(
                        (HSLColor.fromColor(cat.color).lightness - 0.14)
                            .clamp(0.0, 1.0),
                      )
                      .toColor(),
                  width: 4,
                ),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'UNIT $unitIndex · EXAM WEIGHT ${cat.weightLabel} · ${qs.length} Qs',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.88),
                          fontWeight: FontWeight.w900,
                          fontSize: 11.5,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        cat.name,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 20,
                        ),
                      ),
                      Text(
                        'Mastery ${cp.masteryScore}% · ${cp.crownTier.label}',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.92),
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.7),
                      width: 1.6,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () => _openListenLearn(context, cat.id),
                  icon: const Icon(Icons.headphones_rounded, size: 18),
                  label: const Text(
                    'Listen',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Curved S-Shaped Winding Skill Tree Canvas!
          _WindingSkillTreeSection(
            nodes: nodes,
            pulseAnimation: _pulseCtrl,
            accentColor: cat.color,
            unitIndex: unitIndex,
          ),
        ],
      ),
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
          "Pick today's Head Coach boost, Raveena! Claim once every day:",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppColors.heartRed),
            onPressed: () {
              widget.appState.activateUtsavSecondWind(chooseHearts: true);
              Navigator.pop(ctx);
            },
            icon: const Icon(Icons.favorite_rounded),
            label: const Text('+2 Hearts'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppColors.skyBlue),
            onPressed: () {
              widget.appState.activateUtsavSecondWind(chooseHearts: false);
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

class _WindingSkillTreeSection extends StatelessWidget {
  final List<_SkillNodeSpec> nodes;
  final Animation<double> pulseAnimation;
  final Color accentColor;
  final int unitIndex;

  const _WindingSkillTreeSection({
    required this.nodes,
    required this.pulseAnimation,
    required this.accentColor,
    required this.unitIndex,
  });

  static const double _rowHeight = 122.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final centerX = w / 2;
        final amp = min(92.0, w * 0.24);
        final totalH = nodes.length * _rowHeight + 16;

        final centers = <Offset>[];
        for (int i = 0; i < nodes.length; i++) {
          final phase = (i + unitIndex) * 0.95;
          final x = centerX + sin(phase) * amp;
          final y = i * _rowHeight + 56;
          centers.add(Offset(x, y));
        }

        return SizedBox(
          width: w,
          height: totalH,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Winding curved S-path connector lines behind nodes
              Positioned.fill(
                child: CustomPaint(
                  painter: _SkillTreePathPainter(
                    centers: centers,
                    color: accentColor.withValues(alpha: 0.28),
                  ),
                ),
              ),

              // Decorative friendly family mascot standing beside the S-curve!
              Positioned(
                left: centers.first.dx > centerX ? 14 : null,
                right: centers.first.dx <= centerX ? 14 : null,
                top: _rowHeight * 0.6,
                child: Opacity(
                  opacity: 0.95,
                  child: MascotStage(
                    mascotId: MascotId.values[(unitIndex - 1) % 8],
                    pose: MascotPose.encouraging,
                    height: 112,
                    showAura: false,
                  ),
                ),
              ),

              // 3D Pressable Skill Tree Nodes
              for (int i = 0; i < nodes.length; i++)
                Positioned(
                  left: centers[i].dx - 88,
                  top: centers[i].dy - 46,
                  width: 176,
                  child: _PressableSkillNode(
                    spec: nodes[i],
                    pulseAnimation: pulseAnimation,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _SkillTreePathPainter extends CustomPainter {
  final List<Offset> centers;
  final Color color;

  _SkillTreePathPainter({required this.centers, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (centers.length < 2) return;
    final path = Path()..moveTo(centers.first.dx, centers.first.dy);
    for (int i = 0; i < centers.length - 1; i++) {
      final p0 = centers[i];
      final p1 = centers[i + 1];
      final midY = (p0.dy + p1.dy) / 2;
      path.cubicTo(p0.dx, midY, p1.dx, midY, p1.dx, p1.dy);
    }

    final trackPaint = Paint()
      ..color = color
      ..strokeWidth = 10
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, trackPaint);

    // Inner bright dashed trail
    final innerPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.72)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, innerPaint);
  }

  @override
  bool shouldRepaint(covariant _SkillTreePathPainter oldDelegate) => false;
}

class _PressableSkillNode extends StatefulWidget {
  final _SkillNodeSpec spec;
  final Animation<double> pulseAnimation;

  const _PressableSkillNode({
    required this.spec,
    required this.pulseAnimation,
  });

  @override
  State<_PressableSkillNode> createState() => _PressableSkillNodeState();
}

class _PressableSkillNodeState extends State<_PressableSkillNode> {
  bool _pressed = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.spec;
    final isLocked = s.state == _SkillNodeState.locked;
    final isActive = s.state == _SkillNodeState.active;
    final isCrowned = s.state == _SkillNodeState.crowned;
    final isCompleted = s.state == _SkillNodeState.completed;

    final baseColor = isLocked
        ? const Color(0xFFCBD5E1)
        : (isCrowned || isCompleted
            ? (s.kind == _SkillNodeKind.boss
                ? AppColors.bossPurple
                : AppColors.feverGold)
            : s.color);
    final rimColor = HSLColor.fromColor(baseColor)
        .withLightness(
          (HSLColor.fromColor(baseColor).lightness - 0.16).clamp(0.0, 1.0),
        )
        .toColor();

    return RepaintBoundary(
      child: MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Floating START bubble for active pulsing node or Crown tag
        if (isActive && s.kind == _SkillNodeKind.lesson)
          AnimatedBuilder(
            animation: widget.pulseAnimation,
            builder: (_, child) => Transform.translate(
              offset: Offset(0, -widget.pulseAnimation.value * 5),
              child: child,
            ),
            child: Container(
              margin: const EdgeInsets.only(bottom: 4),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: s.color, width: 1.8),
                boxShadow: [
                  BoxShadow(
                    color: s.color.withValues(alpha: 0.2),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Text(
                'START',
                style: TextStyle(
                  color: s.color,
                  fontWeight: FontWeight.w900,
                  fontSize: 10.5,
                  letterSpacing: 0.8,
                ),
              ),
            ),
          )
        else if (isCrowned)
          Container(
            margin: const EdgeInsets.only(bottom: 4),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF3C7),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.feverGold),
            ),
            child: const Text(
              '👑 CROWNED',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w900,
                color: Color(0xFF92400E),
              ),
            ),
          ),

        // 3D Tactile Circular Skill Node
        GestureDetector(
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) {
            setState(() => _pressed = false);
            s.onTap();
          },
          onTapCancel: () => setState(() => _pressed = false),
          child: AnimatedBuilder(
            animation: widget.pulseAnimation,
            builder: (_, child) {
              final glow = isActive
                  ? (6.0 + widget.pulseAnimation.value * 8.0)
                  : (_hovered ? 10.0 : 0.0);
              return Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: (isActive || _hovered)
                      ? [
                          BoxShadow(
                            color: baseColor.withValues(alpha: 0.42),
                            blurRadius: glow,
                            spreadRadius: _hovered ? 3 : 2,
                          ),
                        ]
                      : null,
                ),
                child: child,
              );
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 90),
              width: s.kind == _SkillNodeKind.boss ? 82 : 76,
              height: s.kind == _SkillNodeKind.boss ? 76 : 70,
              transform: Matrix4.translationValues(
                0,
                _pressed ? 4 : (_hovered ? -2 : 0),
                0,
              ),
              decoration: BoxDecoration(
                color: baseColor,
                shape: BoxShape.circle,
                border: Border(
                  bottom: BorderSide(color: rimColor, width: _pressed ? 2 : 6),
                ),
              ),
              child: Center(
                child: s.kind == _SkillNodeKind.boss
                    ? const MascotFaceBadge(
                        mascotId: MascotId.lordAmnesia,
                        expression: MascotExpression.dramatic,
                        size: 52,
                        showBorder: false,
                        animatePop: false,
                      )
                    : Icon(
                        isCompleted
                            ? Icons.star_rounded
                            : (isLocked ? Icons.lock_open_rounded : s.icon),
                        color: isLocked ? const Color(0xFF64748B) : Colors.white,
                        size: 32,
                      ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 5),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            s.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: isLocked ? AppColors.inkMuted : AppColors.inkDark,
            ),
          ),
        ),
      ],
    ),
    ),
    );
  }
}

class _DailyGoalAndRankCard extends StatelessWidget {
  final UserProgress progress;
  final VoidCallback? onClaimChest;

  const _DailyGoalAndRankCard({
    required this.progress,
    this.onClaimChest,
  });

  @override
  Widget build(BuildContext context) {
    final completedQuests =
        progress.dailyQuests.where((q) => q.isCompleted).length;
    final dailyGoalPct = ((progress.xp % 50) / 50.0).clamp(0.08, 1.0);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0EA5E9), Color(0xFF2563EB)],
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 62,
            height: 62,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: dailyGoalPct,
                  strokeWidth: 6.5,
                  backgroundColor: Colors.white.withValues(alpha: 0.25),
                  color: AppColors.feverGold,
                ),
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Lv${progress.level}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 13.5,
                        ),
                      ),
                      const Text(
                        'GOAL',
                        style: TextStyle(
                          color: Color(0xFFFEF08A),
                          fontWeight: FontWeight.w900,
                          fontSize: 8.5,
                        ),
                      ),
                    ],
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
                    fontSize: 18.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${progress.xp} XP · Daily Quests $completedQuests/${progress.dailyQuests.length} · ${progress.powerUpCharges} Power Charges',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.92),
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
          if (onClaimChest != null)
            QuestButton(
              label: 'Chest!',
              icon: Icons.card_giftcard_rounded,
              color: AppColors.feverGold,
              textColor: AppColors.inkDark,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              onPressed: onClaimChest,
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
            onPressed: () => appState.voice.speak(ann.mascotId, ann.message),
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
