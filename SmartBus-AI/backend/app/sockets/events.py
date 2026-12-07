from flask import current_app, request
from flask_login import current_user, login_user
from flask_socketio import emit, join_room, leave_room
from itsdangerous import BadSignature, SignatureExpired, URLSafeTimedSerializer

from backend.app.models.fleet import Bus, StudentBusAssignment
from backend.app.models.tracking import Trip
from backend.app.models.user import User
from backend.app.services.tracking_service import record_gps_update
from backend.extensions import db, socketio


def _user_can_track_bus(bus_id: int) -> bool:
    if not current_user.is_authenticated:
        return False
    if current_user.role == "admin":
        return True
    if current_user.role == "driver" and current_user.driver_profile:
        bus = Bus.query.filter_by(id=bus_id, driver_id=current_user.driver_profile.id).first()
        return bus is not None
    if current_user.role == "parent" and current_user.parent_profile:
        student_ids = [s.id for s in current_user.parent_profile.students.all()]
        if not student_ids:
            return False
        assign = StudentBusAssignment.query.filter(
            StudentBusAssignment.student_id.in_(student_ids),
            StudentBusAssignment.bus_id == bus_id,
            StudentBusAssignment.is_active.is_(True),
        ).first()
        return assign is not None
    if current_user.role == "student" and current_user.student_profile:
        assign = current_user.student_profile.assignment
        return bool(assign and assign.is_active and assign.bus_id == bus_id)
    return False


def _authenticate_socket(auth=None) -> bool:
    if current_user.is_authenticated:
        return True
    token = None
    if isinstance(auth, dict):
        token = auth.get("token")
    if not token:
        token = request.args.get("token")
    if not token:
        hdr = request.headers.get("Authorization", "")
        if hdr.startswith("Bearer "):
            token = hdr[7:].strip()
    if not token:
        return False
    s = URLSafeTimedSerializer(current_app.config["SECRET_KEY"], salt="smartbus-mobile-auth")
    try:
        data = s.loads(token, max_age=7 * 24 * 3600)
        user = db.session.get(User, int(data.get("uid", 0)))
        if user and user.is_active:
            login_user(user)
            return True
    except (BadSignature, SignatureExpired, TypeError, ValueError):
        return False
    return False


def handle_connect(auth=None):
    if not _authenticate_socket(auth):
        return False
    join_room(f"user_{current_user.id}")
    join_room(f"role_{current_user.role}")

    # Auto-join authorized bus rooms for parents/students/drivers
    if current_user.role == "driver" and current_user.driver_profile:
        for b in current_user.driver_profile.assigned_buses.all():
            join_room(f"bus_{b.id}")
    elif current_user.role == "parent" and current_user.parent_profile:
        for s in current_user.parent_profile.students.all():
            if s.assignment and s.assignment.is_active:
                join_room(f"bus_{s.assignment.bus_id}")
    elif current_user.role == "student" and current_user.student_profile:
        if current_user.student_profile.assignment and current_user.student_profile.assignment.is_active:
            join_room(f"bus_{current_user.student_profile.assignment.bus_id}")

    emit("socket:connected", {"user_id": current_user.id, "role": current_user.role})


def handle_subscribe_bus(data):
    if not current_user.is_authenticated:
        return
    try:
        bus_id = int((data or {}).get("bus_id", 0))
    except (TypeError, ValueError):
        return
    if _user_can_track_bus(bus_id):
        join_room(f"bus_{bus_id}")
        emit("socket:subscribed", {"bus_id": bus_id})
    else:
        emit("socket:error", {"error": "Not authorized to track this bus."})


def handle_unsubscribe_bus(data):
    try:
        bus_id = int((data or {}).get("bus_id", 0))
    except (TypeError, ValueError):
        return
    leave_room(f"bus_{bus_id}")


def handle_driver_gps(data):
    if not current_user.is_authenticated or current_user.role != "driver" or not current_user.driver_profile:
        emit("socket:error", {"error": "Unauthorized GPS emitter."})
        return
    payload = data or {}
    driver = current_user.driver_profile
    trip = Trip.query.filter(
        Trip.driver_id == driver.id,
        Trip.status.in_(["active", "delayed"]),
    ).first()
    if not trip:
        emit("socket:error", {"error": "No active trip found for driver."})
        return

    try:
        snap = record_gps_update(
            trip=trip,
            latitude=payload.get("latitude"),
            longitude=payload.get("longitude"),
            speed_kmh=payload.get("speed_kmh", 0.0),
            heading=payload.get("heading", 0.0),
            accuracy_m=payload.get("accuracy_m"),
            is_simulated=False,
        )
        emit("driver:gps_ack", {"ok": True, "recorded_at": snap["latest_gps"]["recorded_at"]})
    except ValueError as exc:
        emit("socket:error", {"error": str(exc)})
    except Exception as exc:
        current_app.logger.error("Socket GPS update failed: %s", exc)
        emit("socket:error", {"error": "Failed to process GPS update."})


def register_socket_handlers(sio=socketio):
    """Attach Socket.IO handlers to the current SocketIO server instance."""
    sio.on_event("connect", handle_connect)
    sio.on_event("subscribe_bus", handle_subscribe_bus)
    sio.on_event("unsubscribe_bus", handle_unsubscribe_bus)
    sio.on_event("driver:gps_update", handle_driver_gps)
