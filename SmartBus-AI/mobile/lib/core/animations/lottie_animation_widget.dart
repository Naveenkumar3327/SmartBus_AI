import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'animation_engine.dart';

/// Reusable Lottie wrapper with reduced-motion compliance and resilient fallback.
class LottieAnimationWidget extends StatelessWidget {
  const LottieAnimationWidget({
    super.key,
    required this.assetPath,
    this.width = 120,
    this.height = 120,
    this.repeat = true,
    this.fallback,
  });

  final String assetPath;
  final double width;
  final double height;
  final bool repeat;
  final Widget? fallback;

  @override
  Widget build(BuildContext context) {
    final reduce = AnimationEngine.reduceMotion(context);
    return RepaintBoundary(
      child: Lottie.asset(
        assetPath,
        width: width,
        height: height,
        repeat: repeat && !reduce,
        animate: !reduce,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) =>
            fallback ?? SizedBox(width: width, height: height, child: const Center(child: CircularProgressIndicator())),
      ),
    );
  }
}
