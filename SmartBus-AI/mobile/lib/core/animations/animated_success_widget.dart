import 'package:flutter/material.dart';
import 'lottie_animation_widget.dart';
import 'rive_animation_widget.dart';

/// Celebratory emerald success indicator backed by Lottie & Rive.
class AnimatedSuccessWidget extends StatelessWidget {
  const AnimatedSuccessWidget({
    super.key,
    this.title = 'Verified',
    this.subtitle,
    this.size = 110,
  });

  final String title;
  final String? subtitle;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        LottieAnimationWidget(
          assetPath: 'assets/lottie/success_pulse.json',
          width: size,
          height: size,
          repeat: false,
          fallback: RiveAnimationWidget(asset: SmartBusRiveAsset.successCheck, width: size, height: size),
        ),
        const SizedBox(height: 8),
        Text(title, style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(subtitle!, style: Theme.of(context).textTheme.bodyMedium, textAlign: TextAlign.center),
        ],
      ],
    );
  }
}
