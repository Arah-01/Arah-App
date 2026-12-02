import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../app/brand/arah_logo.dart';
import '../../app/theme/midnight_teal.dart';
import '../../app/widgets/brand/arah_ui.dart';

/// Opening logo intro, drawn as an OVERLAY above [child].
///
/// The ARAH emblem is visible from the first frame and hops gently three
/// times (each hop a little lower than the last) over [introDuration]
/// (~3 s), then the overlay fades away.
///
/// [child] (the existing AuthGate) is built immediately underneath, so
/// Firebase session restoration and routing run exactly as before, in
/// parallel with the animation. The overlay never navigates, and the
/// child keeps its slot in the Stack so its State is never rebuilt.
class ArahSplashHost extends StatefulWidget {
  final Widget child;
  const ArahSplashHost({super.key, required this.child});

  static const Duration introDuration = Duration(milliseconds: 3000);
  static const int hops = 3;

  @override
  State<ArahSplashHost> createState() => _ArahSplashHostState();
}

class _ArahSplashHostState extends State<ArahSplashHost>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: ArahSplashHost.introDuration);
  bool _started = false;
  bool _done = false;
  double _exit = 0; // 0 = intro fully visible, 1 = gone

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      // Reduced motion: static logo, brief hold, no bouncing.
      _c.value = 1;
      Future.delayed(const Duration(milliseconds: 600), _fadeOut);
    } else {
      _c.forward().whenComplete(_fadeOut);
    }
  }

  void _fadeOut() {
    if (!mounted) return;
    setState(() => _exit = 1);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// 0..1 hop height for animation time t (0..1). Parabolic arcs, each hop
  /// lower than the previous, landing exactly at rest when t == 1.
  static double _hop(double t) {
    final phase = t * ArahSplashHost.hops;
    final f = phase - phase.floorToDouble();
    final arc = 4 * f * (1 - f); // 0 -> 1 -> 0
    final decay = 1 - 0.55 * t; // each hop a little lower
    return arc * decay;
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child, // keep slot 0 so AuthGate state is preserved
        if (!_done)
          AnimatedOpacity(
            opacity: 1 - _exit,
            duration: const Duration(milliseconds: 380),
            curve: Curves.easeOut,
            onEnd: () {
              if (_exit == 1 && mounted) setState(() => _done = true);
            },
            child: IgnorePointer(
              ignoring: _exit == 1,
              child: ArahScaffold(
                safeArea: false,
                body: Center(
                  child: AnimatedBuilder(
                    animation: _c,
                    builder: (context, _) {
                      final t = _c.value;
                      final h = _hop(t);
                      final word =
                          const Interval(0.0, 0.25, curve: Curves.easeOut)
                              .transform(t);
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Emblem + soft ground shadow that shrinks as it rises.
                          SizedBox(
                            height: 150,
                            child: Stack(
                              alignment: Alignment.bottomCenter,
                              children: [
                                Positioned(
                                  bottom: 0,
                                  child: Opacity(
                                    opacity: 0.28 * (1 - 0.6 * h),
                                    child: Container(
                                      width: 70 * (1 - 0.35 * h),
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: Colors.black,
                                        borderRadius:
                                            BorderRadius.circular(40),
                                      ),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  bottom: 14 + 22 * h,
                                  child: Transform.scale(
                                    // tiny squash on landing, imperceptible mid-air
                                    scaleY: 1 - 0.035 * math.pow(1 - h, 6),
                                    scaleX: 1 + 0.02 * math.pow(1 - h, 6),
                                    alignment: Alignment.bottomCenter,
                                    child: const ArahSymbol(size: 112),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          Opacity(
                            opacity: word,
                            child: const ArahWordmark(
                                fontSize: 44, color: MT.text),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
