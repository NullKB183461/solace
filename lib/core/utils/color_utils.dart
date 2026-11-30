import 'dart:math' as math;
import 'dart:ui';

double clamp01(double v) => math.min(1.0, math.max(0.0, v));

/// [c] with its opacity replaced by [opacity] (0..1).
Color tint(Color c, double opacity) => c.withValues(alpha: clamp01(opacity));
