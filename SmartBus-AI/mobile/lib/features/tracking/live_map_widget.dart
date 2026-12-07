import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gmap;
import '../../core/animations/animated_glass_card.dart';
import '../../core/animations/animated_gps_indicator.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/bus_snapshot_model.dart';

/// Real-time map widget supporting Google Maps Flutter AND an automatic
/// Precision Vector Telemetry Map fallback when no Google Maps API key is configured.
class LiveMapWidget extends StatefulWidget {
  const LiveMapWidget({
    super.key,
    required this.buses,
    this.selectedBus,
    this.onBusSelected,
    this.height = 300,
    this.showControls = true,
  });

  final List<BusSnapshotModel> buses;
  final BusSnapshotModel? selectedBus;
  final ValueChanged<BusSnapshotModel>? onBusSelected;
  final double height;
  final bool showControls;

  @override
  State<LiveMapWidget> createState() => _LiveMapWidgetState();
}

class _LiveMapWidgetState extends State<LiveMapWidget> {
  bool _useGoogleMap = AppConstants.googleMapsApiKey.isNotEmpty &&
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);
  gmap.GoogleMapController? _mapCtrl;

  BusSnapshotModel? get _focusBus => widget.selectedBus ?? (widget.buses.isNotEmpty ? widget.buses.first : null);

  @override
  void didUpdateWidget(covariant LiveMapWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final gps = _focusBus?.latestGps;
    if (_useGoogleMap && _mapCtrl != null && gps != null && oldWidget.selectedBus?.busId != _focusBus?.busId) {
      _mapCtrl!.animateCamera(
        gmap.CameraUpdate.newLatLngZoom(gmap.LatLng(gps.latitude, gps.longitude), 13.8),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final focus = _focusBus;
    final hasSimulated = widget.buses.any((b) => b.isSimulated);

    return AnimatedGlassCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          SizedBox(
            height: widget.height,
            child: Stack(
              children: [
                Positioned.fill(
                  child: _useGoogleMap ? _buildGoogleMap(focus) : _buildVectorTelemetryMap(focus),
                ),
                // Top Telemetry Overlay
                Positioned(
                  left: 12,
                  right: 12,
                  top: 12,
                  child: Row(
                    children: [
                      if (focus != null) AnimatedGpsIndicator(gpsStatus: focus.gpsStatus, size: 22),
                      const Spacer(),
                      if (hasSimulated)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.warning.withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text(
                            'DEMO GPS SIMULATION',
                            style: TextStyle(color: Color(0xFF0F172A), fontSize: 10, fontWeight: FontWeight.w800),
                          ),
                        ),
                      if (widget.showControls && AppConstants.googleMapsApiKey.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: () => setState(() => _useGoogleMap = !_useGoogleMap),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppColors.darkNavigation.withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: AppColors.darkBorderStrong),
                            ),
                            child: Text(
                              _useGoogleMap ? 'Vector Map' : 'Google Map',
                              style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                // Bottom Selected Bus Telemetry Bar
                if (focus != null)
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.darkNavigation.withValues(alpha: 0.88),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.darkBorderStrong),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.primaryBlue.withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.directions_bus_rounded, color: AppColors.cyan, size: 18),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${focus.busNumber} • ${focus.routeName}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12.5),
                                ),
                                Text(
                                  'Driver: ${focus.driverName} • Updated ${AppFormatters.formatAgeSeconds(focus.gpsAgeSeconds)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: AppColors.darkSecondaryText, fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                          if (focus.etaPrediction != null)
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${focus.etaPrediction!.predictedEtaMinutes.toStringAsFixed(0)} min',
                                  style: const TextStyle(color: AppColors.cyan, fontWeight: FontWeight.w800, fontSize: 14),
                                ),
                                Text(
                                  '${focus.latestGps?.speedKmh.toStringAsFixed(0) ?? '0'} km/h',
                                  style: const TextStyle(color: AppColors.darkSecondaryText, fontSize: 10.5),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGoogleMap(BusSnapshotModel? focus) {
    final initLat = focus?.latestGps?.latitude ??
        (focus?.routeStops.isNotEmpty == true ? focus!.routeStops.first.latitude : 12.9716);
    final initLng = focus?.latestGps?.longitude ??
        (focus?.routeStops.isNotEmpty == true ? focus!.routeStops.first.longitude : 77.5946);

    final markers = <gmap.Marker>{};
    final polylines = <gmap.Polyline>{};
    final circles = <gmap.Circle>{};

    for (final bus in widget.buses) {
      final gps = bus.latestGps;
      if (gps != null) {
        markers.add(
          gmap.Marker(
            markerId: gmap.MarkerId('bus_${bus.busId}'),
            position: gmap.LatLng(gps.latitude, gps.longitude),
            rotation: gps.heading,
            infoWindow: gmap.InfoWindow(
              title: bus.busNumber,
              snippet: '${bus.routeName} • ${gps.speedKmh.toStringAsFixed(0)} km/h',
            ),
            icon: gmap.BitmapDescriptor.defaultMarkerWithHue(
              bus.isSimulated ? gmap.BitmapDescriptor.hueOrange : gmap.BitmapDescriptor.hueAzure,
            ),
            onTap: () => widget.onBusSelected?.call(bus),
          ),
        );
      }
      if (bus.busId == focus?.busId && bus.polylinePoints.isNotEmpty) {
        polylines.add(
          gmap.Polyline(
            polylineId: gmap.PolylineId('route_${bus.busId}'),
            points: bus.polylinePoints.map((p) => gmap.LatLng(p.lat, p.lng)).toList(),
            color: AppColors.cyan,
            width: 4,
          ),
        );
        for (final stop in bus.routeStops) {
          markers.add(
            gmap.Marker(
              markerId: gmap.MarkerId('stop_${stop.id}'),
              position: gmap.LatLng(stop.latitude, stop.longitude),
              infoWindow: gmap.InfoWindow(title: stop.stopName, snippet: 'Stop #${stop.stopOrder}'),
              icon: gmap.BitmapDescriptor.defaultMarkerWithHue(gmap.BitmapDescriptor.hueGreen),
            ),
          );
          circles.add(
            gmap.Circle(
              circleId: gmap.CircleId('geo_${stop.id}'),
              center: gmap.LatLng(stop.latitude, stop.longitude),
              radius: stop.geofenceRadiusM,
              fillColor: AppColors.primaryBlue.withValues(alpha: 0.12),
              strokeColor: AppColors.electricBlue.withValues(alpha: 0.5),
              strokeWidth: 1,
            ),
          );
        }
      }
    }

    return gmap.GoogleMap(
      initialCameraPosition: gmap.CameraPosition(target: gmap.LatLng(initLat, initLng), zoom: 13.4),
      onMapCreated: (c) => _mapCtrl = c,
      markers: markers,
      polylines: polylines,
      circles: circles,
      myLocationButtonEnabled: false,
      zoomControlsEnabled: false,
    );
  }

  Widget _buildVectorTelemetryMap(BusSnapshotModel? focus) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: _VectorTelemetryMapPainter(
          buses: widget.buses,
          focusBus: focus,
          isDark: Theme.of(context).brightness == Brightness.dark,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _VectorTelemetryMapPainter extends CustomPainter {
  _VectorTelemetryMapPainter({
    required this.buses,
    required this.focusBus,
    required this.isDark,
  });

  final List<BusSnapshotModel> buses;
  final BusSnapshotModel? focusBus;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    // Deep radar grid background
    final bgRect = Offset.zero & size;
    canvas.drawRect(
      bgRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [const Color(0xFF071123), const Color(0xFF0E1B34)]
              : [const Color(0xFFE8F0FE), const Color(0xFFF8FAFC)],
        ).createShader(bgRect),
    );

    final gridPaint = Paint()
      ..color = (isDark ? AppColors.electricBlue : AppColors.primaryBlue).withValues(alpha: isDark ? 0.12 : 0.08)
      ..strokeWidth = 1;
    const step = 32.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Collect bounds across stops and live buses
    final allLatLng = <({double lat, double lng})>[];
    for (final b in buses) {
      for (final p in b.polylinePoints) {
        allLatLng.add((lat: p.lat, lng: p.lng));
      }
      for (final s in b.routeStops) {
        allLatLng.add((lat: s.latitude, lng: s.longitude));
      }
      if (b.latestGps != null) {
        allLatLng.add((lat: b.latestGps!.latitude, lng: b.latestGps!.longitude));
      }
    }

    if (allLatLng.isEmpty) {
      return;
    }

    double minLat = allLatLng.first.lat, maxLat = allLatLng.first.lat;
    double minLng = allLatLng.first.lng, maxLng = allLatLng.first.lng;
    for (final p in allLatLng) {
      minLat = math.min(minLat, p.lat);
      maxLat = math.max(maxLat, p.lat);
      minLng = math.min(minLng, p.lng);
      maxLng = math.max(maxLng, p.lng);
    }
    final padLat = math.max(0.012, (maxLat - minLat) * 0.28);
    final padLng = math.max(0.012, (maxLng - minLng) * 0.28);
    minLat -= padLat;
    maxLat += padLat;
    minLng -= padLng;
    maxLng += padLng;

    Offset project(double lat, double lng) {
      final nx = ((lng - minLng) / math.max(0.0001, maxLng - minLng)).clamp(0.0, 1.0);
      final ny = (1.0 - (lat - minLat) / math.max(0.0001, maxLat - minLat)).clamp(0.0, 1.0);
      return Offset(28 + nx * (size.width - 56), 52 + ny * (size.height - 125));
    }

    // Draw focus route polyline & stops
    if (focusBus != null) {
      final pts = focusBus!.polylinePoints.isNotEmpty
          ? focusBus!.polylinePoints.map((p) => project(p.lat, p.lng)).toList()
          : focusBus!.routeStops.map((s) => project(s.latitude, s.longitude)).toList();

      if (pts.length >= 2) {
        final path = Path()..moveTo(pts.first.dx, pts.first.dy);
        for (int i = 1; i < pts.length; i++) {
          path.lineTo(pts[i].dx, pts[i].dy);
        }
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 6
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..color = AppColors.primaryBlue.withValues(alpha: 0.25),
        );
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..color = AppColors.cyan,
        );
      }

      for (int i = 0; i < focusBus!.routeStops.length; i++) {
        final stop = focusBus!.routeStops[i];
        final pos = project(stop.latitude, stop.longitude);
        final isLast = i == focusBus!.routeStops.length - 1;
        final stopColor = isLast ? AppColors.warning : AppColors.success;

        canvas.drawCircle(pos, 14, Paint()..color = stopColor.withValues(alpha: 0.14));
        canvas.drawCircle(pos, 5.5, Paint()..color = stopColor);
        canvas.drawCircle(
          pos,
          5.5,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = Colors.white,
        );

        final tp = TextPainter(
          text: TextSpan(
            text: stop.stopName,
            style: TextStyle(
              color: isDark ? Colors.white.withValues(alpha: 0.85) : AppColors.lightPrimaryText,
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: 110);
        tp.paint(canvas, pos.translate(8, -6));
      }
    }

    // Draw all live bus pins
    for (final b in buses) {
      final gps = b.latestGps;
      if (gps == null) continue;
      final pos = project(gps.latitude, gps.longitude);
      final isFocus = b.busId == focusBus?.busId;
      final color = b.isSimulated ? AppColors.warning : AppColors.electricBlue;

      canvas.drawCircle(pos, isFocus ? 22 : 16, Paint()..color = color.withValues(alpha: 0.2));
      canvas.drawCircle(pos, isFocus ? 11 : 8.5, Paint()..color = color);
      canvas.drawCircle(
        pos,
        isFocus ? 11 : 8.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..color = Colors.white,
      );

      final label = TextPainter(
        text: TextSpan(
          text: b.busNumber,
          style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final badgeRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(pos.dx - label.width / 2 - 6, pos.dy - 29, label.width + 12, 16),
        const Radius.circular(6),
      );
      canvas.drawRRect(badgeRect, Paint()..color = AppColors.darkNavigation.withValues(alpha: 0.9));
      label.paint(canvas, Offset(pos.dx - label.width / 2, pos.dy - 27));
    }
  }

  @override
  bool shouldRepaint(covariant _VectorTelemetryMapPainter old) =>
      old.buses != buses || old.focusBus != focusBus || old.isDark != isDark;
}
