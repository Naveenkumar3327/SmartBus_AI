import 'bus_snapshot_model.dart';

class BusModel {
  const BusModel({
    required this.id,
    required this.busNumber,
    required this.registrationNumber,
    required this.model,
    required this.capacity,
    required this.status,
    this.manufacturer = 'Ashok Leyland',
    this.year = 2023,
    this.driverId,
    this.driverName,
    this.driverPhone,
    this.routeId,
    this.routeName,
    this.routeCode,
    this.odometerKm = 0.0,
    this.fuelType = 'Diesel',
    this.assignedStudentsCount = 0,
    this.nextServiceDate,
  });

  final int id;
  final String busNumber;
  final String registrationNumber;
  final String model;
  final String manufacturer;
  final int capacity;
  final int year;
  final int? driverId;
  final String? driverName;
  final String? driverPhone;
  final int? routeId;
  final String? routeName;
  final String? routeCode;
  final String status;
  final double odometerKm;
  final String fuelType;
  final int assignedStudentsCount;
  final String? nextServiceDate;

  factory BusModel.fromJson(Map<String, dynamic> json) => BusModel(
        id: (json['id'] as num?)?.toInt() ?? 0,
        busNumber: json['bus_number']?.toString() ?? '',
        registrationNumber: json['registration_number']?.toString() ?? '',
        model: json['model']?.toString() ?? '',
        manufacturer: json['manufacturer']?.toString() ?? 'Ashok Leyland',
        capacity: (json['capacity'] as num?)?.toInt() ?? 40,
        year: (json['year'] as num?)?.toInt() ?? 2023,
        driverId: (json['driver_id'] as num?)?.toInt(),
        driverName: json['driver_name']?.toString(),
        driverPhone: json['driver_phone']?.toString(),
        routeId: (json['route_id'] as num?)?.toInt(),
        routeName: json['route_name']?.toString(),
        routeCode: json['route_code']?.toString(),
        status: json['status']?.toString() ?? 'idle',
        odometerKm: (json['odometer_km'] as num?)?.toDouble() ?? 0.0,
        fuelType: json['fuel_type']?.toString() ?? 'Diesel',
        assignedStudentsCount: (json['assigned_students_count'] as num?)?.toInt() ?? 0,
        nextServiceDate: json['next_service_date']?.toString(),
      );
}

class DriverModel {
  const DriverModel({
    required this.id,
    required this.userId,
    required this.fullName,
    required this.licenseNumber,
    this.email,
    this.phone,
    this.experienceYears = 1,
    this.availabilityStatus = 'available',
    this.rating = 4.8,
    this.assignedBusId,
    this.assignedBusNumber,
    this.assignedRouteName,
    this.emergencyContact,
  });

  final int id;
  final int userId;
  final String fullName;
  final String? email;
  final String? phone;
  final String licenseNumber;
  final int experienceYears;
  final String availabilityStatus;
  final double rating;
  final int? assignedBusId;
  final String? assignedBusNumber;
  final String? assignedRouteName;
  final String? emergencyContact;

  factory DriverModel.fromJson(Map<String, dynamic> json) => DriverModel(
        id: (json['id'] as num?)?.toInt() ?? 0,
        userId: (json['user_id'] as num?)?.toInt() ?? 0,
        fullName: json['full_name']?.toString() ?? 'Driver',
        email: json['email']?.toString(),
        phone: json['phone']?.toString(),
        licenseNumber: json['license_number']?.toString() ?? '',
        experienceYears: (json['experience_years'] as num?)?.toInt() ?? 1,
        availabilityStatus: json['availability_status']?.toString() ?? 'available',
        rating: (json['rating'] as num?)?.toDouble() ?? 4.8,
        assignedBusId: (json['assigned_bus_id'] as num?)?.toInt(),
        assignedBusNumber: json['assigned_bus_number']?.toString(),
        assignedRouteName: json['assigned_route_name']?.toString(),
        emergencyContact: json['emergency_contact']?.toString(),
      );
}

class StudentModel {
  const StudentModel({
    required this.id,
    required this.studentCode,
    required this.fullName,
    required this.classGrade,
    required this.qrToken,
    this.userId,
    this.department,
    this.parentId,
    this.parentName,
    this.parentContactPhone,
    this.parentContactEmail,
    this.busId,
    this.busNumber,
    this.routeId,
    this.routeName,
    this.pickupLabel,
    this.dropoffLabel,
  });

  final int id;
  final int? userId;
  final String studentCode;
  final String fullName;
  final String classGrade;
  final String? department;
  final int? parentId;
  final String? parentName;
  final String? parentContactPhone;
  final String? parentContactEmail;
  final String qrToken;
  final int? busId;
  final String? busNumber;
  final int? routeId;
  final String? routeName;
  final String? pickupLabel;
  final String? dropoffLabel;

  String get qrPayload => 'SMARTBUS:STU:$studentCode:$qrToken';

