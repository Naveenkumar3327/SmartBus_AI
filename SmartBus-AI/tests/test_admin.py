from tests.conftest import login_as


def test_admin_pages_and_overview_stats(client):
    login_as(client, "admin@test.edu", "Admin@123")
    for path in [
        "/admin/dashboard",
        "/admin/live-tracking",
        "/admin/buses",
        "/admin/drivers",
        "/admin/students",
        "/admin/parents",
        "/admin/routes",
        "/admin/trips",
        "/admin/notifications",
        "/admin/ai-insights",
        "/admin/reports",
        "/admin/settings",
        "/admin/attendance",
        "/admin/maintenance",
    ]:
        assert client.get(path).status_code == 200

    assert client.get("/admin/api/attendance").status_code == 200

    ov = client.get("/admin/api/overview").get_json()
    assert ov["stats"]["total_buses"] == 2
    assert ov["stats"]["total_drivers"] == 2
    assert ov["stats"]["total_students"] == 2


def test_bus_driver_student_parent_route_crud(client):
    login_as(client, "admin@test.edu", "Admin@123")

    # Create Route + Stop
    r_res = client.post(
        "/admin/api/routes",
        json={
            "route_code": "RT-NEW",
            "name": "South Campus",
            "origin_name": "South Gate",
            "destination_name": "Main Campus",
            "stops": [
                {"stop_name": "South Gate", "latitude": 12.94, "longitude": 77.58},
                {"stop_name": "Main Campus", "latitude": 12.97, "longitude": 77.59},
            ],
        },
    )
    assert r_res.status_code == 201
    route_id = r_res.get_json()["route"]["id"]
    assert r_res.get_json()["route"]["total_distance_km"] > 0

    # Create Bus + duplicate conflict check
    b_res = client.post(
        "/admin/api/buses",
        json={"bus_number": "BUS-99", "registration_number": "KA-01-9999", "model": "Eicher EV", "capacity": 45, "route_id": route_id},
    )
    assert b_res.status_code == 201
    bus_id = b_res.get_json()["bus"]["id"]

    dup_bus = client.post(
        "/admin/api/buses",
        json={"bus_number": "BUS-99", "registration_number": "KA-01-9999", "model": "Eicher EV"},
    )
    assert dup_bus.status_code == 409

    # Update & Maintenance
    assert client.put(f"/admin/api/buses/{bus_id}", json={"capacity": 50}).status_code == 200
    assert client.post("/admin/api/maintenance", json={"bus_id": bus_id, "service_type": "Oil & Brake", "cost": 200}).status_code == 201

    # Create Driver
    d_res = client.post(
        "/admin/api/drivers",
        json={"full_name": "Driver Three", "email": "d3@test.edu", "license_number": "LIC-003", "bus_id": bus_id},
    )
    assert d_res.status_code == 201

    # Create Parent & Student linked together
    s_res = client.post(
        "/admin/api/students",
        json={"student_code": "STU-099", "full_name": "Alice Test", "class_grade": "Grade 9", "bus_id": bus_id},
    )
    assert s_res.status_code == 201
    stu_id = s_res.get_json()["student"]["id"]

    p_res = client.post(
        "/admin/api/parents",
        json={"full_name": "Bob Test", "email": "bob@test.edu", "student_ids": [stu_id]},
    )
    assert p_res.status_code == 201
    assert len(p_res.get_json()["parent"]["students"]) == 1

    # Cleanup delete bus
    assert client.delete(f"/admin/api/buses/{bus_id}").status_code == 200
