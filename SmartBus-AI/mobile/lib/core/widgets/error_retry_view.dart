import 'package:flutter/material.dart';
import '../animations/animated_glass_card.dart';
import '../animations/animated_primary_button.dart';
import '../constants/app_colors.dart';

/// Resilient error & offline retry banner/view.
class ErrorRetryView extends StatelessWidget {
  const ErrorRetryView({
    super.key,
    required this.message,
    required this.onRetry,
    this.isOffline = false,
  });

  final String message;
  final VoidCallback onRetry;
  final bool isOffline;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: AnimatedGlassCard(
          glowColor: AppColors.danger.withValues(alpha: 0.18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: (isOffline ? AppColors.warning : AppColors.danger).withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isOffline ? Icons.wifi_off_rounded : Icons.error_outline_rounded,
                  color: isOffline ? AppColors.warning : AppColors.danger,
                  size: 32,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                isOffline ? 'Connection Unavailable' : 'Unable to Load Data',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(message, style: Theme.of(context).textTheme.bodyMedium, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              AnimatedPrimaryButton(
                label: 'Retry',
                icon: Icons.refresh_rounded,
                onPressed: onRetry,
                expanded: false,
                height: 44,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
