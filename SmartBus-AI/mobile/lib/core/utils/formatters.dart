import 'package:intl/intl.dart';

/// Formatting helpers for dates, durations, telemetry ages, and greetings.
class AppFormatters {
  AppFormatters._();

  static String greetingForHour([DateTime? now]) {
    final hour = (now ?? DateTime.now()).hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  static String formattedToday([DateTime? now]) {
    return DateFormat('EEEE, MMM d • y').format(now ?? DateTime.now());
  }

  static String formatIsoTime(String? iso) {
    if (iso == null || iso.isEmpty) return '—';
    try {
      final dt = DateTime.parse(iso).toLocal();
      return DateFormat('hh:mm a').format(dt);
    } catch (_) {
      return iso;
    }
  }

  static String formatIsoDateTime(String? iso) {
    if (iso == null || iso.isEmpty) return '—';
    try {
      final dt = DateTime.parse(iso).toLocal();
      return DateFormat('MMM d, hh:mm a').format(dt);
    } catch (_) {
      return iso;
    }
  }

  static String formatAgeSeconds(int? seconds) {
    if (seconds == null) return 'No telemetry';
    if (seconds < 5) return 'Just now';
    if (seconds < 60) return '${seconds}s ago';
    final mins = seconds ~/ 60;
    if (mins < 60) return '${mins}m ago';
    final hrs = mins ~/ 60;
    return '${hrs}h ago';
  }

  static String initials(String? fullName) {
    if (fullName == null || fullName.trim().isEmpty) return 'SB';
    final parts = fullName.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return 'SB';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }
}
