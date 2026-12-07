import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

/// Semantic status pill for trip, bus, GPS, maintenance, and alert states.
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.label, required this.color, this.icon});

  final String label;
  final Color color;
  final IconData? icon;

  factory StatusBadge.fromStatus(String status) {
    final s = status.toLowerCase();
    return switch (s) {
      'active' || 'live' || 'completed' || 'boarded' || 'resolved' || 'available' =>
        StatusBadge(label: status.toUpperCase(), color: AppColors.success),
      'delayed' || 'simulated' || 'paused' || 'in_progress' || 'acknowledged' || 'warning' =>
        StatusBadge(label: status.toUpperCase(), color: AppColors.warning),
      'maintenance' || 'open' || 'critical' || 'danger' || 'cancelled' =>
        StatusBadge(label: status.toUpperCase(), color: AppColors.danger),
      'on_trip' || 'scheduled' || 'alighted' =>
        StatusBadge(label: status.toUpperCase().replaceAll('_', ' '), color: AppColors.electricBlue),
      _ => StatusBadge(label: status.toUpperCase().replaceAll('_', ' '), color: AppColors.darkSecondaryText),
    };
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.4),
          ),
        ],
      ),
    );
  }
}
