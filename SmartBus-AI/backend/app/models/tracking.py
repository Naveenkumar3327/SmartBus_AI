from backend.extensions import db
from backend.app.models.user import utcnow


class Trip(db.Model):
    __tablename__ = "trips"

    id = db.Column(db.Integer, primary_key=True)
    trip_code = db.Column(db.String(60), unique=True, nullable=False, index=True)
    bus_id = db.Column(db.Integer, db.ForeignKey("buses.id", ondelete="CASCADE"), nullable=False, index=True)
    driver_id = db.Column(db.Integer, db.ForeignKey("drivers.id", ondelete="CASCADE"), nullable=False, index=True)
    route_id = db.Column(db.Integer, db.ForeignKey("routes.id", ondelete="CASCADE"), nullable=False, index=True)
    trip_type = db.Column(db.String(40), default="morning_pickup", nullable=False)
    status = db.Column(
        db.String(30), default="scheduled", nullable=False, index=True
    )  # scheduled, active, completed, cancelled, delayed
    is_simulated = db.Column(db.Boolean, default=False, nullable=False)
    started_at = db.Column(db.DateTime, nullable=True, index=True)
    ended_at = db.Column(db.DateTime, nullable=True)
    scheduled_start = db.Column(db.DateTime, nullable=True)
    scheduled_end = db.Column(db.DateTime, nullable=True)
    start_latitude = db.Column(db.Float, nullable=True)
    start_longitude = db.Column(db.Float, nullable=True)
    end_latitude = db.Column(db.Float, nullable=True)
    end_longitude = db.Column(db.Float, nullable=True)
    current_stop_index = db.Column(db.Integer, default=0)
    delay_minutes = db.Column(db.Integer, default=0)
    distance_covered_km = db.Column(db.Float, default=0.0)
    notes = db.Column(db.Text, nullable=True)
    created_at = db.Column(db.DateTime, default=utcnow, nullable=False)

    bus = db.relationship("Bus", back_populates="trips")
    driver = db.relationship("Driver", back_populates="trips")
    route = db.relationship("Route", back_populates="trips")
    gps_locations = db.relationship("GpsLocation", back_populates="trip", lazy="dynamic", cascade="all, delete-orphan")
    boarding_records = db.relationship("BoardingRecord", back_populates="trip", lazy="dynamic")

    def to_dict(self) -> dict:
        latest_gps = self.gps_locations.order_by(GpsLocation.recorded_at.desc()).first()
        return {
            "id": self.id,
            "trip_code": self.trip_code,
            "bus_id": self.bus_id,
            "bus_number": self.bus.bus_number if self.bus else None,
            "registration_number": self.bus.registration_number if self.bus else None,
            "driver_id": self.driver_id,
            "driver_name": self.driver.user.full_name if self.driver and self.driver.user else None,
            "driver_phone": self.driver.user.phone if self.driver and self.driver.user else None,
            "route_id": self.route_id,
            "route_name": self.route.name if self.route else None,
            "route_code": self.route.route_code if self.route else None,
            "trip_type": self.trip_type,
            "status": self.status,
            "is_simulated": self.is_simulated,
            "started_at": self.started_at.isoformat() if self.started_at else None,
            "ended_at": self.ended_at.isoformat() if self.ended_at else None,
            "scheduled_start": self.scheduled_start.isoformat() if self.scheduled_start else None,
            "current_stop_index": self.current_stop_index,
            "delay_minutes": self.delay_minutes,
            "distance_covered_km": round(self.distance_covered_km or 0.0, 2),
            "latest_gps": latest_gps.to_dict() if latest_gps else None,
        }


