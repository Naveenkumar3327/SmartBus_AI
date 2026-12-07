from flask import Blueprint, Response, current_app, jsonify, request
from flask_login import current_user, login_required

from backend.app.ai.predictor import calculate_remaining_distance_km, predict_trip_eta_and_delay
from backend.app.models.fleet import Bus, Route, StudentBusAssignment
from backend.app.models.tracking import EmergencyAlert, Notification, Trip
from backend.app.services.notification_service import notify_admins
from backend.app.services.report_service import REPORT_TYPES, export_report_csv, export_report_pdf
from backend.app.services.simulation_service import simulation_manager
from backend.app.services.tracking_service import get_bus_tracking_snapshot
from backend.app.utils.decorators import role_required
from backend.app.utils.validators import sanitize_text, validate_coordinates
from backend.extensions import db, socketio

api_bp = Blueprint("api", __name__, url_prefix="/api")


def _authorized_buses_for_user():
    if current_user.role == "admin":
        return Bus.query.order_by(Bus.bus_number.asc()).all()
    if current_user.role == "driver" and current_user.driver_profile:
        return current_user.driver_profile.assigned_buses.all()
    if current_user.role == "parent" and current_user.parent_profile:
        sids = [s.id for s in current_user.parent_profile.students.all()]
        if not sids:
            return []
        bus_ids = {
            a.bus_id
            for a in StudentBusAssignment.query.filter(
                StudentBusAssignment.student_id.in_(sids), StudentBusAssignment.is_active.is_(True)
            ).all()
        }
        return Bus.query.filter(Bus.id.in_(bus_ids)).all() if bus_ids else []
    if current_user.role == "student" and current_user.student_profile:
        assign = current_user.student_profile.assignment
        if assign and assign.is_active and assign.bus:
            return [assign.bus]
    return []


@api_bp.route("/tracking/buses")
@login_required
def api_tracking_buses():
    route_id = request.args.get("route_id", type=int)
    status_filter = sanitize_text(request.args.get("status"), 30).lower()
    search = sanitize_text(request.args.get("search"), 80).lower()

    buses = _authorized_buses_for_user()
    snapshots = []
    for b in buses:
        if route_id and b.route_id != route_id:
            continue
        snap = get_bus_tracking_snapshot(b)
        if status_filter and status_filter != "all":
            if status_filter == "active" and snap["trip_status"] not in ("active", "delayed"):
                continue
            elif status_filter == "inactive" and snap["trip_status"] in ("active", "delayed"):
                continue
        if search:
            haystack = f"{snap['bus_number']} {snap['registration_number']} {snap['driver_name']} {snap['route_name']}".lower()
            if search not in haystack:
                continue
        snapshots.append(snap)

    return jsonify({"buses": snapshots, "count": len(snapshots), "sim_running": simulation_manager.is_running})


@api_bp.route("/tracking/buses/<int:bus_id>")
@login_required
def api_tracking_bus_detail(bus_id: int):
    authorized = {b.id: b for b in _authorized_buses_for_user()}
    bus = authorized.get(bus_id)
    if not bus:
        return jsonify({"error": "Not authorized to track this bus or bus not found."}), 403
    return jsonify({"bus": get_bus_tracking_snapshot(bus)})


# --- NOTIFICATIONS ---
@api_bp.route("/notifications")
@login_required
def api_list_notifications():
    filter_type = sanitize_text(request.args.get("type"), 50)
    unread_only = request.args.get("unread_only", "").lower() in ("1", "true")

    query = Notification.query.filter_by(user_id=current_user.id)
    if filter_type and filter_type != "all":
        query = query.filter_by(notification_type=filter_type)
    if unread_only:
        query = query.filter_by(is_read=False)

    items = query.order_by(Notification.created_at.desc()).limit(60).all()
    unread_count = Notification.query.filter_by(user_id=current_user.id, is_read=False).count()
    return jsonify({"items": [n.to_dict() for n in items], "unread_count": unread_count})


