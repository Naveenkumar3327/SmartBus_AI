import secrets
from datetime import date, datetime, timedelta

from flask import Blueprint, current_app, jsonify, render_template, request
from flask_login import current_user
from sqlalchemy import func, or_

from backend.app.ai.pipeline import get_model_metadata, train_models
from backend.app.ai.predictor import predict_trip_eta_and_delay
from backend.app.models.analytics import HistoricalTripData, PredictionRecord
from backend.app.models.fleet import Bus, MaintenanceRecord, Route, RouteStop, StudentBusAssignment
from backend.app.models.tracking import BoardingRecord, EmergencyAlert, Notification, Trip
from backend.app.models.user import Driver, Parent, Student, User, utcnow
from backend.app.services.notification_service import create_notification, notify_bus_stakeholders
from backend.app.services.qr_service import generate_student_qr_base64
from backend.app.services.simulation_service import simulation_manager
from backend.app.services.tracking_service import get_bus_tracking_snapshot
from backend.app.utils.decorators import role_required
from backend.app.utils.validators import haversine_meters, sanitize_text, validate_email
from backend.extensions import db

admin_bp = Blueprint("admin", __name__, url_prefix="/admin")


def _compute_overview_stats():
    today_start = utcnow().replace(hour=0, minute=0, second=0, microsecond=0)
    active_trips = Trip.query.filter(Trip.status.in_(["active", "delayed"])).all()
    active_trip_ids = [t.id for t in active_trips]
    travelling_count = 0
    if active_trip_ids:
        boarded_ids = {
            r.student_id
            for r in BoardingRecord.query.filter(
                BoardingRecord.trip_id.in_(active_trip_ids), BoardingRecord.boarding_status == "boarded"
            ).all()
        }
        alighted_ids = {
            r.student_id
            for r in BoardingRecord.query.filter(
                BoardingRecord.trip_id.in_(active_trip_ids), BoardingRecord.boarding_status == "alighted"
            ).all()
        }
        travelling_count = len(boarded_ids - alighted_ids)

    return {
        "total_buses": Bus.query.count(),
        "active_buses": Bus.query.filter_by(status="active").count(),
        "idle_buses": Bus.query.filter_by(status="idle").count(),
        "maintenance_buses": Bus.query.filter_by(status="maintenance").count(),
        "total_drivers": Driver.query.count(),
        "total_students": Student.query.count(),
        "total_parents": Parent.query.count(),
        "total_routes": Route.query.count(),
        "students_travelling": travelling_count,
        "active_trips": len(active_trips),
        "delayed_buses": Trip.query.filter(
            (Trip.status == "delayed") | ((Trip.status == "active") & (Trip.delay_minutes > 5))
        ).count(),
        "completed_trips": Trip.query.filter_by(status="completed").count(),
        "today_trips": Trip.query.filter(Trip.created_at >= today_start).count(),
        "emergency_alerts": EmergencyAlert.query.filter(EmergencyAlert.status != "resolved").count(),
    }


def _weekly_trip_chart_data():
    today = utcnow().date()
    labels = []
    completed_counts = []
    delayed_counts = []
    for i in range(6, -1, -1):
        d = today - timedelta(days=i)
        labels.append(d.strftime("%a %d"))
        day_start = datetime.combine(d, datetime.min.time())
        day_end = day_start + timedelta(days=1)
        completed = Trip.query.filter(
            Trip.created_at >= day_start, Trip.created_at < day_end, Trip.status == "completed"
        ).count()
        delayed = Trip.query.filter(
            Trip.created_at >= day_start,
            Trip.created_at < day_end,
            or_(Trip.status == "delayed", Trip.delay_minutes > 5),
        ).count()
        # Supplement with historical trip data for that date if live trips table has fewer days
        hist_total = HistoricalTripData.query.filter_by(recorded_date=d).count()
        hist_del = HistoricalTripData.query.filter_by(recorded_date=d, was_delayed=True).count()
        completed_counts.append(completed + max(0, hist_total - hist_del))
        delayed_counts.append(delayed + hist_del)
    return {"labels": labels, "on_time": completed_counts, "delayed": delayed_counts}


@admin_bp.route("/")
@admin_bp.route("/dashboard")
@role_required("admin")
def dashboard():
    stats = _compute_overview_stats()
    weekly_chart = _weekly_trip_chart_data()
    buses = Bus.query.order_by(Bus.bus_number.asc()).all()
    bus_snapshots = [get_bus_tracking_snapshot(b) for b in buses]
    recent_notifications = Notification.query.order_by(Notification.created_at.desc()).limit(6).all()
    recent_trips = Trip.query.order_by(Trip.created_at.desc()).limit(8).all()
    delayed_trips = (
        Trip.query.filter(or_(Trip.status == "delayed", Trip.delay_minutes > 5))
        .order_by(Trip.created_at.desc())
        .limit(5)
        .all()
    )
    open_alerts = EmergencyAlert.query.filter(EmergencyAlert.status != "resolved").order_by(
        EmergencyAlert.created_at.desc()
    ).all()
    routes = Route.query.all()
    route_perf = []
    for r in routes:
        hist = HistoricalTripData.query.filter_by(route_id=r.id).all()
        avg_dur = round(sum(h.actual_duration_min for h in hist) / len(hist), 1) if hist else r.estimated_duration_min
        delay_rate = round((sum(1 for h in hist if h.was_delayed) / len(hist)) * 100, 1) if hist else 0.0
        route_perf.append(
            {
                "id": r.id,
                "name": r.name,
                "route_code": r.route_code,
                "avg_duration": avg_dur,
                "scheduled": r.estimated_duration_min,
                "delay_rate": delay_rate,
                "bus_count": r.buses.count(),
            }
        )

    occupancy_chart = {
        "labels": [s["bus_number"] for s in bus_snapshots],
        "assigned": [s["assigned_students_count"] for s in bus_snapshots],
        "boarded": [s["boarded_count"] for s in bus_snapshots],
        "capacity": [s["capacity"] for s in bus_snapshots],
    }
    gps_summary = {
        "live": sum(1 for s in bus_snapshots if s["gps_status"] == "live"),
        "simulated": sum(1 for s in bus_snapshots if s["gps_status"] == "simulated"),
        "stale": sum(1 for s in bus_snapshots if s["gps_status"] == "stale"),
        "offline": sum(1 for s in bus_snapshots if s["gps_status"] in ("offline", "waiting_gps")),
    }

    return render_template(
        "admin/dashboard.html",
        stats=stats,
        weekly_chart=weekly_chart,
        occupancy_chart=occupancy_chart,
        gps_summary=gps_summary,
        bus_snapshots=bus_snapshots,
        recent_notifications=recent_notifications,
        recent_trips=recent_trips,
        delayed_trips=delayed_trips,
        open_alerts=open_alerts,
        route_perf=route_perf,
    )


