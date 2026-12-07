import 'bus_snapshot_model.dart';
import 'notification_model.dart';
import 'trip_models.dart';

class AdminStatsModel {
  const AdminStatsModel({
    this.totalBuses = 0,
    this.activeBuses = 0,
    this.idleBuses = 0,
    this.maintenanceBuses = 0,
    this.totalDrivers = 0,
    this.totalStudents = 0,
    this.totalParents = 0,
    this.totalRoutes = 0,
    this.studentsTravelling = 0,
    this.activeTrips = 0,
    this.delayedBuses = 0,
    this.completedTrips = 0,
    this.todayTrips = 0,
    this.emergencyAlerts = 0,
  });

  final int totalBuses;
  final int activeBuses;
  final int idleBuses;
  final int maintenanceBuses;
  final int totalDrivers;
  final int totalStudents;
  final int totalParents;
  final int totalRoutes;
  final int studentsTravelling;
  final int activeTrips;
  final int delayedBuses;
  final int completedTrips;
  final int todayTrips;
  final int emergencyAlerts;

  factory AdminStatsModel.fromJson(Map<String, dynamic> json) => AdminStatsModel(
        totalBuses: (json['total_buses'] as num?)?.toInt() ?? 0,
        activeBuses: (json['active_buses'] as num?)?.toInt() ?? 0,
        idleBuses: (json['idle_buses'] as num?)?.toInt() ?? 0,
        maintenanceBuses: (json['maintenance_buses'] as num?)?.toInt() ?? 0,
        totalDrivers: (json['total_drivers'] as num?)?.toInt() ?? 0,
        totalStudents: (json['total_students'] as num?)?.toInt() ?? 0,
        totalParents: (json['total_parents'] as num?)?.toInt() ?? 0,
        totalRoutes: (json['total_routes'] as num?)?.toInt() ?? 0,
        studentsTravelling: (json['students_travelling'] as num?)?.toInt() ?? 0,
        activeTrips: (json['active_trips'] as num?)?.toInt() ?? 0,
        delayedBuses: (json['delayed_buses'] as num?)?.toInt() ?? 0,
        completedTrips: (json['completed_trips'] as num?)?.toInt() ?? 0,
        todayTrips: (json['today_trips'] as num?)?.toInt() ?? 0,
        emergencyAlerts: (json['emergency_alerts'] as num?)?.toInt() ?? 0,
      );
}

class AdminOverviewModel {
  const AdminOverviewModel({
    required this.stats,
    this.weeklyLabels = const [],
    this.weeklyOnTime = const [],
    this.weeklyDelayed = const [],
    this.gpsSummary = const {},
    this.routePerf = const [],
    this.busSnapshots = const [],
    this.recentTrips = const [],
    this.openAlerts = const [],
  });

  final AdminStatsModel stats;
  final List<String> weeklyLabels;
  final List<int> weeklyOnTime;
  final List<int> weeklyDelayed;
  final Map<String, int> gpsSummary;
  final List<Map<String, dynamic>> routePerf;
  final List<BusSnapshotModel> busSnapshots;
  final List<TripModel> recentTrips;
  final List<EmergencyAlertModel> openAlerts;

  factory AdminOverviewModel.fromJson(Map<String, dynamic> json) {
    final wc = (json['weekly_chart'] as Map?)?.cast<String, dynamic>() ?? {};
    final gpsRaw = (json['gps_summary'] as Map?)?.cast<String, dynamic>() ?? {};
    return AdminOverviewModel(
      stats: AdminStatsModel.fromJson((json['stats'] as Map?)?.cast<String, dynamic>() ?? {}),
      weeklyLabels: (wc['labels'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      weeklyOnTime: (wc['on_time'] as List?)?.map((e) => (e as num).toInt()).toList() ?? const [],
      weeklyDelayed: (wc['delayed'] as List?)?.map((e) => (e as num).toInt()).toList() ?? const [],
      gpsSummary: gpsRaw.map((k, v) => MapEntry(k, (v as num?)?.toInt() ?? 0)),
      routePerf: (json['route_perf'] as List?)?.map((e) => (e as Map).cast<String, dynamic>()).toList() ?? const [],
      busSnapshots: (json['bus_snapshots'] as List?)
              ?.map((e) => BusSnapshotModel.fromJson((e as Map).cast<String, dynamic>()))
              .toList() ??
          const [],
      recentTrips: (json['recent_trips'] as List?)
              ?.map((e) => TripModel.fromJson((e as Map).cast<String, dynamic>()))
              .toList() ??
          const [],
      openAlerts: (json['open_alerts'] as List?)
              ?.map((e) => EmergencyAlertModel.fromJson((e as Map).cast<String, dynamic>()))
              .toList() ??
          const [],
    );
  }
}
