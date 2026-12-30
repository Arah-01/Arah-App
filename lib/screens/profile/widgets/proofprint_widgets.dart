import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme/midnight_teal.dart';
import '../../../app/widgets/brand/arah_motion.dart';

/// Slow looping clock (0..1) shared by the Proofprint visuals.
/// Under reduced motion it stops and renders one calm, static frame.
class ProofprintClock extends StatefulWidget {
  final Duration period;
  final Widget Function(BuildContext context, double t) builder;
  const ProofprintClock({
    super.key,
    required this.builder,
    this.period = const Duration(seconds: 14),
  });

  @override
  State<ProofprintClock> createState() => _ProofprintClockState();
}

class _ProofprintClockState extends State<ProofprintClock>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: widget.period);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (arahReduceMotion(context)) {
      _c.stop();
      _c.value = 0.3;
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (ctx, _) => widget.builder(ctx, _c.value),
    );
  }
}

/// Organic radius multiplier. Every term is an integer multiple of the
/// phase, so the shape loops seamlessly as the clock wraps from 1 to 0.
double _blobR(double a, double phase) =>
    1 +
    0.07 * math.sin(3 * a + phase) +
    0.05 * math.sin(2 * a - phase) +
    0.03 * math.sin(5 * a + 2 * phase);

void _dashedPath(Canvas canvas, Path path, Paint paint) {
  for (final m in path.computeMetrics()) {
    var d = 0.0;
    while (d < m.length) {
      canvas.drawPath(m.extractPath(d, math.min(d + 6, m.length)), paint);
      d += 11;
    }
  }
}

// ═══════════════════════════════════════════════════════════════════════
// The Proofprint seal
// ═══════════════════════════════════════════════════════════════════════

/// ARAH's signature identity shape: a living, organic outline holding the
/// Trust Score.
///
/// It evolves from real data only:
///  • no activity yet → a dashed "seed" outline with one travelling node and
///    a sprout — intentional and complete, never a zero;
///  • each completed task adds a node on the outline (up to 12);
///  • the Trust Score deepens the glow and adds echo rings (33 / 66).
class ProofprintSeal extends StatelessWidget {
  final int score;
  final int completed;
  final bool loading;
  final bool failed;
  final double size;
  final VoidCallback onTap;

  const ProofprintSeal({
    super.key,
    required this.score,
    required this.completed,
    required this.loading,
    required this.failed,
    required this.size,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasScore = score > 0 || (completed > 0 && !loading && !failed);
    final seed = !hasScore;

    final cap = (size * 0.1).clamp(9.5, 11.5);
    final Widget center;
    if (hasScore) {
      center = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$score',
              style: MT.display.copyWith(fontSize: size * 0.26, height: 1.0)),
          const SizedBox(height: 2),
          Text('Trust Score', style: MT.caption.copyWith(fontSize: cap)),
        ],
      );
    } else if (loading) {
      center = const SizedBox(
          width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 1.8));
    } else if (failed) {
      center = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.refresh_rounded, color: MT.error, size: 24),
          const SizedBox(height: 4),
          Text('Retry', style: MT.caption.copyWith(color: MT.error)),
        ],
      );
    } else {
      center = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.eco_rounded, color: MT.champagne, size: size * 0.17),
          const SizedBox(height: 4),
          Text('Trust Score', style: MT.caption.copyWith(fontSize: cap)),
          Text('begins here',
              style: MT.caption.copyWith(fontSize: cap - 0.5, color: MT.champagne)),
        ],
      );
    }

    final label = hasScore
        ? 'Trust Score $score out of 100. Tap for details.'
        : loading
            ? 'Trust Score loading'
            : failed
                ? 'Trust Score could not load. Tap to retry.'
                : 'Trust Score begins with your first completed task. '
                    'Tap for details.';

    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ProofprintClock(
          builder: (context, t) => SizedBox(
            width: size,
            height: size,
            child: CustomPaint(
              painter: _SealPainter(
                t: t,
                strength: (score / 100).clamp(0.0, 1.0),
                nodes: completed.clamp(0, 12),
                seed: seed,
              ),
              child: Center(child: center),
            ),
          ),
        ),
      ),
    );
  }
}

