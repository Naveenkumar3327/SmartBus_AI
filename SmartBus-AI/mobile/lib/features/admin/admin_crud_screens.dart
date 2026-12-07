import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/animations/animated_empty_state.dart';
import '../../core/animations/animated_glass_card.dart';
import '../../core/animations/animated_primary_button.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/status_badge.dart';
import '../../data/repositories/admin_repository.dart';
import '../auth/auth_provider.dart';
import 'admin_provider.dart';

/// Unified Admin CRUD & Management Screen supporting Buses, Drivers, Students, Parents,
/// Routes, Trips, Attendance, Maintenance, Emergencies, Broadcasts, and System Settings.
class AdminModuleScreen extends StatefulWidget {
  const AdminModuleScreen({super.key, required this.module});
  final String module;

  @override
  State<AdminModuleScreen> createState() => _AdminModuleScreenState();
}

class _AdminModuleScreenState extends State<AdminModuleScreen> {
  final _repo = AdminRepository();
  String _search = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final demo = context.read<AuthProvider>().isDemoMode;
    final admin = context.read<AdminProvider>();
    switch (widget.module) {
      case 'buses':
      case 'drivers':
      case 'students':
      case 'parents':
      case 'routes':
        await admin.loadAllManagement(demoMode: demo);
      case 'trips':
        await admin.loadTrips(demoMode: demo);
      case 'attendance':
        await admin.loadAttendance(demoMode: demo);
      case 'maintenance':
        await Future.wait([admin.loadMaintenance(demoMode: demo), admin.loadAllManagement(demoMode: demo)]);
      case 'emergencies':
        await admin.loadEmergencies(demoMode: demo);
      case 'settings':
        await admin.loadSettings(demoMode: demo);
    }
  }

  String get _title => switch (widget.module) {
        'buses' => 'Bus Management',
        'drivers' => 'Driver Management',
        'students' => 'Student Management',
        'parents' => 'Parent Management',
        'routes' => 'Route Management',
        'trips' => 'Trip Management',
        'attendance' => 'Attendance Logs',
        'maintenance' => 'Fleet Maintenance',
        'emergencies' => 'Emergency SOS Alerts',
        'broadcast' => 'Broadcast Notification',
        'settings' => 'System Settings',
        _ => 'Management',
      };

  Future<void> _createDialog() async {
    final demo = context.read<AuthProvider>().isDemoMode;
    if (demo) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Switch off Demo Mode to persist new records to MySQL.')),
      );
      return;
    }

    final c1 = TextEditingController();
    final c2 = TextEditingController();
    final c3 = TextEditingController();
    final c4 = TextEditingController();

    final fields = switch (widget.module) {
      'buses' => ['Bus Number (e.g. BUS-12)', 'Registration No.', 'Model', 'Capacity (40)'],
      'drivers' => ['Full Name', 'Email', 'License Number', 'Phone'],
      'students' => ['Full Name', 'Student Code', 'Class / Grade', 'Department'],
      'parents' => ['Full Name', 'Email', 'Phone', 'Address'],
      'routes' => ['Route Code (RT-05)', 'Route Name', 'Origin Name', 'Destination Name'],
      'maintenance' => ['Bus ID (numeric)', 'Service Type', 'Cost', 'Description'],
      _ => <String>[],
    };
    if (fields.isEmpty) return;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Add ${widget.module.toUpperCase()}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: c1, decoration: InputDecoration(labelText: fields[0])),
              const SizedBox(height: 10),
              TextField(controller: c2, decoration: InputDecoration(labelText: fields[1])),
              const SizedBox(height: 10),
              TextField(controller: c3, decoration: InputDecoration(labelText: fields[2])),
              const SizedBox(height: 10),
              TextField(controller: c4, decoration: InputDecoration(labelText: fields[3])),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Create')),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    try {
      switch (widget.module) {
        case 'buses':
          await _repo.createBus({
            'bus_number': c1.text,
            'registration_number': c2.text,
            'model': c3.text,
            'capacity': int.tryParse(c4.text) ?? 40,
          });
        case 'drivers':
          await _repo.createDriver({
            'full_name': c1.text,
            'email': c2.text,
            'license_number': c3.text,
            'phone': c4.text,
          });
        case 'students':
          await _repo.createStudent({
            'full_name': c1.text,
            'student_code': c2.text,
            'class_grade': c3.text,
            'department': c4.text,
          });
        case 'parents':
          await _repo.createParent({
            'full_name': c1.text,
            'email': c2.text,
            'phone': c3.text,
            'address': c4.text,
          });
        case 'routes':
          await _repo.createRoute({
            'route_code': c1.text,
            'name': c2.text,
            'origin_name': c3.text,
            'destination_name': c4.text,
          });
        case 'maintenance':
          await _repo.addMaintenance({
            'bus_id': int.tryParse(c1.text) ?? 1,
            'service_type': c2.text,
            'cost': double.tryParse(c3.text) ?? 0,
            'description': c4.text,
          });
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Record saved to MySQL.')));
        await _load();
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminProvider>();
    final demo = context.watch<AuthProvider>().isDemoMode;
    final canCreate = const ['buses', 'drivers', 'students', 'parents', 'routes', 'maintenance'].contains(widget.module);

    return Scaffold(
      appBar: AppBar(title: Text(_title)),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              onPressed: _createDialog,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add'),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (const ['buses', 'drivers', 'students', 'routes'].contains(widget.module)) ...[
              TextField(
                decoration: const InputDecoration(hintText: 'Filter records...', prefixIcon: Icon(Icons.search_rounded)),
                onChanged: (v) => setState(() => _search = v.toLowerCase()),
              ),
              const SizedBox(height: 12),
            ],
            ..._buildModuleBody(admin, demo),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildModuleBody(AdminProvider admin, bool demo) {
    switch (widget.module) {
      case 'buses':
        final list = admin.buses
            .where((b) => _search.isEmpty || b.busNumber.toLowerCase().contains(_search) || b.registrationNumber.toLowerCase().contains(_search))
            .toList();
        if (list.isEmpty) return [const AnimatedEmptyState(title: 'No Buses', subtitle: 'Add a bus to start tracking.')];
        return list
            .map((b) => AnimatedGlassCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${b.busNumber} • ${b.registrationNumber}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('${b.model} • Cap ${b.capacity} • Driver: ${b.driverName ?? "Unassigned"}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        StatusBadge.fromStatus(b.status),
                        if (!demo)
                          IconButton(
                            icon: const Icon(Icons.delete_outline, color: AppColors.danger),
                            onPressed: () async {
                              await _repo.deleteBus(b.id);
                              await _load();
                            },
                          ),
                      ],
                    ),
                  ),
                ))
            .toList();

      case 'drivers':
        final list = admin.drivers
            .where((d) => _search.isEmpty || d.fullName.toLowerCase().contains(_search) || d.licenseNumber.toLowerCase().contains(_search))
            .toList();
        if (list.isEmpty) return [const AnimatedEmptyState(title: 'No Drivers', subtitle: 'Add a driver account.')];
        return list
            .map((d) => AnimatedGlassCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(d.fullName, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('License: ${d.licenseNumber} • Bus: ${d.assignedBusNumber ?? "Unassigned"}'),
                    trailing: StatusBadge.fromStatus(d.availabilityStatus),
                  ),
                ))
            .toList();

      case 'students':
        final list = admin.students
            .where((s) => _search.isEmpty || s.fullName.toLowerCase().contains(_search) || s.studentCode.toLowerCase().contains(_search))
            .toList();
        if (list.isEmpty) return [const AnimatedEmptyState(title: 'No Students', subtitle: 'Add a student profile.')];
        return list
            .map((s) => AnimatedGlassCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${s.fullName} (${s.studentCode})', style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('${s.classGrade} • Bus: ${s.busNumber ?? "None"} • Stop: ${s.pickupLabel ?? "N/A"}'),
                    trailing: StatusBadge(label: s.busNumber ?? 'NO BUS', color: AppColors.electricBlue),
                  ),
                ))
            .toList();

      case 'parents':
        if (admin.parents.isEmpty) return [const AnimatedEmptyState(title: 'No Parents', subtitle: 'Add parent guardians.')];
        return admin.parents
            .map((p) => AnimatedGlassCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(p.fullName, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('${p.email ?? ""} • ${p.students.length} linked student(s)'),
                    trailing: StatusBadge(label: p.relationshipType.toUpperCase(), color: AppColors.purple),
                  ),
                ))
            .toList();

      case 'routes':
        final list = admin.routes
            .where((r) => _search.isEmpty || r.name.toLowerCase().contains(_search) || r.routeCode.toLowerCase().contains(_search))
            .toList();
        if (list.isEmpty) return [const AnimatedEmptyState(title: 'No Routes', subtitle: 'Create transit corridors & stops.')];
        return list
            .map((r) => AnimatedGlassCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${r.routeCode} • ${r.name}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('${r.originName} -> ${r.destinationName} • ${r.totalDistanceKm} km • ${r.stopCount} stops'),
                    trailing: Text('${r.estimatedDurationMin}m', style: const TextStyle(color: AppColors.cyan, fontWeight: FontWeight.w700)),
                  ),
                ))
            .toList();

      case 'trips':
        if (admin.trips.isEmpty) return [const AnimatedEmptyState(title: 'No Trips', subtitle: 'Trips appear here once started.')];
        return admin.trips
            .map((t) => AnimatedGlassCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${t.tripCode} (${t.busNumber ?? ""})', style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('${t.routeName ?? ""} • Driver: ${t.driverName ?? ""} • ${t.distanceCoveredKm} km'),
                    trailing: StatusBadge.fromStatus(t.status),
                  ),
                ))
            .toList();

      case 'attendance':
        if (admin.attendance.isEmpty) return [const AnimatedEmptyState(title: 'No Attendance Records', subtitle: 'QR boarding logs appear here.')];
        return admin.attendance
            .map((a) => AnimatedGlassCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${a.studentName ?? ""} (${a.studentCode ?? ""})', style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('${a.busNumber ?? ""} • ${AppFormatters.formatIsoDateTime(a.boardedAt)}'),
                    trailing: StatusBadge.fromStatus(a.boardingStatus),
                  ),
                ))
            .toList();

      case 'maintenance':
        if (admin.maintenance.isEmpty) return [const AnimatedEmptyState(title: 'No Maintenance Logs', subtitle: 'Add service records.')];
        return admin.maintenance
            .map((m) => AnimatedGlassCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${m.busNumber ?? "Bus"} • ${m.serviceType}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('Date: ${m.serviceDate ?? "—"} • Cost: ₹${m.cost.toStringAsFixed(0)}'),
                    trailing: StatusBadge.fromStatus(m.status),
                  ),
                ))
            .toList();

      case 'emergencies':
        if (admin.emergencies.isEmpty) return [const AnimatedEmptyState(title: 'No SOS Alerts', subtitle: 'Fleet emergency feed is clear.')];
        return admin.emergencies
            .map((e) => AnimatedGlassCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('${e.busNumber ?? "Fleet"} • ${e.alertType.toUpperCase()}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(e.message),
                    trailing: e.status == 'resolved'
                        ? StatusBadge.fromStatus(e.status)
                        : TextButton(
                            onPressed: () async {
                              if (!demo) {
                                await _repo.resolveEmergency(e.id);
                                await _load();
                              }
                            },
                            child: const Text('Resolve'),
                          ),
                  ),
                ))
            .toList();

      case 'broadcast':
        return [_BroadcastForm(repo: _repo, demoMode: demo)];

      case 'settings':
        final cfg = (admin.settings['config_info'] as Map?)?.cast<String, dynamic>() ?? {};
        return [
          AnimatedGlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Backend Telemetry Configuration', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                _SettingRow('Database Dialect', '${cfg['db_dialect'] ?? 'mysql'}'),
                _SettingRow('GPS Stale Threshold', '${cfg['gps_stale_seconds'] ?? 120} sec'),
                _SettingRow('Route Deviation Threshold', '${cfg['deviation_meters'] ?? 350} m'),
                _SettingRow('Geofence Default Radius', '${cfg['geofence_meters'] ?? 150} m'),
                _SettingRow('Google Maps Key', cfg['has_maps_key'] == true ? 'Configured' : 'Vector Telemetry Fallback'),
              ],
            ),
          ),
        ];

      default:
        return [];
    }
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodyMedium),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.cyan)),
        ],
      ),
    );
  }
}

