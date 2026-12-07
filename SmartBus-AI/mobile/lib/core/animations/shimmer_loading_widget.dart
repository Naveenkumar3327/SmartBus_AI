import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';
import '../constants/app_colors.dart';
import '../constants/app_spacing.dart';

/// Skeleton loading placeholder matching SmartBus AI cards.
class ShimmerLoadingWidget extends StatelessWidget {
  const ShimmerLoadingWidget({super.key, this.itemCount = 4, this.cardHeight = 104});

  final int itemCount;
  final double cardHeight;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final base = isDark ? AppColors.darkSurface : const Color(0xFFE2E8F0);
    final highlight = isDark ? AppColors.darkSecondarySurface : const Color(0xFFF8FAFC);

    return Shimmer.fromColors(
      baseColor: base,
      highlightColor: highlight,
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: itemCount,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, _) => Container(
          height: cardHeight,
          decoration: BoxDecoration(
            color: base,
            borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
          ),
        ),
      ),
    );
  }
}
