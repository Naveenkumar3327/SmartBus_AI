import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/network/socket_service.dart';
import '../../data/models/bus_snapshot_model.dart';
import '../../data/repositories/tracking_repository.dart';

class TrackingProvider extends ChangeNotifier {
  final TrackingRepository _repo = TrackingRepository();
  StreamSubscription<BusSnapshotModel>? _busSub;
  Timer? _demoTicker;

  List<BusSnapshotModel> _buses = [];
  bool _simRunning = false;
  bool _isLoading = false;
  String? _error;
  int? _selectedBusId;

  List<BusSnapshotModel> get buses => _buses;
  bool get simRunning => _simRunning;
  bool get isLoading => _isLoading;
  String? get error => _error;
  int? get selectedBusId => _selectedBusId;

  BusSnapshotModel? get selectedBus {
    if (_buses.isEmpty) return null;
    if (_selectedBusId == null) return _buses.first;
    return _buses.firstWhere((b) => b.busId == _selectedBusId, orElse: () => _buses.first);
  }

  void selectBus(int busId) {
    _selectedBusId = busId;
    SocketService.instance.subscribeBus(busId);
    notifyListeners();
  }

  void attachSocket() {
    _busSub?.cancel();
    _busSub = SocketService.instance.busLocationStream.listen((snap) {
      final idx = _buses.indexWhere((b) => b.busId == snap.busId);
      if (idx >= 0) {
        final copy = List<BusSnapshotModel>.from(_buses);
        copy[idx] = snap;
        _buses = copy;
      } else {
        _buses = [..._buses, snap];
      }
      notifyListeners();
    });
  }

  Future<void> loadBuses({int? routeId, String? status, String? search, bool demoMode = false}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _repo.fetchBuses(
        routeId: routeId,
        status: status,
        search: search,
        demoMode: demoMode,
      );
      _buses = res.buses;
      _simRunning = res.simRunning;
      if (_buses.isNotEmpty && _selectedBusId == null) {
        _selectedBusId = _buses.first.busId;
      }
      if (demoMode) {
        _startLocalDemoTicker();
      } else {
        _demoTicker?.cancel();
      }
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void _startLocalDemoTicker() {
    _demoTicker?.cancel();
    _demoTicker = Timer.periodic(const Duration(seconds: 3), (_) {
      if (_buses.isEmpty) return;
      _buses = _buses.map((b) {
        final stops = b.routeStops;
        if (stops.length < 2 || b.latestGps == null) return b;
        final curLat = b.latestGps!.latitude;
        final curLng = b.latestGps!.longitude;
        final target = stops.last;
        final nextLat = curLat + (target.latitude - curLat) * 0.14;
        final nextLng = curLng + (target.longitude - curLng) * 0.14;
        final reset = (target.latitude - nextLat).abs() < 0.001 && (target.longitude - nextLng).abs() < 0.001;
        return BusSnapshotModel(
          busId: b.busId,
          busNumber: b.busNumber,
          registrationNumber: b.registrationNumber,
          model: b.model,
          capacity: b.capacity,
          assignedStudentsCount: b.assignedStudentsCount,
          boardedCount: b.boardedCount,
          occupancyPct: b.occupancyPct,
          busStatus: b.busStatus,
          driverId: b.driverId,
          driverName: b.driverName,
          driverPhone: b.driverPhone,
          routeId: b.routeId,
          routeName: b.routeName,
          routeCode: b.routeCode,
          routeStops: b.routeStops,
          polylinePoints: b.polylinePoints,
          activeTripId: b.activeTripId,
          activeTripCode: b.activeTripCode,
          tripStatus: b.tripStatus,
          delayMinutes: b.delayMinutes,
          gpsStatus: 'simulated',
          isSimulated: true,
          gpsAgeSeconds: 1,
          latestGps: GpsPointModel(
            latitude: reset ? stops.first.latitude : nextLat,
            longitude: reset ? stops.first.longitude : nextLng,
            speedKmh: b.latestGps!.speedKmh,
            heading: b.latestGps!.heading,
            isSimulated: true,
          ),
          nextStop: b.nextStop,
          etaPrediction: b.etaPrediction,
        );
      }).toList();
      notifyListeners();
    });
  }

  Future<void> toggleBackendSimulation({bool demoMode = false}) async {
    if (demoMode) {
      _simRunning = !_simRunning;
      if (_simRunning) {
        _startLocalDemoTicker();
      } else {
        _demoTicker?.cancel();
      }
      notifyListeners();
      return;
    }
    final res = await _repo.toggleSimulation();
    _simRunning = res['running'] as bool? ?? !_simRunning;
    await loadBuses(demoMode: demoMode);
  }

  Future<void> stepBackendSimulation({bool demoMode = false}) async {
    if (demoMode) return;
    await _repo.stepSimulation();
    await loadBuses(demoMode: demoMode);
  }

  @override
  void dispose() {
    _busSub?.cancel();
    _demoTicker?.cancel();
    super.dispose();
  }
}
