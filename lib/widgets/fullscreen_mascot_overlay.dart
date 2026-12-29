import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:ascpi_quest/models/mascot.dart';
import 'package:ascpi_quest/widgets/mascot_widgets.dart';

enum MascotOverlayAction {
  kaleBottomTrot, // Fluffy black Bhote Kukur trots across bottom bar
  kaleZoomies, // Full-screen happy zoomies with paw-print sparkles
  gopiTopSwoop, // Emerald parrot flies across top & perches momentarily
  edgePeekLeft, // Ram or Shanti Maya gently peeks from left edge
  edgePeekRight, // Ram or Shanti Maya gently peeks from right edge
  utsavSprintCelebrate, // Utsav sprints in for Victory Lift + Confetti Cannon
  shantiWarmGlide, // Shanti Maya glides in with floating warm hearts
  sisterStarDance, // Rotating Sabina/Sunita/Anita sprints across doing Star Dance
  microWebSwing, // Micro-Web swings across diagonal web line
  pocketBotPop, // Pocket-Bot pops up from corner with gadget sparkles
  labPrincessCrownDrop, // Lab Princess floats down with sparkling crown
  lordAmnesiaMist, // Lord Amnesia sweeps across with purple mist pulse
}

class MascotOverlayEvent {
  final MascotId mascotId;
  final MascotOverlayAction action;
  final String? caption;
  final Duration duration;

  const MascotOverlayEvent({
    required this.mascotId,
    required this.action,
    this.caption,
    this.duration = const Duration(milliseconds: 3400),
  });
}

class MascotOverlayController extends ChangeNotifier {
  MascotOverlayEvent? _activeEvent;
  int _eventNonce = 0;

  MascotOverlayEvent? get activeEvent => _activeEvent;
  int get eventNonce => _eventNonce;

  void trigger(MascotOverlayEvent event) {
    _activeEvent = event;
    _eventNonce++;
    notifyListeners();
  }

  void clear() {
    _activeEvent = null;
    notifyListeners();
  }
}

/// Global `IgnorePointer` full-screen mascot roaming layer stacked above the entire app.
/// Characters walk across the bottom bar, swoop across the top, peek from screen edges,
/// swing on web lines, and leap onto cards to celebrate WITHOUT ever blocking taps!
class FullScreenMascotOverlay extends StatefulWidget {
  final MascotOverlayController controller;
  final bool enableAutonomousRoaming;

  const FullScreenMascotOverlay({
    super.key,
    required this.controller,
    this.enableAutonomousRoaming = true,
  });

  @override
  State<FullScreenMascotOverlay> createState() => _FullScreenMascotOverlayState();
}

