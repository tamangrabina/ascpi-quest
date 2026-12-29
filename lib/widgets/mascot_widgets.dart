import 'dart:math';
import 'package:flutter/material.dart';
import 'package:ascpi_quest/models/mascot.dart';
import 'package:ascpi_quest/theme/app_theme.dart';

/// Widget 1: Synchronized expressive face avatar for HUD, speech bubbles,
/// power-up bar, and streak popups.
/// Loads `assets/mascots/<name>/face/<expression>.png` with vector fallback.
class MascotFaceBadge extends StatefulWidget {
  final MascotId mascotId;
  final MascotExpression expression;
  final double size;
  final bool showBorder;
  final bool animatePop;
  final VoidCallback? onTap;

  const MascotFaceBadge({
    super.key,
    required this.mascotId,
    this.expression = MascotExpression.happy,
    this.size = 48,
    this.showBorder = true,
    this.animatePop = true,
    this.onTap,
  });

  @override
  State<MascotFaceBadge> createState() => _MascotFaceBadgeState();
}

class _MascotFaceBadgeState extends State<MascotFaceBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _popCtrl;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _popCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
    _scale = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.85, end: 1.12), weight: 55),
      TweenSequenceItem(tween: Tween(begin: 1.12, end: 1.0), weight: 45),
    ]).animate(CurvedAnimation(parent: _popCtrl, curve: Curves.easeOut));
    if (widget.animatePop) {
      _popCtrl.forward();
    }
  }

  @override
  void didUpdateWidget(covariant MascotFaceBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mascotId != widget.mascotId ||
        oldWidget.expression != widget.expression) {
      _popCtrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _popCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = kMascots[widget.mascotId]!;
    final asset = profile.faceAsset(widget.expression);

    Widget badge = Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: profile.primaryColor.withValues(alpha: 0.14),
        border: widget.showBorder
            ? Border.all(color: profile.primaryColor, width: 2.5)
            : null,
        boxShadow: [
          BoxShadow(
            color: profile.primaryColor.withValues(alpha: 0.18),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipOval(
        child: Image.asset(
          asset,
          fit: BoxFit.cover,
          cacheWidth: 160,
          errorBuilder: (_, _, _) => Center(
            child: Text(
              profile.displayName.substring(0, 1),
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: widget.size * 0.45,
                color: profile.primaryColor,
              ),
            ),
          ),
        ),
      ),
    );

    if (widget.animatePop) {
      badge = ScaleTransition(scale: _scale, child: badge);
    }
    if (widget.onTap != null) {
      return GestureDetector(onTap: widget.onTap, child: badge);
    }
    return badge;
  }
}

/// Widget 2: Full-body stage mascot sprite with bouncy idle loops,
/// squash-and-stretch jumps, particle trails, and confetti bursts.
/// Loads `assets/mascots/<name>/body/<pose>.png` with vector fallback.
class MascotStage extends StatefulWidget {
  final MascotId mascotId;
  final MascotPose pose;
  final double height;
  final bool showConfetti;
  final bool showAura;
  final VoidCallback? onTap;

  const MascotStage({
    super.key,
    required this.mascotId,
    this.pose = MascotPose.idle,
    this.height = 156,
    this.showConfetti = false,
    this.showAura = true,
    this.onTap,
  });

  @override
  State<MascotStage> createState() => _MascotStageState();
}

