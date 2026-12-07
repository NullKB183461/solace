import 'package:flutter/material.dart';

import 'soft_page_route.dart';

/// Small navigation helper so screens never build routes themselves.
class AppRouter {
  /// Opens [page] on top of the current screen.
  ///
  /// Ignored when [context]'s screen is no longer the top one, which is
  /// what a quick second tap looks like (the first tap already opened a
  /// page), so double taps never stack duplicate screens.
  static Future<T?> push<T>(BuildContext context, Widget page) {
    if (!isFrontmost(context)) return Future<T?>.value();
    return Navigator.of(context)
        .push<T>(SoftPageRoute<T>(builder: (_) => page));
  }

  /// Whether [context] belongs to the screen (or sheet) currently on top.
  static bool isFrontmost(BuildContext context) =>
      ModalRoute.of(context)?.isCurrent ?? true;

  /// Back to the root of the app (the auth/shell gate).
  static void popToRoot(BuildContext context) {
    Navigator.of(context).popUntil((route) => route.isFirst);
  }
}
