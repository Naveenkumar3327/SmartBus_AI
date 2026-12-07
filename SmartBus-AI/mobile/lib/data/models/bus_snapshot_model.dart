class GpsPointModel {
  const GpsPointModel({
    required this.latitude,
    required this.longitude,
    this.speedKmh = 0.0,
    this.heading = 0.0,
    this.accuracyM,
    this.isSimulated = false,
    this.isDeviation = false,
    this.deviationDistanceM = 0.0,
    this.recordedAt,
  });

  final double latitude;
  final double longitude;
  final double speedKmh;
  final double heading;
  final double? accuracyM;
  final bool isSimulated;
  final bool isDeviation;
  final double deviationDistanceM;
  final String? recordedAt;

  factory GpsPointModel.fromJson(Map<String, dynamic> json) {
    return GpsPointModel(
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
      speedKmh: (json['speed_kmh'] as num?)?.toDouble() ?? 0.0,
      heading: (json['heading'] as num?)?.toDouble() ?? 0.0,
      accuracyM: (json['accuracy_m'] as num?)?.toDouble(),
      isSimulated: json['is_simulated'] as bool? ?? false,
      isDeviation: json['is_deviation'] as bool? ?? false,
      deviationDistanceM: (json['deviation_distance_m'] as num?)?.toDouble() ?? 0.0,
      recordedAt: json['recorded_at']?.toString(),
    );
  }
}

class RouteStopModel {
  const RouteStopModel({
    required this.id,
    required this.stopName,
    required this.stopOrder,
    required this.latitude,
    required this.longitude,
    this.scheduledArrivalOffsetMin = 0,
    this.geofenceRadiusM = 150.0,
    this.stopType = 'both',
  });

  final int id;
  final String stopName;
  final int stopOrder;
  final double latitude;
  final double longitude;
  final int scheduledArrivalOffsetMin;
  final double geofenceRadiusM;
  final String stopType;

  factory RouteStopModel.fromJson(Map<String, dynamic> json) {
    return RouteStopModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      stopName: json['stop_name']?.toString() ?? 'Stop',
      stopOrder: (json['stop_order'] as num?)?.toInt() ?? 1,
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
      scheduledArrivalOffsetMin: (json['scheduled_arrival_offset_min'] as num?)?.toInt() ?? 0,
      geofenceRadiusM: (json['geofence_radius_m'] as num?)?.toDouble() ?? 150.0,
      stopType: json['stop_type']?.toString() ?? 'both',
    );
  }
}

class EtaPredictionModel {
  const EtaPredictionModel({
    required this.predictedEtaMinutes,
    required this.delayProbability,
    required this.isDelayedPredicted,
    required this.methodUsed,
    this.modelTrained = false,
    this.confidenceScore = 0.0,
    this.remainingDistanceKm = 0.0,
  });

  final double predictedEtaMinutes;
  final double delayProbability;
  final bool isDelayedPredicted;
  final String methodUsed;
  final bool modelTrained;
  final double confidenceScore;
  final double remainingDistanceKm;

