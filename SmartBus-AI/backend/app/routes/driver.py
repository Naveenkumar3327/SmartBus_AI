import uuid
from datetime import datetime

from flask import Blueprint, jsonify, render_template, request
from flask_login import current_user

from backend.app.models.analytics import HistoricalTripData
from backend.app.models.fleet import Bus, StudentBusAssignment
from backend.app.models.tracking import BoardingRecord, Trip
from backend.app.models.user import utcnow
from backend.app.services.notification_service import notify_admins, notify_bus_stakeholders
from backend.app.services.qr_service import verify_and_record_boarding
from backend.app.services.simulation_service import simulation_manager
from backend.app.services.tracking_service import get_bus_tracking_snapshot, record_gps_update
from backend.app.utils.decorators import role_required
from backend.app.utils.validators import sanitize_text, validate_coordinates
from backend.extensions import db

driver_bp = Blueprint("driver", __name__, url_prefix="/driver")


def _build_driver_context():
    driver = current_user.driver_profile
    bus = driver.assigned_buses.first() if driver else None
    active_trip = (
        Trip.query.filter(Trip.driver_id == driver.id, Trip.status.in_(["active", "delayed", "paused"]))
        .order_by(Trip.started_at.desc())
        .first()
        if driver
        else None
    )
    snapshot = get_bus_tracking_snapshot(bus) if bus else None
    trip_history = driver.trips.order_by(Trip.created_at.desc()).limit(20).all() if driver else []
    assigned_students = []
    if bus:
        assigns = StudentBusAssignment.query.filter_by(bus_id=bus.id, is_active=True).all()
        for a in assigns:
            if a.student:
                boarded_now = False
                alighted_now = False
                if active_trip:
                    boarded_now = (
                        BoardingRecord.query.filter_by(
                            student_id=a.student.id, trip_id=active_trip.id, boarding_status="boarded"
                        ).first()
                        is not None
                    )
                    alighted_now = (
                        BoardingRecord.query.filter_by(
                            student_id=a.student.id, trip_id=active_trip.id, boarding_status="alighted"
                        ).first()
                        is not None
                    )
                assigned_students.append(
                    {
                        "id": a.student.id,
                        "student_code": a.student.student_code,
                        "full_name": a.student.full_name,
                        "class_grade": a.student.class_grade,
                        "pickup_label": a.pickup_label or (a.pickup_stop.stop_name if a.pickup_stop else "Main Stop"),
                        "dropoff_label": a.dropoff_label or (a.dropoff_stop.stop_name if a.dropoff_stop else "Campus"),
                        "parent_contact_phone": a.student.parent_contact_phone,
                        "qr_token": a.student.qr_token,
                        "boarded": boarded_now,
                        "alighted": alighted_now,
                    }
                )

    today_start = utcnow().replace(hour=0, minute=0, second=0, microsecond=0)
    today_trips = driver.trips.filter(Trip.created_at >= today_start).all() if driver else []
    daily_summary = {
        "trips_today": len(today_trips),
        "completed_today": sum(1 for t in today_trips if t.status == "completed"),
        "distance_today_km": round(sum(t.distance_covered_km or 0.0 for t in today_trips), 2),
        "boarded_count": snapshot["boarded_count"] if snapshot else 0,
        "capacity": bus.capacity if bus else 0,
    }
    return driver, bus, active_trip, snapshot, daily_summary, trip_history, assigned_students


@driver_bp.route("/")
@driver_bp.route("/dashboard")
@role_required("driver")
def dashboard():
    driver, bus, active_trip, snapshot, daily_summary, trip_history, assigned_students = _build_driver_context()
    return render_template(
        "driver/dashboard.html",
        driver=driver,
        bus=bus,
        active_trip=active_trip,
        snapshot=snapshot,
        daily_summary=daily_summary,
        trip_history=[t.to_dict() for t in trip_history],
        assigned_students=assigned_students,
    )


