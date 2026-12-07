import '../models/admin_overview_model.dart';
import '../models/bus_snapshot_model.dart';
import '../models/fleet_models.dart';
import '../models/notification_model.dart';
import '../models/trip_models.dart';
import '../models/user_model.dart';

/// Development-only fallback datasource for offline college demonstrations
/// when the Flask + MySQL backend is not running or unreachable.
/// Clearly labeled as DEMO DATA and switchable off anytime.
class DemoMockDatasource {
  DemoMockDatasource._();

  static UserModel userForRole(String identifier) {
    final lower = identifier.toLowerCase();
    if (lower.contains('admin')) {
      return const UserModel(
        id: 1,
        email: 'admin@smartbus.edu',
        username: 'admin',
        fullName: 'Dr. Elena Vance',
        phone: '+91-98450-10000',
        role: 'admin',
      );
    }
    if (lower.contains('driver')) {
      return const UserModel(
        id: 2,
        email: 'driver1@smartbus.edu',
        username: 'driver1',
        fullName: 'Marcus Sterling',
        phone: '+91-98450-20101',
        role: 'driver',
      );
    }
    if (lower.contains('parent')) {
      return const UserModel(
        id: 10,
        email: 'parent1@smartbus.edu',
        username: 'parent1',
        fullName: 'Ananya Sharma',
        phone: '+91-98450-30101',
        role: 'parent',
      );
    }
    return const UserModel(
      id: 30,
      email: 'student1@smartbus.edu',
      username: 'student1',
      fullName: 'Aarav Sharma',
      phone: '+91-98450-40101',
      role: 'student',
    );
  }

  static final List<RouteStopModel> _northStops = [
    const RouteStopModel(
      id: 1,
      stopName: 'Indiranagar 100ft Rd',
      stopOrder: 1,
      latitude: 12.9784,
      longitude: 77.6408,
      scheduledArrivalOffsetMin: 0,
    ),
    const RouteStopModel(
      id: 2,
      stopName: 'Domlur Flyover',
      stopOrder: 2,
      latitude: 12.9609,
      longitude: 77.6387,
      scheduledArrivalOffsetMin: 8,
    ),
    const RouteStopModel(
      id: 3,
      stopName: 'MG Road Metro',
      stopOrder: 3,
      latitude: 12.9756,
      longitude: 77.6066,
      scheduledArrivalOffsetMin: 16,
    ),
    const RouteStopModel(
      id: 4,
      stopName: 'SmartBus Main Campus',
      stopOrder: 4,
      latitude: 12.9716,
      longitude: 77.5946,
      scheduledArrivalOffsetMin: 26,
    ),
  ];

  static final List<BusSnapshotModel> busSnapshots = [
    BusSnapshotModel(
      busId: 1,
      busNumber: 'BUS-101',
      registrationNumber: 'KA-01-SB-101',
      model: 'Tata Starbus EV',
      capacity: 42,
      assignedStudentsCount: 34,
      boardedCount: 28,
      occupancyPct: 66.7,
      busStatus: 'active',
      driverId: 1,
      driverName: 'Marcus Sterling',
      driverPhone: '+91-98450-20101',
      routeId: 1,
      routeName: 'North Tech Corridor',
      routeCode: 'RT-N1',
      routeStops: _northStops,
      polylinePoints: _northStops.map((s) => LatLngPoint(lat: s.latitude, lng: s.longitude)).toList(),
      activeTripId: 101,
      activeTripCode: 'TRP-BUS-101-DEMO',
      tripStatus: 'active',
      delayMinutes: 0,
      gpsStatus: 'simulated',
      isSimulated: true,
      gpsAgeSeconds: 3,
      latestGps: const GpsPointModel(
        latitude: 12.9690,
        longitude: 77.6240,
        speedKmh: 36.4,
        heading: 265,
        isSimulated: true,
      ),
      nextStop: _northStops[2],
      etaPrediction: const EtaPredictionModel(
        predictedEtaMinutes: 11.4,
        delayProbability: 0.14,
        isDelayedPredicted: false,
        methodUsed: 'ml_random_forest',
        modelTrained: true,
        confidenceScore: 0.89,
        remainingDistanceKm: 4.2,
      ),
    ),
    BusSnapshotModel(
      busId: 2,
      busNumber: 'BUS-102',
      registrationNumber: 'KA-01-SB-102',
      model: 'Volvo 9400 Hybrid',
      capacity: 45,
      assignedStudentsCount: 38,
      boardedCount: 35,
      occupancyPct: 77.8,
      busStatus: 'active',
      driverId: 2,
      driverName: 'Priya Nair',
      driverPhone: '+91-98450-20102',
      routeId: 2,
      routeName: 'East Express Loop',
      routeCode: 'RT-E2',
      routeStops: _northStops,
      polylinePoints: _northStops.map((s) => LatLngPoint(lat: s.latitude, lng: s.longitude)).toList(),
      activeTripId: 102,
      activeTripCode: 'TRP-BUS-102-DEMO',
      tripStatus: 'delayed',
      delayMinutes: 7,
      gpsStatus: 'simulated',
      isSimulated: true,
      gpsAgeSeconds: 6,
      latestGps: const GpsPointModel(
        latitude: 12.9825,
        longitude: 77.6180,
        speedKmh: 22.1,
        heading: 210,
        isSimulated: true,
      ),
      nextStop: _northStops[3],
      etaPrediction: const EtaPredictionModel(
        predictedEtaMinutes: 17.8,
        delayProbability: 0.72,
        isDelayedPredicted: true,
        methodUsed: 'ml_random_forest',
        modelTrained: true,
        confidenceScore: 0.84,
        remainingDistanceKm: 6.1,
      ),
    ),
  ];

