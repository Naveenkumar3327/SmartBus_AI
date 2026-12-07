import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import 'rive_animation_widget.dart';

/// Live pulsing GPS status indicator for live, simulated, stale, and offline states.
class AnimatedGpsIndicator extends StatelessWidget {
  const AnimatedGpsIndicator({
    super.key,
    required this.gpsStatus,
    this.showLabel = true,
    this.size = 24,
  });

  final String gpsStatus;
  final bool showLabel;
  final double size;

  @override
  Widget build(BuildContext context) {
    final normalized = gpsStatus.toLowerCase();
    final bool isLive = normalized == 'live';
    final bool isSim = normalized == 'simulated';
    final bool isStale = normalized == 'stale' || normalized == 'waiting_gps';

    final color = isLive
        ? AppColors.success
        : isSim
            ? AppColors.warning
            : isStale
                ? AppColors.electricBlue
                : AppColors.darkSecondaryText;

    final label = isLive
        ? 'LIVE GPS'
        : isSim
            ? 'DEMO SIMULATION'
            : normalized == 'waiting_gps'
                ? 'WAITING GPS'
                : isStale
                    ? 'STALE SIGNAL'
                    : 'OFFLINE';

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        RiveAnimationWidget(
          asset: SmartBusRiveAsset.gpsPulse,
          width: size,
          height: size,
          isActive: isLive || isSim,
          isAlert: isSim || isStale,
        ),
        if (showLabel) ...[
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: color.withValues(alpha: 0.35)),
            ),
            child: Text(
              label,
              style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.4),
            ),
          ),
        ],
      ],
    );
  }
}