class _FullScreenMascotOverlayState extends State<FullScreenMascotOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _moveCtrl;
  late final AnimationController _breathCtrl;
  Timer? _autonomousTimer;
  Timer? _dismissTimer;
  final Random _rng = Random();
  MascotOverlayEvent? _visibleEvent;

  @override
  void initState() {
    super.initState();
    _moveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    );
    _breathCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    widget.controller.addListener(_onExternalEvent);

    if (widget.enableAutonomousRoaming) {
      _autonomousTimer = Timer.periodic(
        const Duration(seconds: 26),
        (_) => _spawnAmbientRoamer(),
      );
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onExternalEvent);
    _autonomousTimer?.cancel();
    _dismissTimer?.cancel();
    _moveCtrl.dispose();
    _breathCtrl.dispose();
    super.dispose();
  }

  void _onExternalEvent() {
    final ev = widget.controller.activeEvent;
    if (ev == null) return;
    _playEvent(ev);
  }

  void _spawnAmbientRoamer() {
    if (!mounted || _visibleEvent != null) return;
    final pick = _rng.nextInt(4);
    if (pick == 0) {
      _playEvent(
        const MascotOverlayEvent(
          mascotId: MascotId.kale,
          action: MascotOverlayAction.kaleBottomTrot,
          caption: 'Kale is patrolling the lab!',
          duration: Duration(milliseconds: 4600),
        ),
      );
    } else if (pick == 1) {
      _playEvent(
        const MascotOverlayEvent(
          mascotId: MascotId.gopi,
          action: MascotOverlayAction.gopiTopSwoop,
          caption: 'Gopi swooped by to cheer you on!',
          duration: Duration(milliseconds: 4200),
        ),
      );
    } else if (pick == 2) {
      _playEvent(
        const MascotOverlayEvent(
          mascotId: MascotId.ram,
          action: MascotOverlayAction.edgePeekLeft,
          caption: 'Take your time, Raveena—spot the clue!',
          duration: Duration(milliseconds: 3800),
        ),
      );
    } else {
      _playEvent(
        const MascotOverlayEvent(
          mascotId: MascotId.shantiMaya,
          action: MascotOverlayAction.edgePeekRight,
          caption: 'So proud of your focus, beta!',
          duration: Duration(milliseconds: 3800),
        ),
      );
    }
  }

  void _playEvent(MascotOverlayEvent ev) {
    _dismissTimer?.cancel();
    _moveCtrl.duration = ev.duration;
    setState(() => _visibleEvent = ev);
    _moveCtrl.forward(from: 0);
    _dismissTimer = Timer(ev.duration + const Duration(milliseconds: 120), () {
      if (mounted) {
        setState(() => _visibleEvent = null);
      }
    });
  }

  MascotPose _poseForAction(MascotOverlayAction action, double t) {
    switch (action) {
      case MascotOverlayAction.kaleBottomTrot:
        return (t > 0.42 && t < 0.62) ? MascotPose.thinking : MascotPose.walking;
      case MascotOverlayAction.kaleZoomies:
      case MascotOverlayAction.utsavSprintCelebrate:
      case MascotOverlayAction.sisterStarDance:
      case MascotOverlayAction.microWebSwing:
      case MascotOverlayAction.pocketBotPop:
      case MascotOverlayAction.labPrincessCrownDrop:
      case MascotOverlayAction.lordAmnesiaMist:
        return MascotPose.signatureMove;
      case MascotOverlayAction.gopiTopSwoop:
        return (t > 0.45 && t < 0.68) ? MascotPose.idle : MascotPose.walking;
      case MascotOverlayAction.shantiWarmGlide:
        return MascotPose.encouraging;
      case MascotOverlayAction.edgePeekLeft:
      case MascotOverlayAction.edgePeekRight:
        return MascotPose.encouraging;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ev = _visibleEvent;
    if (ev == null) return const SizedBox.shrink();

    final profile = kMascots[ev.mascotId]!;
    final showConfetti = ev.action == MascotOverlayAction.utsavSprintCelebrate ||
        ev.action == MascotOverlayAction.sisterStarDance ||
        ev.action == MascotOverlayAction.kaleZoomies ||
        ev.action == MascotOverlayAction.labPrincessCrownDrop;

    return IgnorePointer(
      ignoring: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;

          return AnimatedBuilder(
            animation: Listenable.merge([_moveCtrl, _breathCtrl]),
            builder: (context, _) {
              final t = _moveCtrl.value;
              final breath = sin(_breathCtrl.value * pi) * 4.0;
              final pose = _poseForAction(ev.action, t);

              // Compute full-screen trajectory (x, y) and rotation per behavior
              double x = w * 0.5;
              double y = h * 0.5;
              double tilt = 0;
              double opacity = 1.0;

              // Smooth fade-in and fade-out at edges
              if (t < 0.08) opacity = t / 0.08;
              if (t > 0.90) opacity = ((1.0 - t) / 0.10).clamp(0.0, 1.0);

              switch (ev.action) {
                case MascotOverlayAction.kaleBottomTrot:
                  // Trots left-to-right across bottom bar, pauses mid-screen to tilt head!
                  final eased = t < 0.42
                      ? (t / 0.42) * 0.5
                      : (t < 0.62 ? 0.5 : 0.5 + ((t - 0.62) / 0.38) * 0.5);
                  x = -90 + (w + 180) * eased;
                  y = h - 165 - (t > 0.42 && t < 0.62 ? 0 : (sin(t * pi * 14).abs() * 10));
                  tilt = (t > 0.42 && t < 0.62) ? 0.14 : 0;
                case MascotOverlayAction.kaleZoomies:
                  // High-energy zig-zag zoomies across bottom-middle!
                  x = -100 + (w + 200) * t;
                  y = h - 220 - sin(t * pi * 4).abs() * 85;
                  tilt = sin(t * pi * 8) * 0.15;
                case MascotOverlayAction.gopiTopSwoop:
                  // Swoops across top of screen & temporarily perches near top-right!
                  x = w + 80 - (w + 160) * t;
                  y = 64 + sin(t * pi * 3) * 34;
                  tilt = -0.10 * cos(t * pi * 3);
                case MascotOverlayAction.edgePeekLeft:
                  // Gently peeks in from left edge!
                  final peek = t < 0.2 ? t / 0.2 : (t > 0.8 ? (1 - t) / 0.2 : 1.0);
                  x = -72 + 100 * peek;
                  y = h * 0.58 + breath;
                  tilt = 0.08 * peek;
                case MascotOverlayAction.edgePeekRight:
                  // Gently peeks in from right edge!
                  final peek = t < 0.2 ? t / 0.2 : (t > 0.8 ? (1 - t) / 0.2 : 1.0);
                  x = w - 38 - 95 * peek;
                  y = h * 0.56 + breath;
                  tilt = -0.08 * peek;
                case MascotOverlayAction.utsavSprintCelebrate:
                  // Sprints in from left to center-bottom and leaps with confetti!
                  final runIn = (t < 0.28) ? (t / 0.28) : 1.0;
                  x = -80 + (w * 0.5 + 10) * runIn;
                  y = h * 0.58 - (t >= 0.28 ? sin(((t - 0.28) / 0.72) * pi * 2).abs() * 55 : 0);
                case MascotOverlayAction.shantiWarmGlide:
                  // Glides gently from right edge with warm floating hearts
                  final glide = t < 0.25 ? t / 0.25 : (t > 0.8 ? (1 - t) / 0.2 : 1.0);
                  x = w - 155 * glide;
                  y = h * 0.60 + breath;
                case MascotOverlayAction.sisterStarDance:
                  // Rotating sister sprints across doing spinning Star Dance!
                  x = -90 + (w + 180) * t;
                  y = h * 0.45 - sin(t * pi * 3).abs() * 65;
                  tilt = sin(t * pi * 6) * 0.22;
                case MascotOverlayAction.microWebSwing:
                  // Swings on diagonal web arc from top-left across the question card!
                  x = -70 + (w + 140) * t;
                  y = 90 + sin(t * pi) * (h * 0.36);
                  tilt = -0.22 + t * 0.44;
                case MascotOverlayAction.pocketBotPop:
                  final pop = t < 0.25 ? t / 0.25 : (t > 0.8 ? (1 - t) / 0.2 : 1.0);
                  x = w * 0.78;
                  y = h - 190 * pop + breath;
                case MascotOverlayAction.labPrincessCrownDrop:
                  final drop = t < 0.3 ? t / 0.3 : 1.0;
                  x = w * 0.5 - 65;
                  y = -120 + (h * 0.36 + 120) * drop + breath;
                case MascotOverlayAction.lordAmnesiaMist:
                  x = w + 90 - (w + 180) * t;
                  y = h * 0.30 + sin(t * pi * 2) * 30;
              }

              return Stack(
                children: [
                  // Diagonal web line when Micro-Web swings across!
                  if (ev.action == MascotOverlayAction.microWebSwing)
                    CustomPaint(
                      size: Size(w, h),
                      painter: _WebLinePainter(
                        anchor: Offset(w * 0.5, 0),
                        hero: Offset(x + 60, y + 40),
                        opacity: opacity,
                      ),
                    ),

                  // Purple mist veil when Lord Amnesia sweeps across!
                  if (ev.action == MascotOverlayAction.lordAmnesiaMist)
                    Positioned.fill(
                      child: Container(
                        color: const Color(0xFF581C87)
                            .withValues(alpha: 0.14 * opacity),
                      ),
                    ),

                  Positioned(
                    left: x.clamp(-120.0, w + 80.0),
                    top: y.clamp(12.0, h - 140.0),
                    child: Opacity(
                      opacity: opacity.clamp(0.0, 1.0),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (ev.caption != null && ev.caption!.isNotEmpty)
                            Container(
                              constraints: const BoxConstraints(maxWidth: 220),
                              margin: const EdgeInsets.only(bottom: 4),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.96),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: profile.primaryColor,
                                  width: 1.8,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.12),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Text(
                                ev.caption!,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: profile.primaryColor,
                                ),
                              ),
                            ),
                          Transform.rotate(
                            angle: tilt,
                            child: MascotStage(
                              mascotId: ev.mascotId,
                              pose: pose,
                              height: 122,
                              showConfetti: showConfetti,
                              showAura: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _WebLinePainter extends CustomPainter {
  final Offset anchor;
  final Offset hero;
  final double opacity;

  _WebLinePainter({
    required this.anchor,
    required this.hero,
    required this.opacity,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.85 * opacity)
      ..strokeWidth = 3.0
      ..style = PaintingStyle.stroke;
    canvas.drawLine(anchor, hero, paint);
  }

  @override
  bool shouldRepaint(covariant _WebLinePainter oldDelegate) =>
      oldDelegate.hero != hero || oldDelegate.opacity != opacity;
}