  factory EtaPredictionModel.fromJson(Map<String, dynamic> json) {
    return EtaPredictionModel(
      predictedEtaMinutes: (json['predicted_eta_minutes'] as num?)?.toDouble() ?? 0.0,
      delayProbability: (json['delay_probability'] as num?)?.toDouble() ?? 0.0,
      isDelayedPredicted: json['is_delayed_predicted'] as bool? ?? false,
      methodUsed: json['method_used']?.toString() ?? 'baseline_haversine',
      modelTrained: json['model_trained'] as bool? ?? false,
      confidenceScore: (json['confidence_score'] as num?)?.toDouble() ?? 0.0,
      remainingDistanceKm: (json['remaining_distance_km'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class LatLngPoint {
  const LatLngPoint({required this.lat, required this.lng});
  final double lat;
  final double lng;

  factory LatLngPoint.fromJson(Map<String, dynamic> json) {
    return LatLngPoint(
      lat: (json['lat'] as num?)?.toDouble() ?? 0.0,
      lng: (json['lng'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class BusSnapshotModel {
  const BusSnapshotModel({
    required this.busId,
    required this.busNumber,
    required this.registrationNumber,
    required this.model,
    required this.capacity,
    required this.assignedStudentsCount,
    required this.boardedCount,
    required this.occupancyPct,
    required this.busStatus,
    required this.driverName,
    required this.routeName,
    required this.tripStatus,
    required this.gpsStatus,
    this.driverId,
    this.driverPhone,
    this.routeId,
    this.routeCode,
    this.routeStops = const [],
    this.polylinePoints = const [],
    this.activeTripId,
    this.activeTripCode,
    this.delayMinutes = 0,
    this.isLiveGps = false,
    this.isSimulated = false,
    this.isDeviation = false,
    this.deviationDistanceM = 0.0,
    this.gpsAgeSeconds,
    this.latestGps,
    this.nextStop,
    this.etaPrediction,
  });

  final int busId;
  final String busNumber;
  final String registrationNumber;
  final String model;
  final int capacity;
  final int assignedStudentsCount;
  final int boardedCount;
  final double occupancyPct;
  final String busStatus;
  final int? driverId;
  final String driverName;
  final String? driverPhone;
  final int? routeId;
  final String routeName;
  final String? routeCode;
  final List<RouteStopModel> routeStops;
  final List<LatLngPoint> polylinePoints;
  final int? activeTripId;
  final String? activeTripCode;
  final String tripStatus;
  final int delayMinutes;
  final String gpsStatus;
  final bool isLiveGps;
  final bool isSimulated;
  final bool isDeviation;
  final double deviationDistanceM;
  final int? gpsAgeSeconds;
  final GpsPointModel? latestGps;
  final RouteStopModel? nextStop;
  final EtaPredictionModel? etaPrediction;

  factory BusSnapshotModel.fromJson(Map<String, dynamic> json) {
    return BusSnapshotModel(
      busId: (json['bus_id'] as num?)?.toInt() ?? 0,
      busNumber: json['bus_number']?.toString() ?? 'BUS',
      registrationNumber: json['registration_number']?.toString() ?? '',
      model: json['model']?.toString() ?? '',
      capacity: (json['capacity'] as num?)?.toInt() ?? 40,
      assignedStudentsCount: (json['assigned_students_count'] as num?)?.toInt() ?? 0,
      boardedCount: (json['boarded_count'] as num?)?.toInt() ?? 0,
      occupancyPct: (json['occupancy_pct'] as num?)?.toDouble() ?? 0.0,
      busStatus: json['bus_status']?.toString() ?? 'idle',
      driverId: (json['driver_id'] as num?)?.toInt(),
      driverName: json['driver_name']?.toString() ?? 'Unassigned',
      driverPhone: json['driver_phone']?.toString(),
      routeId: (json['route_id'] as num?)?.toInt(),
      routeName: json['route_name']?.toString() ?? 'Unassigned',
      routeCode: json['route_code']?.toString(),
      routeStops: (json['route_stops'] as List?)
              ?.map((e) => RouteStopModel.fromJson((e as Map).cast<String, dynamic>()))
              .toList() ??
          const [],
      polylinePoints: (json['polyline_points'] as List?)
              ?.map((e) => LatLngPoint.fromJson((e as Map).cast<String, dynamic>()))
              .toList() ??
          const [],
      activeTripId: (json['active_trip_id'] as num?)?.toInt(),
      activeTripCode: json['active_trip_code']?.toString(),
      tripStatus: json['trip_status']?.toString() ?? 'idle',
      delayMinutes: (json['delay_minutes'] as num?)?.toInt() ?? 0,
      gpsStatus: json['gps_status']?.toString() ?? 'offline',
      isLiveGps: json['is_live_gps'] as bool? ?? false,
      isSimulated: json['is_simulated'] as bool? ?? false,
      isDeviation: json['is_deviation'] as bool? ?? false,
      deviationDistanceM: (json['deviation_distance_m'] as num?)?.toDouble() ?? 0.0,
      gpsAgeSeconds: (json['gps_age_seconds'] as num?)?.toInt(),
      latestGps: json['latest_gps'] is Map
          ? GpsPointModel.fromJson((json['latest_gps'] as Map).cast<String, dynamic>())
          : null,
      nextStop: json['next_stop'] is Map
          ? RouteStopModel.fromJson((json['next_stop'] as Map).cast<String, dynamic>())
          : null,
      etaPrediction: json['eta_prediction'] is Map
          ? EtaPredictionModel.fromJson((json['eta_prediction'] as Map).cast<String, dynamic>())
          : null,
    );
  }
}