class GpsLocation(db.Model):
    __tablename__ = "gps_locations"

    id = db.Column(db.Integer, primary_key=True)
    trip_id = db.Column(db.Integer, db.ForeignKey("trips.id", ondelete="CASCADE"), nullable=False, index=True)
    bus_id = db.Column(db.Integer, db.ForeignKey("buses.id", ondelete="CASCADE"), nullable=False, index=True)
    latitude = db.Column(db.Float, nullable=False)
    longitude = db.Column(db.Float, nullable=False)
    speed_kmh = db.Column(db.Float, default=0.0)
    heading = db.Column(db.Float, default=0.0)
    accuracy_m = db.Column(db.Float, nullable=True)
    is_simulated = db.Column(db.Boolean, default=False, nullable=False)
    is_deviation = db.Column(db.Boolean, default=False, nullable=False)
    deviation_distance_m = db.Column(db.Float, default=0.0)
    recorded_at = db.Column(db.DateTime, default=utcnow, nullable=False, index=True)

    trip = db.relationship("Trip", back_populates="gps_locations")
    bus = db.relationship("Bus")

    def to_dict(self) -> dict:
        return {
            "id": self.id,
            "trip_id": self.trip_id,
            "bus_id": self.bus_id,
            "latitude": self.latitude,
            "longitude": self.longitude,
            "speed_kmh": round(self.speed_kmh or 0.0, 1),
            "heading": round(self.heading or 0.0, 1),
            "accuracy_m": self.accuracy_m,
            "is_simulated": self.is_simulated,
            "is_deviation": self.is_deviation,
            "deviation_distance_m": round(self.deviation_distance_m or 0.0, 1),
            "recorded_at": self.recorded_at.isoformat() if self.recorded_at else None,
        }


class GeofenceEvent(db.Model):
    __tablename__ = "geofence_events"

    id = db.Column(db.Integer, primary_key=True)
    trip_id = db.Column(db.Integer, db.ForeignKey("trips.id", ondelete="CASCADE"), nullable=False, index=True)
    bus_id = db.Column(db.Integer, db.ForeignKey("buses.id", ondelete="CASCADE"), nullable=False, index=True)
    route_stop_id = db.Column(db.Integer, db.ForeignKey("route_stops.id", ondelete="CASCADE"), nullable=False)
    event_type = db.Column(db.String(20), nullable=False)  # approaching, enter, exit
    created_at = db.Column(db.DateTime, default=utcnow, nullable=False)

    __table_args__ = (
        db.UniqueConstraint("trip_id", "route_stop_id", "event_type", name="uq_geofence_trip_stop_event"),
    )


class BoardingRecord(db.Model):
    __tablename__ = "boarding_records"

    id = db.Column(db.Integer, primary_key=True)
    student_id = db.Column(db.Integer, db.ForeignKey("students.id", ondelete="CASCADE"), nullable=False, index=True)
    bus_id = db.Column(db.Integer, db.ForeignKey("buses.id", ondelete="CASCADE"), nullable=False)
    trip_id = db.Column(db.Integer, db.ForeignKey("trips.id", ondelete="CASCADE"), nullable=False, index=True)
    verified_by_driver_id = db.Column(db.Integer, db.ForeignKey("drivers.id", ondelete="SET NULL"), nullable=True)
    boarding_status = db.Column(db.String(20), default="boarded", nullable=False)  # boarded, alighted
    latitude = db.Column(db.Float, nullable=True)
    longitude = db.Column(db.Float, nullable=True)
    boarded_at = db.Column(db.DateTime, default=utcnow, nullable=False)

    student = db.relationship("Student", back_populates="boarding_records")
    trip = db.relationship("Trip", back_populates="boarding_records")
    bus = db.relationship("Bus")

    __table_args__ = (
        db.UniqueConstraint("student_id", "trip_id", "boarding_status", name="uq_student_trip_boarding_status"),
    )

    def to_dict(self) -> dict:
        return {
            "id": self.id,
            "student_id": self.student_id,
            "student_code": self.student.student_code if self.student else None,
            "student_name": self.student.full_name if self.student else None,
            "class_grade": self.student.class_grade if self.student else None,
            "bus_id": self.bus_id,
            "bus_number": self.bus.bus_number if self.bus else None,
            "trip_id": self.trip_id,
            "trip_code": self.trip.trip_code if self.trip else None,
            "boarding_status": self.boarding_status,
            "boarded_at": self.boarded_at.isoformat() if self.boarded_at else None,
        }


