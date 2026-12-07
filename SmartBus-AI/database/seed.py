import argparse
import os
import random
import secrets
import sys
from datetime import date, datetime, timedelta
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parent.parent
if str(ROOT_DIR) not in sys.path:
    sys.path.insert(0, str(ROOT_DIR))

from backend.app import create_app
from backend.app.ai.pipeline import train_models
from backend.app.models import (
    Administrator,
    BoardingRecord,
    Bus,
    Driver,
    EmergencyAlert,
    GeofenceEvent,
    GpsLocation,
    HistoricalTripData,
    MaintenanceRecord,
    Notification,
    Parent,
    PredictionRecord,
    Route,
    RouteStop,
    Student,
    StudentBusAssignment,
    Trip,
    User,
    utcnow,
)
from backend.extensions import db


def clear_all_data():
    """Clear tables in dependency-safe order when --reset is explicitly requested."""
    for model in [
        PredictionRecord,
        HistoricalTripData,
        Notification,
        EmergencyAlert,
        BoardingRecord,
        GeofenceEvent,
        GpsLocation,
        Trip,
        MaintenanceRecord,
        StudentBusAssignment,
        Student,
        Parent,
        Bus,
        Driver,
        RouteStop,
        Route,
        Administrator,
        User,
    ]:
        db.session.query(model).delete()
    db.session.commit()


def _get_or_create_user(email, username, full_name, phone, role, password, avatar_color):
    user = User.query.filter((User.email == email) | (User.username == username)).first()
    if user:
        return user, False
    user = User(
        email=email,
        username=username,
        full_name=full_name,
        phone=phone,
        role=role,
        avatar_color=avatar_color,
        is_active=True,
    )
    user.set_password(password)
    db.session.add(user)
    db.session.flush()
    return user, True