@driver_bp.route("/api/dashboard")
@role_required("driver")
def api_driver_dashboard():
    driver, bus, active_trip, snapshot, daily_summary, trip_history, assigned_students = _build_driver_context()
    return jsonify(
        {
            "driver": driver.to_dict() if driver else None,
            "bus": bus.to_dict() if bus else None,
            "route": bus.route.to_dict() if bus and bus.route else None,
            "active_trip": active_trip.to_dict() if active_trip else None,
            "snapshot": snapshot,
            "daily_summary": daily_summary,
            "trip_history": [t.to_dict() for t in trip_history],
            "assigned_students": assigned_students,
        }
    )


@driver_bp.route("/api/trip/start", methods=["POST"])
@role_required("driver")
def api_start_trip():
    driver = current_user.driver_profile
    if not driver:
        return jsonify({"error": "Driver profile not found."}), 404

    bus = driver.assigned_buses.first()
    if not bus:
        return jsonify({"error": "No bus is currently assigned to your driver profile."}), 400
    if not bus.route_id or not bus.route:
        return jsonify({"error": "Assigned bus does not have an assigned route."}), 400

    existing_driver_trip = Trip.query.filter(
        Trip.driver_id == driver.id, Trip.status.in_(["active", "delayed", "paused"])
    ).first()
    if existing_driver_trip:
        return jsonify({"error": "You already have an active trip in progress.", "trip": existing_driver_trip.to_dict()}), 409

    existing_bus_trip = Trip.query.filter(
        Trip.bus_id == bus.id, Trip.status.in_(["active", "delayed", "paused"])
    ).first()
    if existing_bus_trip:
        return jsonify({"error": "This bus already has an active trip.", "trip": existing_bus_trip.to_dict()}), 409

    data = request.get_json(silent=True) or {}
    trip_type = sanitize_text(data.get("trip_type") or "morning_pickup", 40)
    lat = data.get("latitude")
    lng = data.get("longitude")

    trip = Trip(
        trip_code=f"TRP-{bus.bus_number}-{uuid.uuid4().hex[:6].upper()}",
        bus_id=bus.id,
        driver_id=driver.id,
        route_id=bus.route_id,
        trip_type=trip_type,
        status="active",
        is_simulated=False,
        started_at=utcnow(),
        scheduled_start=utcnow(),
    )
    if lat is not None and lng is not None:
        ok, _ = validate_coordinates(lat, lng)
        if ok:
            trip.start_latitude = float(lat)
            trip.start_longitude = float(lng)

    bus.status = "active"
    driver.availability_status = "on_trip"
    db.session.add(trip)
    db.session.commit()

    if trip.start_latitude is not None and trip.start_longitude is not None:
        record_gps_update(trip, trip.start_latitude, trip.start_longitude, speed_kmh=0.0, is_simulated=False)

    notify_bus_stakeholders(
        bus_id=bus.id,
        title=f"Bus Started: {bus.bus_number}",
        message=f"Driver {current_user.full_name} started {bus.route.name} ({trip.trip_code}).",
        notification_type="bus_started",
        severity="success",
        trip_id=trip.id,
        include_admins=False,
    )
    notify_admins(
        title=f"Driver Started Trip: {bus.bus_number}",
        message=f"{current_user.full_name} started trip {trip.trip_code} on {bus.route.name}.",
        notification_type="driver_started_trip",
        severity="info",
        bus_id=bus.id,
        trip_id=trip.id,
    )

    return jsonify({"message": "Trip started successfully.", "trip": trip.to_dict(), "snapshot": get_bus_tracking_snapshot(bus)}), 201