class _BroadcastForm extends StatefulWidget {
  const _BroadcastForm({required this.repo, required this.demoMode});
  final AdminRepository repo;
  final bool demoMode;

  @override
  State<_BroadcastForm> createState() => _BroadcastFormState();
}

class _BroadcastFormState extends State<_BroadcastForm> {
  final _titleCtrl = TextEditingController();
  final _msgCtrl = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _msgCtrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_titleCtrl.text.trim().isEmpty || _msgCtrl.text.trim().isEmpty) return;
    if (widget.demoMode) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('[DEMO] Broadcast alert queued.')));
      return;
    }
    setState(() => _sending = true);
    try {
      final res = await widget.repo.broadcastNotification(title: _titleCtrl.text, message: _msgCtrl.text);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res['message']?.toString() ?? 'Sent!')));
        _titleCtrl.clear();
        _msgCtrl.clear();
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedGlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Fleet-Wide Announcement', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          TextField(controller: _titleCtrl, decoration: const InputDecoration(labelText: 'Alert Title')),
          const SizedBox(height: 12),
          TextField(controller: _msgCtrl, maxLines: 4, decoration: const InputDecoration(labelText: 'Message')),
          const SizedBox(height: 16),
          AnimatedPrimaryButton(
            label: 'Dispatch Broadcast',
            icon: Icons.campaign_rounded,
            isLoading: _sending,
            onPressed: _send,
          ),
        ],
      ),
    );
  }
}
