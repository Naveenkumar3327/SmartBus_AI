import os
import sys
from datetime import date, timedelta
from pathlib import Path

import pytest

ROOT_DIR = Path(__file__).resolve().parent.parent
if str(ROOT_DIR) not in sys.path:
    sys.path.insert(0, str(ROOT_DIR))

from backend.app import create_app
from backend.app.models import (
    Administrator,
    Bus,
    Driver,
    HistoricalTripData,
    Parent,
    Route,
    RouteStop,
    Student,
    StudentBusAssignment,
    User,
)
from backend.config import TestingConfig
from backend.extensions import db


@pytest.fixture()
def app(tmp_path):
    class LocalTestConfig(TestingConfig):
        AI_MODEL_DIR = str(tmp_path / "ai_artifacts")

    application = create_app(LocalTestConfig)
    with application.app_context():
        db.create_all()
        _seed_test_fixtures()
    yield application
    with application.app_context():
        db.session.remove()
        db.drop_all()


@pytest.fixture()
def client(app):
    return app.test_client()


def _seed_test_fixtures():
    # Admin
    admin_u = User(email="admin@test.edu", username="admin", full_name="Test Admin", role="admin")
    admin_u.set_password("Admin@123")
    db.session.add(admin_u)
    db.session.flush()
    db.session.add(Administrator(user_id=admin_u.id, employee_code="ADM-T1"))

    # Drivers
    d1_u = User(email="driver1@test.edu", username="driver1", full_name="Driver One", phone="111", role="driver")
    d1_u.set_password("Driver@123")
    d2_u = User(email="driver2@test.edu", username="driver2", full_name="Driver Two", phone="222", role="driver")
    d2_u.set_password("Driver@123")
    db.session.add_all([d1_u, d2_u])
    db.session.flush()
    d1 = Driver(user_id=d1_u.id, license_number="LIC-001")
    d2 = Driver(user_id=d2_u.id, license_number="LIC-002")
    db.session.add_all([d1, d2])
    db.session.flush()

    # Parents
    p1_u = User(email="parent1@test.edu", username="parent1", full_name="Parent One", phone="333", role="parent")
    p1_u.set_password("Parent@123")
    p2_u = User(email="parent2@test.edu", username="parent2", full_name="Parent Two", phone="444", role="parent")
    p2_u.set_password("Parent@123")
    db.session.add_all([p1_u, p2_u])
    db.session.flush()
    p1 = Parent(user_id=p1_u.id, address="Addr 1")
    p2 = Parent(user_id=p2_u.id, address="Addr 2")
    db.session.add_all([p1, p2])
    db.session.flush()

    # Routes & Stops
    r1 = Route(
        route_code="RT-1",
        name="North Loop",
        origin_name="Origin A",
        destination_name="Campus",
        total_distance_km=10.0,
        estimated_duration_min=30,
        polyline_points=[{"lat": 12.9900, "lng": 77.5700}, {"lat": 12.9716, "lng": 77.5946}],
    )
    r2 = Route(
        route_code="RT-2",
        name="East Loop",
        origin_name="Origin B",
        destination_name="Campus",
        total_distance_km=12.0,
        estimated_duration_min=35,
        polyline_points=[{"lat": 12.9850, "lng": 77.6410}, {"lat": 12.9716, "lng": 77.5946}],
    )
    db.session.add_all([r1, r2])
    db.session.flush()

    s1 = RouteStop(route_id=r1.id, stop_name="Stop A", stop_order=1, latitude=12.9900, longitude=77.5700, geofence_radius_m=150.0)
    s2 = RouteStop(route_id=r1.id, stop_name="Campus Gate", stop_order=2, latitude=12.9716, longitude=77.5946, geofence_radius_m=150.0)
    s3 = RouteStop(route_id=r2.id, stop_name="Stop B", stop_order=1, latitude=12.9850, longitude=77.6410, geofence_radius_m=150.0)
    db.session.add_all([s1, s2, s3])
    db.session.flush()

    # Buses
    b1 = Bus(registration_number="KA-01-001", bus_number="BUS-01", model="Volvo EV", capacity=40, driver_id=d1.id, route_id=r1.id, status="idle")
    b2 = Bus(registration_number="KA-01-002", bus_number="BUS-02", model="Tata Star", capacity=40, driver_id=d2.id, route_id=r2.id, status="idle")
    db.session.add_all([b1, b2])
    db.session.flush()

    # Students
    st1_u = User(email="student1@test.edu", username="student1", full_name="Student One", role="student")
    st1_u.set_password("Student@123")
    st2_u = User(email="student2@test.edu", username="student2", full_name="Student Two", role="student")
    st2_u.set_password("Student@123")
    db.session.add_all([st1_u, st2_u])
    db.session.flush()

    st1 = Student(user_id=st1_u.id, student_code="STU-001", full_name="Student One", class_grade="Grade 10", parent_id=p1.id, qr_token="QR-TOK-1")
    st2 = Student(user_id=st2_u.id, student_code="STU-002", full_name="Student Two", class_grade="Grade 11", parent_id=p2.id, qr_token="QR-TOK-2")
    db.session.add_all([st1, st2])
    db.session.flush()

    db.session.add_all([
        StudentBusAssignment(student_id=st1.id, bus_id=b1.id, route_id=r1.id, pickup_stop_id=s1.id, dropoff_stop_id=s2.id, pickup_label="Stop A", dropoff_label="Campus Gate"),
        StudentBusAssignment(student_id=st2.id, bus_id=b2.id, route_id=r2.id, pickup_stop_id=s3.id, pickup_label="Stop B", dropoff_label="Campus Gate"),
    ])
    db.session.commit()


def login_as(client, identifier, password):
    return client.post("/login", data={"identifier": identifier, "password": password}, follow_redirects=False)
