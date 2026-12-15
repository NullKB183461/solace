/// Spacing and radius scale. Use these instead of magic numbers.
class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;

  /// Horizontal padding for screen content.
  static const double screen = 20;

  /// Space left at the bottom of tab screens so the floating nav bar
  /// never covers content.
  static const double navClearance = 112;

  /// Space the navigation bar takes above the bottom safe area
  /// (12 margin + ~60 bar), plus a small gap.
  static const double navBarReserve = 86;
}

class AppRadius {
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 22;
  static const double xl = 30;
  static const double pill = 999;
}
