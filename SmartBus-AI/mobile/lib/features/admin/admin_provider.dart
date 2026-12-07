import 'package:flutter/material.dart';
import '../../data/models/admin_overview_model.dart';
import '../../data/models/fleet_models.dart';
import '../../data/models/notification_model.dart';
import '../../data/models/trip_models.dart';
import '../../data/repositories/admin_repository.dart';

class AdminProvider extends ChangeNotifier {
  final AdminRepository _repo = AdminRepository();

  AdminOverviewModel? _overview;
  List<BusModel> _buses = [];
  List<DriverModel> _drivers = [];
  List<StudentModel> _students = [];
  List<ParentModel> _parents = [];
  List<RouteModel> _routes = [];
  List<TripModel> _trips = [];
  List<BoardingRecordModel> _attendance = [];
  List<MaintenanceRecordModel> _maintenance = [];
  Map<String, dynamic> _maintenanceSummary = {};
  List<EmergencyAlertModel> _emergencies = [];
  Map<String, dynamic> _aiInsights = {};
  Map<String, dynamic> _settings = {};

  bool _isLoading = false;
  String? _error;

  AdminOverviewModel? get overview => _overview;
  List<BusModel> get buses => _buses;
  List<DriverModel> get drivers => _drivers;
  List<StudentModel> get students => _students;
  List<ParentModel> get parents => _parents;
  List<RouteModel> get routes => _routes;
  List<TripModel> get trips => _trips;
  List<BoardingRecordModel> get attendance => _attendance;
  List<MaintenanceRecordModel> get maintenance => _maintenance;
  Map<String, dynamic> get maintenanceSummary => _maintenanceSummary;
  List<EmergencyAlertModel> get emergencies => _emergencies;
  Map<String, dynamic> get aiInsights => _aiInsights;
  Map<String, dynamic> get settings => _settings;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadOverview({bool demoMode = false}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _overview = await _repo.fetchOverview(demoMode: demoMode);
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadAllManagement({bool demoMode = false}) async {
    try {
      final results = await Future.wait([
        _repo.fetchBuses(demoMode: demoMode),
        _repo.fetchDrivers(demoMode: demoMode),
        _repo.fetchStudents(demoMode: demoMode),
        _repo.fetchParents(demoMode: demoMode),
        _repo.fetchRoutes(demoMode: demoMode),
      ]);
      _buses = results[0] as List<BusModel>;
      _drivers = results[1] as List<DriverModel>;
      _students = results[2] as List<StudentModel>;
      _parents = results[3] as List<ParentModel>;
      _routes = results[4] as List<RouteModel>;
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    }
  }

  Future<void> loadTrips({bool demoMode = false}) async {
    _trips = await _repo.fetchTrips(demoMode: demoMode);
    notifyListeners();
  }

  Future<void> loadAttendance({bool demoMode = false}) async {
    _attendance = await _repo.fetchAttendance(demoMode: demoMode);
    notifyListeners();
  }

  Future<void> loadMaintenance({bool demoMode = false}) async {
    final res = await _repo.fetchMaintenance(demoMode: demoMode);
    _maintenance = res.items;
    _maintenanceSummary = res.summary;
    notifyListeners();
  }

  Future<void> loadEmergencies({bool demoMode = false}) async {
    _emergencies = await _repo.fetchEmergencies(demoMode: demoMode);
    notifyListeners();
  }

  Future<void> loadAiInsights({bool demoMode = false}) async {
    _aiInsights = await _repo.fetchAiInsights(demoMode: demoMode);
    notifyListeners();
  }

  Future<void> loadSettings({bool demoMode = false}) async {
    _settings = await _repo.fetchSettings(demoMode: demoMode);
    notifyListeners();
  }
}
