import 'package:flutter/material.dart';
import 'animated_primary_button.dart';
import 'rive_animation_widget.dart';

/// Animated empty-state illustration with optional primary action.
class AnimatedEmptyState extends StatelessWidget {
  const AnimatedEmptyState({
    super.key,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const RiveAnimationWidget(
              asset: SmartBusRiveAsset.emptyState,
              width: 150,
              height: 125,
            ),
            const SizedBox(height: 12),
            Text(title, style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text(subtitle, style: Theme.of(context).textTheme.bodyMedium, textAlign: TextAlign.center),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 18),
              AnimatedPrimaryButton(
                label: actionLabel!,
                onPressed: onAction,
                expanded: false,
                height: 44,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
