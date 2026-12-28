import 'package:flutter/material.dart';
import 'package:ascpi_quest/models/category_info.dart';
import 'package:ascpi_quest/models/mascot.dart';
import 'package:ascpi_quest/state/app_state.dart';
import 'package:ascpi_quest/theme/app_theme.dart';
import 'package:ascpi_quest/widgets/mascot_widgets.dart';

class OnboardingScreen extends StatefulWidget {
  final AppState appState;

  const OnboardingScreen({super.key, required this.appState});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  StudyTrack _selected = StudyTrack.fullAscpi;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const MascotStage(
                        mascotId: MascotId.utsav,
                        pose: MascotPose.cheering,
                        height: 150,
                        showConfetti: true,
                      ),
                      const SizedBox(width: 8),
                      if (MediaQuery.of(context).size.width > 520)
                        const MascotStage(
                          mascotId: MascotId.kale,
                          pose: MascotPose.victory,
                          height: 120,
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primaryGreen.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'BUILT WITH LOVE FOR RAVEENA',
                      style: TextStyle(
                        color: AppColors.primaryGreenDark,
                        fontWeight: FontWeight.w900,
                        fontSize: 12,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Welcome to ASCPi Quest!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                      color: AppColors.inkDark,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Choose your active ASCPi study track below. You can switch between the Full Generalist path and any Categorical specialty anytime!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      color: AppColors.inkMuted,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Primary Full ASCPi Track Card
                  _TrackOptionCard(
                    track: StudyTrack.fullAscpi,
                    selected: _selected == StudyTrack.fullAscpi,
                    featured: true,
                    onTap: () => setState(() => _selected = StudyTrack.fullAscpi),
                  ),
                  const SizedBox(height: 16),

                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Or Focus on a Categorical Specialty Track:',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: AppColors.inkDark,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  LayoutBuilder(
                    builder: (context, constraints) {
                      final cols = constraints.maxWidth > 620 ? 2 : 1;
                      final categorical = StudyTrack.values
                          .where((t) => !t.isFullTrack)
                          .toList();
                      return GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: categorical.length,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: cols,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 10,
                          mainAxisExtent: 104,
                        ),
                        itemBuilder: (_, i) {
                          final track = categorical[i];
                          return _TrackOptionCard(
                            track: track,
                            selected: _selected == track,
                            onTap: () => setState(() => _selected = track),
                          );
                        },
                      );
                    },
                  ),

                  const SizedBox(height: 24),
                  // Family cheer preview strip
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: const [
                      MascotFaceBadge(mascotId: MascotId.utsav, size: 42),
                      MascotFaceBadge(mascotId: MascotId.ram, size: 42),
                      MascotFaceBadge(mascotId: MascotId.shantiMaya, size: 42),
                      MascotFaceBadge(mascotId: MascotId.sabina, size: 42),
                      MascotFaceBadge(mascotId: MascotId.sunita, size: 42),
                      MascotFaceBadge(mascotId: MascotId.anita, size: 42),
                      MascotFaceBadge(mascotId: MascotId.kale, size: 42),
                      MascotFaceBadge(mascotId: MascotId.gopi, size: 42),
                      MascotFaceBadge(mascotId: MascotId.labPrincess, size: 42),
                      MascotFaceBadge(mascotId: MascotId.microWeb, size: 42),
                      MascotFaceBadge(mascotId: MascotId.pocketBot, size: 42),
                    ],
                  ),
                  const SizedBox(height: 24),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 380),
                    child: QuestButton(
                      label: 'Start My ASCPi Quest!',
                      icon: Icons.rocket_launch_rounded,
                      expanded: true,
                      onPressed: () =>
                          widget.appState.completeOnboarding(_selected),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TrackOptionCard extends StatelessWidget {
  final StudyTrack track;
  final bool selected;
  final bool featured;
  final VoidCallback onTap;

  const _TrackOptionCard({
    required this.track,
    required this.selected,
    required this.onTap,
    this.featured = false,
  });

  @override
  Widget build(BuildContext context) {
    final cat = track.focusCategoryId != null
        ? categoryById(track.focusCategoryId!)
        : null;
    final accent = cat?.color ?? AppColors.primaryGreen;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.1) : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? accent : AppColors.borderSoft,
            width: selected ? 2.5 : 1.5,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: featured ? 50 : 42,
              height: featured ? 50 : 42,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                cat?.icon ?? Icons.workspace_premium_rounded,
                color: accent,
                size: featured ? 28 : 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: featured ? 17 : 14.5,
                            color: AppColors.inkDark,
                          ),
                        ),
                      ),
                      if (featured) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primaryGreen,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text(
                            'RECOMMENDED',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    track.subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              selected
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: selected ? accent : const Color(0xFFCBD5E1),
              size: 24,
            ),
          ],
        ),
      ),
    );
  }
}
