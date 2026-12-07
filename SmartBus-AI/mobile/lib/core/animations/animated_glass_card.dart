import 'dart:ui';
import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../constants/app_spacing.dart';
import 'animation_engine.dart';

/// Frosted glassmorphism container with gradient border, subtle glow, and optional press scale.
class AnimatedGlassCard extends StatefulWidget {
  const AnimatedGlassCard({
    super.key,
    required this.child,
    this.padding = AppSpacing.cardPadding,
    this.borderRadius = AppSpacing.radiusLg,
    this.onTap,
    this.gradient,
    this.glowColor,
    this.blurSigma = 12,
    this.margin,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final VoidCallback? onTap;
  final Gradient? gradient;
  final Color? glowColor;
  final double blurSigma;
  final EdgeInsetsGeometry? margin;

  @override
  State<AnimatedGlassCard> createState() => _AnimatedGlassCardState();
}

class _AnimatedGlassCardState extends State<AnimatedGlassCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduce = AnimationEngine.reduceMotion(context);
    final baseColor = isDark
        ? AppColors.darkSurface.withValues(alpha: 0.78)
        : AppColors.lightSurface.withValues(alpha: 0.9);
    final borderColor = isDark ? AppColors.darkBorderStrong : AppColors.lightBorder;
    final glow = widget.glowColor ?? (isDark ? AppColors.primaryBlue.withValues(alpha: 0.14) : Colors.black.withValues(alpha: 0.05));

    Widget content = Container(
      decoration: BoxDecoration(
        gradient: widget.gradient,
        color: widget.gradient == null ? baseColor : null,
        borderRadius: BorderRadius.circular(widget.borderRadius),
        border: Border.all(color: borderColor, width: 1.1),
        boxShadow: [
          BoxShadow(
            color: glow,
            blurRadius: isDark ? 22 : 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.borderRadius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: widget.blurSigma, sigmaY: widget.blurSigma),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: widget.onTap,
              onTapDown: widget.onTap != null ? (_) => setState(() => _pressed = true) : null,
              onTapCancel: widget.onTap != null ? () => setState(() => _pressed = false) : null,
              onTapUp: widget.onTap != null ? (_) => setState(() => _pressed = false) : null,
              borderRadius: BorderRadius.circular(widget.borderRadius),
              child: Padding(padding: widget.padding, child: widget.child),
            ),
          ),
        ),
      ),
    );

    if (widget.onTap != null && !reduce) {
      content = AnimatedScale(
        scale: _pressed ? 0.98 : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        child: content,
      );
    }

    if (widget.margin != null) {
      content = Padding(padding: widget.margin!, child: content);
    }

    return RepaintBoundary(child: content);
  }
}