@driver_bp.route("/api/trip/end", methods=["POST"])
@role_required("driver")
def api_end_trip():
    driver = current_user.driver_profile
    if not driver:
        return jsonify({"error": "Driver profile not found."}), 404

    trip = Trip.query.filter(Trip.driver_id == driver.id, Trip.status.in_(["active", "delayed", "paused"])).first()
    if not trip:
        return jsonify({"error": "No active trip found to end."}), 404

    data = request.get_json(silent=True) or {}
    lat = data.get("latitude")
    lng = data.get("longitude")

    if lat is not None and lng is not None:
        ok, _ = validate_coordinates(lat, lng)
        if ok:
            trip.end_latitude = float(lat)
            trip.end_longitude = float(lng)
            record_gps_update(trip, trip.end_latitude, trip.end_longitude, speed_kmh=0.0, is_simulated=trip.is_simulated)

    now = utcnow()
    trip.ended_at = now
    trip.status = "completed"
    if trip.bus:
        trip.bus.status = "idle"
        trip.bus.odometer_km = round((trip.bus.odometer_km or 0.0) + (trip.distance_covered_km or 0.0), 2)
    driver.availability_status = "available"

    # Persist completed trip metrics for AI training pipeline (only real non-simulated trips or clearly tracked)
    if trip.started_at and trip.route and not trip.is_simulated:
        actual_min = max(1.0, (now - trip.started_at).total_seconds() / 60.0)
        sched_min = float(trip.route.estimated_duration_min or 30.0)
        delay_min = max(0.0, actual_min - sched_min)
        hist = HistoricalTripData(
            route_id=trip.route_id,
            bus_id=trip.bus_id,
            trip_id=trip.id,
            day_of_week=trip.started_at.weekday(),
            departure_hour=trip.started_at.hour,
            distance_km=float(trip.distance_covered_km or trip.route.total_distance_km or 10.0),
            traffic_level="moderate",
            weather_condition="clear",
            stop_count=len(trip.route.stops) if trip.route.stops else 4,
            scheduled_duration_min=sched_min,
            actual_duration_min=round(actual_min, 2),
            delay_minutes=round(delay_min, 2),
            was_delayed=delay_min > 5.0,
            recorded_date=trip.started_at.date(),
        )
        db.session.add(hist)

    db.session.commit()

    bus_num = trip.bus.bus_number if trip.bus else f"Bus #{trip.bus_id}"
    notify_bus_stakeholders(
        bus_id=trip.bus_id,
        title=f"Trip Completed: {bus_num}",
        message=f"Trip {trip.trip_code} has arrived safely and is now completed.",
        notification_type="trip_completed",
        severity="success",
        trip_id=trip.id,
        is_simulated=trip.is_simulated,
        include_admins=False,
    )
    notify_admins(
        title=f"Driver Ended Trip: {bus_num}",
        message=f"{current_user.full_name} completed trip {trip.trip_code}. Distance: {trip.distance_covered_km:.2f} km.",
        notification_type="driver_ended_trip",
        severity="info",
        bus_id=trip.bus_id,
        trip_id=trip.id,
        is_simulated=trip.is_simulated,
    )

    return jsonify({"message": "Trip completed successfully.", "trip": trip.to_dict()})


@driver_bp.route("/api/trip/pause", methods=["POST"])
@role_required("driver")
def api_pause_trip():
    driver = current_user.driver_profile
    if not driver:
        return jsonify({"error": "Driver profile not found."}), 404
    trip = Trip.query.filter(Trip.driver_id == driver.id, Trip.status.in_(["active", "delayed"])).first()
    if not trip:
        return jsonify({"error": "No active trip found to pause."}), 404
    trip.status = "paused"
    db.session.commit()
    return jsonify({"message": "Trip paused.", "trip": trip.to_dict(), "snapshot": get_bus_tracking_snapshot(trip.bus)})