class _SealPainter extends CustomPainter {
  final double t;
  final double strength;
  final int nodes;
  final bool seed;
  const _SealPainter({
    required this.t,
    required this.strength,
    required this.nodes,
    required this.seed,
  });

  Path _blob(Offset c, double base, double phase) {
    final path = Path();
    const steps = 120;
    for (var i = 0; i <= steps; i++) {
      final a = 2 * math.pi * i / steps;
      final r = base * _blobR(a, phase);
      final pt = Offset(c.dx + r * math.cos(a), c.dy + r * math.sin(a));
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final half = size.shortestSide / 2;
    final base = half * 0.56;
    final phase = t * 2 * math.pi;

    // Orbit ring around the blob (as in the reference). A second, fainter
    // ring appears once the Trust Score passes 50.
    final orbit = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = MT.sage.withValues(alpha: 0.38);
    final rx = half * 0.97;
    final ry = half * 0.66;
    const tilt = -0.4;

    void ring(double rot, double sx, double sy, Paint paint) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(rot);
      canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: sx * 2, height: sy * 2),
          paint);
      canvas.restore();
    }

    ring(tilt, rx, ry, orbit);
    if (!seed && strength > 0.5) {
      ring(0.5, rx * 0.9, ry * 0.8,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = MT.sage.withValues(alpha: 0.2));
    }

    final main = _blob(c, base, phase);

    canvas.drawPath(
      main,
      Paint()
        ..shader = RadialGradient(colors: [
          MT.champagne.withValues(alpha: 0.08 + 0.12 * strength),
          Colors.transparent,
        ]).createShader(Rect.fromCircle(center: c, radius: base * 1.3)),
    );

    canvas.drawPath(
      main,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..color = MT.champagne.withValues(alpha: 0.12 + 0.28 * strength)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..color = MT.champagne.withValues(alpha: seed ? 0.6 : 0.95);
    if (seed) {
      _dashedPath(canvas, main, line);
    } else {
      canvas.drawPath(main, line);
    }

    // Glowing nodes travelling on the orbit: one per completed task
    // (2 to 8). A new user gets a single pulsing seed node.
    void node(Offset p, double radius, double alpha) {
      canvas.drawCircle(
        p,
        radius * 2.4,
        Paint()
          ..color = MT.champagne.withValues(alpha: 0.28 * alpha)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      canvas.drawCircle(
          p, radius, Paint()..color = MT.champagne.withValues(alpha: alpha));
    }

    final count = seed ? 1 : math.max(2, math.min(nodes, 8));
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(tilt);
    for (var k = 0; k < count; k++) {
      final a = 2 * math.pi * k / count + phase;
      final p = Offset(rx * math.cos(a), ry * math.sin(a));
      if (seed) {
        node(p, 3.8, 0.65 + 0.35 * math.sin(phase * 2).abs());
      } else {
        node(p, k == 0 ? 4.2 : 3.2, 1.0);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SealPainter old) =>
      old.t != t ||
      old.strength != strength ||
      old.nodes != nodes ||
      old.seed != seed;
}

// ═══════════════════════════════════════════════════════════════════════
// Orbiting avatar
// ═══════════════════════════════════════════════════════════════════════

/// Wraps the avatar in two slow orbit rings. One node always orbits (that's
/// "you"); each completed task adds another, up to 6.
class OrbitAvatar extends StatelessWidget {
  final double avatarOuter;
  final int completed;
  final Widget child;
  const OrbitAvatar({
    super.key,
    required this.avatarOuter,
    required this.completed,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final size = avatarOuter * 1.38;
    return ProofprintClock(
      period: const Duration(seconds: 22),
      builder: (context, t) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _OrbitPainter(t: t, nodes: math.max(1, math.min(completed, 6))),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _OrbitPainter extends CustomPainter {
  final double t;
  final int nodes;
  const _OrbitPainter({required this.t, required this.nodes});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final rx = size.width / 2 * 0.96;
    final ry = size.width / 2 * 0.80;
    const rotations = [-0.55, 0.65];

    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = MT.sage.withValues(alpha: 0.32);

    for (var r = 0; r < 2; r++) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(rotations[r]);
      canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2),
          ring);
      for (var k = r; k < nodes; k += 2) {
        final slot = k ~/ 2;
        final perRing = (nodes + (1 - r)) ~/ 2;
        final dir = r == 0 ? 1.0 : -1.0;
        final a = 2 * math.pi * (slot / math.max(1, perRing)) +
            dir * t * 2 * math.pi;
        final p = Offset(rx * math.cos(a), ry * math.sin(a));
        canvas.drawCircle(
          p,
          7,
          Paint()
            ..color = MT.champagne.withValues(alpha: 0.22)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        );
        canvas.drawCircle(p, 3.3, Paint()..color = MT.champagne);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_OrbitPainter old) => old.t != t || old.nodes != nodes;
}

// ═══════════════════════════════════════════════════════════════════════
// Growth plant
// ═══════════════════════════════════════════════════════════════════════

/// The Growth Journey plant. It is driven only by the real completed-task
/// count and grows through the same milestones as the journey:
///
///   0 tasks  → a seed in the soil
///   1 task   → a sprout with two tiny leaves
///   5 tasks  → a growing plant with more leaves
///   10 tasks → tall, with a bud forming
///   25 tasks → fully in bloom
///
/// Growth is continuous between milestones. Tap the plant to replay its
/// growth animation. The sway stops under reduced motion.
class GrowthPlant extends StatefulWidget {
  final int tasks;
  const GrowthPlant({super.key, required this.tasks});

  static const List<int> _ms = [0, 1, 5, 10, 25];
  static const List<double> _g = [0.0, 0.25, 0.5, 0.75, 1.0];

  static double growthFor(int tasks) {
    if (tasks >= _ms.last) return 1.0;
    for (var i = 1; i < _ms.length; i++) {
      if (tasks < _ms[i]) {
        final f = (tasks - _ms[i - 1]) / (_ms[i] - _ms[i - 1]);
        return _g[i - 1] + (_g[i] - _g[i - 1]) * f;
      }
    }
    return 1.0;
  }

  static String stageFor(int tasks) {
    if (tasks >= 25) return 'In bloom';
    if (tasks >= 10) return 'Thriving';
    if (tasks >= 5) return 'Growing';
    if (tasks >= 1) return 'Sprout';
    return 'Seed';
  }

  @override
  State<GrowthPlant> createState() => _GrowthPlantState();
}

class _GrowthPlantState extends State<GrowthPlant> {
  int _replay = 0;

  @override
  Widget build(BuildContext context) {
    final g = GrowthPlant.growthFor(widget.tasks);
    final stage = GrowthPlant.stageFor(widget.tasks);

    return Semantics(
      button: true,
      label: 'Your plant: $stage. Tap to replay its growth.',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _replay++),
        child: SizedBox(
          width: 88,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 88,
                height: 84,
                child: Stack(
                  alignment: Alignment.bottomCenter,
                  children: [
                    Positioned(
                      bottom: 0,
                      child: Container(
                        width: 76,
                        height: 18,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(
                              color: MT.sage.withValues(alpha: 0.55)),
                          gradient: LinearGradient(colors: [
                            MT.sage.withValues(alpha: 0.35),
                            MT.sage.withValues(alpha: 0.08),
                          ]),
                        ),
                      ),
                    ),
                    TweenAnimationBuilder<double>(
                      key: ValueKey(_replay),
                      tween: Tween(begin: 0, end: g),
                      duration: arahDuration(context, 1400),
                      curve: Curves.easeOutCubic,
                      builder: (context, v, _) => ProofprintClock(
                        period: const Duration(seconds: 6),
                        builder: (context, t) => CustomPaint(
                          size: const Size(88, 84),
                          painter: _PlantPainter(g: v, t: t),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(stage,
                  style: MT.caption
                      .copyWith(fontSize: 11, color: MT.champagne)),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlantPainter extends CustomPainter {
  final double g; // 0..1 growth
  final double t; // 0..1 sway clock
  const _PlantPainter({required this.g, required this.t});

  @override
  void paint(Canvas canvas, Size size) {
    final phase = t * 2 * math.pi;
    final sway = math.sin(phase);
    final base = Offset(size.width / 2, size.height - 9);

    // Seed: just a glowing seed resting in the soil.
    if (g < 0.03) {
      final seed = base.translate(0, -3);
      canvas.drawCircle(
        seed,
        9,
        Paint()
          ..color = MT.champagne.withValues(alpha: 0.3)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
      canvas.drawOval(
        Rect.fromCenter(center: seed, width: 9, height: 12),
        Paint()..color = MT.champagne,
      );
      return;
    }

    final stemH = 10 + 48 * g;
    final top = Offset(base.dx + sway * 2.5 * g, base.dy - stemH);
    final ctrl = Offset(base.dx + 3 * g + sway * 1.2, base.dy - stemH * 0.5);

    Offset onStem(double f) {
      final u = 1 - f;
      return Offset(
        u * u * base.dx + 2 * u * f * ctrl.dx + f * f * top.dx,
        u * u * base.dy + 2 * u * f * ctrl.dy + f * f * top.dy,
      );
    }

    canvas.drawPath(
      Path()
        ..moveTo(base.dx, base.dy)
        ..quadraticBezierTo(ctrl.dx, ctrl.dy, top.dx, top.dy),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..color = MT.sage,
    );

    // (position along stem, side, growth threshold, max length)
    const leaves = [
      [1.0, -1.0, 0.03, 9.0],
      [1.0, 1.0, 0.07, 9.0],
      [0.62, -1.0, 0.27, 12.0],
      [0.62, 1.0, 0.32, 12.0],
      [0.32, -1.0, 0.50, 14.0],
      [0.32, 1.0, 0.56, 14.0],
    ];

    final leafPaint = Paint()..color = MT.champagne.withValues(alpha: 0.92);
    for (final l in leaves) {
      final s = ((g - l[2]) / 0.15).clamp(0.0, 1.0);
      if (s <= 0) continue;
      final len = l[3] * s * (0.8 + 0.2 * g);
      final isTop = l[0] == 1.0;
      final spread = isTop ? 0.5 : 0.85;
      final angle = (l[1] > 0 ? -spread : math.pi + spread) + sway * 0.06;
      final p = onStem(l[0]);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(angle);
      canvas.drawPath(
        Path()
          ..moveTo(0, 0)
          ..quadraticBezierTo(len * 0.5, -len * 0.55, len, 0)
          ..quadraticBezierTo(len * 0.5, len * 0.55, 0, 0),
        leafPaint,
      );
      canvas.restore();
    }

    // Bud → bloom.
    if (g > 0.6) {
      final bloom = ((g - 0.78) / 0.22).clamp(0.0, 1.0);
      if (bloom <= 0) {
        final budR = 2 + 2.5 * ((g - 0.6) / 0.18).clamp(0.0, 1.0);
        canvas.drawCircle(top, budR, Paint()..color = MT.champagne);
      } else {
        if (bloom > 0.4) {
          canvas.drawCircle(
            top,
            16 * bloom,
            Paint()
              ..color = MT.champagne.withValues(alpha: 0.22 * bloom)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
          );
        }
        const petals = 7;
        final petalPaint = Paint()
          ..color = MT.champagne.withValues(alpha: 0.95);
        for (var k = 0; k < petals; k++) {
          canvas.save();
          canvas.translate(top.dx, top.dy);
          canvas.rotate(2 * math.pi * k / petals - math.pi / 2);
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset(3 + 5.5 * bloom, 0),
              width: 4 + 9 * bloom,
              height: 3 + 2.5 * bloom,
            ),
            petalPaint,
          );
          canvas.restore();
        }
        canvas.drawCircle(top, 2.6, Paint()..color = const Color(0xFFF3E7CF));
      }
    }
  }

  @override
  bool shouldRepaint(_PlantPainter old) => old.g != g || old.t != t;
}