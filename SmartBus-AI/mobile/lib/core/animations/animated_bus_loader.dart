import 'package:flutter/material.dart';
import 'lottie_animation_widget.dart';
import 'rive_animation_widget.dart';

/// Animated SmartBus loader combining Rive / Lottie telemetry visuals.
class AnimatedBusLoader extends StatelessWidget {
  const AnimatedBusLoader({super.key, this.message = 'Syncing telemetry...', this.useLottie = false});

  final String message;
  final bool useLottie;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (useLottie)
            const LottieAnimationWidget(
              assetPath: 'assets/lottie/bus_loading.json',
              width: 140,
              height: 90,
            )
          else
            const RiveAnimationWidget(
              asset: SmartBusRiveAsset.loadingBus,
              width: 140,
              height: 85,
            ),
          const SizedBox(height: 8),
          Text(
            message,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}
