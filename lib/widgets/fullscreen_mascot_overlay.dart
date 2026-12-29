import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:ascpi_quest/models/mascot.dart';
import 'package:ascpi_quest/widgets/mascot_widgets.dart';

enum MascotOverlayAction {
  kaleBottomTrot, // Fluffy black Bhote Kukur trots in briefly
  kaleZoomies, // Happy zoomies at lesson completion / bonus XP chest
  gopiTopSwoop, // Emerald parrot swoops in briefly for overdue categories (3+ days)
  edgePeekLeft, // Ram enters cleanly for Clinical Pearl Shield / Level 3 vignette
  edgePeekRight, // Shanti Maya enters cleanly for wrong answer / Heart Mend
  utsavSprintCelebrate, // Utsav enters on level-ups, daily goals & mock exam finishes
  shantiWarmGlide, // Shanti Maya glides in with floating warm hearts
  sisterStarDance, // One rotating sister pops in briefly on 3x / 5x+ Combo Fever
  microWebSwing, // Micro-Web swings only when Keyword Web power-up is tapped
  pocketBotPop, // Pocket-Bot pops in only when 50/50 Lab Gadget is tapped
  labPrincessCrownDrop, // Lab Princess drops crown on mastery upgrade
  lordAmnesiaMist, // Lord Amnesia enters only during overdue Revision Battles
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
    this.duration = const Duration(milliseconds: 3000),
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

/// Strictly event-driven, non-blocking `IgnorePointer` mascot layer.
/// Mascots NEVER roam randomly over active quizzes or PDF lessons — they appear
/// ONLY when meaningfully triggered, perform their action, and exit cleanly after 3s.
class FullScreenMascotOverlay extends StatefulWidget {
  final MascotOverlayController controller;
  final bool enableAutonomousRoaming;

  const FullScreenMascotOverlay({
    super.key,
    required this.controller,
    this.enableAutonomousRoaming = false,
  });

  @override
  State<FullScreenMascotOverlay> createState() => _FullScreenMascotOverlayState();
}

class _FullScreenMascotOverlayState extends State<FullScreenMascotOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _moveCtrl;
  late final AnimationController _breathCtrl;
  Timer? _dismissTimer;
  MascotOverlayEvent? _visibleEvent;

