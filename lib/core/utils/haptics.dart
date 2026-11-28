import 'package:flutter/services.dart';

class Haptics {
  static void light() => HapticFeedback.selectionClick();
  static void medium() => HapticFeedback.lightImpact();
  static void success() => HapticFeedback.mediumImpact();
}
