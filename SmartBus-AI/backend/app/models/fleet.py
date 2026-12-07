from backend.extensions import db
from backend.app.models.user import utcnow


class Route(db.Model):
    __tablename__ = "routes"

    id = db.Column(db.Integer, primary_key=True)
    route_code = db.Column(db.String(40), unique=True, nullable=False, index=True)
    name = db.Column(db.String(150), nullable=False)
    description = db.Column(db.Text, nullable=True)
    origin_name = db.Column(db.String(150), nullable=False)
    destination_name = db.Column(db.String(150), nullable=False)
    total_distance_km = db.Column(db.Float, default=0.0)
    estimated_duration_min = db.Column(db.Integer, default=30)
    polyline_points = db.Column(db.JSON, default=list)
    is_active = db.Column(db.Boolean, default=True, nullable=False)
    created_at = db.Column(db.DateTime, default=utcnow, nullable=False)
    updated_at = db.Column(db.DateTime, default=utcnow, onupdate=utcnow, nullable=False)

    stops = db.relationship(
        "RouteStop",
        back_populates="route",
        order_by="RouteStop.stop_order",
        cascade="all, delete-orphan",
    )
    buses = db.relationship("Bus", back_populates="route", lazy="dynamic")
    trips = db.relationship("Trip", back_populates="route", lazy="dynamic")

    def to_dict(self, include_stops: bool = True) -> dict:
        data = {
            "id": self.id,
            "route_code": self.route_code,
            "name": self.name,
            "description": self.description,
            "origin_name": self.origin_name,
            "destination_name": self.destination_name,
            "total_distance_km": round(self.total_distance_km or 0.0, 2),
            "estimated_duration_min": self.estimated_duration_min,
            "polyline_points": self.polyline_points or [],
            "is_active": self.is_active,
            "stop_count": len(self.stops),
            "bus_count": self.buses.count(),
        }
        if include_stops:
            data["stops"] = [s.to_dict() for s in self.stops]
        return data


class RouteStop(db.Model):
    __tablename__ = "route_stops"

    id = db.Column(db.Integer, primary_key=True)
    route_id = db.Column(db.Integer, db.ForeignKey("routes.id", ondelete="CASCADE"), nullable=False, index=True)
    stop_name = db.Column(db.String(150), nullable=False)
    stop_order = db.Column(db.Integer, nullable=False, default=1)
    latitude = db.Column(db.Float, nullable=False)
    longitude = db.Column(db.Float, nullable=False)
    scheduled_arrival_offset_min = db.Column(db.Integer, default=0)
    geofence_radius_m = db.Column(db.Float, default=150.0)
    stop_type = db.Column(db.String(20), default="both", nullable=False)  # pickup, dropoff, both
    created_at = db.Column(db.DateTime, default=utcnow, nullable=False)

    route = db.relationship("Route", back_populates="stops")

    def to_dict(self) -> dict:
        return {
            "id": self.id,
            "route_id": self.route_id,
            "stop_name": self.stop_name,
            "stop_order": self.stop_order,
            "latitude": self.latitude,
            "longitude": self.longitude,
            "scheduled_arrival_offset_min": self.scheduled_arrival_offset_min,
            "geofence_radius_m": self.geofence_radius_m,
            "stop_type": self.stop_type,
        }


