import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import 'animation_engine.dart';

/// Ambient deep-navy / light gradient backdrop with subtle slow-drifting orbs.
class AnimatedGradientBackground extends StatefulWidget {
  const AnimatedGradientBackground({super.key, required this.child});

  final Widget child;

  @override
  State<AnimatedGradientBackground> createState() => _AnimatedGradientBackgroundState();
}

class _AnimatedGradientBackgroundState extends State<AnimatedGradientBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 12));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AnimationEngine.reduceMotion(context)) {
      _ctrl.stop();
    } else if (!_ctrl.isAnimating) {
      _ctrl.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : AppColors.lightBackground;

    return Stack(
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _ctrl,
              builder: (context, _) {
                final shift = _ctrl.value;
                return DecoratedBox(
                  decoration: BoxDecoration(
                    color: bg,
                    gradient: RadialGradient(
                      center: Alignment(-0.7 + shift * 0.4, -0.8 + shift * 0.25),
                      radius: 1.15,
                      colors: [
                        AppColors.primaryBlue.withValues(alpha: isDark ? 0.16 : 0.08),
                        bg,
                      ],
                    ),
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        right: -80 + shift * 30,
                        bottom: 80 - shift * 40,
                        child: Container(
                          width: 240,
                          height: 240,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                AppColors.cyan.withValues(alpha: isDark ? 0.12 : 0.07),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}