@admin_bp.route("/live-tracking")
@role_required("admin")
def live_tracking():
    routes = Route.query.order_by(Route.name.asc()).all()
    buses = Bus.query.order_by(Bus.bus_number.asc()).all()
    snapshots = [get_bus_tracking_snapshot(b) for b in buses]
    return render_template(
        "admin/live_tracking.html",
        routes=[r.to_dict() for r in routes],
        snapshots=snapshots,
        sim_running=simulation_manager.is_running,
    )


@admin_bp.route("/buses")
@role_required("admin")
def buses_page():
    drivers = Driver.query.all()
    routes = Route.query.order_by(Route.name.asc()).all()
    upcoming_maintenance = (
        MaintenanceRecord.query.filter(MaintenanceRecord.next_due_date.isnot(None))
        .order_by(MaintenanceRecord.next_due_date.asc())
        .limit(10)
        .all()
    )
    return render_template(
        "admin/buses.html",
        drivers=[d.to_dict() for d in drivers],
        routes=[r.to_dict(include_stops=False) for r in routes],
        maintenance_records=[m.to_dict() for m in MaintenanceRecord.query.order_by(MaintenanceRecord.service_date.desc()).all()],
        upcoming_maintenance=[m.to_dict() for m in upcoming_maintenance],
    )


@admin_bp.route("/drivers")
@role_required("admin")
def drivers_page():
    buses = Bus.query.order_by(Bus.bus_number.asc()).all()
    return render_template("admin/drivers.html", buses=[b.to_dict() for b in buses])


@admin_bp.route("/students")
@role_required("admin")
def students_page():
    buses = Bus.query.order_by(Bus.bus_number.asc()).all()
    routes = Route.query.order_by(Route.name.asc()).all()
    parents = Parent.query.all()
    return render_template(
        "admin/students.html",
        buses=[b.to_dict() for b in buses],
        routes=[r.to_dict() for r in routes],
        parents=[p.to_dict() for p in parents],
    )


@admin_bp.route("/parents")
@role_required("admin")
def parents_page():
    students = Student.query.order_by(Student.full_name.asc()).all()
    return render_template("admin/parents.html", students=[s.to_dict() for s in students])


@admin_bp.route("/routes")
@role_required("admin")
def routes_page():
    buses = Bus.query.order_by(Bus.bus_number.asc()).all()
    return render_template("admin/routes.html", buses=[b.to_dict() for b in buses])


@admin_bp.route("/trips")
@role_required("admin")
def trips_page():
    buses = Bus.query.order_by(Bus.bus_number.asc()).all()
    trips = Trip.query.order_by(Trip.created_at.desc()).limit(100).all()
    return render_template(
        "admin/trips.html",
        buses=[b.to_dict() for b in buses],
        trips=[t.to_dict() for t in trips],
    )


@admin_bp.route("/notifications")
@role_required("admin")
def notifications_page():
    alerts = EmergencyAlert.query.order_by(EmergencyAlert.created_at.desc()).all()
    buses = Bus.query.order_by(Bus.bus_number.asc()).all()
    return render_template(
        "admin/notifications.html",
        emergency_alerts=[a.to_dict() for a in alerts],
        buses=[b.to_dict() for b in buses],
    )


@admin_bp.route("/ai-insights")
@role_required("admin")
def ai_insights_page():
    model_dir = current_app.config.get("AI_MODEL_DIR", "backend/app/ai/artifacts")
    model_meta = get_model_metadata(model_dir)
    sample_count = HistoricalTripData.query.count()
    buses = Bus.query.filter(Bus.route_id.isnot(None)).all()
    live_predictions = []
    for bus in buses:
        snap = get_bus_tracking_snapshot(bus)
        if snap.get("eta_prediction"):
            pred = snap["eta_prediction"]
            pred["bus_number"] = bus.bus_number
            pred["gps_status"] = snap["gps_status"]
            pred["is_deviation"] = snap["latest_gps"]["is_deviation"] if snap["latest_gps"] else False
            pred["deviation_meters"] = snap["latest_gps"]["deviation_distance_m"] if snap["latest_gps"] else 0.0
            live_predictions.append(pred)

    recent_preds = PredictionRecord.query.order_by(PredictionRecord.created_at.desc()).limit(20).all()
    routes = Route.query.all()
    route_trends = []
    for r in routes:
        hist = HistoricalTripData.query.filter_by(route_id=r.id).all()
        route_trends.append(
            {
                "route_name": r.name,
                "scheduled_min": r.estimated_duration_min,
                "avg_actual_min": round(sum(h.actual_duration_min for h in hist) / len(hist), 1)
                if hist
                else r.estimated_duration_min,
                "trips": len(hist),
                "delay_pct": round(sum(1 for h in hist if h.was_delayed) / len(hist) * 100, 1) if hist else 0.0,
            }
        )

    return render_template(
        "admin/ai_insights.html",
        model_meta=model_meta,
        sample_count=sample_count,
        live_predictions=live_predictions,
        recent_preds=[p.to_dict() for p in recent_preds],
        route_trends=route_trends,
    )


@admin_bp.route("/reports")
@role_required("admin")
def reports_page():
    stats = _compute_overview_stats()
    weekly = _weekly_trip_chart_data()
    return render_template("admin/reports.html", stats=stats, weekly=weekly)


@admin_bp.route("/settings")
@role_required("admin")
def settings_page():
    api_key = current_app.config.get("GOOGLE_MAPS_API_KEY", "")
    has_maps_key = bool(api_key and not api_key.startswith("your_"))
    config_info = {
        "has_maps_key": has_maps_key,
        "gps_stale_seconds": current_app.config.get("GPS_STALE_THRESHOLD_SECONDS", 120),
        "deviation_meters": current_app.config.get("ROUTE_DEVIATION_THRESHOLD_METERS", 350),
        "geofence_meters": current_app.config.get("GEOFENCE_DEFAULT_RADIUS_METERS", 150),
        "db_dialect": db.engine.dialect.name,
    }
    return render_template("admin/settings.html", config_info=config_info)


# ==================== ADMIN REST CRUD APIs ====================


