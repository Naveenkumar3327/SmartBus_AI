from datetime import timedelta
from typing import Any, Dict, Optional
from flask import current_app

from backend.app.ai.predictor import (
    calculate_remaining_distance_km,
    detect_route_deviation,
    predict_trip_eta_and_delay,
)
from backend.app.models.fleet import Bus, RouteStop, StudentBusAssignment
from backend.app.models.tracking import BoardingRecord, GeofenceEvent, GpsLocation, Notification, Trip
from backend.app.models.user import utcnow
from backend.app.services.notification_service import notify_admins, notify_bus_stakeholders
from backend.app.utils.validators import haversine_meters, validate_coordinates
from backend.extensions import db, socketio


def record_gps_update(
    trip: Trip,
    latitude: float,
    longitude: float,
    speed_kmh: float = 0.0,
    heading: float = 0.0,
    accuracy_m: Optional[float] = None,
    is_simulated: Optional[bool] = None,
) -> Dict[str, Any]:
    """Validate, persist, evaluate geofences/deviations, and broadcast a GPS update."""
    ok, err = validate_coordinates(latitude, longitude)
    if not ok:
        raise ValueError(err or "Invalid coordinates")

    lat_f = float(latitude)
    lng_f = float(longitude)
    spd_f = max(0.0, float(speed_kmh or 0.0))
    hdg_f = float(heading or 0.0) % 360.0
    sim_flag = trip.is_simulated if is_simulated is None else bool(is_simulated)

    prev_gps = (
        GpsLocation.query.filter_by(trip_id=trip.id)
        .order_by(GpsLocation.recorded_at.desc(), GpsLocation.id.desc())
        .first()
    )
    if prev_gps:
        delta_m = haversine_meters(prev_gps.latitude, prev_gps.longitude, lat_f, lng_f)
        if delta_m < 50000:  # sanity guard against GPS jumps >50km
            trip.distance_covered_km = round((trip.distance_covered_km or 0.0) + (delta_m / 1000.0), 3)

    threshold_m = float(current_app.config.get("ROUTE_DEVIATION_THRESHOLD_METERS", 350.0))
    is_deviation, deviation_dist_m = detect_route_deviation(lat_f, lng_f, trip.route, threshold_meters=threshold_m)

    gps = GpsLocation(
        trip_id=trip.id,
        bus_id=trip.bus_id,
        latitude=lat_f,
        longitude=lng_f,
        speed_kmh=spd_f,
        heading=hdg_f,
        accuracy_m=accuracy_m,
        is_simulated=sim_flag,
        is_deviation=is_deviation,
        deviation_distance_m=deviation_dist_m,
        recorded_at=utcnow(),
    )
    db.session.add(gps)

    # Evaluate geofences cleanly without duplicate alerts
    geofence_alerts = _evaluate_geofences(trip, lat_f, lng_f, sim_flag)

    # Throttled deviation alert (once per 5 minutes per trip)
    if is_deviation:
        cutoff = utcnow() - timedelta(minutes=5)
        recent_dev = Notification.query.filter(
            Notification.trip_id == trip.id,
            Notification.notification_type == "route_changed",
            Notification.created_at >= cutoff,
        ).first()
        if not recent_dev:
            sim_tag = "[DEMO SIM] " if sim_flag else ""
            notify_admins(
                title=f"{sim_tag}Route Deviation Detected: {trip.bus.bus_number}",
                message=(
                    f"Bus {trip.bus.bus_number} on {trip.route.name} is {deviation_dist_m:.0f}m off the assigned corridor."
                ),
                notification_type="route_changed",
                severity="warning",
                bus_id=trip.bus_id,
                trip_id=trip.id,
                is_simulated=sim_flag,
                metadata={"deviation_meters": deviation_dist_m, "lat": lat_f, "lng": lng_f},
            )

    db.session.commit()

    rem_km = calculate_remaining_distance_km(lat_f, lng_f, trip.route)
    eta_info = predict_trip_eta_and_delay(
        route=trip.route,
        bus_id=trip.bus_id,
        trip_id=trip.id,
        remaining_distance_km=rem_km,
        current_speed_kmh=spd_f,
        persist=False,
    )

    snapshot = get_bus_tracking_snapshot(trip.bus)
    snapshot["eta_prediction"] = eta_info
    snapshot["geofence_events"] = geofence_alerts

    try:
        socketio.emit("bus:location_update", snapshot, room="role_admin")
        socketio.emit("bus:location_update", snapshot, room=f"bus_{trip.bus_id}")
    except Exception as exc:
        current_app.logger.warning("SocketIO location broadcast failed: %s", exc)

    return snapshot


