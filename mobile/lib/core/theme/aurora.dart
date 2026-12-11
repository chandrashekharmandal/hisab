import 'dart:math' as math;
import 'dart:ui' show PointMode;

import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';

/// The app's backdrop: soft colour glows at the top corners, both sides and
/// the bottom, a fading dot grid and a few thin rings, over the plain surface.
/// Every screen sits on it (see [AuroraTransitions]); the tab shell passes its
/// own colours so the glow follows the tab you swipe to.
class AuroraBackground extends StatelessWidget {
  const AuroraBackground({super.key, required this.child, this.primary, this.secondary});

  final Widget child;

  /// Glow colours; default to the brand gradient.
  final Color? primary;
  final Color? secondary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = HisabColors.of(context);
    return CustomPaint(
      painter: _AuroraPainter(
        base: theme.colorScheme.surface,
        ink: theme.colorScheme.onSurface,
        a: primary ?? c.heroStart,
        b: secondary ?? c.heroEnd,
        dark: theme.brightness == Brightness.dark,
      ),
      child: child,
    );
  }
}

class _AuroraPainter extends CustomPainter {
  _AuroraPainter({
    required this.base,
    required this.ink,
    required this.a,
    required this.b,
    required this.dark,
  });

  final Color base;
  final Color ink;
  final Color a;
  final Color b;
  final bool dark;

  void _glow(Canvas canvas, Size size, Offset centre, double radius, Color color, double alpha) {
    final rect = Rect.fromCircle(center: centre, radius: radius);
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: alpha),
          color.withValues(alpha: alpha * 0.45),
          color.withValues(alpha: 0),
        ],
        stops: const [0, 0.45, 1],
      ).createShader(rect);
    canvas.drawRect(Offset.zero & size, paint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawRect(Offset.zero & size, Paint()..color = base);

    final k = dark ? 1.35 : 1.0;
    // Top: two big glows meeting in the middle.
    _glow(canvas, size, Offset(-0.05 * w, -0.04 * h), 0.95 * w, a, 0.30 * k);
    _glow(canvas, size, Offset(1.05 * w, 0.02 * h), 0.80 * w, b, 0.26 * k);
    // Sides: quieter glows hugging the left and right edges.
    _glow(canvas, size, Offset(-0.18 * w, 0.48 * h), 0.55 * w, b, 0.13 * k);
    _glow(canvas, size, Offset(1.18 * w, 0.66 * h), 0.55 * w, a, 0.13 * k);
    // Bottom: a low wash behind the navigation bar.
    _glow(canvas, size, Offset(0.5 * w, 1.06 * h), 0.85 * w, a, 0.12 * k);

    // Thin rings radiating from the top-right corner.
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final (i, r) in [0.32, 0.52, 0.74].indexed) {
      ring.color = ink.withValues(alpha: (dark ? 0.07 : 0.055) - i * 0.012);
      canvas.drawCircle(Offset(w * 0.98, -h * 0.01), w * r, ring);
    }

    // Dot grid across the top, fading out downwards.
    const step = 22.0;
    final fadeTo = h * 0.36;
    final dot = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.8;
    for (var y = step / 2; y < fadeTo; y += step) {
      final f = 1 - y / fadeTo;
      dot.color = ink.withValues(alpha: (dark ? 0.10 : 0.07) * f * f);
      final points = <Offset>[for (var x = step / 2; x < w; x += step) Offset(x, y)];
      canvas.drawPoints(PointMode.points, points, dot);
    }

    // A faint arc sweeping down the left side.
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          b.withValues(alpha: 0),
          b.withValues(alpha: dark ? 0.28 : 0.20),
          b.withValues(alpha: 0),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawArc(
      Rect.fromCircle(center: Offset(-w * 0.55, h * 0.55), radius: w * 0.75),
      -math.pi / 3,
      math.pi * 2 / 3,
      false,
      arc,
    );
  }

  @override
  bool shouldRepaint(covariant _AuroraPainter old) =>
      old.base != base || old.ink != ink || old.a != a || old.b != b || old.dark != dark;
}

/// Wraps another page transition so every pushed screen gets its own
/// [AuroraBackground] (Scaffolds are transparent).
class AuroraTransitions extends PageTransitionsBuilder {
  const AuroraTransitions(this.inner);

  final PageTransitionsBuilder inner;

  @override
  DelegatedTransitionBuilder? get delegatedTransition => inner.delegatedTransition;

  @override
  Duration get transitionDuration => inner.transitionDuration;

  @override
  Duration get reverseTransitionDuration => inner.reverseTransitionDuration;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => inner.buildTransitions(
    route,
    context,
    animation,
    secondaryAnimation,
    AuroraBackground(child: RepaintBoundary(child: child)),
  );
}
