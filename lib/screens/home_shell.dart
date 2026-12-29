import 'package:flutter/material.dart';
import 'package:ascpi_quest/models/category_info.dart';
import 'package:ascpi_quest/models/mascot.dart';
import 'package:ascpi_quest/screens/learning_path_screen.dart';
import 'package:ascpi_quest/screens/lesson_screen.dart';
import 'package:ascpi_quest/screens/mock_exam_screen.dart';
import 'package:ascpi_quest/screens/pdf_reader_screen.dart';
import 'package:ascpi_quest/screens/quests_mascots_screen.dart';
import 'package:ascpi_quest/screens/settings_screen.dart';
import 'package:ascpi_quest/state/app_state.dart';
import 'package:ascpi_quest/theme/app_theme.dart';
import 'package:ascpi_quest/widgets/mascot_widgets.dart';
import 'package:ascpi_quest/widgets/top_hud.dart';

/// Responsive Material 3 Shell:
/// - Compact (Phone < 680): BottomNavigationBar + single-column content
/// - Medium (Tablet / iPad 680–1079): NavigationRail + split-pane lesson/mascot layout
/// - Expanded (Windows x64 / Web >= 1080): Side navigation + centered path + persistent Mascot Coach panel
class HomeShell extends StatefulWidget {
  final AppState appState;

  const HomeShell({super.key, required this.appState});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tabIndex = 0;

  static const _destinations = [
    (label: 'Learn', icon: Icons.route_rounded),
    (label: 'Reader', icon: Icons.menu_book_rounded),
    (label: 'Mock Exam', icon: Icons.assignment_turned_in_rounded),
    (label: 'Badges', icon: Icons.emoji_events_rounded),
    (label: 'Settings', icon: Icons.tune_rounded),
  ];

  void _openTrackPicker() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Switch Active ASCPi Track',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 6),
              const Text(
                'Dynamically tailors your learning path, daily quests, and mock exam blueprint.',
                style: TextStyle(color: AppColors.inkMuted, fontSize: 13),
              ),
              const SizedBox(height: 14),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: StudyTrack.values.map((t) {
                    final active = widget.appState.progress.activeTrack == t;
                    return ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      selected: active,
                      selectedTileColor:
                          AppColors.primaryGreen.withValues(alpha: 0.1),
                      leading: Icon(
                        t.isFullTrack
                            ? Icons.auto_awesome_rounded
                            : categoryById(t.focusCategoryId!).icon,
                        color: t.isFullTrack
                            ? AppColors.primaryGreenDark
                            : categoryById(t.focusCategoryId!).color,
                      ),
                      title: Text(
                        t.title,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(t.subtitle),
                      trailing: active
                          ? const Icon(Icons.check_circle_rounded,
                              color: AppColors.primaryGreenDark)
                          : null,
                      onTap: () {
                        widget.appState.setTrack(t);
                        Navigator.pop(ctx);
                      },
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openHeartsSheet() {
    final p = widget.appState.progress;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            const MascotFaceBadge(
              mascotId: MascotId.shantiMaya,
              expression: MascotExpression.happy,
              size: 44,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Hearts (${p.hearts}/5)',
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ),
        content: const Text(
          'Hearts regenerate automatically over time, or refill all 5 right away with a 3-question Quick Review drill or Utsav\'s Second Wind!',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
          if (p.canUseSecondWindToday)
            OutlinedButton.icon(
              onPressed: () {
                widget.appState.activateUtsavSecondWind(chooseHearts: true);
                Navigator.pop(ctx);
              },
              icon: const Icon(Icons.favorite_rounded,
                  color: AppColors.heartRed),
              label: const Text('Utsav +2 Hearts'),
            ),
          FilledButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              final weakest =
                  widget.appState.weakestCategoryForActiveTrack();
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => LessonScreen(
                    appState: widget.appState,
                    categoryId: weakest.id,
                    mode: LessonMode.rapidDrill,
                    titleOverride: 'Heart Refill Quick Review',
                  ),
                ),
              );
            },
            icon: const Icon(Icons.replay_rounded),
            label: const Text('3-Q Heart Refill'),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveTab(bool showInlineCoach) {
    switch (_tabIndex) {
      case 0:
        return LearningPathScreen(
          appState: widget.appState,
          showInlineCoach: showInlineCoach,
        );
      case 1:
        return PdfReaderScreen(appState: widget.appState);
      case 2:
        return MockExamScreen(appState: widget.appState);
      case 3:
        return QuestsMascotsScreen(appState: widget.appState);
      case 4:
      default:
        return SettingsScreen(appState: widget.appState);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = layoutSizeForWidth(constraints.maxWidth);
        final showRightCoach =
            size != LayoutSize.compact && _tabIndex != 1 && _tabIndex != 2;

        final hud = TopHud(
          appState: widget.appState,
          onSwitchTrack: _openTrackPicker,
          onTapHearts: _openHeartsSheet,
          onTapQuests: () => setState(() => _tabIndex = 3),
          onTapSync: () => widget.appState.triggerManualSync(),
        );

        final mainContent = Column(
          children: [
            hud,
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _buildActiveTab(!showRightCoach),
                  ),
                  if (showRightCoach)
                    _PersistentMascotCoachPanel(
                      appState: widget.appState,
                      compact: size == LayoutSize.medium,
                      onOpenQuests: () => setState(() => _tabIndex = 3),
                    ),
                ],
              ),
            ),
          ],
        );

