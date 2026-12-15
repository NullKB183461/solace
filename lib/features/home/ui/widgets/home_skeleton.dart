import 'package:flutter/material.dart';

import '../../../../shared/shared.dart';

/// Placeholder shown while the dashboard loads, in the same arrangement and
/// filling the same space.
class HomeSkeleton extends StatelessWidget {
  const HomeSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    const box = SkeletonBox(height: double.infinity, radius: 22);
    const gap = SizedBox(height: 12);
    return const Shimmer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(flex: 10, child: box),
          gap,
          Expanded(
            flex: 4,
            child: Row(
              children: [
                Expanded(child: box),
                SizedBox(width: 10),
                Expanded(child: box),
                SizedBox(width: 10),
                Expanded(child: box),
              ],
            ),
          ),
          gap,
          Expanded(flex: 5, child: box),
          gap,
          Expanded(
            flex: 5,
            child: Row(
              children: [
                Expanded(child: box),
                SizedBox(width: 12),
                Expanded(child: box),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
