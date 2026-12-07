import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import '../../core/network/socket_service.dart';
import '../../data/models/bus_snapshot_model.dart';
import '../../data/repositories/driver_repository.dart';
import '../../data/repositories/tracking_repository.dart';

class DriverProvider extends ChangeNotifier {
  final DriverRepository _repo = DriverRepository();
  final TrackingRepository _trackingRepo = TrackingRepository();

  DriverDashboardData? _data;
  BusSnapshotModel? _liveSnapshot;
  bool _isLoading = false;
  bool _isActionBusy = false;
  bool _isGpsStreaming = false;
  String? _gpsPermissionNote;
  String? _error;
  StreamSubscription<Position>? _posSub;

  DriverDashboardData? get data => _data;
  BusSnapshotModel? get liveSnapshot => _liveSnapshot ?? _data?.snapshot;
  bool get isLoading => _isLoading;
  bool get isActionBusy => _isActionBusy;
  bool get isGpsStreaming => _isGpsStreaming;
  String? get gpsPermissionNote => _gpsPermissionNote;
  String? get error => _error;

  Future<void> loadDashboard({bool demoMode = false}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _data = await _repo.fetchDashboard(demoMode: demoMode);
      _liveSnapshot = _data?.snapshot;
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<Position?> _tryAcquirePosition() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _gpsPermissionNote = 'Device location services are disabled.';
        return null;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        _gpsPermissionNote = 'Location permission denied. Enable GPS permission or use DEMO GPS mode.';
        return null;
      }
      _gpsPermissionNote = null;
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 6)),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> startGpsStreaming({bool demoMode = false}) async {
    if (demoMode) {
      _isGpsStreaming = true;
      notifyListeners();
      return;
    }
    if (kIsWeb || defaultTargetPlatform == TargetPlatform.windows) {
      _gpsPermissionNote = 'Desktop host detected — use DEMO GPS Simulation step or physical Android GPS.';
      notifyListeners();
      return;
    }
    final pos = await _tryAcquirePosition();
    if (pos == null) {
      notifyListeners();
      return;
    }
    await _posSub?.cancel();
    _isGpsStreaming = true;
    notifyListeners();

    _posSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 10),
    ).listen((p) async {
      final speedKmh = (p.speed * 3.6).clamp(0.0, 140.0);
      if (SocketService.instance.isConnected) {
        SocketService.instance.emitDriverGps(
          latitude: p.latitude,
          longitude: p.longitude,
          speedKmh: speedKmh,
          heading: p.heading,
          accuracyM: p.accuracy,
        );
      }
      try {
        _liveSnapshot = await _repo.sendGps(
          latitude: p.latitude,
          longitude: p.longitude,
          speedKmh: speedKmh,
          heading: p.heading,
          accuracyM: p.accuracy,
        );
        notifyListeners();
      } catch (_) {}
    });
  }

  Future<void> stopGpsStreaming() async {
    await _posSub?.cancel();
    _posSub = null;
    _isGpsStreaming = false;
    notifyListeners();
  }

  Future<String> startTrip({bool demoMode = false}) async {
    if (demoMode) {
      _isGpsStreaming = true;
      notifyListeners();
      return '[DEMO] Trip started.';
    }
    _isActionBusy = true;
    notifyListeners();
    try {
      final pos = await _tryAcquirePosition();
      final res = await _repo.startTrip(latitude: pos?.latitude, longitude: pos?.longitude);
      await loadDashboard(demoMode: false);
      await startGpsStreaming(demoMode: false);
      return res['message']?.toString() ?? 'Trip started.';
    } finally {
      _isActionBusy = false;
      notifyListeners();
    }
  }

  Future<String> pauseTrip({bool demoMode = false}) async {
    if (demoMode) return '[DEMO] Trip paused.';
    _isActionBusy = true;
    notifyListeners();
    try {
      final res = await _repo.pauseTrip();
      await stopGpsStreaming();
      await loadDashboard(demoMode: false);
      return res['message']?.toString() ?? 'Trip paused.';
    } finally {
      _isActionBusy = false;
      notifyListeners();
    }
  }

  Future<String> resumeTrip({bool demoMode = false}) async {
    if (demoMode) return '[DEMO] Trip resumed.';
    _isActionBusy = true;
    notifyListeners();
    try {
      final res = await _repo.resumeTrip();
      await loadDashboard(demoMode: false);
      await startGpsStreaming(demoMode: false);
      return res['message']?.toString() ?? 'Trip resumed.';
    } finally {
      _isActionBusy = false;
      notifyListeners();
    }
  }

  Future<String> endTrip({bool demoMode = false}) async {
    if (demoMode) {
      await stopGpsStreaming();
      return '[DEMO] Trip completed.';
    }
    _isActionBusy = true;
    notifyListeners();
    try {
      final pos = await _tryAcquirePosition();
      final res = await _repo.endTrip(latitude: pos?.latitude, longitude: pos?.longitude);
      await stopGpsStreaming();
      await loadDashboard(demoMode: false);
      return res['message']?.toString() ?? 'Trip completed.';
    } finally {
      _isActionBusy = false;
      notifyListeners();
    }
  }

  Future<String> stepDemoGps({bool demoMode = false}) async {
    if (demoMode) return '[DEMO] Simulated GPS coordinate stepped.';
    _liveSnapshot = await _repo.stepDemoGps();
    await loadDashboard(demoMode: false);
    return 'Simulated GPS step transmitted (DEMO SIMULATION MODE).';
  }

  Future<Map<String, dynamic>> verifyQr(String payload, {String status = 'boarded', bool demoMode = false}) async {
    if (demoMode) {
      return {'message': '[DEMO] Verified $status for $payload'};
    }
    final res = await _repo.verifyQrBoarding(qrPayload: payload, boardingStatus: status);
    await loadDashboard(demoMode: false);
    return res;
  }

  Future<String> triggerSos({bool demoMode = false}) async {
    final pos = await _tryAcquirePosition();
    final res = await _trackingRepo.triggerSos(
      message: 'Driver Emergency SOS triggered from Driver Cockpit.',
      busId: _data?.bus?.id,
      tripId: _data?.activeTrip?.id,
      latitude: pos?.latitude ?? _liveSnapshot?.latestGps?.latitude,
      longitude: pos?.longitude ?? _liveSnapshot?.latestGps?.longitude,
      demoMode: demoMode,
    );
    return res['message']?.toString() ?? 'Emergency SOS sent!';
  }

  @override
  void dispose() {
    _posSub?.cancel();
    super.dispose();
  }
}