@admin_bp.route("/api/overview")
@role_required("admin")
def api_overview():
    stats = _compute_overview_stats()
    weekly_chart = _weekly_trip_chart_data()
    buses = Bus.query.order_by(Bus.bus_number.asc()).all()
    bus_snapshots = [get_bus_tracking_snapshot(b) for b in buses]
    recent_trips = Trip.query.order_by(Trip.created_at.desc()).limit(10).all()
    delayed_trips = (
        Trip.query.filter(or_(Trip.status == "delayed", Trip.delay_minutes > 5))
        .order_by(Trip.created_at.desc())
        .limit(8)
        .all()
    )
    open_alerts = (
        EmergencyAlert.query.filter(EmergencyAlert.status != "resolved")
        .order_by(EmergencyAlert.created_at.desc())
        .all()
    )
    routes = Route.query.all()
    route_perf = []
    for r in routes:
        hist = HistoricalTripData.query.filter_by(route_id=r.id).all()
        avg_dur = round(sum(h.actual_duration_min for h in hist) / len(hist), 1) if hist else r.estimated_duration_min
        delay_rate = round((sum(1 for h in hist if h.was_delayed) / len(hist)) * 100, 1) if hist else 0.0
        route_perf.append(
            {
                "id": r.id,
                "name": r.name,
                "route_code": r.route_code,
                "avg_duration": avg_dur,
                "scheduled": r.estimated_duration_min,
                "delay_rate": delay_rate,
                "bus_count": r.buses.count(),
            }
        )
    occupancy_chart = {
        "labels": [s["bus_number"] for s in bus_snapshots],
        "assigned": [s["assigned_students_count"] for s in bus_snapshots],
        "boarded": [s["boarded_count"] for s in bus_snapshots],
        "capacity": [s["capacity"] for s in bus_snapshots],
    }
    gps_summary = {
        "live": sum(1 for s in bus_snapshots if s["gps_status"] == "live"),
        "simulated": sum(1 for s in bus_snapshots if s["gps_status"] == "simulated"),
        "stale": sum(1 for s in bus_snapshots if s["gps_status"] == "stale"),
        "offline": sum(1 for s in bus_snapshots if s["gps_status"] in ("offline", "waiting_gps")),
    }
    return jsonify(
        {
            "stats": stats,
            "weekly_chart": weekly_chart,
            "occupancy_chart": occupancy_chart,
            "gps_summary": gps_summary,
            "route_perf": route_perf,
            "bus_snapshots": bus_snapshots,
            "recent_trips": [t.to_dict() for t in recent_trips],
            "delayed_trips": [t.to_dict() for t in delayed_trips],
            "open_alerts": [a.to_dict() for a in open_alerts],
        }
    )


@admin_bp.route("/api/trips")
@role_required("admin")
def api_admin_trips():
    status = sanitize_text(request.args.get("status"), 30).lower()
    bus_id = request.args.get("bus_id", type=int)
    query = Trip.query.order_by(Trip.created_at.desc())
    if status and status != "all":
        query = query.filter_by(status=status)
    if bus_id:
        query = query.filter_by(bus_id=bus_id)
    trips = query.limit(100).all()
    return jsonify({"items": [t.to_dict() for t in trips], "total": len(trips)})


@admin_bp.route("/api/maintenance", methods=["GET"])
@role_required("admin")
def api_admin_maintenance_list():
    records = MaintenanceRecord.query.order_by(MaintenanceRecord.service_date.desc()).all()
    today = date.today()
    overdue = [r for r in records if r.next_due_date and r.next_due_date <= today and r.status != "completed"]
    upcoming = [r for r in records if r.next_due_date and r.next_due_date > today]
    total_cost = round(sum(r.cost or 0.0 for r in records), 2)
    return jsonify(
        {
            "items": [r.to_dict() for r in records],
            "summary": {
                "total_records": len(records),
                "in_progress": sum(1 for r in records if r.status == "in_progress"),
                "upcoming": len(upcoming),
                "overdue": len(overdue),
                "total_cost": total_cost,
            },
        }
    )


@admin_bp.route("/api/emergencies")
@role_required("admin")
def api_admin_emergencies():
    alerts = EmergencyAlert.query.order_by(EmergencyAlert.created_at.desc()).limit(100).all()
    open_count = sum(1 for a in alerts if a.status != "resolved")
    return jsonify({"items": [a.to_dict() for a in alerts], "open_count": open_count})


@admin_bp.route("/api/ai/insights")
@role_required("admin")
def api_admin_ai_insights():
    model_dir = current_app.config.get("AI_MODEL_DIR", "backend/app/ai/artifacts")
    model_meta = get_model_metadata(model_dir)
    sample_count = HistoricalTripData.query.count()
    buses = Bus.query.filter(Bus.route_id.isnot(None)).all()
    live_predictions = []
    for bus in buses:
        snap = get_bus_tracking_snapshot(bus)
        if snap.get("eta_prediction"):
            pred = dict(snap["eta_prediction"])
            pred["bus_id"] = bus.id
            pred["bus_number"] = bus.bus_number
            pred["route_name"] = snap["route_name"]
            pred["gps_status"] = snap["gps_status"]
            pred["is_deviation"] = snap["latest_gps"]["is_deviation"] if snap["latest_gps"] else False
            pred["deviation_meters"] = snap["latest_gps"]["deviation_distance_m"] if snap["latest_gps"] else 0.0
            live_predictions.append(pred)
    recent_preds = PredictionRecord.query.order_by(PredictionRecord.created_at.desc()).limit(20).all()
    routes = Route.query.all()
    route_trends = []
    for r in routes:
        hist = HistoricalTripData.query.filter_by(route_id=r.id).all()
        route_trends.append(
            {
                "route_id": r.id,
                "route_name": r.name,
                "scheduled_min": r.estimated_duration_min,
                "avg_actual_min": round(sum(h.actual_duration_min for h in hist) / len(hist), 1)
                if hist
                else r.estimated_duration_min,
                "trips": len(hist),
                "delay_pct": round(sum(1 for h in hist if h.was_delayed) / len(hist) * 100, 1) if hist else 0.0,
            }
        )
    return jsonify(
        {
            "model_meta": model_meta,
            "sample_count": sample_count,
            "live_predictions": live_predictions,
            "recent_preds": [p.to_dict() for p in recent_preds],
            "route_trends": route_trends,
        }
    )


@admin_bp.route("/api/settings")
@role_required("admin")
def api_admin_settings():
    api_key = current_app.config.get("GOOGLE_MAPS_API_KEY", "")
    has_maps_key = bool(api_key and not api_key.startswith("your_"))
    return jsonify(
        {
            "config_info": {
                "has_maps_key": has_maps_key,
                "gps_stale_seconds": current_app.config.get("GPS_STALE_THRESHOLD_SECONDS", 120),
                "deviation_meters": current_app.config.get("ROUTE_DEVIATION_THRESHOLD_METERS", 350),
                "geofence_meters": current_app.config.get("GEOFENCE_DEFAULT_RADIUS_METERS", 150),
                "db_dialect": db.engine.dialect.name,
            }
        }
    )


