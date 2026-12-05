import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Vector brand mark matching the native Mars desktop icon (`mars_icon.svg`).
class MarsLogo extends StatelessWidget {
  const MarsLogo({
    super.key,
    this.size = 36,
    this.showShadow = true,
  });

  final double size;
  final bool showShadow;

  @override
  Widget build(BuildContext context) {
    final clay = context.clay;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = size * (116.0 / 512.0);

    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          boxShadow: showShadow
              ? [
                  BoxShadow(
                    color: clay.royalBlue.withValues(alpha: isDark ? 0.36 : 0.28),
                    offset: Offset(0, size * 0.06),
                    blurRadius: size * 0.24,
                  ),
                ]
              : const [],
        ),
        child: CustomPaint(
          size: Size.square(size),
          painter: const _MarsLogoPainter(),
        ),
      ),
    );
  }
}

class _MarsLogoPainter extends CustomPainter {
  const _MarsLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 512.0;

    final outerRect = Rect.fromLTWH(16 * s, 16 * s, 480 * s, 480 * s);
    final outerRRect = RRect.fromRectAndRadius(
      outerRect,
      Radius.circular(116 * s),
    );

    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFF3370FF),
          Color(0xFF2255D6),
          Color(0xFF163A9F),
        ],
        stops: [0.0, 0.52, 1.0],
      ).createShader(outerRect);
    canvas.drawRRect(outerRRect, bgPaint);

    final glowPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.42, -0.54),
        radius: 0.9,
        colors: [
          const Color(0xFF78A7FF).withValues(alpha: 0.34),
          const Color(0xFF163A9F).withValues(alpha: 0.0),
        ],
      ).createShader(outerRect);
    canvas.drawRRect(outerRRect, glowPaint);

    final innerRRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(20 * s, 20 * s, 472 * s, 472 * s),
      Radius.circular(112 * s),
    );
    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (6 * s).clamp(0.8, 8.0)
      ..color = Colors.white.withValues(alpha: 0.24);
    canvas.drawRRect(innerRRect, borderPaint);

    final orbitRect = Rect.fromLTWH(100 * s, 90 * s, 280 * s, 90 * s);
    final orbitPath = Path()
      ..moveTo(108 * s, 166 * s)
      ..quadraticBezierTo(232 * s, 94 * s, 352 * s, 122 * s);
    final orbitPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 18 * s
      ..strokeCap = StrokeCap.round
      ..shader = LinearGradient(
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
        colors: [
          const Color(0xFFFF5A1F).withValues(alpha: 0.18),
          const Color(0xFFFF723F).withValues(alpha: 0.88),
          const Color(0xFFFF8757),
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(orbitRect);
    canvas.drawPath(orbitPath, orbitPaint);

    final orbCenter = Offset(378 * s, 128 * s);
    final orbRadius = 32 * s;
    final orbRect = Rect.fromCircle(center: orbCenter, radius: orbRadius);
    final orbPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFFFF8757),
          Color(0xFFFF5A1F),
        ],
      ).createShader(orbRect);
    canvas.drawCircle(orbCenter, orbRadius, orbPaint);

    final orbHighlightPaint = Paint()
      ..color = const Color(0xFFFFD2BF).withValues(alpha: 0.65);
    canvas.drawCircle(Offset(368 * s, 118 * s), 10 * s, orbHighlightPaint);

    final mPath = Path()
      ..moveTo(142 * s, 374 * s)
      ..lineTo(142 * s, 204 * s)
      ..lineTo(256 * s, 312 * s)
      ..lineTo(370 * s, 204 * s)
      ..lineTo(370 * s, 374 * s);
    final mPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 48 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = Colors.white;
    canvas.drawPath(mPath, mPaint);
  }

  @override
  bool shouldRepaint(covariant _MarsLogoPainter oldDelegate) => false;
}