class Bus(db.Model):
    __tablename__ = "buses"

    id = db.Column(db.Integer, primary_key=True)
    registration_number = db.Column(db.String(50), unique=True, nullable=False, index=True)
    bus_number = db.Column(db.String(40), unique=True, nullable=False, index=True)
    model = db.Column(db.String(100), nullable=False)
    manufacturer = db.Column(db.String(100), default="Ashok Leyland")
    capacity = db.Column(db.Integer, nullable=False, default=40)
    year = db.Column(db.Integer, default=2023)
    driver_id = db.Column(db.Integer, db.ForeignKey("drivers.id", ondelete="SET NULL"), nullable=True, index=True)
    route_id = db.Column(db.Integer, db.ForeignKey("routes.id", ondelete="SET NULL"), nullable=True, index=True)
    status = db.Column(db.String(30), default="idle", nullable=False, index=True)  # active, idle, maintenance, inactive
    last_service_date = db.Column(db.Date, nullable=True)
    next_service_date = db.Column(db.Date, nullable=True)
    odometer_km = db.Column(db.Float, default=0.0)
    fuel_type = db.Column(db.String(30), default="Diesel")
    notes = db.Column(db.Text, nullable=True)
    created_at = db.Column(db.DateTime, default=utcnow, nullable=False)
    updated_at = db.Column(db.DateTime, default=utcnow, onupdate=utcnow, nullable=False)

    driver = db.relationship("Driver", back_populates="assigned_buses")
    route = db.relationship("Route", back_populates="buses")
    trips = db.relationship("Trip", back_populates="bus", lazy="dynamic", cascade="all, delete-orphan")
    maintenance_records = db.relationship(
        "MaintenanceRecord", back_populates="bus", lazy="dynamic", cascade="all, delete-orphan"
    )
    student_assignments = db.relationship(
        "StudentBusAssignment", back_populates="bus", lazy="dynamic", cascade="all, delete-orphan"
    )

    def to_dict(self) -> dict:
        return {
            "id": self.id,
            "registration_number": self.registration_number,
            "bus_number": self.bus_number,
            "model": self.model,
            "manufacturer": self.manufacturer,
            "capacity": self.capacity,
            "year": self.year,
            "driver_id": self.driver_id,
            "driver_name": self.driver.user.full_name if self.driver and self.driver.user else None,
            "driver_phone": self.driver.user.phone if self.driver and self.driver.user else None,
            "route_id": self.route_id,
            "route_name": self.route.name if self.route else None,
            "route_code": self.route.route_code if self.route else None,
            "status": self.status,
            "last_service_date": self.last_service_date.isoformat() if self.last_service_date else None,
            "next_service_date": self.next_service_date.isoformat() if self.next_service_date else None,
            "odometer_km": self.odometer_km,
            "fuel_type": self.fuel_type,
            "notes": self.notes,
            "assigned_students_count": self.student_assignments.filter_by(is_active=True).count(),
        }


class StudentBusAssignment(db.Model):
    __tablename__ = "student_bus_assignments"

    id = db.Column(db.Integer, primary_key=True)
    student_id = db.Column(db.Integer, db.ForeignKey("students.id", ondelete="CASCADE"), unique=True, nullable=False)
    bus_id = db.Column(db.Integer, db.ForeignKey("buses.id", ondelete="CASCADE"), nullable=False, index=True)
    route_id = db.Column(db.Integer, db.ForeignKey("routes.id", ondelete="CASCADE"), nullable=False, index=True)
    pickup_stop_id = db.Column(db.Integer, db.ForeignKey("route_stops.id", ondelete="SET NULL"), nullable=True)
    dropoff_stop_id = db.Column(db.Integer, db.ForeignKey("route_stops.id", ondelete="SET NULL"), nullable=True)
    pickup_label = db.Column(db.String(150), nullable=True)
    dropoff_label = db.Column(db.String(150), nullable=True)
    is_active = db.Column(db.Boolean, default=True, nullable=False)
    assigned_at = db.Column(db.DateTime, default=utcnow, nullable=False)

    student = db.relationship("Student", back_populates="assignment")
    bus = db.relationship("Bus", back_populates="student_assignments")
    route = db.relationship("Route")
    pickup_stop = db.relationship("RouteStop", foreign_keys=[pickup_stop_id])
    dropoff_stop = db.relationship("RouteStop", foreign_keys=[dropoff_stop_id])


class MaintenanceRecord(db.Model):
    __tablename__ = "maintenance_records"

    id = db.Column(db.Integer, primary_key=True)
    bus_id = db.Column(db.Integer, db.ForeignKey("buses.id", ondelete="CASCADE"), nullable=False, index=True)
    service_type = db.Column(db.String(100), nullable=False)
    description = db.Column(db.Text, nullable=True)
    service_date = db.Column(db.Date, nullable=False)
    next_due_date = db.Column(db.Date, nullable=True)
    cost = db.Column(db.Float, default=0.0)
    vendor = db.Column(db.String(120), nullable=True)
    status = db.Column(db.String(30), default="completed", nullable=False)  # scheduled, in_progress, completed
    performed_by = db.Column(db.String(120), nullable=True)
    created_at = db.Column(db.DateTime, default=utcnow, nullable=False)

    bus = db.relationship("Bus", back_populates="maintenance_records")

    def to_dict(self) -> dict:
        return {
            "id": self.id,
            "bus_id": self.bus_id,
            "bus_number": self.bus.bus_number if self.bus else None,
            "service_type": self.service_type,
            "description": self.description,
            "service_date": self.service_date.isoformat() if self.service_date else None,
            "next_due_date": self.next_due_date.isoformat() if self.next_due_date else None,
            "cost": self.cost,
            "vendor": self.vendor,
            "status": self.status,
            "performed_by": self.performed_by,
        }
