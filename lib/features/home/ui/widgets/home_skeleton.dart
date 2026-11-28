import 'package:flutter/material.dart';

import '../../../../shared/shared.dart';

/// Placeholder shown while the dashboard loads.
class HomeSkeleton extends StatelessWidget {
  const HomeSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return const Shimmer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SkeletonBox(height: 168, radius: 22),
          SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: SkeletonBox(height: 92, radius: 20)),
              SizedBox(width: 10),
              Expanded(child: SkeletonBox(height: 92, radius: 20)),
              SizedBox(width: 10),
              Expanded(child: SkeletonBox(height: 92, radius: 20)),
            ],
          ),
          SizedBox(height: 16),
          SkeletonBox(height: 150, radius: 22),
          SizedBox(height: 16),
          SkeletonBox(height: 170, radius: 22),
          SizedBox(height: 24),
          SkeletonBox(width: 160, height: 22),
          SizedBox(height: 8),
          EntryListSkeleton(count: 2),
        ],
      ),
    );
  }
}
