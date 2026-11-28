import 'package:flutter/animation.dart';

/// Shared durations and curves so motion feels consistent everywhere.
class AppMotion {
  static const fast = Duration(milliseconds: 180);
  static const medium = Duration(milliseconds: 320);
  static const slow = Duration(milliseconds: 600);
  static const Curve smooth = Curves.easeOutCubic;
  static const Curve gentle = Curves.easeInOutCubic;
}
