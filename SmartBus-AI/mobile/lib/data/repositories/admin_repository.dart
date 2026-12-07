import '../../core/network/api_client.dart';
import '../datasources/demo_mock_datasource.dart';
import '../models/admin_overview_model.dart';
import '../models/fleet_models.dart';
import '../models/notification_model.dart';
import '../models/trip_models.dart';

class AdminRepository {
  final ApiClient _api = ApiClient.instance;

  Future<AdminOverviewModel> fetchOverview({bool demoMode = false}) async {
    if (demoMode) return DemoMockDatasource.adminOverview();
    final resp = await _api.getJson('/admin/api/overview');
    return AdminOverviewModel.fromJson(resp);
  }

  Future<List<BusModel>> fetchBuses({String? search, String? status, bool demoMode = false}) async {
    if (demoMode) {
      return DemoMockDatasource.busSnapshots
          .map((s) => BusModel(
                id: s.busId,
                busNumber: s.busNumber,
                registrationNumber: s.registrationNumber,
                model: s.model,
                capacity: s.capacity,
                status: s.busStatus,
                driverId: s.driverId,
                driverName: s.driverName,
                routeId: s.routeId,
                routeName: s.routeName,
                assignedStudentsCount: s.assignedStudentsCount,
              ))
          .toList();
    }
    final resp = await _api.getJson('/admin/api/buses', query: {
      'per_page': 50,
      if (search != null && search.isNotEmpty) 'search': search,
      if (status != null && status.isNotEmpty) 'status': status,
    });
    return (resp['items'] as List?)?.map((e) => BusModel.fromJson((e as Map).cast<String, dynamic>())).toList() ?? [];
  }

  Future<BusModel> createBus(Map<String, dynamic> payload) async {
    final resp = await _api.postJson('/admin/api/buses', body: payload);
    return BusModel.fromJson((resp['bus'] as Map).cast<String, dynamic>());
  }

  Future<BusModel> updateBus(int busId, Map<String, dynamic> payload) async {
    final resp = await _api.putJson('/admin/api/buses/$busId', body: payload);
    return BusModel.fromJson((resp['bus'] as Map).cast<String, dynamic>());
  }

  Future<void> deleteBus(int busId) async {
    await _api.deleteJson('/admin/api/buses/$busId');
  }

  Future<List<DriverModel>> fetchDrivers({String? search, bool demoMode = false}) async {
    if (demoMode) {
      return const [
        DriverModel(id: 1, userId: 2, fullName: 'Marcus Sterling', email: 'driver1@smartbus.edu', phone: '+91-98450-20101', licenseNumber: 'KA01-DL-984210', experienceYears: 8, availabilityStatus: 'on_trip', assignedBusId: 1, assignedBusNumber: 'BUS-101', assignedRouteName: 'North Tech Corridor'),
        DriverModel(id: 2, userId: 3, fullName: 'Priya Nair', email: 'driver2@smartbus.edu', phone: '+91-98450-20102', licenseNumber: 'KA01-DL-984211', experienceYears: 6, availabilityStatus: 'on_trip', assignedBusId: 2, assignedBusNumber: 'BUS-102', assignedRouteName: 'East Express Loop'),
      ];
    }
    final resp = await _api.getJson('/admin/api/drivers', query: {if (search != null && search.isNotEmpty) 'search': search});
    return (resp['items'] as List?)?.map((e) => DriverModel.fromJson((e as Map).cast<String, dynamic>())).toList() ?? [];
  }

  Future<DriverModel> createDriver(Map<String, dynamic> payload) async {
    final resp = await _api.postJson('/admin/api/drivers', body: payload);
    return DriverModel.fromJson((resp['driver'] as Map).cast<String, dynamic>());
  }

  Future<void> deleteDriver(int driverId) async {
    await _api.deleteJson('/admin/api/drivers/$driverId');
  }

  Future<List<StudentModel>> fetchStudents({String? search, bool demoMode = false}) async {
    if (demoMode) return [DemoMockDatasource.studentContext().student];
    final resp = await _api.getJson('/admin/api/students', query: {if (search != null && search.isNotEmpty) 'search': search});
    return (resp['items'] as List?)?.map((e) => StudentModel.fromJson((e as Map).cast<String, dynamic>())).toList() ?? [];
  }

  Future<StudentModel> createStudent(Map<String, dynamic> payload) async {
    final resp = await _api.postJson('/admin/api/students', body: payload);
    return StudentModel.fromJson((resp['student'] as Map).cast<String, dynamic>());
  }

  Future<void> deleteStudent(int studentId) async {
    await _api.deleteJson('/admin/api/students/$studentId');
  }

  Future<List<ParentModel>> fetchParents({bool demoMode = false}) async {
    if (demoMode) {
      return const [
        ParentModel(id: 1, userId: 10, fullName: 'Ananya Sharma', email: 'parent1@smartbus.edu', phone: '+91-98450-30101', address: 'Indiranagar, Bengaluru', students: [{'id': 1, 'student_code': 'STU-1001', 'full_name': 'Aarav Sharma', 'class_grade': 'Sem 6'}]),
      ];
    }
    final resp = await _api.getJson('/admin/api/parents');
    return (resp['items'] as List?)?.map((e) => ParentModel.fromJson((e as Map).cast<String, dynamic>())).toList() ?? [];
  }

  Future<ParentModel> createParent(Map<String, dynamic> payload) async {
    final resp = await _api.postJson('/admin/api/parents', body: payload);
    return ParentModel.fromJson((resp['parent'] as Map).cast<String, dynamic>());
  }

