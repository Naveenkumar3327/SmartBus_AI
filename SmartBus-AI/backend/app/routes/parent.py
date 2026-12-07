from flask import Blueprint, Response, jsonify, render_template, request
from flask_login import current_user

from backend.app.models.tracking import BoardingRecord, Notification, Trip
from backend.app.models.user import Student
from backend.app.services.qr_service import generate_student_qr_base64, generate_student_qr_png_bytes
from backend.app.services.tracking_service import get_bus_tracking_snapshot
from backend.app.utils.decorators import role_required
from backend.extensions import db

parent_bp = Blueprint("parent", __name__)


def _authorize_student_access(student_id: int) -> Student | None:
    student = db.session.get(Student, student_id)
    if not student:
        return None
    if current_user.role == "admin":
        return student
    if current_user.role == "parent" and current_user.parent_profile:
        if student.parent_id == current_user.parent_profile.id:
            return student
    if current_user.role == "student" and current_user.student_profile:
        if student.id == current_user.student_profile.id:
            return student
    return None


def _build_student_context(student: Student) -> dict:
    assign = student.assignment
    bus = assign.bus if assign and assign.is_active else None
    snapshot = get_bus_tracking_snapshot(bus) if bus else None
    trip_history = (
        Trip.query.filter_by(bus_id=bus.id).order_by(Trip.created_at.desc()).limit(10).all() if bus else []
    )
    boarding_history = (
        BoardingRecord.query.filter_by(student_id=student.id).order_by(BoardingRecord.boarded_at.desc()).limit(20).all()
    )

    total_boarded = sum(1 for b in boarding_history if b.boarding_status == "boarded")
    total_alighted = sum(1 for b in boarding_history if b.boarding_status == "alighted")
    expected_trips = max(len(trip_history), total_boarded, 1)
    attendance_rate = min(100.0, round((total_boarded / expected_trips) * 100.0, 1)) if trip_history or total_boarded else 0.0

    active_trip_id = snapshot.get("active_trip_id") if snapshot else None
    boarded_active = any(
        b.trip_id == active_trip_id and b.boarding_status == "boarded" for b in boarding_history
    ) if active_trip_id else False
    alighted_active = any(
        b.trip_id == active_trip_id and b.boarding_status == "alighted" for b in boarding_history
    ) if active_trip_id else False

    if alighted_active:
        current_stage_label = "Reached Campus / Dropped Off"
    elif boarded_active:
        current_stage_label = "On Board — En Route"
    elif active_trip_id:
        current_stage_label = "Bus Active — Awaiting Pickup"
    else:
        current_stage_label = "Scheduled / Standby"

    trip_timeline = [
        {"label": "Trip Started", "done": bool(active_trip_id or alighted_active)},
        {"label": "En Route to Stop", "done": bool(active_trip_id and snapshot and snapshot.get("latest_gps"))},
        {"label": "Boarding Verified", "done": bool(boarded_active)},
        {"label": "Reached Campus", "done": bool(alighted_active)},
    ]

    eta_min = snapshot["eta_prediction"]["predicted_eta_minutes"] if snapshot and snapshot.get("eta_prediction") else None
    pickup_eta = round(max(1.0, eta_min * 0.45), 1) if eta_min is not None else None

    return {
        "student": student.to_dict(),
        "qr_image": generate_student_qr_base64(student),
        "bus": bus.to_dict() if bus else None,
        "route": assign.route.to_dict() if assign and assign.route else None,
        "pickup_stop": assign.pickup_stop.to_dict() if assign and assign.pickup_stop else None,
        "dropoff_stop": assign.dropoff_stop.to_dict() if assign and assign.dropoff_stop else None,
        "snapshot": snapshot,
        "pickup_eta_minutes": pickup_eta,
        "attendance_summary": {
            "total_boarded": total_boarded,
            "total_alighted": total_alighted,
            "attendance_rate_pct": attendance_rate,
            "current_stage_label": current_stage_label,
        },
        "trip_timeline": trip_timeline,
        "trip_history": [t.to_dict() for t in trip_history],
        "boarding_history": [b.to_dict() for b in boarding_history],
    }


@parent_bp.route("/parent/dashboard")
@role_required("parent")
def dashboard():
    parent = current_user.parent_profile
    students = parent.students.order_by(Student.full_name.asc()).all() if parent else []

    selected_id = request.args.get("student_id", type=int)
    active_student = None
    if students:
        active_student = next((s for s in students if s.id == selected_id), students[0])

    context = _build_student_context(active_student) if active_student else None
    notifications = (
        Notification.query.filter_by(user_id=current_user.id).order_by(Notification.created_at.desc()).limit(15).all()
    )
    return render_template(
        "parent/dashboard.html",
        parent=parent,
        students=[s.to_dict() for s in students],
        active_context=context,
        notifications=[n.to_dict() for n in notifications],
    )


@parent_bp.route("/student/dashboard")
@role_required("student")
def student_dashboard():
    student = current_user.student_profile
    context = _build_student_context(student) if student else None
    notifications = (
        Notification.query.filter_by(user_id=current_user.id).order_by(Notification.created_at.desc()).limit(15).all()
    )
    return render_template(
        "student/dashboard.html",
        student=student,
        active_context=context,
        notifications=[n.to_dict() for n in notifications],
    )


@parent_bp.route("/api/portal/student/<int:student_id>/tracking")
@role_required("parent", "student", "admin")
def api_student_tracking(student_id: int):
    student = _authorize_student_access(student_id)
    if not student:
        return jsonify({"error": "You are not authorized to view this student's transportation data."}), 403
    return jsonify(_build_student_context(student))


@parent_bp.route("/api/portal/parent/overview")
@role_required("parent")
def api_parent_overview():
    parent = current_user.parent_profile
    students = parent.students.order_by(Student.full_name.asc()).all() if parent else []
    selected_id = request.args.get("student_id", type=int)
    active_student = None
    if students:
        active_student = next((s for s in students if s.id == selected_id), students[0])
    context = _build_student_context(active_student) if active_student else None
    notifications = (
        Notification.query.filter_by(user_id=current_user.id).order_by(Notification.created_at.desc()).limit(25).all()
    )
    return jsonify(
        {
            "parent": parent.to_dict() if parent else None,
            "students": [s.to_dict() for s in students],
            "active_context": context,
            "notifications": [n.to_dict() for n in notifications],
        }
    )


@parent_bp.route("/api/portal/student/overview")
@role_required("student")
def api_student_overview():
    student = current_user.student_profile
    context = _build_student_context(student) if student else None
    notifications = (
        Notification.query.filter_by(user_id=current_user.id).order_by(Notification.created_at.desc()).limit(25).all()
    )
    return jsonify(
        {
            "student": student.to_dict() if student else None,
            "active_context": context,
            "notifications": [n.to_dict() for n in notifications],
        }
    )


@parent_bp.route("/api/portal/student/<int:student_id>/qr.png")
@role_required("parent", "student", "admin")
def api_student_qr_png(student_id: int):
    student = _authorize_student_access(student_id)
    if not student:
        return jsonify({"error": "Forbidden"}), 403
    png_bytes = generate_student_qr_png_bytes(student)
    return Response(png_bytes, mimetype="image/png")