@api_bp.route("/notifications/<int:notif_id>/read", methods=["POST"])
@login_required
def api_mark_notification_read(notif_id: int):
    notif = db.session.get(Notification, notif_id)
    if not notif or notif.user_id != current_user.id:
        return jsonify({"error": "Notification not found."}), 404
    notif.is_read = True
    db.session.commit()
    return jsonify({"message": "Marked as read.", "notification": notif.to_dict()})


@api_bp.route("/notifications/read-all", methods=["POST"])
@login_required
def api_mark_all_read():
    Notification.query.filter_by(user_id=current_user.id, is_read=False).update({"is_read": True})
    db.session.commit()
    return jsonify({"message": "All notifications marked as read."})


@api_bp.route("/notifications/preferences", methods=["GET", "POST"])
@login_required
def api_notification_preferences():
    if request.method == "GET":
        return jsonify({"preferences": current_user.notification_preferences or {}})

    data = request.get_json(silent=True) or {}
    prefs = dict(current_user.notification_preferences or {})
    allowed_keys = {
        "bus_started",
        "bus_approaching",
        "bus_arrived",
        "bus_delayed",
        "route_changed",
        "trip_completed",
        "emergency_alert",
        "browser_push",
    }
    for k in allowed_keys:
        if k in data:
            prefs[k] = bool(data[k])
    current_user.notification_preferences = prefs
    db.session.commit()
    return jsonify({"message": "Notification preferences saved.", "preferences": prefs})


# --- EMERGENCY SOS ---
@api_bp.route("/emergency/sos", methods=["POST"])
@login_required
def api_emergency_sos():
    data = request.get_json(silent=True) or {}
    alert_type = sanitize_text(data.get("alert_type") or "sos", 40)
    message = sanitize_text(data.get("message") or f"Emergency SOS triggered by {current_user.full_name} ({current_user.role}).", 500)

    bus_id = data.get("bus_id")
    trip_id = data.get("trip_id")
    if current_user.role == "driver" and current_user.driver_profile:
        bus = current_user.driver_profile.assigned_buses.first()
        if bus and not bus_id:
            bus_id = bus.id
        active_trip = Trip.query.filter(
            Trip.driver_id == current_user.driver_profile.id, Trip.status.in_(["active", "delayed"])
        ).first()
        if active_trip and not trip_id:
            trip_id = active_trip.id
    elif current_user.role == "parent" and current_user.parent_profile and not bus_id:
        for stu in current_user.parent_profile.students.all():
            if stu.assignment and stu.assignment.is_active:
                bus_id = stu.assignment.bus_id
                break
    elif current_user.role == "student" and current_user.student_profile and not bus_id:
        if current_user.student_profile.assignment:
            bus_id = current_user.student_profile.assignment.bus_id

    lat = data.get("latitude")
    lng = data.get("longitude")
    if lat is not None and lng is not None:
        ok, _ = validate_coordinates(lat, lng)
        if not ok:
            lat, lng = None, None
        else:
            lat, lng = float(lat), float(lng)

    alert = EmergencyAlert(
        triggered_by_user_id=current_user.id,
        bus_id=int(bus_id) if bus_id else None,
        trip_id=int(trip_id) if trip_id else None,
        severity="critical",
        alert_type=alert_type,
        message=message,
        latitude=lat,
        longitude=lng,
        status="open",
    )
    db.session.add(alert)
    db.session.commit()

    notify_admins(
        title=f"EMERGENCY SOS: {alert_type.upper()}",
        message=message,
        notification_type="emergency_alert",
        severity="danger",
        bus_id=alert.bus_id,
        trip_id=alert.trip_id,
        metadata={"alert_id": alert.id, "lat": lat, "lng": lng},
    )

    try:
        socketio.emit("emergency:new", alert.to_dict(), room="role_admin")
    except Exception:
        pass

    return jsonify({"message": "Emergency alert transmitted to fleet administration.", "alert": alert.to_dict()}), 201