# --- BUSES CRUD ---
@admin_bp.route("/api/buses", methods=["GET", "POST"])
@role_required("admin")
def api_buses():
    if request.method == "GET":
        search = sanitize_text(request.args.get("search"), 100).lower()
        status = sanitize_text(request.args.get("status"), 30).lower()
        sort_by = request.args.get("sort", "bus_number")
        order = request.args.get("order", "asc")
        page = max(1, int(request.args.get("page", 1)))
        per_page = min(50, max(1, int(request.args.get("per_page", 10))))

        query = Bus.query
        if search:
            like = f"%{search}%"
            query = query.filter(
                or_(Bus.bus_number.ilike(like), Bus.registration_number.ilike(like), Bus.model.ilike(like))
            )
        if status and status != "all":
            query = query.filter(Bus.status == status)

        sort_col = getattr(Bus, sort_by, Bus.bus_number)
        query = query.order_by(sort_col.desc() if order == "desc" else sort_col.asc())
        pagination = query.paginate(page=page, per_page=per_page, error_out=False)
        return jsonify(
            {
                "items": [b.to_dict() for b in pagination.items],
                "total": pagination.total,
                "page": pagination.page,
                "pages": pagination.pages,
            }
        )

    data = request.get_json(silent=True) or {}
    bus_number = sanitize_text(data.get("bus_number"), 40)
    reg_no = sanitize_text(data.get("registration_number"), 50)
    model = sanitize_text(data.get("model"), 100)
    if not bus_number or not reg_no or not model:
        return jsonify({"error": "Bus number, registration number, and model are required."}), 400

    if Bus.query.filter((Bus.bus_number == bus_number) | (Bus.registration_number == reg_no)).first():
        return jsonify({"error": "A bus with this bus number or registration number already exists."}), 409

    bus = Bus(
        bus_number=bus_number,
        registration_number=reg_no,
        model=model,
        manufacturer=sanitize_text(data.get("manufacturer") or "Ashok Leyland", 100),
        capacity=max(1, int(data.get("capacity") or 40)),
        year=int(data.get("year") or 2023),
        driver_id=int(data["driver_id"]) if data.get("driver_id") else None,
        route_id=int(data["route_id"]) if data.get("route_id") else None,
        status=sanitize_text(data.get("status") or "idle", 30),
        odometer_km=float(data.get("odometer_km") or 0.0),
        fuel_type=sanitize_text(data.get("fuel_type") or "Diesel", 30),
        notes=sanitize_text(data.get("notes"), 500),
    )
    if data.get("last_service_date"):
        bus.last_service_date = date.fromisoformat(data["last_service_date"])
    if data.get("next_service_date"):
        bus.next_service_date = date.fromisoformat(data["next_service_date"])

    db.session.add(bus)
    db.session.commit()
    return jsonify({"message": "Bus created successfully.", "bus": bus.to_dict()}), 201


@admin_bp.route("/api/buses/<int:bus_id>", methods=["GET", "PUT", "DELETE"])
@role_required("admin")
def api_bus_detail(bus_id: int):
    bus = db.session.get(Bus, bus_id)
    if not bus:
        return jsonify({"error": "Bus not found."}), 404

    if request.method == "GET":
        data = bus.to_dict()
        data["maintenance"] = [m.to_dict() for m in bus.maintenance_records.order_by(MaintenanceRecord.service_date.desc()).all()]
        return jsonify({"bus": data})

    if request.method == "DELETE":
        db.session.delete(bus)
        db.session.commit()
        return jsonify({"message": f"Bus {bus.bus_number} deleted."})

    data = request.get_json(silent=True) or {}
    if data.get("bus_number"):
        dup = Bus.query.filter(Bus.bus_number == data["bus_number"], Bus.id != bus.id).first()
        if dup:
            return jsonify({"error": "Bus number already in use."}), 409
        bus.bus_number = sanitize_text(data["bus_number"], 40)
    if data.get("registration_number"):
        dup = Bus.query.filter(Bus.registration_number == data["registration_number"], Bus.id != bus.id).first()
        if dup:
            return jsonify({"error": "Registration number already in use."}), 409
        bus.registration_number = sanitize_text(data["registration_number"], 50)
    if data.get("model"):
        bus.model = sanitize_text(data["model"], 100)
    if data.get("manufacturer"):
        bus.manufacturer = sanitize_text(data["manufacturer"], 100)
    if data.get("capacity") is not None:
        bus.capacity = max(1, int(data["capacity"]))
    if "driver_id" in data:
        bus.driver_id = int(data["driver_id"]) if data["driver_id"] else None
    if "route_id" in data:
        bus.route_id = int(data["route_id"]) if data["route_id"] else None
    if data.get("status"):
        bus.status = sanitize_text(data["status"], 30)
    if data.get("odometer_km") is not None:
        bus.odometer_km = float(data["odometer_km"])
    if data.get("next_service_date"):
        bus.next_service_date = date.fromisoformat(data["next_service_date"])
    if "notes" in data:
        bus.notes = sanitize_text(data.get("notes"), 500)

    db.session.commit()
    return jsonify({"message": "Bus updated successfully.", "bus": bus.to_dict()})


@admin_bp.route("/api/maintenance", methods=["POST"])
@role_required("admin")
def api_add_maintenance():
    data = request.get_json(silent=True) or {}
    bus_id = data.get("bus_id")
    bus = db.session.get(Bus, int(bus_id)) if bus_id else None
    if not bus:
        return jsonify({"error": "Valid bus is required."}), 400
    service_type = sanitize_text(data.get("service_type"), 100)
    if not service_type:
        return jsonify({"error": "Service type is required."}), 400

    svc_date = date.fromisoformat(data["service_date"]) if data.get("service_date") else date.today()
    next_date = date.fromisoformat(data["next_service_date"]) if data.get("next_service_date") else None
    rec = MaintenanceRecord(
        bus_id=bus.id,
        service_type=service_type,
        description=sanitize_text(data.get("description"), 500),
        service_date=svc_date,
        next_due_date=next_date,
        cost=float(data.get("cost") or 0.0),
        vendor=sanitize_text(data.get("vendor"), 120),
        status=sanitize_text(data.get("status") or "completed", 30),
        performed_by=sanitize_text(data.get("performed_by"), 120),
    )
    bus.last_service_date = svc_date
    if next_date:
        bus.next_service_date = next_date
    if rec.status == "in_progress":
        bus.status = "maintenance"
    db.session.add(rec)
    db.session.commit()
    return jsonify({"message": "Maintenance record saved.", "record": rec.to_dict()}), 201


