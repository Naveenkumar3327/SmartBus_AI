from datetime import datetime, timezone
from flask_login import UserMixin
from werkzeug.security import generate_password_hash, check_password_hash
from backend.extensions import db


def utcnow():
    return datetime.now(timezone.utc).replace(tzinfo=None)


class User(UserMixin, db.Model):
    __tablename__ = "users"

    id = db.Column(db.Integer, primary_key=True)
    email = db.Column(db.String(150), unique=True, nullable=False, index=True)
    username = db.Column(db.String(80), unique=True, nullable=False, index=True)
    password_hash = db.Column(db.String(255), nullable=False)
    full_name = db.Column(db.String(150), nullable=False)
    phone = db.Column(db.String(30), nullable=True)
    role = db.Column(db.String(30), nullable=False, index=True)  # admin, driver, parent, student
    avatar_color = db.Column(db.String(20), default="#2563EB")
    is_active = db.Column(db.Boolean, default=True, nullable=False)
    reset_token = db.Column(db.String(120), nullable=True, index=True)
    reset_token_expires_at = db.Column(db.DateTime, nullable=True)
    notification_preferences = db.Column(
        db.JSON,
        default=lambda: {
            "bus_started": True,
            "bus_approaching": True,
            "bus_arrived": True,
            "bus_delayed": True,
            "route_changed": True,
            "trip_completed": True,
            "emergency_alert": True,
            "browser_push": False,
        },
    )
    created_at = db.Column(db.DateTime, default=utcnow, nullable=False)
    updated_at = db.Column(db.DateTime, default=utcnow, onupdate=utcnow, nullable=False)
    last_login_at = db.Column(db.DateTime, nullable=True)

    admin_profile = db.relationship("Administrator", back_populates="user", uselist=False, cascade="all, delete-orphan")
    driver_profile = db.relationship("Driver", back_populates="user", uselist=False, cascade="all, delete-orphan")
    parent_profile = db.relationship("Parent", back_populates="user", uselist=False, cascade="all, delete-orphan")
    student_profile = db.relationship("Student", back_populates="user", uselist=False, cascade="all, delete-orphan")

    def set_password(self, password: str) -> None:
        self.password_hash = generate_password_hash(password)

    def check_password(self, password: str) -> bool:
        return check_password_hash(self.password_hash, password)

    def get_initials(self) -> str:
        parts = [p[0].upper() for p in (self.full_name or self.username).split() if p]
        return "".join(parts[:2]) or "U"

    def to_dict(self) -> dict:
        return {
            "id": self.id,
            "email": self.email,
            "username": self.username,
            "full_name": self.full_name,
            "phone": self.phone,
            "role": self.role,
            "avatar_color": self.avatar_color,
            "is_active": self.is_active,
            "notification_preferences": self.notification_preferences or {},
            "created_at": self.created_at.isoformat() if self.created_at else None,
            "last_login_at": self.last_login_at.isoformat() if self.last_login_at else None,
        }


class Administrator(db.Model):
    __tablename__ = "administrators"

    id = db.Column(db.Integer, primary_key=True)
    user_id = db.Column(db.Integer, db.ForeignKey("users.id", ondelete="CASCADE"), unique=True, nullable=False)
    employee_code = db.Column(db.String(50), unique=True, nullable=False)
    department = db.Column(db.String(100), default="Fleet Operations")
    designation = db.Column(db.String(100), default="Transport Administrator")
    created_at = db.Column(db.DateTime, default=utcnow, nullable=False)

    user = db.relationship("User", back_populates="admin_profile")


class Driver(db.Model):
    __tablename__ = "drivers"

    id = db.Column(db.Integer, primary_key=True)
    user_id = db.Column(db.Integer, db.ForeignKey("users.id", ondelete="CASCADE"), unique=True, nullable=False)
    license_number = db.Column(db.String(60), unique=True, nullable=False, index=True)
    license_expiry = db.Column(db.Date, nullable=True)
    experience_years = db.Column(db.Integer, default=1)
    emergency_contact = db.Column(db.String(30), nullable=True)
    availability_status = db.Column(
        db.String(30), default="available", nullable=False, index=True
    )  # available, on_trip, off_duty, on_leave
    rating = db.Column(db.Float, default=4.8)
    created_at = db.Column(db.DateTime, default=utcnow, nullable=False)
    updated_at = db.Column(db.DateTime, default=utcnow, onupdate=utcnow, nullable=False)

    user = db.relationship("User", back_populates="driver_profile")
    assigned_buses = db.relationship("Bus", back_populates="driver", lazy="dynamic")
    trips = db.relationship("Trip", back_populates="driver", lazy="dynamic")

    def to_dict(self) -> dict:
        bus = self.assigned_buses.first()
        return {
            "id": self.id,
            "user_id": self.user_id,
            "full_name": self.user.full_name if self.user else None,
            "email": self.user.email if self.user else None,
            "phone": self.user.phone if self.user else None,
            "license_number": self.license_number,
            "license_expiry": self.license_expiry.isoformat() if self.license_expiry else None,
            "experience_years": self.experience_years,
            "emergency_contact": self.emergency_contact,
            "availability_status": self.availability_status,
            "rating": self.rating,
            "assigned_bus_id": bus.id if bus else None,
            "assigned_bus_number": bus.bus_number if bus else None,
            "assigned_route_name": bus.route.name if bus and bus.route else None,
            "is_active": self.user.is_active if self.user else False,
        }


