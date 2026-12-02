import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../theme/midnight_teal.dart';

/// ARAH brand marks. ONE symbol, ONE wordmark, ONE lockup — every screen,
/// the splash, the app icon export and the Arah Assistant avatar use these
/// widgets so the logo can never drift into inconsistent versions.
///
/// The symbol is a geometric sprout built from three mirrored layers:
/// a quarter-ring base, a seed-shaped middle petal and a rising top petal,
/// split by a vertical cleft. Source geometry: brand/arah_symbol.svg
/// (100x100 grid; keep both in sync).

/// The standalone symbol. [progress] 0..1 drives the unfold animation
/// (layers rise in sequence: base → middle → top); 1 = fully open.
class ArahSymbol extends StatelessWidget {
  final double size;
  final Color color;
  final double progress;
  const ArahSymbol({
    super.key,
    this.size = 64,
    this.color = MT.champagne,
    this.progress = 1,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Arah',
      image: true,
      child: CustomPaint(
        size: Size.square(size),
        painter: ArahSymbolPainter(color: color, progress: progress),
      ),
    );
  }
}

class ArahSymbolPainter extends CustomPainter {
  final Color color;
  final double progress;
  const ArahSymbolPainter({required this.color, this.progress = 1});

  static final Path _band = Path()
    ..moveTo(4, 43)
    ..arcToPoint(const Offset(47.5, 88.93),
        radius: const Radius.circular(46), clockwise: false)
    ..lineTo(47.5, 76.91)
    ..arcToPoint(const Offset(16, 43),
        radius: const Radius.circular(34), clockwise: true)
    ..close();
  static final Path _middle = Path()
    ..moveTo(47.5, 71.39)
    ..arcToPoint(const Offset(21.5, 43),
        radius: const Radius.circular(28.5), clockwise: true)
    ..cubicTo(21.5, 38, 33, 36, 47.5, 56)
    ..close();
  static final Path _top = Path()
    ..moveTo(22, 17.5)
    ..lineTo(22, 33)
    ..cubicTo(32, 31, 42, 38, 47.5, 49)
    ..lineTo(47.5, 41)
    ..cubicTo(46, 27, 38, 17.5, 28, 17.5)
    ..close();

  static final Float64List _mirror =
      (Matrix4.identity()..translate(100.0, 0.0)..scale(-1.0, 1.0)).storage;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100, size.height / 100);
    final layers = [_band, _middle, _top];
    for (var i = 0; i < layers.length; i++) {
      final p = Interval(i * 0.22, i * 0.22 + 0.56, curve: Curves.easeOutCubic)
          .transform(progress.clamp(0.0, 1.0));
      if (p <= 0) continue;
      final paint = Paint()
        ..color = color.withOpacity(p)
        ..isAntiAlias = true;
      canvas.save();
      canvas.translate(0, (1 - p) * 7);
      canvas.drawPath(layers[i], paint);
      canvas.drawPath(layers[i].transform(_mirror), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(ArahSymbolPainter old) =>
      old.color != color || old.progress != progress;
}

/// Lowercase `arah` wordmark. Sized from [fontSize]; tracking is wide on
/// purpose so it stays calm next to the symbol.
class ArahWordmark extends StatelessWidget {
  final double fontSize;
  final Color color;
  const ArahWordmark({super.key, this.fontSize = 34, this.color = MT.text});

  @override
  Widget build(BuildContext context) {
    return Text(
      'arah',
      semanticsLabel: 'Arah',
      style: TextStyle(
        fontFamily: MT.font,
        fontSize: fontSize,
        fontWeight: FontWeight.w600,
        letterSpacing: fontSize * 0.12,
        height: 1,
        color: color,
      ),
    );
  }
}

enum ArahLogoLayout { stacked, horizontal, symbolOnly }

/// The reusable logo lockup used across the app.
class ArahLogo extends StatelessWidget {
  final ArahLogoLayout layout;
  final double symbolSize;
  final double progress;
  final double wordmarkOpacity;
  const ArahLogo({
    super.key,
    this.layout = ArahLogoLayout.stacked,
    this.symbolSize = 72,
    this.progress = 1,
    this.wordmarkOpacity = 1,
  });

  @override
  Widget build(BuildContext context) {
    final symbol = ArahSymbol(size: symbolSize, progress: progress);
    if (layout == ArahLogoLayout.symbolOnly) return symbol;
    final word = Opacity(
      opacity: wordmarkOpacity,
      child: ArahWordmark(fontSize: symbolSize * 0.5),
    );
    if (layout == ArahLogoLayout.horizontal) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [symbol, SizedBox(width: symbolSize * 0.22), word],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [symbol, SizedBox(height: symbolSize * 0.2), word],
    );
  }
}

/// Round avatar for the Arah Assistant (symbol on elevated teal).
class ArahAssistantAvatar extends StatelessWidget {
  final double size;
  const ArahAssistantAvatar({super.key, this.size = 40});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(color: MT.bg, shape: BoxShape.circle),
      child: ArahSymbol(size: size * 0.58),
    );
  }
}