class EmergencyAlert(db.Model):
    __tablename__ = "emergency_alerts"

    id = db.Column(db.Integer, primary_key=True)
    triggered_by_user_id = db.Column(db.Integer, db.ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    bus_id = db.Column(db.Integer, db.ForeignKey("buses.id", ondelete="SET NULL"), nullable=True, index=True)
    trip_id = db.Column(db.Integer, db.ForeignKey("trips.id", ondelete="SET NULL"), nullable=True)
    severity = db.Column(db.String(20), default="critical", nullable=False)
    alert_type = db.Column(db.String(40), default="sos", nullable=False)
    message = db.Column(db.Text, nullable=False)
    latitude = db.Column(db.Float, nullable=True)
    longitude = db.Column(db.Float, nullable=True)
    status = db.Column(db.String(20), default="open", nullable=False, index=True)  # open, acknowledged, resolved
    resolved_by_user_id = db.Column(db.Integer, db.ForeignKey("users.id", ondelete="SET NULL"), nullable=True)
    resolved_at = db.Column(db.DateTime, nullable=True)
    created_at = db.Column(db.DateTime, default=utcnow, nullable=False, index=True)

    triggered_by = db.relationship("User", foreign_keys=[triggered_by_user_id])
    resolved_by = db.relationship("User", foreign_keys=[resolved_by_user_id])
    bus = db.relationship("Bus")
    trip = db.relationship("Trip")

    def to_dict(self) -> dict:
        return {
            "id": self.id,
            "triggered_by_user_id": self.triggered_by_user_id,
            "triggered_by_name": self.triggered_by.full_name if self.triggered_by else None,
            "triggered_by_role": self.triggered_by.role if self.triggered_by else None,
            "bus_id": self.bus_id,
            "bus_number": self.bus.bus_number if self.bus else None,
            "trip_id": self.trip_id,
            "trip_code": self.trip.trip_code if self.trip else None,
            "severity": self.severity,
            "alert_type": self.alert_type,
            "message": self.message,
            "latitude": self.latitude,
            "longitude": self.longitude,
            "status": self.status,
            "resolved_by_name": self.resolved_by.full_name if self.resolved_by else None,
            "resolved_at": self.resolved_at.isoformat() if self.resolved_at else None,
            "created_at": self.created_at.isoformat() if self.created_at else None,
        }


class Notification(db.Model):
    __tablename__ = "notifications"

    id = db.Column(db.Integer, primary_key=True)
    user_id = db.Column(db.Integer, db.ForeignKey("users.id", ondelete="CASCADE"), nullable=True, index=True)
    target_role = db.Column(db.String(30), nullable=True, index=True)
    bus_id = db.Column(db.Integer, db.ForeignKey("buses.id", ondelete="SET NULL"), nullable=True)
    trip_id = db.Column(db.Integer, db.ForeignKey("trips.id", ondelete="SET NULL"), nullable=True)
    notification_type = db.Column(db.String(50), nullable=False, index=True)
    title = db.Column(db.String(160), nullable=False)
    message = db.Column(db.Text, nullable=False)
    severity = db.Column(db.String(20), default="info", nullable=False)  # info, success, warning, danger
    is_read = db.Column(db.Boolean, default=False, nullable=False, index=True)
    is_simulated = db.Column(db.Boolean, default=False, nullable=False)
    metadata_json = db.Column(db.JSON, default=dict)
    created_at = db.Column(db.DateTime, default=utcnow, nullable=False, index=True)

    user = db.relationship("User")

    def to_dict(self) -> dict:
        return {
            "id": self.id,
            "user_id": self.user_id,
            "target_role": self.target_role,
            "bus_id": self.bus_id,
            "trip_id": self.trip_id,
            "notification_type": self.notification_type,
            "title": self.title,
            "message": self.message,
            "severity": self.severity,
            "is_read": self.is_read,
            "is_simulated": self.is_simulated,
            "metadata": self.metadata_json or {},
            "created_at": self.created_at.isoformat() if self.created_at else None,
        }