class Parent(db.Model):
    __tablename__ = "parents"

    id = db.Column(db.Integer, primary_key=True)
    user_id = db.Column(db.Integer, db.ForeignKey("users.id", ondelete="CASCADE"), unique=True, nullable=False)
    address = db.Column(db.String(255), nullable=True)
    secondary_phone = db.Column(db.String(30), nullable=True)
    relationship_type = db.Column(db.String(40), default="Guardian")
    created_at = db.Column(db.DateTime, default=utcnow, nullable=False)
    updated_at = db.Column(db.DateTime, default=utcnow, onupdate=utcnow, nullable=False)

    user = db.relationship("User", back_populates="parent_profile")
    students = db.relationship("Student", back_populates="parent", lazy="dynamic")

    def to_dict(self) -> dict:
        linked_students = [
            {
                "id": s.id,
                "student_code": s.student_code,
                "full_name": s.full_name,
                "class_grade": s.class_grade,
            }
            for s in self.students.all()
        ]
        return {
            "id": self.id,
            "user_id": self.user_id,
            "full_name": self.user.full_name if self.user else None,
            "email": self.user.email if self.user else None,
            "phone": self.user.phone if self.user else None,
            "secondary_phone": self.secondary_phone,
            "address": self.address,
            "relationship_type": self.relationship_type,
            "students": linked_students,
            "student_count": len(linked_students),
            "is_active": self.user.is_active if self.user else False,
        }


class Student(db.Model):
    __tablename__ = "students"

    id = db.Column(db.Integer, primary_key=True)
    user_id = db.Column(db.Integer, db.ForeignKey("users.id", ondelete="SET NULL"), unique=True, nullable=True)
    student_code = db.Column(db.String(50), unique=True, nullable=False, index=True)
    full_name = db.Column(db.String(150), nullable=False)
    class_grade = db.Column(db.String(80), nullable=False)
    department = db.Column(db.String(100), nullable=True)
    parent_id = db.Column(db.Integer, db.ForeignKey("parents.id", ondelete="SET NULL"), nullable=True, index=True)
    parent_contact_phone = db.Column(db.String(30), nullable=True)
    parent_contact_email = db.Column(db.String(150), nullable=True)
    qr_token = db.Column(db.String(120), unique=True, nullable=False, index=True)
    created_at = db.Column(db.DateTime, default=utcnow, nullable=False)
    updated_at = db.Column(db.DateTime, default=utcnow, onupdate=utcnow, nullable=False)

    user = db.relationship("User", back_populates="student_profile")
    parent = db.relationship("Parent", back_populates="students")
    assignment = db.relationship(
        "StudentBusAssignment", back_populates="student", uselist=False, cascade="all, delete-orphan"
    )
    boarding_records = db.relationship("BoardingRecord", back_populates="student", lazy="dynamic")

    def to_dict(self) -> dict:
        assign = self.assignment
        return {
            "id": self.id,
            "user_id": self.user_id,
            "student_code": self.student_code,
            "full_name": self.full_name,
            "class_grade": self.class_grade,
            "department": self.department,
            "parent_id": self.parent_id,
            "parent_name": self.parent.user.full_name if self.parent and self.parent.user else None,
            "parent_contact_phone": self.parent_contact_phone,
            "parent_contact_email": self.parent_contact_email,
            "qr_token": self.qr_token,
            "bus_id": assign.bus_id if assign else None,
            "bus_number": assign.bus.bus_number if assign and assign.bus else None,
            "route_id": assign.route_id if assign else None,
            "route_name": assign.route.name if assign and assign.route else None,
            "pickup_stop_id": assign.pickup_stop_id if assign else None,
            "dropoff_stop_id": assign.dropoff_stop_id if assign else None,
            "pickup_label": assign.pickup_label if assign else None,
            "dropoff_label": assign.dropoff_label if assign else None,
        }