class _MascotStageState extends State<MascotStage>
    with TickerProviderStateMixin {
  late final AnimationController _idleCtrl;
  late final AnimationController _jumpCtrl;

  @override
  void initState() {
    super.initState();
    _idleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
    _jumpCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    )..forward();
  }

  @override
  void didUpdateWidget(covariant MascotStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mascotId != widget.mascotId ||
        oldWidget.pose != widget.pose ||
        widget.showConfetti) {
      _jumpCtrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _idleCtrl.dispose();
    _jumpCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = kMascots[widget.mascotId]!;
    final asset = profile.bodyAsset(widget.pose);
    final isAction = widget.pose == MascotPose.signatureMove ||
        widget.pose == MascotPose.victory ||
        widget.pose == MascotPose.cheering;

    return RepaintBoundary(
      child: GestureDetector(
      onTap: () {
        _jumpCtrl.forward(from: 0);
        widget.onTap?.call();
      },
      child: SizedBox(
        width: widget.height * 1.15,
        height: widget.height,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            if (widget.showAura)
              AnimatedBuilder(
                animation: _idleCtrl,
                builder: (_, _) {
                  final pulse = 0.88 + _idleCtrl.value * 0.16;
                  return Transform.scale(
                    scale: pulse,
                    child: Container(
                      width: widget.height * 0.78,
                      height: widget.height * 0.78,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            profile.accentColor.withValues(
                              alpha: isAction ? 0.36 : 0.22,
                            ),
                            profile.primaryColor.withValues(alpha: 0.04),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            if (widget.showConfetti || isAction)
              Positioned.fill(
                child: ConfettiBurstOverlay(
                  colorA: profile.primaryColor,
                  colorB: profile.accentColor,
                  intense: widget.showConfetti,
                ),
              ),
            AnimatedBuilder(
              animation: Listenable.merge([_idleCtrl, _jumpCtrl]),
              builder: (_, child) {
                final idleDy = sin(_idleCtrl.value * pi) * -5.0;
                final jumpProgress = _jumpCtrl.value;
                final jumpDy = -sin(jumpProgress * pi) * (isAction ? 22.0 : 12.0);
                // Squash & stretch
                final stretchY = 1.0 + sin(jumpProgress * pi) * 0.08;
                final squashX = 1.0 - sin(jumpProgress * pi) * 0.06;
                return Transform.translate(
                  offset: Offset(0, idleDy + jumpDy),
                  child: Transform(
                    alignment: Alignment.bottomCenter,
                    transform: Matrix4.diagonal3Values(squashX, stretchY, 1.0),
                    child: child,
                  ),
                );
              },
              child: Image.asset(
                asset,
                height: widget.height * 0.94,
                cacheHeight: 320,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => CircleAvatar(
                  radius: widget.height * 0.34,
                  backgroundColor: profile.primaryColor,
                  child: Text(
                    profile.displayName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
    );
  }
}

/// Custom lightweight particle/confetti burst painter (zero external packages).
class ConfettiBurstOverlay extends StatefulWidget {
  final Color colorA;
  final Color colorB;
  final bool intense;

  const ConfettiBurstOverlay({
    super.key,
    required this.colorA,
    required this.colorB,
    this.intense = false,
  });

  @override
  State<ConfettiBurstOverlay> createState() => _ConfettiBurstOverlayState();
}

class _ConfettiBurstOverlayState extends State<ConfettiBurstOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, _) => CustomPaint(
          painter: _ParticlePainter(
            progress: _ctrl.value,
            colorA: widget.colorA,
            colorB: widget.colorB,
            count: widget.intense ? 18 : 10,
          ),
        ),
      ),
    );
  }
}

class _ParticlePainter extends CustomPainter {
  final double progress;
  final Color colorA;
  final Color colorB;
  final int count;

  _ParticlePainter({
    required this.progress,
    required this.colorA,
    required this.colorB,
    required this.count,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final maxR = min(size.width, size.height) * 0.48;
    final palette = [
      colorA,
      colorB,
      AppColors.feverGold,
      AppColors.primaryGreen,
      AppColors.skyBlue,
    ];

    for (int i = 0; i < count; i++) {
      final angle = (2 * pi * i) / count + progress * 0.9;
      final t = (progress + (i * 0.13)) % 1.0;
      final dist = maxR * (0.28 + t * 0.72);
      final alpha = (1.0 - t).clamp(0.0, 1.0);
      final x = cx + cos(angle) * dist;
      final y = cy + sin(angle) * dist - (t * 14);
      final paint = Paint()
        ..color = palette[i % palette.length].withValues(alpha: alpha * 0.85);
      if (i.isEven) {
        canvas.drawCircle(Offset(x, y), 3.4 * (1 - t * 0.4), paint);
      } else {
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(angle + t * 4);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-3.5, -2, 7, 4),
            const Radius.circular(1.5),
          ),
          paint,
        );
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ParticlePainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Triggers a kinetic shake effect on Boss Battle hits or Lord Amnesia snaps.
class ShakeWidget extends StatelessWidget {
  final Animation<double> animation;
  final Widget child;
  final double intensity;

  const ShakeWidget({
    super.key,
    required this.animation,
    required this.child,
    this.intensity = 10,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (_, c) {
        final dx = sin(animation.value * pi * 6) *
            intensity *
            (1.0 - animation.value);
        return Transform.translate(offset: Offset(dx, 0), child: c);
      },
      child: child,
    );
  }
}

/// Wraps quiz cards with Focus Streak (3x warm glow) or Golden Lab Fever (5x+ sparkle border).
class FeverBorderWrapper extends StatelessWidget {
  final int combo;
  final Widget child;

  const FeverBorderWrapper({
    super.key,
    required this.combo,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final isFever = combo >= 5;
    final isFocus = combo >= 3 && combo < 5;
    if (!isFever && !isFocus) return child;

    final borderColor = isFever ? AppColors.feverGold : AppColors.streakOrange;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          colors: isFever
              ? const [
                  AppColors.feverGold,
                  AppColors.streakOrange,
                  Color(0xFFFFE66D),
                  AppColors.feverGold,
                ]
              : [
                  AppColors.streakOrange,
                  AppColors.feverGold.withValues(alpha: 0.7),
                ],
        ),
        boxShadow: [
          BoxShadow(
            color: borderColor.withValues(alpha: isFever ? 0.45 : 0.25),
            blurRadius: isFever ? 18 : 10,
            spreadRadius: isFever ? 2 : 0,
          ),
        ],
      ),
      child: child,
    );
  }
}