def seed_demo_data(reset: bool = False):
    """Idempotently populate a full interconnected dataset in MySQL."""
    if reset:
        clear_all_data()

    now = utcnow()
    rng = random.Random(2026)

    # 1. Admin Account (1)
    admin_user, created = _get_or_create_user(
        "admin@smartbus.edu", "admin", "Dr. Elena Vance", "+91-98450-10000", "admin", "Admin@123", "#2563EB"
    )
    if created or not admin_user.admin_profile:
        if not Administrator.query.filter_by(user_id=admin_user.id).first():
            db.session.add(
                Administrator(
                    user_id=admin_user.id,
                    employee_code="ADM-001",
                    department="Campus Fleet Operations",
                    designation="Director of Smart Transit",
                )
            )

    # 2. Driver Accounts (8 drivers mapped 1:1 to 8 buses)
    driver_specs = [
        ("driver1@smartbus.edu", "driver1", "Marcus Sterling", "+91-98450-20101", "KA01-DL-984210", 8, "on_trip"),
        ("driver2@smartbus.edu", "driver2", "Priya Nair", "+91-98450-20102", "KA01-DL-984211", 6, "on_trip"),
        ("driver3@smartbus.edu", "driver3", "Carlos Mendez", "+91-98450-20103", "KA01-DL-984212", 11, "on_trip"),
        ("driver4@smartbus.edu", "driver4", "David Kim", "+91-98450-20104", "KA01-DL-984213", 5, "on_trip"),
        ("driver5@smartbus.edu", "driver5", "Arjun Verma", "+91-98450-20105", "KA01-DL-984214", 9, "available"),
        ("driver6@smartbus.edu", "driver6", "Suresh Iyer", "+91-98450-20106", "KA01-DL-984215", 7, "available"),
        ("driver7@smartbus.edu", "driver7", "Meera Krishnan", "+91-98450-20107", "KA01-DL-984216", 4, "available"),
        ("driver8@smartbus.edu", "driver8", "Vikram Rathore", "+91-98450-20108", "KA01-DL-984217", 10, "available"),
    ]
    drivers = []
    for email, uname, name, phone, lic, exp, avail in driver_specs:
        u, _ = _get_or_create_user(email, uname, name, phone, "driver", "Driver@123", "#0EA5E9")
        d = Driver.query.filter_by(user_id=u.id).first()
        if not d:
            d = Driver(
                user_id=u.id,
                license_number=lic,
                license_expiry=date.today() + timedelta(days=540),
                experience_years=exp,
                emergency_contact="+91-98450-00911",
                availability_status=avail,
                rating=round(4.6 + rng.uniform(0.1, 0.35), 2),
            )
            db.session.add(d)
            db.session.flush()
        drivers.append(d)

    # 3. Parent Accounts (20)
    parent_names = [
        ("Sarah Jenkins", "742 Evergreen Terrace, North Hills"),
        ("Rajesh Patel", "118 Oakridge Ave, Tech Park"),
        ("Claire Bennett", "59 Meadowbrook Ln, East Valley"),
        ("Ananya Sharma", "24 Lotus Enclave, Indiranagar"),
        ("Michael Foster", "88 Pinecrest Blvd, Whitefield"),
        ("Deepak Menon", "41 Palm Grove Rd, Koramangala"),
        ("Neha Kapoor", "16 Silver Oak St, Jayanagar"),
        ("Robert Hayes", "93 Cedar Heights, Hebbal"),
        ("Kavita Rao", "105 Lakeview Residency, Bellandur"),
        ("Daniel Brooks", "37 Maplewood Court, Yelahanka"),
        ("Sunita Kulkarni", "62 Heritage Park, Malleshwaram"),
        ("Thomas Wright", "19 Crescent Avenue, HSR Layout"),
        ("Pooja Agarwal", "81 Banyan Tree Lane, Banashankari"),
        ("Kevin O'Connor", "44 Horizon Towers, Electronic City"),
        ("Lakshmi Narayanan", "12 Temple Road, Basavanagudi"),
        ("Hannah Abbott", "77 Riverstone Way, Marathahalli"),
        ("Sanjay Deshmukh", "53 Royal Palms, Sadashivanagar"),
        ("Rachel Green", "29 Blossom Square, Ulsoor"),
        ("Manish Tiwari", "64 Tech Vista, Sarjapur Road"),
        ("Olivia Carter", "15 Sunrise Boulevard, JP Nagar"),
    ]
    parents = []
    for i, (pname, addr) in enumerate(parent_names, start=1):
        u, _ = _get_or_create_user(
            f"parent{i}@smartbus.edu",
            f"parent{i}",
            pname,
            f"+91-98451-{30100 + i}",
            "parent",
            "Parent@123",
            "#6366F1",
        )
        p = Parent.query.filter_by(user_id=u.id).first()
        if not p:
            p = Parent(
                user_id=u.id,
                address=addr,
                secondary_phone=f"+91-98452-{40100 + i}",
                relationship_type="Parent" if i % 3 != 0 else "Guardian",
            )
            db.session.add(p)
            db.session.flush()
        parents.append(p)

    # 4. Realistic Bus Routes (8 routes with 5 stops each)
    route_specs = [
        {
            "route_code": "RT-01",
            "name": "North Hills Campus Express",
            "description": "High-frequency corridor connecting North Hills & Hebbal to Main Campus Gate A.",
            "origin_name": "North Hills Plaza",
            "destination_name": "Main Campus Gate A",
            "total_distance_km": 14.6,
            "estimated_duration_min": 34,
            "stops": [
                ("North Hills Plaza", 13.0282, 77.5712, 0, "pickup"),
                ("Hebbal Flyover Junction", 13.0165, 77.5812, 8, "pickup"),
                ("Maple Avenue Crossing", 12.9995, 77.5868, 16, "both"),
                ("University Library Circle", 12.9812, 77.5918, 25, "dropoff"),
                ("Main Campus Gate A", 12.9716, 77.5946, 34, "dropoff"),
            ],
        },
        {
            "route_code": "RT-02",
            "name": "Tech Corridor & Bellandur Shuttle",
            "description": "Dedicated shuttle serving Tech Park, Bellandur, and Innovation Dormitories.",
            "origin_name": "Tech Park Terminal",
            "destination_name": "Innovation Campus Hub",
            "total_distance_km": 12.4,
            "estimated_duration_min": 30,
            "stops": [
                ("Tech Park Terminal", 12.9362, 77.6680, 0, "pickup"),
                ("Bellandur Lake Gate", 12.9448, 77.6480, 8, "pickup"),
                ("Koramangala Water Tank", 12.9540, 77.6260, 16, "both"),
                ("Richmond Circle", 12.9642, 77.6065, 23, "both"),
                ("Innovation Campus Hub", 12.9716, 77.5946, 30, "dropoff"),
            ],
        },
        {
            "route_code": "RT-03",
            "name": "East Valley & Whitefield Loop",
            "description": "Academic feeder route across Whitefield, Marathahalli, and East Valley.",
            "origin_name": "Whitefield Square",
            "destination_name": "Main Campus Gate B",
            "total_distance_km": 17.8,
            "estimated_duration_min": 42,
            "stops": [
                ("Whitefield Square", 12.9850, 77.7110, 0, "pickup"),
                ("Marathahalli Bridge", 12.9785, 77.6840, 11, "pickup"),
                ("Indiranagar 100ft Rd", 12.9762, 77.6420, 22, "both"),
                ("Ulsoor Lake Promenade", 12.9742, 77.6190, 32, "both"),
                ("Main Campus Gate B", 12.9716, 77.5946, 42, "dropoff"),
            ],
        },
        {
            "route_code": "RT-04",
            "name": "South Heritage & Jayanagar Line",
            "description": "Morning & afternoon express through JP Nagar, Jayanagar, and Basavanagudi.",
            "origin_name": "JP Nagar Phase 3",
            "destination_name": "Main Campus Gate A",
            "total_distance_km": 13.2,
            "estimated_duration_min": 32,
            "stops": [
                ("JP Nagar Phase 3", 12.9120, 77.5890, 0, "pickup"),
                ("Jayanagar 4th Block", 12.9270, 77.5840, 9, "pickup"),
                ("Lalbagh West Gate", 12.9480, 77.5810, 18, "both"),
                ("Corporation Circle", 12.9630, 77.5880, 25, "both"),
                ("Main Campus Gate A", 12.9716, 77.5946, 32, "dropoff"),
            ],
        },
        {
            "route_code": "RT-05",
            "name": "Westside Malleshwaram Link",
            "description": "West zone residential route serving Malleshwaram, Rajajinagar, and Science Block.",
            "origin_name": "Yeshwanthpur Plaza",
            "destination_name": "Science Campus Gate",
            "total_distance_km": 11.5,
            "estimated_duration_min": 28,
            "stops": [
                ("Yeshwanthpur Plaza", 13.0210, 77.5490, 0, "pickup"),
                ("Malleshwaram 18th Cross", 13.0090, 77.5640, 7, "pickup"),
                ("Sadashivanagar Park", 12.9990, 77.5750, 14, "both"),
                ("Palace Grounds Gate", 12.9880, 77.5860, 21, "both"),
                ("Science Campus Gate", 12.9716, 77.5946, 28, "dropoff"),
            ],
        },
        {
            "route_code": "RT-06",
            "name": "HSR & Electronic City Express",
            "description": "High-capacity highway route from Electronic City & HSR Layout.",
            "origin_name": "Electronic City Hub",
            "destination_name": "Engineering Block East",
            "total_distance_km": 19.4,
            "estimated_duration_min": 45,
            "stops": [
                ("Electronic City Hub", 12.8850, 77.6520, 0, "pickup"),
                ("Silk Board Junction", 12.9176, 77.6238, 14, "pickup"),
                ("HSR BDA Complex", 12.9120, 77.6380, 22, "both"),
                ("Dairy Circle", 12.9390, 77.6010, 34, "both"),
                ("Engineering Block East", 12.9716, 77.5946, 45, "dropoff"),
            ],
        },
        {
            "route_code": "RT-07",
            "name": "Yelahanka & Sahakar Nagar Shuttle",
            "description": "North suburban college shuttle serving Yelahanka New Town & Jakkur.",
            "origin_name": "Yelahanka New Town",
            "destination_name": "Main Campus Gate A",
            "total_distance_km": 18.1,
            "estimated_duration_min": 40,
            "stops": [
                ("Yelahanka New Town", 13.0950, 77.5820, 0, "pickup"),
                ("Jakkur Aerodrome", 13.0740, 77.5940, 10, "pickup"),
                ("Sahakar Nagar", 13.0580, 77.5860, 18, "both"),
                ("Mekhri Circle", 13.0120, 77.5830, 30, "both"),
                ("Main Campus Gate A", 12.9716, 77.5946, 40, "dropoff"),
            ],
        },
        {
            "route_code": "RT-08",
            "name": "Sarjapur & Central Metro Loop",
            "description": "Balanced feeder connecting Sarjapur Road, Domlur, and Central Campus.",
            "origin_name": "Sarjapur Signal",
            "destination_name": "Main Campus Gate B",
            "total_distance_km": 15.0,
            "estimated_duration_min": 36,
            "stops": [
                ("Sarjapur Signal", 12.9220, 77.6740, 0, "pickup"),
                ("Domlur Flyover", 12.9610, 77.6387, 12, "pickup"),
                ("Trinity Metro Station", 12.9730, 77.6170, 21, "both"),
                ("MG Road Boulevard", 12.9755, 77.6050, 29, "both"),
                ("Main Campus Gate B", 12.9716, 77.5946, 36, "dropoff"),
            ],
        },
    ]

    routes = []
    for rspec in route_specs:
        r = Route.query.filter_by(route_code=rspec["route_code"]).first()
        if not r:
            r = Route(
                route_code=rspec["route_code"],
                name=rspec["name"],
                description=rspec["description"],
                origin_name=rspec["origin_name"],
                destination_name=rspec["destination_name"],
                total_distance_km=rspec["total_distance_km"],
                estimated_duration_min=rspec["estimated_duration_min"],
                polyline_points=[{"lat": s[1], "lng": s[2]} for s in rspec["stops"]],
                is_active=True,
            )
            db.session.add(r)
            db.session.flush()
            for idx, (sname, lat, lng, offset, stype) in enumerate(rspec["stops"], start=1):
                db.session.add(
                    RouteStop(
                        route_id=r.id,
                        stop_name=sname,
                        stop_order=idx,
                        latitude=lat,
                        longitude=lng,
                        scheduled_arrival_offset_min=offset,
                        geofence_radius_m=180.0,
                        stop_type=stype,
                    )
                )
            db.session.flush()
        routes.append(r)

    # 5. Buses (8 buses with unique registration numbers, assigned to drivers 1..8 & routes 1..8)
    bus_specs = [
        ("KA-01-SB-1001", "BUS-01", "Volvo 9400 Electric", "Volvo", 48, 2024, drivers[0].id, routes[0].id, "active", 18420.5, "Electric"),
        ("KA-01-SB-1002", "BUS-02", "Tata Starbus Ultra", "Tata Motors", 42, 2023, drivers[1].id, routes[1].id, "active", 29110.2, "Diesel"),
        ("KA-01-SB-1003", "BUS-03", "Ashok Leyland Oyster", "Ashok Leyland", 40, 2023, drivers[2].id, routes[2].id, "active", 34205.0, "Diesel"),
        ("KA-01-SB-1004", "BUS-04", "Eicher Skyline Pro", "Eicher", 36, 2022, drivers[3].id, routes[3].id, "active", 41890.0, "CNG"),
        ("KA-01-SB-1005", "BUS-05", "BharatBenz 1017", "BharatBenz", 45, 2022, drivers[4].id, routes[4].id, "idle", 52100.8, "Diesel"),
        ("KA-01-SB-1006", "BUS-06", "Olectra eBuzz K9", "Olectra", 46, 2024, drivers[5].id, routes[5].id, "idle", 14210.0, "Electric"),
        ("KA-01-SB-1007", "BUS-07", "Force Traveller Campus", "Force Motors", 32, 2023, drivers[6].id, routes[6].id, "idle", 22980.4, "Diesel"),
        ("KA-01-SB-1008", "BUS-08", "Tata Ultra EV 9M", "Tata Motors", 44, 2024, drivers[7].id, routes[7].id, "maintenance", 11850.0, "Electric"),
    ]
    buses = []
    for reg, bnum, model, mfr, cap, yr, did, rid, status, odo, fuel in bus_specs:
        b = Bus.query.filter((Bus.bus_number == bnum) | (Bus.registration_number == reg)).first()
        if not b:
            b = Bus(
                registration_number=reg,
                bus_number=bnum,
                model=model,
                manufacturer=mfr,
                capacity=cap,
                year=yr,
                driver_id=did,
                route_id=rid,
                status=status,
                odometer_km=odo,
                last_service_date=date.today() - timedelta(days=30),
                next_service_date=date.today() + timedelta(days=2 if status == "maintenance" else 28),
                fuel_type=fuel,
            )
            db.session.add(b)
            db.session.flush()
        else:
            if b.driver_id is None:
                b.driver_id = did
            if b.route_id is None:
                b.route_id = rid
        buses.append(b)

    # 6. Maintenance Records across all 8 buses
    if MaintenanceRecord.query.count() < 8:
        maint_specs = [
            (buses[0].id, "EV Battery & Brake Calibration", "Quarterly high-voltage diagnostic & regenerative braking check.", -18, 72, 420.0, "VoltFleet Care", "completed", "R. Deshmukh"),
            (buses[1].id, "Engine Oil & Filter Replacement", "10,000 km scheduled preventive oil & air filter replacement.", -25, 65, 290.0, "Metro Motors", "completed", "S. Kulkarni"),
            (buses[2].id, "Tire Rotation & Alignment", "6-wheel alignment and tread depth verification.", -12, 78, 185.0, "Highway Care", "completed", "A. Nair"),
            (buses[3].id, "CNG Kit Pressure Inspection", "Mandatory CNG cylinder safety & valve inspection.", -8, 82, 240.0, "EcoDrive Tech", "completed", "M. Joshi"),
            (buses[4].id, "AC Compressor Servicing", "Cabin cooling coil cleaning & refrigerant top-up.", -5, 25, 310.0, "CoolTransit", "scheduled", "Service Bay 2"),
            (buses[5].id, "Software & Telemetry Diagnostics", "OBD telemetry firmware & charging port inspection.", -10, 80, 150.0, "Olectra Care", "completed", "K. Menon"),
            (buses[6].id, "Suspension & Steering Check", "Front axle ball joint lubrication & wheel bearing check.", -3, 18, 275.0, "Force Service", "scheduled", "Service Bay 1"),
            (buses[7].id, "Traction Inverter Overhaul", "In-progress preventive inverter cooling module replacement.", 0, 90, 1180.0, "Tata EV Care", "in_progress", "Service Bay 3"),
        ]
        for bid, stype, desc, s_off, n_off, cost, vendor, st, perf in maint_specs:
            if not MaintenanceRecord.query.filter_by(bus_id=bid, service_type=stype).first():
                db.session.add(
                    MaintenanceRecord(
                        bus_id=bid,
                        service_type=stype,
                        description=desc,
                        service_date=date.today() + timedelta(days=s_off),
                        next_due_date=date.today() + timedelta(days=n_off),
                        cost=cost,
                        vendor=vendor,
                        status=st,
                        performed_by=perf,
                    )
                )

    # 7. Student Accounts (30) linked to 20 Parents & 8 Buses/Routes
    student_names = [
        ("Ethan Jenkins", "Grade 11 - Science", "Senior High"),
        ("Maya Jenkins", "Grade 8 - STEM", "Middle School"),
        ("Aarav Patel", "B.Tech CS - Sem 4", "Computer Science"),
        ("Diya Patel", "Grade 9 - Honors", "High School"),
        ("Liam Bennett", "Grade 12 - Commerce", "Senior High"),
        ("Chloe Bennett", "Grade 7 - Arts", "Middle School"),
        ("Rohan Sharma", "B.Tech AI - Sem 6", "Artificial Intelligence"),
        ("Ishaan Sharma", "Grade 10 - STEM", "High School"),
        ("Noah Foster", "B.Tech ECE - Sem 2", "Electronics"),
        ("Ella Foster", "Grade 6 - General", "Middle School"),
        ("Siddharth Menon", "B.Tech Mech - Sem 4", "Mechanical"),
        ("Tara Menon", "Grade 11 - Bio", "Senior High"),
        ("Aryan Kapoor", "B.Sc Data Science", "Data Science"),
        ("Zoya Kapoor", "Grade 9 - General", "High School"),
        ("Lucas Hayes", "B.Tech CS - Sem 8", "Computer Science"),
        ("Mia Hayes", "Grade 10 - Honors", "High School"),
        ("Pranav Rao", "MBA Tech - Sem 2", "Management"),
        ("Anika Rao", "Grade 8 - Science", "Middle School"),
        ("Owen Brooks", "B.Tech Civil - Sem 6", "Civil Engineering"),
        ("Grace Brooks", "Grade 12 - STEM", "Senior High"),
        ("Aditi Kulkarni", "B.Tech CS - Sem 4", "Computer Science"),
        ("Oliver Wright", "Grade 11 - Honors", "Senior High"),
        ("Kabir Agarwal", "B.Tech AI - Sem 2", "Artificial Intelligence"),
        ("Nora O'Connor", "Grade 10 - Science", "High School"),
        ("Karthik Narayanan", "B.Tech IT - Sem 6", "Information Tech"),
        ("Sophie Abbott", "Grade 9 - STEM", "High School"),
        ("Vivaan Deshmukh", "B.Tech Robotics", "Robotics"),
        ("Emma Green", "Grade 12 - Arts", "Senior High"),
        ("Harsh Tiwari", "B.Tech CS - Sem 6", "Computer Science"),
        ("Lily Carter", "Grade 11 - STEM", "Senior High"),
    ]

    students = []
    for idx, (sname, cls, dept) in enumerate(student_names, start=1):
        code = f"STU-2026-{idx:03d}"
        parent = parents[(idx - 1) // 2] if idx <= 20 else parents[10 + (idx - 21)]
        bus = buses[(idx - 1) % len(buses)]
        route = bus.route or routes[(idx - 1) % len(routes)]
        stops = sorted(route.stops, key=lambda s: s.stop_order)
        pickup = stops[(idx - 1) % max(1, len(stops) - 1)]
        dropoff = stops[-1]

        stu = Student.query.filter_by(student_code=code).first()
        if stu and stu.user_id is not None:
            if stu.parent_id is None:
                stu.parent_id = parent.id
        else:
            email_cand = f"student{idx}@smartbus.edu"
            uname_cand = f"student{idx}"
            existing_u = User.query.filter((User.email == email_cand) | (User.username == uname_cand)).first()
            if existing_u and Student.query.filter(Student.user_id == existing_u.id).first():
                email_cand = f"stu{idx}@smartbus.edu"
                uname_cand = f"stu{idx}"

            su, _ = _get_or_create_user(
                email_cand,
                uname_cand,
                sname,
                f"+91-98453-{50100 + idx}",
                "student",
                "Student@123",
                "#10B981",
            )

            if not stu:
                stu = Student(
                    user_id=su.id,
                    student_code=code,
                    full_name=sname,
                    class_grade=cls,
                    department=dept,
                    parent_id=parent.id,
                    parent_contact_phone=parent.user.phone,
                    parent_contact_email=parent.user.email,
                    qr_token=f"QR-{code}-{secrets.token_hex(4).upper()}",
                )
                db.session.add(stu)
                db.session.flush()
            else:
                stu.user_id = su.id
                if stu.parent_id is None:
                    stu.parent_id = parent.id

            if not stu.assignment:
                db.session.add(
                    StudentBusAssignment(
                        student_id=stu.id,
                        bus_id=bus.id,
                        route_id=route.id,
                        pickup_stop_id=pickup.id,
                        dropoff_stop_id=dropoff.id,
                        pickup_label=pickup.stop_name,
                        dropoff_label=dropoff.stop_name,
                        is_active=True,
                    )
                )
        students.append(stu)

    # Guarantee every demo credential student1..student30 exists and is fully linked
    for i in range(1, 31):
        uname = f"student{i}"
        email = f"student{i}@smartbus.edu"
        u = User.query.filter((User.username == uname) | (User.email == email)).first()
        if not u:
            u, _ = _get_or_create_user(
                email, uname, f"Diya Patel ({i})", f"+91-98453-{50200 + i}", "student", "Student@123", "#10B981"
            )
            parent = parents[(i - 1) // 2] if i <= 20 else parents[10 + (i - 21)]
            bus = buses[(i - 1) % len(buses)]
            route = bus.route or routes[0]
            stops = sorted(route.stops, key=lambda s: s.stop_order)
            pickup = stops[0] if stops else None
            dropoff = stops[-1] if stops else None
            extra_stu = Student(
                user_id=u.id,
                student_code=f"STU-2026-{30 + i:03d}",
                full_name=u.full_name,
                class_grade="Grade 10 - STEM",
                department="High School",
                parent_id=parent.id,
                parent_contact_phone=parent.user.phone,
                parent_contact_email=parent.user.email,
                qr_token=f"QR-STU-{30 + i:03d}-{secrets.token_hex(4).upper()}",
            )
            db.session.add(extra_stu)
            db.session.flush()
            db.session.add(
                StudentBusAssignment(
                    student_id=extra_stu.id,
                    bus_id=bus.id,
                    route_id=route.id,
                    pickup_stop_id=pickup.id if pickup else None,
                    dropoff_stop_id=dropoff.id if dropoff else None,
                    pickup_label=pickup.stop_name if pickup else "Main Stop",
                    dropoff_label=dropoff.stop_name if dropoff else "Campus Gate",
                    is_active=True,
                )
            )
            students.append(extra_stu)
    db.session.flush()

    # 8. Active Simulated Trips (BUS-01..BUS-04) + GPS History + Boarding/Attendance
    active_specs = [
        (buses[0], "SIM-LIVE-BUS01", "active", 0, 2, 34.5, False),
        (buses[1], "SIM-LIVE-BUS02", "active", 0, 2, 29.0, False),
        (buses[2], "SIM-LIVE-BUS03", "active", 0, 1, 31.2, False),
        (buses[3], "SIM-LIVE-BUS04", "delayed", 12, 2, 18.4, True),
    ]
    for bus, tcode, st, delay_m, stop_idx, spd, add_dev in active_specs:
        if Trip.query.filter_by(trip_code=tcode).first():
            continue
        bus.status = "active"
        if bus.driver:
            bus.driver.availability_status = "on_trip"
        route = bus.route or routes[0]
        stops = sorted(route.stops, key=lambda s: s.stop_order)
        trip = Trip(
            trip_code=tcode,
            bus_id=bus.id,
            driver_id=bus.driver_id,
            route_id=route.id,
            trip_type="morning_pickup",
            status=st,
            is_simulated=True,
            started_at=now - timedelta(minutes=18),
            scheduled_start=now - timedelta(minutes=20),
            scheduled_end=now + timedelta(minutes=16),
            start_latitude=stops[0].latitude,
            start_longitude=stops[0].longitude,
            current_stop_index=stop_idx,
            delay_minutes=delay_m,
            distance_covered_km=round(route.total_distance_km * 0.45, 2),
        )
        db.session.add(trip)
        db.session.flush()

        for step in range(4):
            s_a = stops[min(step, len(stops) - 1)]
            lat = s_a.latitude + (0.0045 if (add_dev and step == 3) else 0.0)
            lng = s_a.longitude - (0.0045 if (add_dev and step == 3) else 0.0)
            db.session.add(
                GpsLocation(
                    trip_id=trip.id,
                    bus_id=bus.id,
                    latitude=lat,
                    longitude=lng,
                    speed_kmh=spd,
                    heading=125.0,
                    accuracy_m=6.0,
                    is_simulated=True,
                    is_deviation=bool(add_dev and step == 3),
                    deviation_distance_m=480.0 if (add_dev and step == 3) else 12.0,
                    recorded_at=now - timedelta(minutes=(12 - step * 3)),
                )
            )

        for s_done in stops[:stop_idx]:
            db.session.add(GeofenceEvent(trip_id=trip.id, bus_id=bus.id, route_stop_id=s_done.id, event_type="enter"))

        bus_students = [s for s in students if s.assignment and s.assignment.bus_id == bus.id]
        for s in bus_students:
            db.session.add(
                BoardingRecord(
                    student_id=s.id,
                    bus_id=bus.id,
                    trip_id=trip.id,
                    verified_by_driver_id=bus.driver_id,
                    boarding_status="boarded",
                    latitude=stops[0].latitude,
                    longitude=stops[0].longitude,
                    boarded_at=now - timedelta(minutes=14),
                )
            )

    # 9. Completed Trips across past 5 days with Boarding & Alighting Attendance
    for day_back in range(1, 6):
        for b_idx, b in enumerate(buses[:6]):
            tcode = f"TRP-D{day_back}-{b.bus_number}"
            if Trip.query.filter_by(trip_code=tcode).first():
                continue
            r = b.route or routes[b_idx % len(routes)]
            stops = sorted(r.stops, key=lambda s: s.stop_order)
            start_t = now - timedelta(days=day_back, hours=3)
            delay_val = 9 if (day_back == 2 and b_idx in (1, 3)) else 0
            end_t = start_t + timedelta(minutes=r.estimated_duration_min + delay_val)
            trp = Trip(
                trip_code=tcode,
                bus_id=b.id,
                driver_id=b.driver_id,
                route_id=r.id,
                trip_type="morning_pickup" if day_back % 2 == 1 else "afternoon_dropoff",
                status="completed",
                is_simulated=False,
                started_at=start_t,
                ended_at=end_t,
                scheduled_start=start_t,
                scheduled_end=start_t + timedelta(minutes=r.estimated_duration_min),
                start_latitude=stops[0].latitude,
                start_longitude=stops[0].longitude,
                end_latitude=stops[-1].latitude,
                end_longitude=stops[-1].longitude,
                current_stop_index=len(stops),
                delay_minutes=delay_val,
                distance_covered_km=r.total_distance_km,
            )
            db.session.add(trp)
            db.session.flush()

            bus_students = [s for s in students if s.assignment and s.assignment.bus_id == b.id]
            for s in bus_students:
                db.session.add(
                    BoardingRecord(
                        student_id=s.id,
                        bus_id=b.id,
                        trip_id=trp.id,
                        verified_by_driver_id=b.driver_id,
                        boarding_status="boarded",
                        boarded_at=start_t + timedelta(minutes=5),
                    )
                )
                db.session.add(
                    BoardingRecord(
                        student_id=s.id,
                        bus_id=b.id,
                        trip_id=trp.id,
                        verified_by_driver_id=b.driver_id,
                        boarding_status="alighted",
                        boarded_at=end_t - timedelta(minutes=1),
                    )
                )

    # 10. Historical Trip Data for AI Model Training (240 records)
    if HistoricalTripData.query.count() < 200:
        for day_offset in range(1, 16):
            rec_date = date.today() - timedelta(days=day_offset)
            for r_idx, r in enumerate(routes):
                for dep_hr, traffic in [(7, "moderate"), (8, "high")]:
                    weather = rng.choices(["clear", "rain", "fog"], weights=[0.74, 0.18, 0.08])[0]
                    traffic_mult = {"low": 0.9, "moderate": 1.04, "high": 1.24}[traffic]
                    weather_mult = {"clear": 1.0, "rain": 1.16, "fog": 1.22}[weather]
                    noise = rng.uniform(-2.0, 6.0)
                    actual = max(14.0, round(r.estimated_duration_min * traffic_mult * weather_mult + noise, 1))
                    delay = max(0.0, round(actual - r.estimated_duration_min, 1))
                    db.session.add(
                        HistoricalTripData(
                            route_id=r.id,
                            bus_id=buses[r_idx].id,
                            day_of_week=rec_date.weekday(),
                            departure_hour=dep_hr,
                            distance_km=r.total_distance_km,
                            traffic_level=traffic,
                            weather_condition=weather,
                            stop_count=len(r.stops),
                            scheduled_duration_min=float(r.estimated_duration_min),
                            actual_duration_min=actual,
                            delay_minutes=delay,
                            was_delayed=delay > 5.0,
                            recorded_date=rec_date,
                        )
                    )

    # 11. Rich Notifications & Emergency Alerts (ensure every user has relevant notifications)
    if Notification.query.filter_by(user_id=admin_user.id).count() < 3:
        db.session.add_all(
            [
                Notification(
                    user_id=admin_user.id,
                    target_role="admin",
                    bus_id=buses[3].id,
                    notification_type="route_changed",
                    title="[DEMO SIM] Route Deviation Detected: BUS-04",
                    message="BUS-04 deviated 480m near Lalbagh West Gate due to traffic diversion.",
                    severity="warning",
                    is_simulated=True,
                ),
                Notification(
                    user_id=admin_user.id,
                    target_role="admin",
                    bus_id=buses[7].id,
                    notification_type="bus_delayed",
                    title="Maintenance Bay Alert: BUS-08",
                    message="BUS-08 traction inverter overhaul in progress at Service Bay 3.",
                    severity="warning",
                ),
                Notification(
                    user_id=admin_user.id,
                    target_role="admin",
                    bus_id=buses[0].id,
                    notification_type="driver_started_trip",
                    title="Driver Started Trip: BUS-01",
                    message="Marcus Sterling started morning pickup on assigned campus route.",
                    severity="info",
                    is_simulated=True,
                ),
            ]
        )

    for stu in students:
        if not stu.assignment:
            continue
        b = stu.assignment.bus
        is_sim_bus = b.id in (buses[0].id, buses[1].id, buses[2].id, buses[3].id)
        if stu.parent and stu.parent.user_id and Notification.query.filter_by(user_id=stu.parent.user_id).count() == 0:
            if is_sim_bus:
                db.session.add(
                    Notification(
                        user_id=stu.parent.user_id,
                        target_role="parent",
                        bus_id=b.id,
                        notification_type="bus_arrived",
                        title=f"Boarding Confirmed: {stu.full_name}",
                        message=f"{stu.full_name} boarded {b.bus_number} at {stu.assignment.pickup_label}.",
                        severity="success",
                        is_simulated=True,
                    )
                )
                if b.id == buses[3].id:
                    db.session.add(
                        Notification(
                            user_id=stu.parent.user_id,
                            target_role="parent",
                            bus_id=b.id,
                            notification_type="bus_delayed",
                            title=f"Delay Alert: {b.bus_number}",
                            message=f"{b.bus_number} is running 12 min behind schedule.",
                            severity="warning",
                            is_simulated=True,
                        )
                    )
            else:
                db.session.add(
                    Notification(
                        user_id=stu.parent.user_id,
                        target_role="parent",
                        bus_id=b.id,
                        notification_type="trip_completed",
                        title=f"Student Reached Campus: {stu.full_name}",
                        message=f"{stu.full_name} arrived safely and alighted from {b.bus_number}.",
                        severity="success",
                    )
                )
        if stu.user_id and Notification.query.filter_by(user_id=stu.user_id).count() == 0:
            db.session.add(
                Notification(
                    user_id=stu.user_id,
                    target_role="student",
                    bus_id=b.id,
                    notification_type="bus_started" if is_sim_bus else "bus_arrived",
                    title=f"{b.bus_number} {'En Route to Campus' if is_sim_bus else 'QR Boarding Pass Ready'}",
                    message=f"Assigned route: {stu.assignment.route.name}.",
                    severity="info",
                    is_simulated=is_sim_bus,
                )
            )

    if EmergencyAlert.query.count() == 0:
        db.session.add_all(
            [
                EmergencyAlert(
                    triggered_by_user_id=drivers[3].user_id,
                    bus_id=buses[3].id,
                    severity="high",
                    alert_type="breakdown",
                    message="Heavy corridor congestion & detour near Lalbagh West Gate; 12 min delay reported.",
                    latitude=12.9480,
                    longitude=77.5810,
                    status="open",
                ),
                EmergencyAlert(
                    triggered_by_user_id=drivers[2].user_id,
                    bus_id=buses[2].id,
                    severity="high",
                    alert_type="breakdown",
                    message="Minor tire pressure warning checked and cleared at Whitefield Square depot.",
                    latitude=12.9850,
                    longitude=77.7110,
                    status="resolved",
                    resolved_by_user_id=admin_user.id,
                    resolved_at=now - timedelta(days=1),
                ),
            ]
        )

    db.session.commit()

    model_dir = os.path.join(str(ROOT_DIR), "backend", "app", "ai", "artifacts")
    train_res = train_models(model_dir)
    print("Seed completed successfully.")
    print(
        f"Totals -> Users: {User.query.count()}, Drivers: {Driver.query.count()}, "
        f"Parents: {Parent.query.count()}, Students: {Student.query.count()}, "
        f"Buses: {Bus.query.count()}, Routes: {Route.query.count()}, "
        f"Trips: {Trip.query.count()}, Boarding: {BoardingRecord.query.count()}, "
        f"Maintenance: {MaintenanceRecord.query.count()}, Notifications: {Notification.query.count()}"
    )
    print("AI Model Training Result:", train_res)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Seed AI Smart Bus Tracking demo data.")
    parser.add_argument("--reset", action="store_true", help="Clear existing data before seeding.")
    args = parser.parse_args()

    app = create_app()
    with app.app_context():
        db.create_all()
        seed_demo_data(reset=args.reset)
