import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/network/socket_service.dart';
import '../../data/models/bus_snapshot_model.dart';
import '../../data/models/fleet_models.dart';
import '../../data/models/trip_models.dart';
import '../../data/repositories/portal_repository.dart';

class ParentProvider extends ChangeNotifier {
  final PortalRepository _repo = PortalRepository();
  StreamSubscription<BusSnapshotModel>? _busSub;

  ParentModel? _parent;
  List<StudentModel> _students = [];
  StudentPortalContext? _activeContext;
  BusSnapshotModel? _liveSnapshot;
  int? _selectedStudentId;
  bool _isLoading = false;
  String? _error;

  ParentModel? get parent => _parent;
  List<StudentModel> get students => _students;
  StudentPortalContext? get activeContext => _activeContext;
  BusSnapshotModel? get liveSnapshot => _liveSnapshot ?? _activeContext?.snapshot;
  int? get selectedStudentId => _selectedStudentId ?? _activeContext?.student.id;
  bool get isLoading => _isLoading;
  String? get error => _error;

  void attachSocket() {
    _busSub?.cancel();
    _busSub = SocketService.instance.busLocationStream.listen((snap) {
      if (snap.busId == _activeContext?.bus?.id) {
        _liveSnapshot = snap;
        notifyListeners();
      }
    });
  }

  Future<void> load({int? studentId, bool demoMode = false}) async {
    _isLoading = true;
    _error = null;
    if (studentId != null) _selectedStudentId = studentId;
    notifyListeners();
    try {
      final res = await _repo.fetchParentOverview(studentId: _selectedStudentId, demoMode: demoMode);
      _parent = res.parent;
      _students = res.students;
      _activeContext = res.activeContext;
      _liveSnapshot = res.activeContext?.snapshot;
      if (_activeContext?.bus != null && !demoMode) {
        SocketService.instance.subscribeBus(_activeContext!.bus!.id);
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