# --- DRIVERS CRUD ---
@admin_bp.route("/api/drivers", methods=["GET", "POST"])
@role_required("admin")
def api_drivers():
    if request.method == "GET":
        search = sanitize_text(request.args.get("search"), 100).lower()
        drivers = Driver.query.all()
        items = [d.to_dict() for d in drivers]
        if search:
            items = [
                d
                for d in items
                if search in (d["full_name"] or "").lower()
                or search in (d["license_number"] or "").lower()
                or search in (d["phone"] or "").lower()
            ]
        return jsonify({"items": items, "total": len(items)})

    data = request.get_json(silent=True) or {}
    full_name = sanitize_text(data.get("full_name"), 150)
    email = sanitize_text(data.get("email"), 150).lower()
    phone = sanitize_text(data.get("phone"), 30)
    license_no = sanitize_text(data.get("license_number"), 60)
    password = data.get("password") or "Driver@123"

    if not full_name or not validate_email(email) or not license_no:
        return jsonify({"error": "Full name, valid email, and license number are required."}), 400
    if User.query.filter_by(email=email).first():
        return jsonify({"error": "Email already registered."}), 409
    if Driver.query.filter_by(license_number=license_no).first():
        return jsonify({"error": "License number already registered."}), 409

    username = sanitize_text(data.get("username") or email.split("@")[0], 80).lower()
    if User.query.filter_by(username=username).first():
        username = f"{username}_{secrets.token_hex(2)}"

    user = User(full_name=full_name, email=email, username=username, phone=phone, role="driver", avatar_color="#0EA5E9")
    user.set_password(password)
    db.session.add(user)
    db.session.flush()

    driver = Driver(
        user_id=user.id,
        license_number=license_no,
        license_expiry=date.fromisoformat(data["license_expiry"]) if data.get("license_expiry") else None,
        experience_years=int(data.get("experience_years") or 3),
        emergency_contact=sanitize_text(data.get("emergency_contact"), 30),
        availability_status=sanitize_text(data.get("availability_status") or "available", 30),
    )
    db.session.add(driver)
    db.session.flush()

    if data.get("bus_id"):
        bus = db.session.get(Bus, int(data["bus_id"]))
        if bus:
            bus.driver_id = driver.id

    db.session.commit()
    return jsonify({"message": "Driver created successfully.", "driver": driver.to_dict()}), 201


@admin_bp.route("/api/drivers/<int:driver_id>", methods=["GET", "PUT", "DELETE"])
@role_required("admin")
def api_driver_detail(driver_id: int):
    driver = db.session.get(Driver, driver_id)
    if not driver:
        return jsonify({"error": "Driver not found."}), 404

    if request.method == "GET":
        data = driver.to_dict()
        data["trips"] = [t.to_dict() for t in driver.trips.order_by(Trip.created_at.desc()).limit(15).all()]
        return jsonify({"driver": data})

    if request.method == "DELETE":
        for bus in driver.assigned_buses.all():
            bus.driver_id = None
        user = driver.user
        db.session.delete(driver)
        if user:
            db.session.delete(user)
        db.session.commit()
        return jsonify({"message": "Driver deleted."})

    data = request.get_json(silent=True) or {}
    if driver.user:
        if data.get("full_name"):
            driver.user.full_name = sanitize_text(data["full_name"], 150)
        if "phone" in data:
            driver.user.phone = sanitize_text(data.get("phone"), 30)
    if data.get("license_number"):
        dup = Driver.query.filter(Driver.license_number == data["license_number"], Driver.id != driver.id).first()
        if dup:
            return jsonify({"error": "License number already exists."}), 409
        driver.license_number = sanitize_text(data["license_number"], 60)
    if data.get("availability_status"):
        driver.availability_status = sanitize_text(data["availability_status"], 30)
    if data.get("experience_years") is not None:
        driver.experience_years = int(data["experience_years"])
    if "emergency_contact" in data:
        driver.emergency_contact = sanitize_text(data.get("emergency_contact"), 30)
    if "bus_id" in data:
        for old_bus in driver.assigned_buses.all():
            old_bus.driver_id = None
        if data["bus_id"]:
            new_bus = db.session.get(Bus, int(data["bus_id"]))
            if new_bus:
                new_bus.driver_id = driver.id

    db.session.commit()
    return jsonify({"message": "Driver updated.", "driver": driver.to_dict()})


# --- STUDENTS CRUD ---
@admin_bp.route("/api/students", methods=["GET", "POST"])
@role_required("admin")
def api_students():
    if request.method == "GET":
        search = sanitize_text(request.args.get("search"), 100).lower()
        students = Student.query.order_by(Student.full_name.asc()).all()
        items = [s.to_dict() for s in students]
        if search:
            items = [
                s
                for s in items
                if search in (s["full_name"] or "").lower()
                or search in (s["student_code"] or "").lower()
                or search in (s["class_grade"] or "").lower()
            ]
        return jsonify({"items": items, "total": len(items)})

    data = request.get_json(silent=True) or {}
    full_name = sanitize_text(data.get("full_name"), 150)
    student_code = sanitize_text(data.get("student_code"), 50)
    class_grade = sanitize_text(data.get("class_grade"), 80)
    if not full_name or not student_code or not class_grade:
        return jsonify({"error": "Student ID, full name, and class/department are required."}), 400
    if Student.query.filter_by(student_code=student_code).first():
        return jsonify({"error": "Student ID already exists."}), 409

    user_id = None
    if data.get("email") and validate_email(data["email"]):
        email = data["email"].strip().lower()
        if not User.query.filter_by(email=email).first():
            u = User(
                full_name=full_name,
                email=email,
                username=student_code.lower(),
                phone=sanitize_text(data.get("parent_contact_phone"), 30),
                role="student",
                avatar_color="#059669",
            )
            u.set_password(data.get("password") or "Student@123")
            db.session.add(u)
            db.session.flush()
            user_id = u.id

    student = Student(
        user_id=user_id,
        student_code=student_code,
        full_name=full_name,
        class_grade=class_grade,
        department=sanitize_text(data.get("department") or class_grade, 100),
        parent_id=int(data["parent_id"]) if data.get("parent_id") else None,
        parent_contact_phone=sanitize_text(data.get("parent_contact_phone"), 30),
        parent_contact_email=sanitize_text(data.get("parent_contact_email"), 150),
        qr_token=secrets.token_urlsafe(18),
    )
    db.session.add(student)
    db.session.flush()

    if data.get("bus_id"):
        bus = db.session.get(Bus, int(data["bus_id"]))
        if bus and bus.route_id:
            assign = StudentBusAssignment(
                student_id=student.id,
                bus_id=bus.id,
                route_id=int(data.get("route_id") or bus.route_id),
                pickup_stop_id=int(data["pickup_stop_id"]) if data.get("pickup_stop_id") else None,
                dropoff_stop_id=int(data["dropoff_stop_id"]) if data.get("dropoff_stop_id") else None,
                pickup_label=sanitize_text(data.get("pickup_label"), 150),
                dropoff_label=sanitize_text(data.get("dropoff_label"), 150),
            )
            db.session.add(assign)

    db.session.commit()
    return jsonify({"message": "Student created successfully.", "student": student.to_dict()}), 201


