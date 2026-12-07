import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../core/animations/animated_gradient_background.dart';
import '../../core/animations/rive_animation_widget.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AnimatedGradientBackground(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Hero(
                tag: 'smartbus-logo',
                child: RiveAnimationWidget(
                  asset: SmartBusRiveAsset.smartbusLogo,
                  width: 150,
                  height: 150,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                AppConstants.appName,
                style: Theme.of(context).textTheme.displaySmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                    ),
              ).animate().fadeIn(duration: 450.ms).slideY(begin: 0.2, end: 0),
              const SizedBox(height: 6),
              Text(
                AppConstants.appTagline,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.cyan),
              ).animate(delay: 150.ms).fadeIn(duration: 450.ms),
              const SizedBox(height: 28),
              const SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.electricBlue),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