  factory StudentModel.fromJson(Map<String, dynamic> json) => StudentModel(
        id: (json['id'] as num?)?.toInt() ?? 0,
        userId: (json['user_id'] as num?)?.toInt(),
        studentCode: json['student_code']?.toString() ?? '',
        fullName: json['full_name']?.toString() ?? 'Student',
        classGrade: json['class_grade']?.toString() ?? '',
        department: json['department']?.toString(),
        parentId: (json['parent_id'] as num?)?.toInt(),
        parentName: json['parent_name']?.toString(),
        parentContactPhone: json['parent_contact_phone']?.toString(),
        parentContactEmail: json['parent_contact_email']?.toString(),
        qrToken: json['qr_token']?.toString() ?? '',
        busId: (json['bus_id'] as num?)?.toInt(),
        busNumber: json['bus_number']?.toString(),
        routeId: (json['route_id'] as num?)?.toInt(),
        routeName: json['route_name']?.toString(),
        pickupLabel: json['pickup_label']?.toString(),
        dropoffLabel: json['dropoff_label']?.toString(),
      );
}

class ParentModel {
  const ParentModel({
    required this.id,
    required this.userId,
    required this.fullName,
    this.email,
    this.phone,
    this.secondaryPhone,
    this.address,
    this.relationshipType = 'Parent',
    this.students = const [],
  });

  final int id;
  final int userId;
  final String fullName;
  final String? email;
  final String? phone;
  final String? secondaryPhone;
  final String? address;
  final String relationshipType;
  final List<Map<String, dynamic>> students;

  factory ParentModel.fromJson(Map<String, dynamic> json) => ParentModel(
        id: (json['id'] as num?)?.toInt() ?? 0,
        userId: (json['user_id'] as num?)?.toInt() ?? 0,
        fullName: json['full_name']?.toString() ?? 'Parent',
        email: json['email']?.toString(),
        phone: json['phone']?.toString(),
        secondaryPhone: json['secondary_phone']?.toString(),
        address: json['address']?.toString(),
        relationshipType: json['relationship_type']?.toString() ?? 'Parent',
        students: (json['students'] as List?)
                ?.map((e) => (e as Map).cast<String, dynamic>())
                .toList() ??
            const [],
      );
}

class RouteModel {
  const RouteModel({
    required this.id,
    required this.routeCode,
    required this.name,
    required this.originName,
    required this.destinationName,
    this.description,
    this.totalDistanceKm = 0.0,
    this.estimatedDurationMin = 30,
    this.stopCount = 0,
    this.busCount = 0,
    this.stops = const [],
    this.polylinePoints = const [],
  });

  final int id;
  final String routeCode;
  final String name;
  final String? description;
  final String originName;
  final String destinationName;
  final double totalDistanceKm;
  final int estimatedDurationMin;
  final int stopCount;
  final int busCount;
  final List<RouteStopModel> stops;
  final List<LatLngPoint> polylinePoints;

  factory RouteModel.fromJson(Map<String, dynamic> json) => RouteModel(
        id: (json['id'] as num?)?.toInt() ?? 0,
        routeCode: json['route_code']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        description: json['description']?.toString(),
        originName: json['origin_name']?.toString() ?? '',
        destinationName: json['destination_name']?.toString() ?? '',
        totalDistanceKm: (json['total_distance_km'] as num?)?.toDouble() ?? 0.0,
        estimatedDurationMin: (json['estimated_duration_min'] as num?)?.toInt() ?? 30,
        stopCount: (json['stop_count'] as num?)?.toInt() ?? 0,
        busCount: (json['bus_count'] as num?)?.toInt() ?? 0,
        stops: (json['stops'] as List?)
                ?.map((e) => RouteStopModel.fromJson((e as Map).cast<String, dynamic>()))
                .toList() ??
            const [],
        polylinePoints: (json['polyline_points'] as List?)
                ?.map((e) => LatLngPoint.fromJson((e as Map).cast<String, dynamic>()))
                .toList() ??
            const [],
      );
}

class MaintenanceRecordModel {
  const MaintenanceRecordModel({
    required this.id,
    required this.busId,
    required this.serviceType,
    this.busNumber,
    this.description,
    this.serviceDate,
    this.nextDueDate,
    this.cost = 0.0,
    this.vendor,
    this.status = 'completed',
  });

  final int id;
  final int busId;
  final String? busNumber;
  final String serviceType;
  final String? description;
  final String? serviceDate;
  final String? nextDueDate;
  final double cost;
  final String? vendor;
  final String status;

  factory MaintenanceRecordModel.fromJson(Map<String, dynamic> json) => MaintenanceRecordModel(
        id: (json['id'] as num?)?.toInt() ?? 0,
        busId: (json['bus_id'] as num?)?.toInt() ?? 0,
        busNumber: json['bus_number']?.toString(),
        serviceType: json['service_type']?.toString() ?? '',
        description: json['description']?.toString(),
        serviceDate: json['service_date']?.toString(),
        nextDueDate: json['next_due_date']?.toString(),
        cost: (json['cost'] as num?)?.toDouble() ?? 0.0,
        vendor: json['vendor']?.toString(),
        status: json['status']?.toString() ?? 'completed',
      );
}