@driver_bp.route("/api/trip/resume", methods=["POST"])
@role_required("driver")
def api_resume_trip():
    driver = current_user.driver_profile
    if not driver:
        return jsonify({"error": "Driver profile not found."}), 404
    trip = Trip.query.filter(Trip.driver_id == driver.id, Trip.status == "paused").first()
    if not trip:
        return jsonify({"error": "No paused trip found to resume."}), 404
    trip.status = "active"
    db.session.commit()
    return jsonify({"message": "Trip resumed.", "trip": trip.to_dict(), "snapshot": get_bus_tracking_snapshot(trip.bus)})


@driver_bp.route("/api/gps", methods=["POST"])
@role_required("driver")
def api_post_gps():
    driver = current_user.driver_profile
    if not driver:
        return jsonify({"error": "Driver profile not found."}), 404

    trip = Trip.query.filter(Trip.driver_id == driver.id, Trip.status.in_(["active", "delayed"])).first()
    if not trip:
        return jsonify({"error": "Start a trip before transmitting GPS coordinates."}), 400

    data = request.get_json(silent=True) or {}
    try:
        snapshot = record_gps_update(
            trip=trip,
            latitude=data.get("latitude"),
            longitude=data.get("longitude"),
            speed_kmh=data.get("speed_kmh", 0.0),
            heading=data.get("heading", 0.0),
            accuracy_m=data.get("accuracy_m"),
            is_simulated=False,
        )
        return jsonify({"message": "GPS updated.", "snapshot": snapshot})
    except ValueError as exc:
        return jsonify({"error": str(exc)}), 400


@driver_bp.route("/api/boarding/verify", methods=["POST"])
@role_required("driver")
def api_verify_boarding():
    driver = current_user.driver_profile
    if not driver:
        return jsonify({"error": "Driver profile not found."}), 404

    trip = Trip.query.filter(Trip.driver_id == driver.id, Trip.status.in_(["active", "delayed"])).first()
    if not trip:
        return jsonify({"error": "An active trip is required before verifying student boarding."}), 400

    data = request.get_json(silent=True) or {}
    raw_qr = sanitize_text(data.get("qr_payload"), 255)
    boarding_status = sanitize_text(data.get("boarding_status") or "boarded", 20).lower()
    ok, payload, status_code = verify_and_record_boarding(
        raw_qr=raw_qr,
        driver=driver,
        trip=trip,
        boarding_status=boarding_status,
        latitude=data.get("latitude"),
        longitude=data.get("longitude"),
    )
    return jsonify(payload), status_code


@driver_bp.route("/api/demo-gps", methods=["POST"])
@role_required("driver")
def api_driver_demo_gps_step():
    """Clearly labeled DEMO GPS SIMULATION endpoint when physical GPS hardware is unavailable."""
    driver = current_user.driver_profile
    if not driver:
        return jsonify({"error": "Driver profile not found."}), 404
    bus = driver.assigned_buses.first()
    if not bus or not bus.route:
        return jsonify({"error": "Assigned bus and route required for demo simulation."}), 400

    trip = Trip.query.filter(Trip.driver_id == driver.id, Trip.status.in_(["active", "delayed"])).first()
    if not trip:
        trip = simulation_manager.start_demo_trip_for_bus(bus)
    elif not trip.is_simulated:
        return jsonify({"error": "Cannot inject simulated coordinates into a real GPS trip."}), 409

    waypoints = simulation_manager._get_route_waypoints(bus)
    if not waypoints:
        return jsonify({"error": "Route has no waypoints to simulate."}), 400

    t = simulation_manager._progress.get(trip.id, 0.1) + 0.12
    if t >= 1.0:
        t = 0.08
    simulation_manager._progress[trip.id] = t
    lat, lng, heading = simulation_manager._interpolate_point(waypoints, t)
    snap = record_gps_update(
        trip=trip,
        latitude=lat,
        longitude=lng,
        speed_kmh=32.0,
        heading=heading,
        accuracy_m=5.0,
        is_simulated=True,
    )
    return jsonify({"message": "Simulated GPS step transmitted (DEMO SIMULATION MODE).", "snapshot": snap})