  static AdminOverviewModel adminOverview() => AdminOverviewModel(
        stats: const AdminStatsModel(
          totalBuses: 8,
          activeBuses: 4,
          idleBuses: 3,
          maintenanceBuses: 1,
          totalDrivers: 8,
          totalStudents: 30,
          totalParents: 20,
          totalRoutes: 4,
          studentsTravelling: 63,
          activeTrips: 4,
          delayedBuses: 1,
          completedTrips: 42,
          todayTrips: 6,
          emergencyAlerts: 1,
        ),
        weeklyLabels: const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
        weeklyOnTime: const [12, 14, 13, 15, 14, 8, 6],
        weeklyDelayed: const [1, 2, 1, 0, 2, 1, 0],
        gpsSummary: const {'live': 2, 'simulated': 2, 'stale': 1, 'offline': 3},
        routePerf: const [
          {'id': 1, 'name': 'North Tech Corridor', 'route_code': 'RT-N1', 'avg_duration': 26.5, 'scheduled': 28, 'delay_rate': 8.2, 'bus_count': 2},
          {'id': 2, 'name': 'East Express Loop', 'route_code': 'RT-E2', 'avg_duration': 34.0, 'scheduled': 30, 'delay_rate': 19.5, 'bus_count': 2},
        ],
        busSnapshots: busSnapshots,
        recentTrips: const [
          TripModel(id: 101, tripCode: 'TRP-BUS-101-DEMO', busId: 1, driverId: 1, routeId: 1, status: 'active', busNumber: 'BUS-101', driverName: 'Marcus Sterling', routeName: 'North Tech Corridor', distanceCoveredKm: 6.4, isSimulated: true),
          TripModel(id: 102, tripCode: 'TRP-BUS-102-DEMO', busId: 2, driverId: 2, routeId: 2, status: 'delayed', busNumber: 'BUS-102', driverName: 'Priya Nair', routeName: 'East Express Loop', delayMinutes: 7, distanceCoveredKm: 8.1, isSimulated: true),
        ],
        openAlerts: const [
          EmergencyAlertModel(
            id: 1,
            alertType: 'traffic_delay',
            message: 'Heavy congestion near Domlur junction (+7 min delay).',
            status: 'open',
            severity: 'warning',
            triggeredByName: 'Priya Nair',
            triggeredByRole: 'driver',
            busNumber: 'BUS-102',
          ),
        ],
      );

  static StudentPortalContext studentContext() => StudentPortalContext(
        student: const StudentModel(
          id: 1,
          studentCode: 'STU-1001',
          fullName: 'Aarav Sharma',
          classGrade: 'B.Tech CSE - Sem 6',
          department: 'Computer Science',
          parentName: 'Ananya Sharma',
          parentContactPhone: '+91-98450-30101',
          qrToken: 'DEMO-QR-STU-1001',
          busId: 1,
          busNumber: 'BUS-101',
          routeId: 1,
          routeName: 'North Tech Corridor',
          pickupLabel: 'MG Road Metro',
          dropoffLabel: 'SmartBus Main Campus',
        ),
        bus: const BusModel(
          id: 1,
          busNumber: 'BUS-101',
          registrationNumber: 'KA-01-SB-101',
          model: 'Tata Starbus EV',
          capacity: 42,
          status: 'active',
          driverId: 1,
          driverName: 'Marcus Sterling',
          driverPhone: '+91-98450-20101',
          routeId: 1,
          routeName: 'North Tech Corridor',
        ),
        route: RouteModel(
          id: 1,
          routeCode: 'RT-N1',
          name: 'North Tech Corridor',
          originName: 'Indiranagar 100ft Rd',
          destinationName: 'SmartBus Main Campus',
          totalDistanceKm: 12.4,
          estimatedDurationMin: 26,
          stops: _northStops,
        ),
        pickupStop: _northStops[2],
        dropoffStop: _northStops[3],
        snapshot: busSnapshots.first,
        pickupEtaMinutes: 5.1,
        totalBoarded: 18,
        totalAlighted: 17,
        attendanceRatePct: 94.7,
        currentStageLabel: 'On Board — En Route',
        tripTimeline: const [
          {'label': 'Trip Started', 'done': true},
          {'label': 'En Route to Stop', 'done': true},
          {'label': 'Boarding Verified', 'done': true},
          {'label': 'Reached Campus', 'done': false},
        ],
        tripHistory: const [
          TripModel(id: 101, tripCode: 'TRP-BUS-101-DEMO', busId: 1, driverId: 1, routeId: 1, status: 'active', busNumber: 'BUS-101', routeName: 'North Tech Corridor', distanceCoveredKm: 6.4, isSimulated: true),
        ],
        boardingHistory: const [
          BoardingRecordModel(id: 1, studentId: 1, tripId: 101, boardingStatus: 'boarded', studentCode: 'STU-1001', studentName: 'Aarav Sharma', busNumber: 'BUS-101', tripCode: 'TRP-BUS-101-DEMO'),
        ],
      );

  static final List<NotificationModel> notifications = [
    const NotificationModel(
      id: 1,
      notificationType: 'bus_approaching',
      title: '[DEMO] BUS-101 Approaching MG Road Metro',
      message: 'Bus BUS-101 is approximately 320m away from MG Road Metro.',
      severity: 'info',
      isRead: false,
      isSimulated: true,
    ),
    const NotificationModel(
      id: 2,
      notificationType: 'bus_arrived',
      title: '[DEMO] Boarding Confirmed',
      message: 'Aarav Sharma (STU-1001) boarded BUS-101 safely.',
      severity: 'success',
      isRead: true,
      isSimulated: true,
    ),
  ];
}
