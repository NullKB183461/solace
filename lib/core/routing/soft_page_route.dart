import 'package:flutter/material.dart';

/// Fade + gentle slide. The page underneath fades out while the new one fades
/// in, so transparent screens never overlap visibly.
class SoftPageRoute<T> extends PageRouteBuilder<T> {
  SoftPageRoute({
    required WidgetBuilder builder,
    Duration duration = const Duration(milliseconds: 420),
    bool slide = true,
  }) : super(
         transitionDuration: duration,
         reverseTransitionDuration: const Duration(milliseconds: 320),
         pageBuilder: (context, animation, secondary) => builder(context),
         transitionsBuilder: (context, animation, secondary, child) {
           final fadeIn = CurvedAnimation(
             parent: animation,
             curve: Curves.easeOutCubic,
             reverseCurve: Curves.easeInCubic,
           );
           final fadeOut = CurvedAnimation(
             parent: secondary,
             curve: Curves.easeInOut,
           );
           Widget page = child;
           if (slide) {
             page = SlideTransition(
               position: Tween<Offset>(
                 begin: const Offset(0, 0.04),
                 end: Offset.zero,
               ).animate(fadeIn),
               child: page,
             );
           }
           return FadeTransition(
             opacity: Tween<double>(begin: 1, end: 0).animate(fadeOut),
             child: FadeTransition(opacity: fadeIn, child: page),
           );
         },
       );
}
