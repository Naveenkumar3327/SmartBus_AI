import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import 'animated_glass_card.dart';

/// Animated KPI stat card with rolling counter, accent icon, subtle glow, and press feedback.
class AnimatedStatCard extends StatelessWidget {
  const AnimatedStatCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.accentColor = AppColors.electricBlue,
    this.suffix = '',
    this.subtitle,
    this.onTap,
  });

  final String label;
  final num value;
  final IconData icon;
  final Color accentColor;
  final String suffix;
  final String? subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isDecimal = value is double && value % 1 != 0;

    return AnimatedGlassCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      glowColor: accentColor.withValues(alpha: isDark ? 0.18 : 0.08),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          accentColor.withValues(alpha: isDark ? 0.16 : 0.09),
          isDark ? AppColors.darkSurface.withValues(alpha: 0.9) : AppColors.lightSurface,
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: accentColor.withValues(alpha: 0.3)),
                ),
                child: Icon(icon, color: accentColor, size: 20),
              ),
              const Spacer(),
              if (subtitle != null)
                Flexible(
                  child: Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(color: accentColor),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: value.toDouble()),
            duration: const Duration(milliseconds: 650),
            curve: Curves.easeOutCubic,
            builder: (context, animated, _) {
              final text = isDecimal ? animated.toStringAsFixed(1) : animated.round().toString();
              return Text(
                '$text$suffix',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
              );
            },
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}
