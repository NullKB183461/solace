import 'dart:ui';

/// Crescent = circle minus an offset circle.
Path crescentPath(Offset center, double radius) => Path.combine(
  PathOperation.difference,
  Path()..addOval(Rect.fromCircle(center: center, radius: radius)),
  Path()..addOval(
    Rect.fromCircle(
      center: center + Offset(radius * 0.42, -radius * 0.36),
      radius: radius * 0.92,
    ),
  ),
);

/// Four-point sparkle with softly pinched sides.
Path sparklePath(Offset c, double s) {
  final k = s * 0.18;
  return Path()
    ..moveTo(c.dx, c.dy - s)
    ..quadraticBezierTo(c.dx + k, c.dy - k, c.dx + s, c.dy)
    ..quadraticBezierTo(c.dx + k, c.dy + k, c.dx, c.dy + s)
    ..quadraticBezierTo(c.dx - k, c.dy + k, c.dx - s, c.dy)
    ..quadraticBezierTo(c.dx - k, c.dy - k, c.dx, c.dy - s)
    ..close();
}

/// Puffy cloud drawn at origin (0, 0): pill base with three round bumps.
Path cloudPath(double w) {
  final h = w * 0.46;
  return Path()
    ..addRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, h * 0.48, w, h * 0.52),
        Radius.circular(h * 0.26),
      ),
    )
    ..addOval(
      Rect.fromCircle(center: Offset(w * 0.30, h * 0.50), radius: h * 0.34),
    )
    ..addOval(
      Rect.fromCircle(center: Offset(w * 0.52, h * 0.38), radius: h * 0.40),
    )
    ..addOval(
      Rect.fromCircle(center: Offset(w * 0.74, h * 0.52), radius: h * 0.30),
    );
}

/// Speech bubble: circle with a small tail at the bottom-left.
Path bubblePath(Offset c, double r) {
  final circle = Path()..addOval(Rect.fromCircle(center: c, radius: r));
  final tail = Path()
    ..moveTo(c.dx - r * 0.20, c.dy + r * 0.92)
    ..quadraticBezierTo(
      c.dx - r * 0.62,
      c.dy + r * 1.04,
      c.dx - r * 1.02,
      c.dy + r * 1.16,
    )
    ..quadraticBezierTo(
      c.dx - r * 0.92,
      c.dy + r * 0.80,
      c.dx - r * 0.90,
      c.dy + r * 0.40,
    )
    ..close();
  return Path.combine(PathOperation.union, circle, tail);
}
