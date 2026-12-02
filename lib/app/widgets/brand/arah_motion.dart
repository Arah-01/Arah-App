import 'package:flutter/material.dart';

/// True when the OS asks for reduced motion ("Remove animations").
bool arahReduceMotion(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context);

/// [milliseconds] as a Duration, or zero when reduced motion is on.
Duration arahDuration(BuildContext context, int milliseconds) =>
    arahReduceMotion(context) ? Duration.zero : Duration(milliseconds: milliseconds);

/// Tappable surface with a ripple and a tiny press-in scale. The scale is
/// skipped under reduced motion; the ripple stays (it is state feedback).
///
/// [color] / [side] draw the surface on the Material itself so the ripple is
/// visible on top of it (a coloured Container between the InkWell and the
/// Material would hide it).
class ArahPressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final BorderRadius borderRadius;
  final Color? color;
  final BorderSide side;

  /// Optional override. When null the child's own text is read as one
  /// merged "button" node, which is what a card of text wants.
  final String? semanticLabel;

  const ArahPressable({
    super.key,
    required this.child,
    this.onTap,
    this.borderRadius = const BorderRadius.all(Radius.circular(16)),
    this.color,
    this.side = BorderSide.none,
    this.semanticLabel,
  });

  @override
  State<ArahPressable> createState() => _ArahPressableState();
}

class _ArahPressableState extends State<ArahPressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final reduce = arahReduceMotion(context);
    final body = AnimatedScale(
      scale: _down && !reduce ? 0.985 : 1.0,
      duration: arahDuration(context, 110),
      curve: Curves.easeOut,
      child: Material(
        color: widget.color ?? Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: widget.borderRadius,
          side: widget.side,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          onHighlightChanged: (v) {
            if (mounted) setState(() => _down = v);
          },
          child: widget.child,
        ),
      ),
    );

    if (widget.semanticLabel != null) {
      return Semantics(
        button: true,
        enabled: widget.onTap != null,
        label: widget.semanticLabel,
        excludeSemantics: true,
        child: body,
      );
    }
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: widget.onTap != null,
        child: body,
      ),
    );
  }
}
