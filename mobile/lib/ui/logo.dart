import 'package:material_ui/material_ui.dart';

/// The Hisab mark: an open ledger book (rows on one page, ₹ on the other)
/// in rounded strokes on a teal → emerald gradient.
/// Same geometry as the launcher icon (`res/drawable/ic_launcher_foreground.xml`).
class HisabLogo extends StatelessWidget {
  const HisabLogo({super.key, this.size = 56, this.plain = false});

  final double size;

  /// Glyph only (white), for use on a gradient that's already there.
  final bool plain;

  @override
  Widget build(BuildContext context) {
    final glyph = CustomPaint(size: Size.square(size), painter: _LedgerPainter());
    if (plain) return glyph;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F766E), Color(0xFF10B981)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(size * 0.26),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F766E).withValues(alpha: 0.35),
            blurRadius: size * 0.25,
            offset: Offset(0, size * 0.08),
          ),
        ],
      ),
      child: glyph,
    );
  }
}

class _LedgerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // 108-unit grid, scaled around the centre like the adaptive icon (a bit
    // larger here, as there's no launcher mask to leave room for).
    final k = size.width / 108 * 1.1 * 1.3;
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(k);
    canvas.translate(-54, -54);
    Paint stroke(double w) => Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final book = Path()
      ..moveTo(54, 40)
      ..cubicTo(46, 35, 36, 35, 30, 38)
      ..lineTo(30, 72)
      ..cubicTo(36, 69, 46, 69, 54, 74)
      ..cubicTo(62, 69, 72, 69, 78, 72)
      ..lineTo(78, 38)
      ..cubicTo(72, 35, 62, 35, 54, 40)
      ..close()
      ..moveTo(54, 40)
      ..lineTo(54, 74);
    canvas.drawPath(book, stroke(4));
    final rows = Path()
      ..moveTo(36, 48)
      ..lineTo(48, 47)
      ..moveTo(36, 55)
      ..lineTo(48, 54)
      ..moveTo(36, 62)
      ..lineTo(45, 61.4);
    canvas.drawPath(rows, stroke(3.2));
    final rupee = Path()
      ..moveTo(60, 45)
      ..lineTo(72, 45)
      ..moveTo(60, 49.5)
      ..lineTo(72, 49.5)
      ..moveTo(60, 45)
      ..lineTo(65, 45)
      ..cubicTo(68.5, 45, 70, 47.2, 70, 49.5)
      ..cubicTo(70, 51.8, 68.5, 54, 65, 54)
      ..lineTo(61, 54)
      ..moveTo(61.5, 54)
      ..lineTo(70, 62.5);
    canvas.drawPath(rupee, stroke(3.2));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