        final hasUpdate = widget.appState.updater.isUpdateAvailable;

        Widget navIcon(int index, IconData icon) {
          if (index == 4 && hasUpdate) {
            return Badge(
              backgroundColor: AppColors.heartRed,
              smallSize: 9,
              child: Icon(icon),
            );
          }
          return Icon(icon);
        }

        if (size == LayoutSize.compact) {
          return Scaffold(
            body: SafeArea(child: mainContent),
            bottomNavigationBar: NavigationBar(
              selectedIndex: _tabIndex,
              onDestinationSelected: (i) => setState(() => _tabIndex = i),
              destinations: List.generate(
                _destinations.length,
                (i) => NavigationDestination(
                  icon: navIcon(i, _destinations[i].icon),
                  label: _destinations[i].label,
                ),
              ),
            ),
          );
        }

        // Medium (Tablet/iPad) & Expanded (Windows x64 / Web)
        return Scaffold(
          body: SafeArea(
            child: Row(
              children: [
                NavigationRail(
                  extended: size == LayoutSize.expanded,
                  backgroundColor: Colors.white,
                  selectedIndex: _tabIndex,
                  onDestinationSelected: (i) => setState(() => _tabIndex = i),
                  leading: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 14,
                      horizontal: 12,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const MascotFaceBadge(
                          mascotId: MascotId.utsav,
                          size: 36,
                          animatePop: false,
                        ),
                        if (size == LayoutSize.expanded) ...[
                          const SizedBox(width: 10),
                          const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'ASCPi Quest',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 16,
                                  color: AppColors.primaryGreenDark,
                                ),
                              ),
                              Text(
                                'For Raveena',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.inkMuted,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  destinations: List.generate(
                    _destinations.length,
                    (i) => NavigationRailDestination(
                      icon: navIcon(i, _destinations[i].icon),
                      label: Text(_destinations[i].label),
                    ),
                  ),
                ),
                const VerticalDivider(width: 1, color: AppColors.borderSoft),
                Expanded(child: mainContent),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Persistent Mascot Coach Panel displayed on Medium (iPad/Tablet) & Expanded (Windows/Web).
class _PersistentMascotCoachPanel extends StatelessWidget {
  final AppState appState;
  final bool compact;
  final VoidCallback onOpenQuests;

  const _PersistentMascotCoachPanel({
    required this.appState,
    required this.compact,
    required this.onOpenQuests,
  });

  @override
  Widget build(BuildContext context) {
    final ann = appState.announcement;
    final profile = kMascots[ann.mascotId]!;
    final p = appState.progress;

    return Container(
      width: compact ? 255 : 310,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          left: BorderSide(color: AppColors.borderSoft, width: 1.5),
        ),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: profile.primaryColor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: profile.primaryColor.withValues(alpha: 0.35),
                ),
              ),
              child: Column(
                children: [
                  MascotStage(
                    mascotId: ann.mascotId,
                    pose: ann.pose,
                    height: compact ? 130 : 155,
                    showConfetti: ann.showConfetti,
                    onTap: () => appState.voice
                        .speakAsMascot(ann.mascotId, ann.message),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    profile.displayName,
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 17,
                      color: profile.primaryColor,
                    ),
                  ),
                  Text(
                    ann.moveBadge ?? profile.roleTitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.inkMuted,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      '"${ann.message}"',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        height: 1.35,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: () => appState.voice
                        .speakAsMascot(ann.mascotId, ann.message),
                    icon: const Icon(Icons.volume_up_rounded, size: 18),
                    label: const Text('Speak Cheer'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Mini Daily Quests card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.borderSoft),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Daily Quests',
                        style: TextStyle(
                            fontWeight: FontWeight.w900, fontSize: 14),
                      ),
                      TextButton(
                        onPressed: onOpenQuests,
                        child: const Text('View All'),
                      ),
                    ],
                  ),
                  ...p.dailyQuests.map((q) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Icon(
                            q.isCompleted
                                ? Icons.check_circle_rounded
                                : Icons.circle_outlined,
                            size: 16,
                            color: q.isCompleted
                                ? AppColors.primaryGreen
                                : AppColors.inkMuted,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              q.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            '${q.progress}/${q.target}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
