import '../../core/network/api_client.dart';
import '../datasources/demo_mock_datasource.dart';
import '../models/fleet_models.dart';
import '../models/notification_model.dart';
import '../models/trip_models.dart';

class PortalRepository {
  final ApiClient _api = ApiClient.instance;

  Future<({ParentModel? parent, List<StudentModel> students, StudentPortalContext? activeContext, List<NotificationModel> notifications})>
      fetchParentOverview({int? studentId, bool demoMode = false}) async {
    if (demoMode) {
      final ctx = DemoMockDatasource.studentContext();
      return (
        parent: const ParentModel(id: 1, userId: 10, fullName: 'Ananya Sharma', email: 'parent1@smartbus.edu', phone: '+91-98450-30101', address: 'Indiranagar, Bengaluru'),
        students: [ctx.student],
        activeContext: ctx,
        notifications: DemoMockDatasource.notifications,
      );
    }

    final resp = await _api.getJson('/api/portal/parent/overview', query: {'student_id': ?studentId});
    return (
      parent: resp['parent'] is Map ? ParentModel.fromJson((resp['parent'] as Map).cast<String, dynamic>()) : null,
      students: (resp['students'] as List?)?.map((e) => StudentModel.fromJson((e as Map).cast<String, dynamic>())).toList() ?? const <StudentModel>[],
      activeContext: resp['active_context'] is Map
          ? StudentPortalContext.fromJson((resp['active_context'] as Map).cast<String, dynamic>())
          : null,
      notifications: (resp['notifications'] as List?)
              ?.map((e) => NotificationModel.fromJson((e as Map).cast<String, dynamic>()))
              .toList() ??
          const <NotificationModel>[],
    );
  }

  Future<({StudentModel? student, StudentPortalContext? activeContext, List<NotificationModel> notifications})>
      fetchStudentOverview({bool demoMode = false}) async {
    if (demoMode) {
      final ctx = DemoMockDatasource.studentContext();
      return (student: ctx.student, activeContext: ctx, notifications: DemoMockDatasource.notifications);
    }

    final resp = await _api.getJson('/api/portal/student/overview');
    return (
      student: resp['student'] is Map ? StudentModel.fromJson((resp['student'] as Map).cast<String, dynamic>()) : null,
      activeContext: resp['active_context'] is Map
          ? StudentPortalContext.fromJson((resp['active_context'] as Map).cast<String, dynamic>())
          : null,
      notifications: (resp['notifications'] as List?)
              ?.map((e) => NotificationModel.fromJson((e as Map).cast<String, dynamic>()))
              .toList() ??
          const <NotificationModel>[],
    );
  }
}