@admin_bp.route("/api/students/<int:student_id>", methods=["GET", "PUT", "DELETE"])
@role_required("admin")
def api_student_detail(student_id: int):
    student = db.session.get(Student, student_id)
    if not student:
        return jsonify({"error": "Student not found."}), 404

    if request.method == "GET":
        data = student.to_dict()
        data["qr_image"] = generate_student_qr_base64(student)
        return jsonify({"student": data})

    if request.method == "DELETE":
        user = student.user
        db.session.delete(student)
        if user:
            db.session.delete(user)
        db.session.commit()
        return jsonify({"message": "Student deleted."})

    data = request.get_json(silent=True) or {}
    if data.get("full_name"):
        student.full_name = sanitize_text(data["full_name"], 150)
        if student.user:
            student.user.full_name = student.full_name
    if data.get("class_grade"):
        student.class_grade = sanitize_text(data["class_grade"], 80)
    if "department" in data:
        student.department = sanitize_text(data.get("department"), 100)
    if "parent_id" in data:
        student.parent_id = int(data["parent_id"]) if data["parent_id"] else None
    if "parent_contact_phone" in data:
        student.parent_contact_phone = sanitize_text(data.get("parent_contact_phone"), 30)
    if "parent_contact_email" in data:
        student.parent_contact_email = sanitize_text(data.get("parent_contact_email"), 150)

    if "bus_id" in data:
        if data["bus_id"]:
            bus = db.session.get(Bus, int(data["bus_id"]))
            if not bus:
                return jsonify({"error": "Selected bus not found."}), 404
            route_id = int(data.get("route_id") or bus.route_id or 0)
            if not route_id:
                return jsonify({"error": "Bus must have an assigned route before assigning students."}), 400
            if student.assignment:
                student.assignment.bus_id = bus.id
                student.assignment.route_id = route_id
                student.assignment.pickup_stop_id = int(data["pickup_stop_id"]) if data.get("pickup_stop_id") else None
                student.assignment.dropoff_stop_id = int(data["dropoff_stop_id"]) if data.get("dropoff_stop_id") else None
                student.assignment.pickup_label = sanitize_text(data.get("pickup_label"), 150)
                student.assignment.dropoff_label = sanitize_text(data.get("dropoff_label"), 150)
            else:
                db.session.add(
                    StudentBusAssignment(
                        student_id=student.id,
                        bus_id=bus.id,
                        route_id=route_id,
                        pickup_stop_id=int(data["pickup_stop_id"]) if data.get("pickup_stop_id") else None,
                        dropoff_stop_id=int(data["dropoff_stop_id"]) if data.get("dropoff_stop_id") else None,
                        pickup_label=sanitize_text(data.get("pickup_label"), 150),
                        dropoff_label=sanitize_text(data.get("dropoff_label"), 150),
                    )
                )
        elif student.assignment:
            db.session.delete(student.assignment)

    db.session.commit()
    return jsonify({"message": "Student updated.", "student": student.to_dict()})


# --- PARENTS CRUD ---
@admin_bp.route("/api/parents", methods=["GET", "POST"])
@role_required("admin")
def api_parents():
    if request.method == "GET":
        parents = Parent.query.all()
        return jsonify({"items": [p.to_dict() for p in parents], "total": len(parents)})

    data = request.get_json(silent=True) or {}
    full_name = sanitize_text(data.get("full_name"), 150)
    email = sanitize_text(data.get("email"), 150).lower()
    if not full_name or not validate_email(email):
        return jsonify({"error": "Valid full name and email are required."}), 400
    if User.query.filter_by(email=email).first():
        return jsonify({"error": "Email already registered."}), 409

    username = sanitize_text(data.get("username") or email.split("@")[0], 80).lower()
    if User.query.filter_by(username=username).first():
        username = f"{username}_{secrets.token_hex(2)}"

    user = User(
        full_name=full_name,
        email=email,
        username=username,
        phone=sanitize_text(data.get("phone"), 30),
        role="parent",
        avatar_color="#6366F1",
    )
    user.set_password(data.get("password") or "Parent@123")
    db.session.add(user)
    db.session.flush()

    parent = Parent(
        user_id=user.id,
        address=sanitize_text(data.get("address"), 255),
        secondary_phone=sanitize_text(data.get("secondary_phone"), 30),
        relationship_type=sanitize_text(data.get("relationship_type") or "Parent", 40),
    )
    db.session.add(parent)
    db.session.flush()

    for sid in data.get("student_ids") or []:
        stu = db.session.get(Student, int(sid))
        if stu:
            stu.parent_id = parent.id

    db.session.commit()
    return jsonify({"message": "Parent account created.", "parent": parent.to_dict()}), 201


@admin_bp.route("/api/parents/<int:parent_id>", methods=["PUT", "DELETE"])
@role_required("admin")
def api_parent_detail(parent_id: int):
    parent = db.session.get(Parent, parent_id)
    if not parent:
        return jsonify({"error": "Parent not found."}), 404

    if request.method == "DELETE":
        for stu in parent.students.all():
            stu.parent_id = None
        user = parent.user
        db.session.delete(parent)
        if user:
            db.session.delete(user)
        db.session.commit()
        return jsonify({"message": "Parent deleted."})

    data = request.get_json(silent=True) or {}
    if parent.user:
        if data.get("full_name"):
            parent.user.full_name = sanitize_text(data["full_name"], 150)
        if "phone" in data:
            parent.user.phone = sanitize_text(data.get("phone"), 30)
    if "address" in data:
        parent.address = sanitize_text(data.get("address"), 255)
    if "secondary_phone" in data:
        parent.secondary_phone = sanitize_text(data.get("secondary_phone"), 30)
    if "relationship_type" in data:
        parent.relationship_type = sanitize_text(data.get("relationship_type"), 40)

    if "student_ids" in data:
        target_ids = {int(s) for s in (data.get("student_ids") or [])}
        for stu in parent.students.all():
            if stu.id not in target_ids:
                stu.parent_id = None
        for sid in target_ids:
            stu = db.session.get(Student, sid)
            if stu:
                stu.parent_id = parent.id

    db.session.commit()
    return jsonify({"message": "Parent updated.", "parent": parent.to_dict()})


# --- ROUTES & STOPS CRUD ---
def _recompute_route_metrics(route: Route):
    stops = sorted(route.stops, key=lambda s: s.stop_order)
    if len(stops) >= 2:
        total_m = sum(
            haversine_meters(stops[i].latitude, stops[i].longitude, stops[i + 1].latitude, stops[i + 1].longitude)
            for i in range(len(stops) - 1)
        )
        route.total_distance_km = round((total_m / 1000.0) * 1.18, 2)
        route.polyline_points = [{"lat": s.latitude, "lng": s.longitude} for s in stops]


