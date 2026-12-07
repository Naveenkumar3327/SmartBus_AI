import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import '../theme/theme_provider.dart';

/// Centralized animation helpers, reduced-motion checks, and standard curves.
class AnimationEngine {
  AnimationEngine._();

  static const Curve springCurve = Curves.easeOutCubic;
  static const Duration quick = Duration(milliseconds: 220);
  static const Duration standard = Duration(milliseconds: 340);
  static const Duration hero = Duration(milliseconds: 650);

  /// Respects both OS accessibility reduced-motion and user setting.
  static bool reduceMotion(BuildContext context) {
    final mq = MediaQuery.maybeOf(context);
    final systemDisable = mq?.disableAnimations ?? false;
    bool userOverride = false;
    try {
      userOverride = context.read<ThemeProvider>().reducedMotionOverride;
    } catch (_) {
      userOverride = false;
    }
    return systemDisable || userOverride;
  }

  static Widget fadeSlideIn(
    BuildContext context,
    Widget child, {
    int index = 0,
    double offsetY = 18,
    Duration? duration,
  }) {
    if (reduceMotion(context)) return child;
    final delay = Duration(milliseconds: (index * 55).clamp(0, 360));
    return child
        .animate(delay: delay)
        .fadeIn(duration: duration ?? standard, curve: springCurve)
        .slideY(begin: offsetY / 100, end: 0, duration: duration ?? standard, curve: springCurve);
  }
}
