import 'bus_snapshot_model.dart';
import 'fleet_models.dart';

class TripModel {
  const TripModel({
    required this.id,
    required this.tripCode,
    required this.busId,
    required this.driverId,
    required this.routeId,
    required this.status,
    this.busNumber,
    this.driverName,
    this.routeName,
    this.tripType = 'morning_pickup',
    this.isSimulated = false,
    this.startedAt,
    this.endedAt,
    this.delayMinutes = 0,
    this.distanceCoveredKm = 0.0,
  });

  final int id;
  final String tripCode;
  final int busId;
  final String? busNumber;
  final int driverId;
  final String? driverName;
  final int routeId;
  final String? routeName;
  final String tripType;
  final String status;
  final bool isSimulated;
  final String? startedAt;
  final String? endedAt;
  final int delayMinutes;
  final double distanceCoveredKm;

  factory TripModel.fromJson(Map<String, dynamic> json) => TripModel(
        id: (json['id'] as num?)?.toInt() ?? 0,
        tripCode: json['trip_code']?.toString() ?? '',
        busId: (json['bus_id'] as num?)?.toInt() ?? 0,
        busNumber: json['bus_number']?.toString(),
        driverId: (json['driver_id'] as num?)?.toInt() ?? 0,
        driverName: json['driver_name']?.toString(),
        routeId: (json['route_id'] as num?)?.toInt() ?? 0,
        routeName: json['route_name']?.toString(),
        tripType: json['trip_type']?.toString() ?? 'morning_pickup',
        status: json['status']?.toString() ?? 'scheduled',
        isSimulated: json['is_simulated'] as bool? ?? false,
        startedAt: json['started_at']?.toString(),
        endedAt: json['ended_at']?.toString(),
        delayMinutes: (json['delay_minutes'] as num?)?.toInt() ?? 0,
        distanceCoveredKm: (json['distance_covered_km'] as num?)?.toDouble() ?? 0.0,
      );
}

class BoardingRecordModel {
  const BoardingRecordModel({
    required this.id,
    required this.studentId,
    required this.tripId,
    required this.boardingStatus,
    this.studentCode,
    this.studentName,
    this.classGrade,
    this.busNumber,
    this.tripCode,
    this.boardedAt,
  });

  final int id;
  final int studentId;
  final String? studentCode;
  final String? studentName;
  final String? classGrade;
  final String? busNumber;
  final int tripId;
  final String? tripCode;
  final String boardingStatus;
  final String? boardedAt;

  factory BoardingRecordModel.fromJson(Map<String, dynamic> json) => BoardingRecordModel(
        id: (json['id'] as num?)?.toInt() ?? 0,
        studentId: (json['student_id'] as num?)?.toInt() ?? 0,
        studentCode: json['student_code']?.toString(),
        studentName: json['student_name']?.toString(),
        classGrade: json['class_grade']?.toString(),
        busNumber: json['bus_number']?.toString(),
        tripId: (json['trip_id'] as num?)?.toInt() ?? 0,
        tripCode: json['trip_code']?.toString(),
        boardingStatus: json['boarding_status']?.toString() ?? 'boarded',
        boardedAt: json['boarded_at']?.toString(),
      );
}

class StudentPortalContext {
  const StudentPortalContext({
    required this.student,
    this.qrImageBase64,
    this.bus,
    this.route,
    this.pickupStop,
    this.dropoffStop,
    this.snapshot,
    this.pickupEtaMinutes,
    this.totalBoarded = 0,
    this.totalAlighted = 0,
    this.attendanceRatePct = 0.0,
    this.currentStageLabel = 'Scheduled / Standby',
    this.tripTimeline = const [],
    this.tripHistory = const [],
    this.boardingHistory = const [],
  });

  final StudentModel student;
  final String? qrImageBase64;
  final BusModel? bus;
  final RouteModel? route;
  final RouteStopModel? pickupStop;
  final RouteStopModel? dropoffStop;
  final BusSnapshotModel? snapshot;
  final double? pickupEtaMinutes;
  final int totalBoarded;
  final int totalAlighted;
  final double attendanceRatePct;
  final String currentStageLabel;
  final List<Map<String, dynamic>> tripTimeline;
  final List<TripModel> tripHistory;
  final List<BoardingRecordModel> boardingHistory;

  factory StudentPortalContext.fromJson(Map<String, dynamic> json) {
    final att = (json['attendance_summary'] as Map?)?.cast<String, dynamic>() ?? {};
    return StudentPortalContext(
      student: StudentModel.fromJson((json['student'] as Map).cast<String, dynamic>()),
      qrImageBase64: json['qr_image']?.toString(),
      bus: json['bus'] is Map ? BusModel.fromJson((json['bus'] as Map).cast<String, dynamic>()) : null,
      route: json['route'] is Map ? RouteModel.fromJson((json['route'] as Map).cast<String, dynamic>()) : null,
      pickupStop: json['pickup_stop'] is Map
          ? RouteStopModel.fromJson((json['pickup_stop'] as Map).cast<String, dynamic>())
          : null,
      dropoffStop: json['dropoff_stop'] is Map
          ? RouteStopModel.fromJson((json['dropoff_stop'] as Map).cast<String, dynamic>())
          : null,
      snapshot: json['snapshot'] is Map
          ? BusSnapshotModel.fromJson((json['snapshot'] as Map).cast<String, dynamic>())
          : null,
      pickupEtaMinutes: (json['pickup_eta_minutes'] as num?)?.toDouble(),
      totalBoarded: (att['total_boarded'] as num?)?.toInt() ?? 0,
      totalAlighted: (att['total_alighted'] as num?)?.toInt() ?? 0,
      attendanceRatePct: (att['attendance_rate_pct'] as num?)?.toDouble() ?? 0.0,
      currentStageLabel: att['current_stage_label']?.toString() ?? 'Scheduled / Standby',
      tripTimeline: (json['trip_timeline'] as List?)
              ?.map((e) => (e as Map).cast<String, dynamic>())
              .toList() ??
          const [],
      tripHistory: (json['trip_history'] as List?)
              ?.map((e) => TripModel.fromJson((e as Map).cast<String, dynamic>()))
              .toList() ??
          const [],
      boardingHistory: (json['boarding_history'] as List?)
              ?.map((e) => BoardingRecordModel.fromJson((e as Map).cast<String, dynamic>()))
              .toList() ??
          const [],
    );
  }
}
