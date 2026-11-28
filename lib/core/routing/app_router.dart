import 'package:flutter/material.dart';

import 'soft_page_route.dart';

/// Small navigation helper so screens never build routes themselves.
class AppRouter {
  static Future<T?> push<T>(BuildContext context, Widget page) {
    return Navigator.of(context)
        .push<T>(SoftPageRoute<T>(builder: (_) => page));
  }

  /// Back to the root of the app (the auth/shell gate).
  static void popToRoot(BuildContext context) {
    Navigator.of(context).popUntil((route) => route.isFirst);
  }
}