def _evaluate_geofences(trip: Trip, lat: float, lng: float, is_simulated: bool) -> list:
    if not trip.route or not trip.route.stops:
        return []

    events_triggered = []
    sim_tag = "[DEMO SIM] " if is_simulated else ""
    bus_label = trip.bus.bus_number if trip.bus else f"Bus #{trip.bus_id}"

    for idx, stop in enumerate(trip.route.stops):
        radius = float(stop.geofence_radius_m or current_app.config.get("GEOFENCE_DEFAULT_RADIUS_METERS", 150.0))
        dist = haversine_meters(lat, lng, stop.latitude, stop.longitude)

        # Approaching zone: within 2.5x radius (min 350m)
        approach_radius = max(350.0, radius * 2.5)
        if dist <= approach_radius and dist > radius:
            existing = GeofenceEvent.query.filter_by(
                trip_id=trip.id, route_stop_id=stop.id, event_type="approaching"
            ).first()
            if not existing:
                db.session.add(
                    GeofenceEvent(trip_id=trip.id, bus_id=trip.bus_id, route_stop_id=stop.id, event_type="approaching")
                )
                notify_bus_stakeholders(
                    bus_id=trip.bus_id,
                    title=f"{sim_tag}{bus_label} Approaching {stop.stop_name}",
                    message=f"{bus_label} is approximately {dist:.0f}m away from {stop.stop_name}.",
                    notification_type="bus_approaching",
                    severity="info",
                    trip_id=trip.id,
                    is_simulated=is_simulated,
                    include_admins=False,
                    metadata={"stop_id": stop.id, "stop_name": stop.stop_name},
                )
                events_triggered.append({"stop": stop.stop_name, "event": "approaching"})

        # Inside stop geofence
        if dist <= radius:
            existing_enter = GeofenceEvent.query.filter_by(
                trip_id=trip.id, route_stop_id=stop.id, event_type="enter"
            ).first()
            if not existing_enter:
                db.session.add(
                    GeofenceEvent(trip_id=trip.id, bus_id=trip.bus_id, route_stop_id=stop.id, event_type="enter")
                )
                trip.current_stop_index = max(trip.current_stop_index or 0, idx + 1)
                notify_bus_stakeholders(
                    bus_id=trip.bus_id,
                    title=f"{sim_tag}{bus_label} Arrived at {stop.stop_name}",
                    message=f"{bus_label} has entered the geofence for {stop.stop_name}.",
                    notification_type="bus_arrived",
                    severity="success",
                    trip_id=trip.id,
                    is_simulated=is_simulated,
                    include_admins=True,
                    metadata={"stop_id": stop.id, "stop_name": stop.stop_name},
                )
                events_triggered.append({"stop": stop.stop_name, "event": "enter"})
        else:
            # Check exit if previously entered and now sufficiently outside
            entered = GeofenceEvent.query.filter_by(
                trip_id=trip.id, route_stop_id=stop.id, event_type="enter"
            ).first()
            if entered and dist > radius * 1.4:
                exited = GeofenceEvent.query.filter_by(
                    trip_id=trip.id, route_stop_id=stop.id, event_type="exit"
                ).first()
                if not exited:
                    db.session.add(
                        GeofenceEvent(trip_id=trip.id, bus_id=trip.bus_id, route_stop_id=stop.id, event_type="exit")
                    )
                    events_triggered.append({"stop": stop.stop_name, "event": "exit"})

    return events_triggered