  Future<void> deleteParent(int parentId) async {
    await _api.deleteJson('/admin/api/parents/$parentId');
  }

  Future<List<RouteModel>> fetchRoutes({bool demoMode = false}) async {
    if (demoMode) return [DemoMockDatasource.studentContext().route!];
    final resp = await _api.getJson('/admin/api/routes');
    return (resp['items'] as List?)?.map((e) => RouteModel.fromJson((e as Map).cast<String, dynamic>())).toList() ?? [];
  }

  Future<RouteModel> createRoute(Map<String, dynamic> payload) async {
    final resp = await _api.postJson('/admin/api/routes', body: payload);
    return RouteModel.fromJson((resp['route'] as Map).cast<String, dynamic>());
  }

  Future<void> deleteRoute(int routeId) async {
    await _api.deleteJson('/admin/api/routes/$routeId');
  }

  Future<List<TripModel>> fetchTrips({String? status, bool demoMode = false}) async {
    if (demoMode) return DemoMockDatasource.adminOverview().recentTrips;
    final resp = await _api.getJson('/admin/api/trips', query: {if (status != null && status.isNotEmpty) 'status': status});
    return (resp['items'] as List?)?.map((e) => TripModel.fromJson((e as Map).cast<String, dynamic>())).toList() ?? [];
  }

  Future<TripModel> updateTripStatus(int tripId, String status) async {
    final resp = await _api.postJson('/admin/api/trips/$tripId/status', body: {'status': status});
    return TripModel.fromJson((resp['trip'] as Map).cast<String, dynamic>());
  }

  Future<List<BoardingRecordModel>> fetchAttendance({int? busId, String? status, bool demoMode = false}) async {
    if (demoMode) return DemoMockDatasource.studentContext().boardingHistory;
    final resp = await _api.getJson('/admin/api/attendance', query: {
      'bus_id': ?busId,
      if (status != null && status.isNotEmpty) 'status': status,
    });
    return (resp['items'] as List?)?.map((e) => BoardingRecordModel.fromJson((e as Map).cast<String, dynamic>())).toList() ?? [];
  }

  Future<({List<MaintenanceRecordModel> items, Map<String, dynamic> summary})> fetchMaintenance({bool demoMode = false}) async {
    if (demoMode) {
      return (
        items: const [
          MaintenanceRecordModel(id: 1, busId: 1, busNumber: 'BUS-101', serviceType: 'EV Battery & Brake Inspection', serviceDate: '2026-11-20', nextDueDate: '2027-02-20', cost: 4500, vendor: 'Tata FleetCare', status: 'completed'),
        ],
        summary: {'total_records': 1, 'in_progress': 0, 'upcoming': 1, 'overdue': 0, 'total_cost': 4500.0},
      );
    }
    final resp = await _api.getJson('/admin/api/maintenance');
    final items = (resp['items'] as List?)?.map((e) => MaintenanceRecordModel.fromJson((e as Map).cast<String, dynamic>())).toList() ?? [];
    return (items: items, summary: (resp['summary'] as Map?)?.cast<String, dynamic>() ?? {});
  }

  Future<MaintenanceRecordModel> addMaintenance(Map<String, dynamic> payload) async {
    final resp = await _api.postJson('/admin/api/maintenance', body: payload);
    return MaintenanceRecordModel.fromJson((resp['record'] as Map).cast<String, dynamic>());
  }

  Future<List<EmergencyAlertModel>> fetchEmergencies({bool demoMode = false}) async {
    if (demoMode) return DemoMockDatasource.adminOverview().openAlerts;
    final resp = await _api.getJson('/admin/api/emergencies');
    return (resp['items'] as List?)?.map((e) => EmergencyAlertModel.fromJson((e as Map).cast<String, dynamic>())).toList() ?? [];
  }

  Future<void> resolveEmergency(int alertId, {String status = 'resolved'}) async {
    await _api.postJson('/admin/api/emergencies/$alertId/resolve', body: {'status': status});
  }

  Future<Map<String, dynamic>> fetchAiInsights({bool demoMode = false}) async {
    if (demoMode) {
      return {
        'model_meta': {'is_trained': true, 'model_version': 'rf-demo-v1', 'mae_minutes': 1.8},
        'sample_count': 48,
        'live_predictions': [
          {'bus_number': 'BUS-101', 'route_name': 'North Tech Corridor', 'predicted_eta_minutes': 11.4, 'delay_probability': 0.14, 'is_delayed_predicted': false, 'is_deviation': false},
        ],
        'route_trends': DemoMockDatasource.adminOverview().routePerf,
      };
    }
    return _api.getJson('/admin/api/ai/insights');
  }

  Future<Map<String, dynamic>> trainAiModel() => _api.postJson('/admin/api/ai/train');

  Future<Map<String, dynamic>> broadcastNotification({required String title, required String message, int? busId, String severity = 'warning'}) {
    return _api.postJson('/admin/api/notifications/broadcast', body: {
      'title': title,
      'message': message,
      'bus_id': ?busId,
      'severity': severity,
    });
  }

  Future<Map<String, dynamic>> fetchSettings({bool demoMode = false}) async {
    if (demoMode) {
      return {
        'config_info': {
          'has_maps_key': false,
          'gps_stale_seconds': 120,
          'deviation_meters': 350,
          'geofence_meters': 150,
          'db_dialect': 'demo_offline',
        }
      };
    }
    return _api.getJson('/admin/api/settings');
  }
}