@admin_bp.route("/api/routes", methods=["GET", "POST"])
@role_required("admin")
def api_routes():
    if request.method == "GET":
        routes = Route.query.order_by(Route.route_code.asc()).all()
        return jsonify({"items": [r.to_dict() for r in routes], "total": len(routes)})

    data = request.get_json(silent=True) or {}
    route_code = sanitize_text(data.get("route_code"), 40).upper()
    name = sanitize_text(data.get("name"), 150)
    origin = sanitize_text(data.get("origin_name"), 150)
    dest = sanitize_text(data.get("destination_name"), 150)
    if not route_code or not name or not origin or not dest:
        return jsonify({"error": "Route code, name, origin, and destination are required."}), 400
    if Route.query.filter_by(route_code=route_code).first():
        return jsonify({"error": "Route code already exists."}), 409

    route = Route(
        route_code=route_code,
        name=name,
        description=sanitize_text(data.get("description"), 500),
        origin_name=origin,
        destination_name=dest,
        estimated_duration_min=int(data.get("estimated_duration_min") or 35),
        total_distance_km=float(data.get("total_distance_km") or 0.0),
    )
    db.session.add(route)
    db.session.flush()

    for idx, stop_data in enumerate(data.get("stops") or [], start=1):
        stop = RouteStop(
            route_id=route.id,
            stop_name=sanitize_text(stop_data.get("stop_name"), 150),
            stop_order=int(stop_data.get("stop_order") or idx),
            latitude=float(stop_data["latitude"]),
            longitude=float(stop_data["longitude"]),
            scheduled_arrival_offset_min=int(stop_data.get("scheduled_arrival_offset_min") or idx * 6),
            geofence_radius_m=float(stop_data.get("geofence_radius_m") or 150.0),
            stop_type=sanitize_text(stop_data.get("stop_type") or "both", 20),
        )
        db.session.add(stop)

    db.session.flush()
    _recompute_route_metrics(route)
    db.session.commit()
    return jsonify({"message": "Route created successfully.", "route": route.to_dict()}), 201


@admin_bp.route("/api/routes/<int:route_id>", methods=["GET", "PUT", "DELETE"])
@role_required("admin")
def api_route_detail(route_id: int):
    route = db.session.get(Route, route_id)
    if not route:
        return jsonify({"error": "Route not found."}), 404

    if request.method == "GET":
        return jsonify({"route": route.to_dict()})

    if request.method == "DELETE":
        StudentBusAssignment.query.filter_by(route_id=route.id).delete()
        for b in route.buses.all():
            b.route_id = None
        db.session.delete(route)
        db.session.commit()
        return jsonify({"message": "Route deleted."})

    data = request.get_json(silent=True) or {}
    if data.get("name"):
        route.name = sanitize_text(data["name"], 150)
    if data.get("origin_name"):
        route.origin_name = sanitize_text(data["origin_name"], 150)
    if data.get("destination_name"):
        route.destination_name = sanitize_text(data["destination_name"], 150)
    if "description" in data:
        route.description = sanitize_text(data.get("description"), 500)
    if data.get("estimated_duration_min") is not None:
        route.estimated_duration_min = int(data["estimated_duration_min"])

    if "stops" in data and isinstance(data["stops"], list):
        RouteStop.query.filter_by(route_id=route.id).delete()
        for idx, s in enumerate(data["stops"], start=1):
            db.session.add(
                RouteStop(
                    route_id=route.id,
                    stop_name=sanitize_text(s.get("stop_name"), 150),
                    stop_order=int(s.get("stop_order") or idx),
                    latitude=float(s["latitude"]),
                    longitude=float(s["longitude"]),
                    scheduled_arrival_offset_min=int(s.get("scheduled_arrival_offset_min") or idx * 6),
                    geofence_radius_m=float(s.get("geofence_radius_m") or 150.0),
                    stop_type=sanitize_text(s.get("stop_type") or "both", 20),
                )
            )
        db.session.flush()
        db.session.refresh(route)
        _recompute_route_metrics(route)

    db.session.commit()
    return jsonify({"message": "Route updated.", "route": route.to_dict()})


@admin_bp.route("/api/routes/<int:route_id>/stops", methods=["POST"])
@role_required("admin")
def api_add_route_stop(route_id: int):
    route = db.session.get(Route, route_id)
    if not route:
        return jsonify({"error": "Route not found."}), 404
    data = request.get_json(silent=True) or {}
    stop_name = sanitize_text(data.get("stop_name"), 150)
    if not stop_name or data.get("latitude") is None or data.get("longitude") is None:
        return jsonify({"error": "Stop name, latitude, and longitude are required."}), 400

    next_order = len(route.stops) + 1
    stop = RouteStop(
        route_id=route.id,
        stop_name=stop_name,
        stop_order=int(data.get("stop_order") or next_order),
        latitude=float(data["latitude"]),
        longitude=float(data["longitude"]),
        scheduled_arrival_offset_min=int(data.get("scheduled_arrival_offset_min") or next_order * 6),
        geofence_radius_m=float(data.get("geofence_radius_m") or 150.0),
        stop_type=sanitize_text(data.get("stop_type") or "both", 20),
    )
    db.session.add(stop)
    db.session.flush()
    db.session.refresh(route)
    _recompute_route_metrics(route)
    db.session.commit()
    return jsonify({"message": "Stop added.", "stop": stop.to_dict(), "route": route.to_dict()}), 201


# --- TRIPS & EMERGENCY RESOLUTION ---
@admin_bp.route("/api/trips/<int:trip_id>/status", methods=["POST"])
@role_required("admin")
def api_update_trip_status(trip_id: int):
    trip = db.session.get(Trip, trip_id)
    if not trip:
        return jsonify({"error": "Trip not found."}), 404
    data = request.get_json(silent=True) or {}
    new_status = sanitize_text(data.get("status"), 30).lower()
    if new_status not in ("scheduled", "active", "completed", "cancelled", "delayed"):
        return jsonify({"error": "Invalid trip status."}), 400
    trip.status = new_status
    if data.get("delay_minutes") is not None:
        trip.delay_minutes = int(data["delay_minutes"])
    if new_status in ("completed", "cancelled"):
        trip.ended_at = utcnow()
        if trip.bus:
            trip.bus.status = "idle"
        if trip.driver:
            trip.driver.availability_status = "available"
    db.session.commit()
    return jsonify({"message": "Trip updated.", "trip": trip.to_dict()})


