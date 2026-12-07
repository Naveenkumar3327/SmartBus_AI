import '../../core/network/api_client.dart';
import '../datasources/demo_mock_datasource.dart';
import '../models/bus_snapshot_model.dart';
import '../models/fleet_models.dart';
import '../models/trip_models.dart';

class DriverDashboardData {
  const DriverDashboardData({
    this.driver,
    this.bus,
    this.route,
    this.activeTrip,
    this.snapshot,
    this.dailySummary = const {},
    this.tripHistory = const [],
    this.assignedStudents = const [],
  });

  final DriverModel? driver;
  final BusModel? bus;
  final RouteModel? route;
  final TripModel? activeTrip;
  final BusSnapshotModel? snapshot;
  final Map<String, dynamic> dailySummary;
  final List<TripModel> tripHistory;
  final List<Map<String, dynamic>> assignedStudents;
}

class DriverRepository {
  final ApiClient _api = ApiClient.instance;

  Future<DriverDashboardData> fetchDashboard({bool demoMode = false}) async {
    if (demoMode) {
      final ctx = DemoMockDatasource.studentContext();
      return DriverDashboardData(
        driver: const DriverModel(id: 1, userId: 2, fullName: 'Marcus Sterling', licenseNumber: 'KA01-DL-984210', experienceYears: 8, availabilityStatus: 'on_trip', assignedBusId: 1, assignedBusNumber: 'BUS-101', assignedRouteName: 'North Tech Corridor'),
        bus: ctx.bus,
        route: ctx.route,
        activeTrip: ctx.tripHistory.first,
        snapshot: ctx.snapshot,
        dailySummary: {'trips_today': 2, 'completed_today': 1, 'distance_today_km': 18.8, 'boarded_count': 28, 'capacity': 42},
        tripHistory: ctx.tripHistory,
        assignedStudents: const [
          {'id': 1, 'student_code': 'STU-1001', 'full_name': 'Aarav Sharma', 'class_grade': 'Sem 6', 'pickup_label': 'MG Road Metro', 'qr_token': 'DEMO-QR-STU-1001', 'boarded': true, 'alighted': false},
          {'id': 2, 'student_code': 'STU-1002', 'full_name': 'Diya Menon', 'class_grade': 'Sem 4', 'pickup_label': 'Domlur Flyover', 'qr_token': 'DEMO-QR-STU-1002', 'boarded': false, 'alighted': false},
        ],
      );
    }

    final resp = await _api.getJson('/driver/api/dashboard');
    return DriverDashboardData(
      driver: resp['driver'] is Map ? DriverModel.fromJson((resp['driver'] as Map).cast<String, dynamic>()) : null,
      bus: resp['bus'] is Map ? BusModel.fromJson((resp['bus'] as Map).cast<String, dynamic>()) : null,
      route: resp['route'] is Map ? RouteModel.fromJson((resp['route'] as Map).cast<String, dynamic>()) : null,
      activeTrip: resp['active_trip'] is Map ? TripModel.fromJson((resp['active_trip'] as Map).cast<String, dynamic>()) : null,
      snapshot: resp['snapshot'] is Map ? BusSnapshotModel.fromJson((resp['snapshot'] as Map).cast<String, dynamic>()) : null,
      dailySummary: (resp['daily_summary'] as Map?)?.cast<String, dynamic>() ?? {},
      tripHistory: (resp['trip_history'] as List?)?.map((e) => TripModel.fromJson((e as Map).cast<String, dynamic>())).toList() ?? [],
      assignedStudents: (resp['assigned_students'] as List?)?.map((e) => (e as Map).cast<String, dynamic>()).toList() ?? [],
    );
  }

  Future<Map<String, dynamic>> startTrip({double? latitude, double? longitude, String tripType = 'morning_pickup'}) {
    return _api.postJson('/driver/api/trip/start', body: {
      'trip_type': tripType,
      'latitude': ?latitude,
      'longitude': ?longitude,
    });
  }

  Future<Map<String, dynamic>> pauseTrip() => _api.postJson('/driver/api/trip/pause');

  Future<Map<String, dynamic>> resumeTrip() => _api.postJson('/driver/api/trip/resume');

  Future<Map<String, dynamic>> endTrip({double? latitude, double? longitude}) {
    return _api.postJson('/driver/api/trip/end', body: {
      'latitude': ?latitude,
      'longitude': ?longitude,
    });
  }

  Future<BusSnapshotModel> sendGps({
    required double latitude,
    required double longitude,
    double speedKmh = 0.0,
    double heading = 0.0,
    double? accuracyM,
  }) async {
    final resp = await _api.postJson('/driver/api/gps', body: {
      'latitude': latitude,
      'longitude': longitude,
      'speed_kmh': speedKmh,
      'heading': heading,
      'accuracy_m': ?accuracyM,
    });
    return BusSnapshotModel.fromJson((resp['snapshot'] as Map).cast<String, dynamic>());
  }

  Future<BusSnapshotModel> stepDemoGps() async {
    final resp = await _api.postJson('/driver/api/demo-gps');
    return BusSnapshotModel.fromJson((resp['snapshot'] as Map).cast<String, dynamic>());
  }

  Future<Map<String, dynamic>> verifyQrBoarding({
    required String qrPayload,
    String boardingStatus = 'boarded',
    double? latitude,
    double? longitude,
  }) {
    return _api.postJson('/driver/api/boarding/verify', body: {
      'qr_payload': qrPayload.trim(),
      'boarding_status': boardingStatus,
      'latitude': ?latitude,
      'longitude': ?longitude,
    });
  }
}
