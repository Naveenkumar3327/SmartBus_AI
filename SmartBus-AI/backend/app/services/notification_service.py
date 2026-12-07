from typing import Any, Dict, List, Optional
from flask import current_app
from backend.app.models.fleet import StudentBusAssignment
from backend.app.models.tracking import Notification
from backend.app.models.user import User
from backend.extensions import db, socketio


def create_notification(
    title: str,
    message: str,
    notification_type: str,
    severity: str = "info",
    user_id: Optional[int] = None,
    target_role: Optional[str] = None,
    bus_id: Optional[int] = None,
    trip_id: Optional[int] = None,
    is_simulated: bool = False,
    metadata: Optional[Dict[str, Any]] = None,
    commit: bool = True,
) -> Optional[Notification]:
    """Persist notification and broadcast over Socket.IO."""
    if user_id is not None:
        user = db.session.get(User, user_id)
        if user and user.notification_preferences and notification_type != "emergency_alert":
            prefs = user.notification_preferences
            if notification_type in prefs and not prefs.get(notification_type, True):
                return None

    notif = Notification(
        user_id=user_id,
        target_role=target_role,
        bus_id=bus_id,
        trip_id=trip_id,
        notification_type=notification_type,
        title=title,
        message=message,
        severity=severity,
        is_simulated=is_simulated,
        metadata_json=metadata or {},
    )
    db.session.add(notif)
    if commit:
        db.session.commit()
    else:
        db.session.flush()

    payload = notif.to_dict()
    try:
        if user_id is not None:
            socketio.emit("notification:new", payload, room=f"user_{user_id}")
        elif target_role:
            socketio.emit("notification:new", payload, room=f"role_{target_role}")
        else:
            socketio.emit("notification:new", payload, room="role_admin")
    except Exception as exc:
        current_app.logger.warning("SocketIO notification emit skipped: %s", exc)

    return notif


def notify_admins(
    title: str,
    message: str,
    notification_type: str,
    severity: str = "info",
    bus_id: Optional[int] = None,
    trip_id: Optional[int] = None,
    is_simulated: bool = False,
    metadata: Optional[Dict[str, Any]] = None,
) -> List[Notification]:
    admins = User.query.filter_by(role="admin", is_active=True).all()
    created = []
    for admin in admins:
        n = create_notification(
            title=title,
            message=message,
            notification_type=notification_type,
            severity=severity,
            user_id=admin.id,
            target_role="admin",
            bus_id=bus_id,
            trip_id=trip_id,
            is_simulated=is_simulated,
            metadata=metadata,
            commit=False,
        )
        if n:
            created.append(n)
    db.session.commit()
    return created


def notify_bus_stakeholders(
    bus_id: int,
    title: str,
    message: str,
    notification_type: str,
    severity: str = "info",
    trip_id: Optional[int] = None,
    is_simulated: bool = False,
    include_admins: bool = True,
    metadata: Optional[Dict[str, Any]] = None,
) -> int:
    """Send individualized notifications to parents, students assigned to bus_id, and optionally admins."""
    recipient_ids = set()

    assignments = StudentBusAssignment.query.filter_by(bus_id=bus_id, is_active=True).all()
    for assign in assignments:
        student = assign.student
        if not student:
            continue
        if student.user_id:
            recipient_ids.add((student.user_id, "student"))
        if student.parent and student.parent.user_id:
            recipient_ids.add((student.parent.user_id, "parent"))

    if include_admins:
        for admin in User.query.filter_by(role="admin", is_active=True).all():
            recipient_ids.add((admin.id, "admin"))

    count = 0
    for uid, role in recipient_ids:
        n = create_notification(
            title=title,
            message=message,
            notification_type=notification_type,
            severity=severity,
            user_id=uid,
            target_role=role,
            bus_id=bus_id,
            trip_id=trip_id,
            is_simulated=is_simulated,
            metadata=metadata,
            commit=False,
        )
        if n:
            count += 1
    db.session.commit()
    return count
