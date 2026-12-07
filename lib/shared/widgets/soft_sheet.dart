import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../core/core.dart';

/// Frosted bottom sheet with a drag handle. Use instead of showModalBottomSheet.
///
/// Back, a downward drag or a tap outside closes it. A second tap that
/// arrives while a sheet or screen is already opening is ignored, so
/// sheets never stack.
Future<T?> showSoftSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  if (!AppRouter.isFrontmost(context)) return Future<T?>.value();
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.35),
    builder: (ctx) {
      final p = ctx.palette;
      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(AppRadius.xl),
          ),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              decoration: BoxDecoration(
                color: p.surface,
                border: Border(top: BorderSide(color: p.glassBorder)),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: p.border,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    Flexible(child: builder(ctx)),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
