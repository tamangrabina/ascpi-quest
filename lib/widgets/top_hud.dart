import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:ascpi_quest/models/category_info.dart';
import 'package:ascpi_quest/services/sync_service.dart';
import 'package:ascpi_quest/state/app_state.dart';
import 'package:ascpi_quest/theme/app_theme.dart';

/// Top HUD displaying Track badge, Streak, XP, Hearts, Combo, Daily Quest badge,
/// and subtle Sync Status icon (strictly hidden on Flutter Web).
class TopHud extends StatelessWidget {
  final AppState appState;
  final VoidCallback onSwitchTrack;
  final VoidCallback onTapHearts;
  final VoidCallback onTapQuests;
  final VoidCallback? onTapSync;

  const TopHud({
    super.key,
    required this.appState,
    required this.onSwitchTrack,
    required this.onTapHearts,
    required this.onTapQuests,
    this.onTapSync,
  });

  @override
  Widget build(BuildContext context) {
    final p = appState.progress;
    final completedQuests =
        p.dailyQuests.where((q) => q.isCompleted).length;
    final chestReady = p.allDailyQuestsDone && !p.dailyChestClaimed;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: AppColors.borderSoft, width: 1.5),
        ),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          // Active Track switcher pill
          InkWell(
            onTap: onSwitchTrack,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: p.activeTrack.isFullTrack
                    ? AppColors.skyBlue.withValues(alpha: 0.14)
                    : AppColors.bossPurple.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: p.activeTrack.isFullTrack
                      ? AppColors.skyBlue
                      : AppColors.bossPurple,
                  width: 1.4,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    p.activeTrack.isFullTrack
                        ? Icons.auto_awesome_rounded
                        : Icons.filter_center_focus_rounded,
                    size: 16,
                    color: p.activeTrack.isFullTrack
                        ? AppColors.skyBlueDark
                        : AppColors.bossPurple,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    p.activeTrack.shortBadge,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: p.activeTrack.isFullTrack
                          ? AppColors.skyBlueDark
                          : AppColors.bossPurple,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.keyboard_arrow_down_rounded, size: 16),
                ],
              ),
            ),
          ),

          // Stat pills
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _HudPill(
                icon: Icons.local_fire_department_rounded,
                iconColor: AppColors.streakOrange,
                label: '${p.streakDays}d${p.streakFreezes > 0 ? " ❄️${p.streakFreezes}" : ""}',
                tooltip: 'Daily Streak (${p.streakFreezes} Streak Freezes)',
              ),
              _HudPill(
                icon: Icons.star_rounded,
                iconColor: AppColors.feverGold,
                label: '${p.xp} XP',
                tooltip: 'Level ${p.level} · ${p.rankTitle}',
              ),
              InkWell(
                onTap: onTapHearts,
                borderRadius: BorderRadius.circular(12),
                child: _HudPill(
                  icon: Icons.favorite_rounded,
                  iconColor: AppColors.heartRed,
                  label: '${p.hearts}/5',
                  tooltip: 'Hearts — tap for Quick Review or Utsav Second Wind',
                ),
              ),
              if (appState.sessionCombo > 0)
                _HudPill(
                  icon: Icons.bolt_rounded,
                  iconColor: appState.isGoldenFever
                      ? AppColors.feverGold
                      : AppColors.streakOrange,
                  bgColor: appState.isGoldenFever
                      ? AppColors.feverGold.withValues(alpha: 0.22)
                      : AppColors.streakOrange.withValues(alpha: 0.14),
                  label: '${appState.sessionCombo}x',
                  tooltip: appState.isGoldenFever
                      ? 'Golden Lab Fever (2x XP!)'
                      : 'Active Combo',
                ),
              InkWell(
                onTap: onTapQuests,
                borderRadius: BorderRadius.circular(12),
                child: _HudPill(
                  icon: chestReady
                      ? Icons.card_giftcard_rounded
                      : Icons.flag_rounded,
                  iconColor: chestReady
                      ? AppColors.feverGold
                      : AppColors.primaryGreenDark,
                  bgColor: chestReady
                      ? AppColors.feverGold.withValues(alpha: 0.22)
                      : AppColors.primaryGreen.withValues(alpha: 0.12),
                  label: chestReady
                      ? 'Chest!'
                      : '$completedQuests/${p.dailyQuests.length}',
                  tooltip: 'Daily Quests',
                ),
              ),
              if (p.hasGoldenCrownBoost)
                const _HudPill(
                  icon: Icons.workspace_premium_rounded,
                  iconColor: Color(0xFFD97706),
                  bgColor: Color(0xFFFEF3C7),
                  label: '2x Crown',
                  tooltip: 'Lab Princess Golden Crown Boost active!',
                ),
              // Subtle Sync Status icon — strictly hidden on Flutter Web
              if (!kIsWeb)
                InkWell(
                  onTap: onTapSync,
                  borderRadius: BorderRadius.circular(12),
                  child: _SyncPill(status: appState.sync.status),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HudPill extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color? bgColor;
  final String label;
  final String tooltip;

  const _HudPill({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.tooltip,
    this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: bgColor ?? const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: iconColor),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color: AppColors.inkDark,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SyncPill extends StatelessWidget {
  final SyncStatus status;

  const _SyncPill({required this.status});

  @override
  Widget build(BuildContext context) {
    final syncing = status == SyncStatus.discoveringLan ||
        status == SyncStatus.syncingCloud;
    return Tooltip(
      message: syncing ? 'Syncing devices...' : 'Device Sync Ready',
      child: Container(
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          color: const Color(0xFFEFF6FF),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          syncing ? Icons.sync_rounded : Icons.cloud_done_rounded,
          size: 16,
          color: AppColors.skyBlueDark,
        ),
      ),
    );
  }
}