def get_bus_tracking_snapshot(bus: Bus) -> Dict[str, Any]:
    """Return authoritative live/stale/offline/simulated snapshot for a bus."""
    stale_sec = int(current_app.config.get("GPS_STALE_THRESHOLD_SECONDS", 120))
    active_trip = (
        Trip.query.filter(Trip.bus_id == bus.id, Trip.status.in_(["active", "delayed", "paused"]))
        .order_by(Trip.started_at.desc(), Trip.id.desc())
        .first()
    )

    latest_gps = None
    if active_trip:
        latest_gps = (
            GpsLocation.query.filter_by(trip_id=active_trip.id)
            .order_by(GpsLocation.recorded_at.desc(), GpsLocation.id.desc())
            .first()
        )

    gps_status = "offline"
    age_seconds = None
    is_live_gps = False
    is_simulated = bool(active_trip and active_trip.is_simulated)

    if active_trip and latest_gps:
        age_seconds = max(0, int((utcnow() - latest_gps.recorded_at).total_seconds()))
        if latest_gps.is_simulated or active_trip.is_simulated:
            gps_status = "simulated"
            is_simulated = True
        elif age_seconds <= stale_sec:
            gps_status = "live"
            is_live_gps = True
        else:
            gps_status = "stale"
    elif active_trip:
        gps_status = "waiting_gps"

    next_stop = None
    if bus.route and bus.route.stops:
        idx = active_trip.current_stop_index if active_trip else 0
        if idx < len(bus.route.stops):
            next_stop = bus.route.stops[idx].to_dict()

    eta_info = None
    if bus.route:
        rem_km = calculate_remaining_distance_km(
            latest_gps.latitude if latest_gps else None,
            latest_gps.longitude if latest_gps else None,
            bus.route,
        )
        eta_info = predict_trip_eta_and_delay(
            route=bus.route,
            bus_id=bus.id,
            trip_id=active_trip.id if active_trip else None,
            remaining_distance_km=rem_km,
            current_speed_kmh=latest_gps.speed_kmh if latest_gps else 0.0,
            persist=False,
        )

    assigned_count = StudentBusAssignment.query.filter_by(bus_id=bus.id, is_active=True).count()
    boarded_count = 0
    if active_trip:
        boarded_ids = {
            r.student_id
            for r in BoardingRecord.query.filter_by(trip_id=active_trip.id, boarding_status="boarded").all()
        }
        alighted_ids = {
            r.student_id
            for r in BoardingRecord.query.filter_by(trip_id=active_trip.id, boarding_status="alighted").all()
        }
        boarded_count = len(boarded_ids - alighted_ids)

    occupancy_pct = round((boarded_count / bus.capacity) * 100, 1) if bus.capacity else 0.0

    return {
        "bus_id": bus.id,
        "bus_number": bus.bus_number,
        "registration_number": bus.registration_number,
        "model": bus.model,
        "capacity": bus.capacity,
        "assigned_students_count": assigned_count,
        "boarded_count": boarded_count,
        "occupancy_pct": min(100.0, occupancy_pct),
        "bus_status": bus.status,
        "driver_id": bus.driver_id,
        "driver_name": bus.driver.user.full_name if bus.driver and bus.driver.user else "Unassigned",
        "driver_phone": bus.driver.user.phone if bus.driver and bus.driver.user else None,
        "route_id": bus.route_id,
        "route_name": bus.route.name if bus.route else "Unassigned",
        "route_code": bus.route.route_code if bus.route else None,
        "route_stops": [s.to_dict() for s in bus.route.stops] if bus.route else [],
        "polyline_points": (bus.route.polyline_points or []) if bus.route else [],
        "active_trip_id": active_trip.id if active_trip else None,
        "active_trip_code": active_trip.trip_code if active_trip else None,
        "trip_status": active_trip.status if active_trip else "idle",
        "delay_minutes": active_trip.delay_minutes if active_trip else 0,
        "gps_status": gps_status,
        "is_live_gps": is_live_gps,
        "is_simulated": is_simulated,
        "is_deviation": bool(latest_gps and latest_gps.is_deviation),
        "deviation_distance_m": round(latest_gps.deviation_distance_m or 0.0, 1) if latest_gps else 0.0,
        "gps_age_seconds": age_seconds,
        "latest_gps": latest_gps.to_dict() if latest_gps else None,
        "next_stop": next_stop,
        "eta_prediction": eta_info,
    }
