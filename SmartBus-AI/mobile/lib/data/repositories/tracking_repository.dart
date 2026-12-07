import '../../core/network/api_client.dart';
import '../datasources/demo_mock_datasource.dart';
import '../models/bus_snapshot_model.dart';

class TrackingRepository {
  final ApiClient _api = ApiClient.instance;

  Future<({List<BusSnapshotModel> buses, bool simRunning})> fetchBuses({
    int? routeId,
    String? status,
    String? search,
    bool demoMode = false,
  }) async {
    if (demoMode) {
      return (buses: DemoMockDatasource.busSnapshots, simRunning: true);
    }
    final resp = await _api.getJson('/api/tracking/buses', query: {
      'route_id': ?routeId,
      if (status != null && status.isNotEmpty) 'status': status,
      if (search != null && search.isNotEmpty) 'search': search,
    });
    final list = (resp['buses'] as List?)
            ?.map((e) => BusSnapshotModel.fromJson((e as Map).cast<String, dynamic>()))
            .toList() ??
        const <BusSnapshotModel>[];
    return (buses: list, simRunning: resp['sim_running'] as bool? ?? false);
  }

  Future<BusSnapshotModel> fetchBusDetail(int busId, {bool demoMode = false}) async {
    if (demoMode) {
      return DemoMockDatasource.busSnapshots.firstWhere(
        (b) => b.busId == busId,
        orElse: () => DemoMockDatasource.busSnapshots.first,
      );
    }
    final resp = await _api.getJson('/api/tracking/buses/$busId');
    return BusSnapshotModel.fromJson((resp['bus'] as Map).cast<String, dynamic>());
  }

  Future<EtaPredictionModel> predictEta(int busId, {bool demoMode = false}) async {
    if (demoMode) {
      return DemoMockDatasource.busSnapshots.first.etaPrediction!;
    }
    final resp = await _api.getJson('/api/ai/predict', query: {'bus_id': busId});
    return EtaPredictionModel.fromJson((resp['prediction'] as Map).cast<String, dynamic>());
  }

  Future<Map<String, dynamic>> toggleSimulation({String? action}) {
    return _api.postJson('/api/simulation/toggle', body: {'action': ?action});
  }

  Future<Map<String, dynamic>> stepSimulation() {
    return _api.postJson('/api/simulation/step');
  }

  Future<Map<String, dynamic>> triggerSos({
    String alertType = 'sos',
    required String message,
    int? busId,
    int? tripId,
    double? latitude,
    double? longitude,
    bool demoMode = false,
  }) async {
    if (demoMode) {
      return {'message': '[DEMO] Emergency SOS logged locally.'};
    }
    return _api.postJson('/api/emergency/sos', body: {
      'alert_type': alertType,
      'message': message,
      'bus_id': ?busId,
      'trip_id': ?tripId,
      'latitude': ?latitude,
      'longitude': ?longitude,
    });
  }
}