  @override
  void initState() {
    super.initState();
    _moveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3000),
    );
    _breathCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    widget.controller.addListener(_onExternalEvent);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onExternalEvent);
    _dismissTimer?.cancel();
    _moveCtrl.dispose();
    _breathCtrl.dispose();
    super.dispose();
  }

  void _onExternalEvent() {
    final ev = widget.controller.activeEvent;
    if (ev == null) {
      _dismissTimer?.cancel();
      if (mounted && _visibleEvent != null) {
        setState(() => _visibleEvent = null);
      }
      return;
    }
    _playEvent(ev);
  }

  void _playEvent(MascotOverlayEvent ev) {
    _dismissTimer?.cancel();
    final boundedDuration = ev.duration > const Duration(milliseconds: 3200)
        ? const Duration(milliseconds: 3000)
        : ev.duration;
    _moveCtrl.duration = boundedDuration;
    setState(() => _visibleEvent = ev);
    _moveCtrl.forward(from: 0);
    _dismissTimer = Timer(boundedDuration + const Duration(milliseconds: 100), () {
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
        return (t > 0.45 && t < 0.72) ? MascotPose.idle : MascotPose.walking;
      case MascotOverlayAction.shantiWarmGlide:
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

    return RepaintBoundary(
      child: IgnorePointer(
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

                double x = w * 0.5;
                double y = h * 0.5;
                double tilt = 0;
                double opacity = 1.0;

                if (t < 0.10) opacity = t / 0.10;
                if (t > 0.88) opacity = ((1.0 - t) / 0.12).clamp(0.0, 1.0);

                switch (ev.action) {
                  case MascotOverlayAction.kaleBottomTrot:
                    final eased = t < 0.42
                        ? (t / 0.42) * 0.5
                        : (t < 0.62 ? 0.5 : 0.5 + ((t - 0.62) / 0.38) * 0.5);
                    x = -90 + (w + 180) * eased;
                    y = h - 165 - (t > 0.42 && t < 0.62 ? 0 : (sin(t * pi * 14).abs() * 10));
                    tilt = (t > 0.42 && t < 0.62) ? 0.14 : 0;
                  case MascotOverlayAction.kaleZoomies:
                    x = -100 + (w + 200) * t;
                    y = h - 205 - sin(t * pi * 4).abs() * 68;
                    tilt = sin(t * pi * 8) * 0.15;
                  case MascotOverlayAction.gopiTopSwoop:
                    // Swoops in cleanly and perches near top-right edge out of text flow
                    final perch = t < 0.25 ? t / 0.25 : (t > 0.82 ? (1 - t) / 0.18 : 1.0);
                    x = w - 150 * perch;
                    y = 66 + sin(t * pi * 3) * 14;
                    tilt = -0.08 * cos(t * pi * 3);
                  case MascotOverlayAction.edgePeekLeft:
                    final peek = t < 0.2 ? t / 0.2 : (t > 0.8 ? (1 - t) / 0.2 : 1.0);
                    x = -72 + 100 * peek;
                    y = h * 0.62 + breath;
                    tilt = 0.06 * peek;
                  case MascotOverlayAction.edgePeekRight:
                    final peek = t < 0.2 ? t / 0.2 : (t > 0.8 ? (1 - t) / 0.2 : 1.0);
                    x = w - 38 - 100 * peek;
                    y = h * 0.60 + breath;
                    tilt = -0.06 * peek;
                  case MascotOverlayAction.utsavSprintCelebrate:
                    final runIn = (t < 0.26) ? (t / 0.26) : 1.0;
                    x = -80 + (w * 0.5 + 10) * runIn;
                    y = h * 0.62 - (t >= 0.26 ? sin(((t - 0.26) / 0.74) * pi * 2).abs() * 48 : 0);
                  case MascotOverlayAction.shantiWarmGlide:
                    final glide = t < 0.22 ? t / 0.22 : (t > 0.8 ? (1 - t) / 0.2 : 1.0);
                    x = w - 155 * glide;
                    y = h * 0.62 + breath;
                  case MascotOverlayAction.sisterStarDance:
                    x = -90 + (w + 180) * t;
                    y = h * 0.48 - sin(t * pi * 3).abs() * 55;
                    tilt = sin(t * pi * 6) * 0.20;
                  case MascotOverlayAction.microWebSwing:
                    x = -70 + (w + 140) * t;
                    y = 90 + sin(t * pi) * (h * 0.34);
                    tilt = -0.22 + t * 0.44;
                  case MascotOverlayAction.pocketBotPop:
                    final pop = t < 0.22 ? t / 0.22 : (t > 0.8 ? (1 - t) / 0.2 : 1.0);
                    x = w * 0.78;
                    y = h - 185 * pop + breath;
                  case MascotOverlayAction.labPrincessCrownDrop:
                    final drop = t < 0.28 ? t / 0.28 : 1.0;
                    x = w * 0.5 - 65;
                    y = -120 + (h * 0.36 + 120) * drop + breath;
                  case MascotOverlayAction.lordAmnesiaMist:
                    x = w + 90 - (w + 180) * t;
                    y = h * 0.30 + sin(t * pi * 2) * 26;
                }

                return Stack(
                  children: [
                    if (ev.action == MascotOverlayAction.microWebSwing)
                      CustomPaint(
                        size: Size(w, h),
                        painter: _WebLinePainter(
                          anchor: Offset(w * 0.5, 0),
                          hero: Offset(x + 60, y + 40),
                          opacity: opacity,
                        ),
                      ),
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
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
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
                                height: 118,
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
