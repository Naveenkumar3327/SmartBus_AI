import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/network/socket_service.dart';
import '../../data/models/bus_snapshot_model.dart';
import '../../data/models/trip_models.dart';
import '../../data/repositories/portal_repository.dart';

class StudentProvider extends ChangeNotifier {
  final PortalRepository _repo = PortalRepository();
  StreamSubscription<BusSnapshotModel>? _busSub;

  StudentPortalContext? _context;
  BusSnapshotModel? _liveSnapshot;
  bool _isLoading = false;
  String? _error;

  StudentPortalContext? get contextData => _context;
  BusSnapshotModel? get liveSnapshot => _liveSnapshot ?? _context?.snapshot;
  bool get isLoading => _isLoading;
  String? get error => _error;

  void attachSocket() {
    _busSub?.cancel();
    _busSub = SocketService.instance.busLocationStream.listen((snap) {
      if (snap.busId == _context?.bus?.id) {
        _liveSnapshot = snap;
        notifyListeners();
      }
    });
  }

  Future<void> load({bool demoMode = false}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final res = await _repo.fetchStudentOverview(demoMode: demoMode);
      _context = res.activeContext;
      _liveSnapshot = res.activeContext?.snapshot;
      if (_context?.bus != null && !demoMode) {
        SocketService.instance.subscribeBus(_context!.bus!.id);
      }
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _busSub?.cancel();
    super.dispose();
  }
}