# --- AI PREDICTION ---
@api_bp.route("/ai/predict")
@login_required
def api_ai_predict():
    bus_id = request.args.get("bus_id", type=int)
    route_id = request.args.get("route_id", type=int)
    traffic = sanitize_text(request.args.get("traffic_level") or "moderate", 20).lower()
    weather = sanitize_text(request.args.get("weather_condition") or "clear", 20).lower()
    persist = request.args.get("persist", "").lower() in ("1", "true")

    authorized_buses = {b.id: b for b in _authorized_buses_for_user()}
    bus = None
    route = None

    if bus_id:
        bus = authorized_buses.get(bus_id)
        if not bus:
            return jsonify({"error": "Not authorized for this bus."}), 403
        route = bus.route
    elif route_id:
        if current_user.role == "admin":
            route = db.session.get(Route, route_id)
        else:
            for b in authorized_buses.values():
                if b.route_id == route_id:
                    bus = b
                    route = b.route
                    break
            if not route:
                return jsonify({"error": "Not authorized for this route."}), 403
    else:
        return jsonify({"error": "Provide bus_id or route_id."}), 400

    if not route:
        return jsonify({"error": "No route found for prediction."}), 404

    snap = get_bus_tracking_snapshot(bus) if bus else None
    lat = snap["latest_gps"]["latitude"] if snap and snap.get("latest_gps") else None
    lng = snap["latest_gps"]["longitude"] if snap and snap.get("latest_gps") else None
    spd = snap["latest_gps"]["speed_kmh"] if snap and snap.get("latest_gps") else 0.0
    rem_km = calculate_remaining_distance_km(lat, lng, route)

    result = predict_trip_eta_and_delay(
        route=route,
        bus_id=bus.id if bus else 0,
        trip_id=snap["active_trip_id"] if snap else None,
        remaining_distance_km=rem_km,
        current_speed_kmh=spd,
        traffic_level=traffic,
        weather_condition=weather,
        persist=persist and (bus is not None),
    )
    return jsonify({"prediction": result})


# --- REPORTS EXPORT ---
@api_bp.route("/reports/export")
@role_required("admin")
def api_export_report():
    report_type = sanitize_text(request.args.get("type") or "daily_trips", 50)
    fmt = sanitize_text(request.args.get("format") or "csv", 10).lower()
    if report_type not in REPORT_TYPES:
        return jsonify({"error": "Unknown report type."}), 400

    if fmt == "pdf":
        filename, content = export_report_pdf(report_type)
        return Response(
            content,
            mimetype="application/pdf",
            headers={"Content-Disposition": f'attachment; filename="{filename}"'},
        )

    filename, content = export_report_csv(report_type)
    return Response(
        content,
        mimetype="text/csv; charset=utf-8",
        headers={"Content-Disposition": f'attachment; filename="{filename}"'},
    )


# --- DEMO SIMULATION MODE (CLEARLY LABELED) ---
@api_bp.route("/simulation/toggle", methods=["POST"])
@role_required("admin")
def api_toggle_simulation():
    data = request.get_json(silent=True) or {}
    action = data.get("action")
    if action == "start" or (action is None and not simulation_manager.is_running):
        res = simulation_manager.start_background_loop(current_app._get_current_object(), interval_seconds=4.0)
        # Immediately perform one step so UI shows moving buses right away
        snapshots = simulation_manager.step_all_simulated_trips(step_delta=0.06)
        res["updated_count"] = len(snapshots)
        return jsonify(res)
    else:
        res = simulation_manager.stop_background_loop()
        return jsonify(res)


@api_bp.route("/simulation/step", methods=["POST"])
@role_required("admin")
def api_step_simulation():
    snapshots = simulation_manager.step_all_simulated_trips(step_delta=0.08)
    return jsonify({"message": "Simulated GPS step completed (DEMO SIMULATION MODE).", "buses": snapshots})
