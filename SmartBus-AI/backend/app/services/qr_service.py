import base64
import io
from typing import Any, Dict, Optional, Tuple

import qrcode

from backend.app.models.fleet import StudentBusAssignment
from backend.app.models.tracking import BoardingRecord, Trip
from backend.app.models.user import Driver, Student
from backend.app.services.notification_service import create_notification
from backend.extensions import db


def build_qr_payload(student: Student) -> str:
    return f"SMARTBUS:STU:{student.student_code}:{student.qr_token}"


def generate_student_qr_png_bytes(student: Student) -> bytes:
    qr = qrcode.QRCode(version=1, error_correction=qrcode.constants.ERROR_CORRECT_M, box_size=8, border=2)
    qr.add_data(build_qr_payload(student))
    qr.make(fit=True)
    img = qr.make_image(fill_color="#0F172A", back_color="#FFFFFF")
    buf = io.BytesIO()
    img.save(buf, format="PNG")
    return buf.getvalue()


def generate_student_qr_base64(student: Student) -> str:
    raw = generate_student_qr_png_bytes(student)
    return "data:image/png;base64," + base64.b64encode(raw).decode("ascii")


def parse_qr_payload(raw_value: str) -> Tuple[Optional[str], Optional[str]]:
    """Return (student_code, qr_token) from QR payload or direct token/code."""
    val = (raw_value or "").strip()
    if not val:
        return None, None
    if val.startswith("SMARTBUS:STU:"):
        parts = val.split(":", 3)
        if len(parts) == 4:
            return parts[2], parts[3]
    return val, val


def verify_and_record_boarding(
    raw_qr: str,
    driver: Driver,
    trip: Trip,
    boarding_status: str = "boarded",
    latitude: Optional[float] = None,
    longitude: Optional[float] = None,
) -> Tuple[bool, Dict[str, Any], int]:
    """Verify student QR token against active trip/bus and record boarding without duplicates."""
    if boarding_status not in ("boarded", "alighted"):
        return False, {"error": "Invalid boarding status. Use 'boarded' or 'alighted'."}, 400

    code_or_val, token_or_val = parse_qr_payload(raw_qr)
    if not code_or_val:
        return False, {"error": "Empty or invalid QR code payload."}, 400

    student = Student.query.filter(
        (Student.qr_token == token_or_val) | (Student.student_code == code_or_val)
    ).first()
    if not student:
        return False, {"error": "Student not recognized for this QR code."}, 404

    assignment = StudentBusAssignment.query.filter_by(student_id=student.id, is_active=True).first()
    if not assignment or assignment.bus_id != trip.bus_id:
        assigned_bus = assignment.bus.bus_number if assignment and assignment.bus else "None"
        return (
            False,
            {
                "error": (
                    f"Bus mismatch: {student.full_name} ({student.student_code}) is assigned to {assigned_bus}, "
                    f"not {trip.bus.bus_number}."
                ),
                "student": student.to_dict(),
            },
            409,
        )

    existing = BoardingRecord.query.filter_by(
        student_id=student.id, trip_id=trip.id, boarding_status=boarding_status
    ).first()
    if existing:
        return (
            False,
            {
                "error": f"{student.full_name} has already been marked as '{boarding_status}' on trip {trip.trip_code}.",
                "record": existing.to_dict(),
            },
            409,
        )

    record = BoardingRecord(
        student_id=student.id,
        bus_id=trip.bus_id,
        trip_id=trip.id,
        verified_by_driver_id=driver.id,
        boarding_status=boarding_status,
        latitude=latitude,
        longitude=longitude,
    )
    db.session.add(record)
    db.session.commit()

    # Notify parent and student
    action_label = "boarded" if boarding_status == "boarded" else "alighted from"
    msg = f"{student.full_name} ({student.student_code}) {action_label} {trip.bus.bus_number} on trip {trip.trip_code}."
    if student.parent and student.parent.user_id:
        create_notification(
            title=f"Student {boarding_status.title()} Verified",
            message=msg,
            notification_type="bus_arrived",
            severity="success",
            user_id=student.parent.user_id,
            target_role="parent",
            bus_id=trip.bus_id,
            trip_id=trip.id,
            is_simulated=trip.is_simulated,
        )
    if student.user_id:
        create_notification(
            title=f"Boarding Confirmed ({boarding_status.title()})",
            message=msg,
            notification_type="bus_arrived",
            severity="success",
            user_id=student.user_id,
            target_role="student",
            bus_id=trip.bus_id,
            trip_id=trip.id,
            is_simulated=trip.is_simulated,
        )

    return True, {"message": "Boarding verified successfully.", "record": record.to_dict()}, 201