@admin_bp.route("/api/emergencies/<int:alert_id>/resolve", methods=["POST"])
@role_required("admin")
def api_resolve_emergency(alert_id: int):
    alert = db.session.get(EmergencyAlert, alert_id)
    if not alert:
        return jsonify({"error": "Emergency alert not found."}), 404
    data = request.get_json(silent=True) or {}
    new_status = data.get("status", "resolved")
    if new_status not in ("acknowledged", "resolved"):
        new_status = "resolved"
    alert.status = new_status
    if new_status == "resolved":
        alert.resolved_by_user_id = current_user.id
        alert.resolved_at = utcnow()
    db.session.commit()
    return jsonify({"message": f"Emergency alert marked {new_status}.", "alert": alert.to_dict()})


@admin_bp.route("/api/ai/train", methods=["POST"])
@role_required("admin")
def api_train_ai():
    model_dir = current_app.config.get("AI_MODEL_DIR", "backend/app/ai/artifacts")
    result = train_models(model_dir)
    status_code = 200 if result.get("is_trained") else 400
    return jsonify(result), status_code


@admin_bp.route("/api/notifications/broadcast", methods=["POST"])
@role_required("admin")
def api_broadcast_notification():
    data = request.get_json(silent=True) or {}
    title = sanitize_text(data.get("title"), 160)
    message = sanitize_text(data.get("message"), 500)
    bus_id = data.get("bus_id")
    notif_type = sanitize_text(data.get("notification_type") or "bus_delayed", 50)
    severity = sanitize_text(data.get("severity") or "warning", 20)
    if not title or not message:
        return jsonify({"error": "Title and message are required."}), 400

    if bus_id:
        count = notify_bus_stakeholders(
            bus_id=int(bus_id),
            title=title,
            message=message,
            notification_type=notif_type,
            severity=severity,
            include_admins=True,
        )
        return jsonify({"message": f"Notification dispatched to {count} recipients."}), 201

    users = User.query.filter_by(is_active=True).all()
    for u in users:
        create_notification(
            title=title,
            message=message,
            notification_type=notif_type,
            severity=severity,
            user_id=u.id,
            target_role=u.role,
            commit=False,
        )
    db.session.commit()
    return jsonify({"message": f"Broadcast sent to {len(users)} users."}), 201


# --- ATTENDANCE & MAINTENANCE DEDICATED PAGES ---
@admin_bp.route("/attendance")
@role_required("admin")
def attendance_page():
    buses = Bus.query.order_by(Bus.bus_number.asc()).all()
    students = Student.query.order_by(Student.full_name.asc()).all()
    active_trips = Trip.query.filter(Trip.status.in_(["active", "delayed"])).all()
    total_boarded = BoardingRecord.query.filter_by(boarding_status="boarded").count()
    total_alighted = BoardingRecord.query.filter_by(boarding_status="alighted").count()
    return render_template(
        "admin/attendance.html",
        buses=[b.to_dict() for b in buses],
        students=[s.to_dict() for s in students],
        active_trips=[t.to_dict() for t in active_trips],
        summary={"total_boarded": total_boarded, "total_alighted": total_alighted, "total_students": len(students)},
    )


@admin_bp.route("/api/attendance", methods=["GET", "POST"])
@role_required("admin")
def api_attendance():
    if request.method == "GET":
        bus_id = request.args.get("bus_id", type=int)
        status = sanitize_text(request.args.get("status"), 20).lower()
        search = sanitize_text(request.args.get("search"), 80).lower()

        query = BoardingRecord.query.order_by(BoardingRecord.boarded_at.desc())
        if bus_id:
            query = query.filter_by(bus_id=bus_id)
        if status and status != "all":
            query = query.filter_by(boarding_status=status)

        records = [r.to_dict() for r in query.limit(200).all()]
        if search:
            records = [
                r
                for r in records
                if search in (r["student_name"] or "").lower()
                or search in (r["student_code"] or "").lower()
                or search in (r["trip_code"] or "").lower()
            ]
        return jsonify({"items": records, "total": len(records)})

    data = request.get_json(silent=True) or {}
    student_id = data.get("student_id")
    trip_id = data.get("trip_id")
    status = sanitize_text(data.get("boarding_status") or "boarded", 20).lower()
    if not student_id or not trip_id:
        return jsonify({"error": "Student and active trip are required."}), 400
    student = db.session.get(Student, int(student_id))
    trip = db.session.get(Trip, int(trip_id))
    if not student or not trip:
        return jsonify({"error": "Student or trip not found."}), 404
    existing = BoardingRecord.query.filter_by(student_id=student.id, trip_id=trip.id, boarding_status=status).first()
    if existing:
        return jsonify({"error": f"{student.full_name} is already marked {status} for {trip.trip_code}."}), 409
    rec = BoardingRecord(
        student_id=student.id,
        bus_id=trip.bus_id,
        trip_id=trip.id,
        verified_by_driver_id=trip.driver_id,
        boarding_status=status,
    )
    db.session.add(rec)
    db.session.commit()
    return jsonify({"message": "Attendance recorded.", "record": rec.to_dict()}), 201


@admin_bp.route("/maintenance")
@role_required("admin")
def maintenance_page():
    buses = Bus.query.order_by(Bus.bus_number.asc()).all()
    records = MaintenanceRecord.query.order_by(MaintenanceRecord.service_date.desc()).all()
    today = date.today()
    overdue = [r for r in records if r.next_due_date and r.next_due_date <= today and r.status != "completed"]
    upcoming = [r for r in records if r.next_due_date and r.next_due_date > today]
    total_cost = round(sum(r.cost or 0.0 for r in records), 2)
    return render_template(
        "admin/maintenance.html",
        buses=[b.to_dict() for b in buses],
        records=[r.to_dict() for r in records],
        summary={
            "total_records": len(records),
            "in_progress": sum(1 for r in records if r.status == "in_progress"),
            "upcoming": len(upcoming),
            "overdue": len(overdue),
            "total_cost": total_cost,
        },
    )


@admin_bp.route("/api/maintenance/<int:rec_id>", methods=["PUT", "DELETE"])
@role_required("admin")
def api_maintenance_detail(rec_id: int):
    rec = db.session.get(MaintenanceRecord, rec_id)
    if not rec:
        return jsonify({"error": "Maintenance record not found."}), 404

    if request.method == "DELETE":
        db.session.delete(rec)
        db.session.commit()
        return jsonify({"message": "Maintenance record deleted."})

    data = request.get_json(silent=True) or {}
    if data.get("status"):
        rec.status = sanitize_text(data["status"], 30)
        if rec.bus and rec.status == "completed" and rec.bus.status == "maintenance":
            rec.bus.status = "idle"
        elif rec.bus and rec.status == "in_progress":
            rec.bus.status = "maintenance"
    if data.get("cost") is not None:
        rec.cost = float(data["cost"])
    if data.get("description") is not None:
        rec.description = sanitize_text(data["description"], 500)
    db.session.commit()
    return jsonify({"message": "Maintenance record updated.", "record": rec.to_dict()})
