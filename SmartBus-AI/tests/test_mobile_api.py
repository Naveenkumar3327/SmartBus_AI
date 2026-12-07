def test_mobile_auth_and_portal_json_endpoints(client, app):
    # CSRF token endpoint
    csrf_resp = client.get("/api/auth/csrf-token")
    assert csrf_resp.status_code == 200
    assert csrf_resp.get_json()["csrf_token"]

    # Mobile login as admin
    admin_login = client.post("/api/auth/login", json={"identifier": "admin@test.edu", "password": "Admin@123"})
    assert admin_login.status_code == 200
    admin_data = admin_login.get_json()
    assert admin_data["user"]["role"] == "admin"
    assert admin_data["token"]

    # Admin JSON endpoints
    for ep in [
        "/admin/api/overview",
        "/admin/api/trips",
        "/admin/api/maintenance",
        "/admin/api/emergencies",
        "/admin/api/ai/insights",
        "/admin/api/settings",
    ]:
        res = client.get(ep)
        assert res.status_code == 200, f"Failed {ep}: {res.data}"

    # Logout and login as driver with Bearer token
    assert client.post("/api/auth/logout").status_code == 200
    drv_login = client.post("/api/auth/login", json={"identifier": "driver1@test.edu", "password": "Driver@123"})
    assert drv_login.status_code == 200
    drv_token = drv_login.get_json()["token"]

    # Driver dashboard + trip start/pause/resume/end
    assert client.get("/driver/api/dashboard").status_code == 200
    assert client.post("/driver/api/trip/start", json={"latitude": 12.99, "longitude": 77.57}).status_code == 201
    pause = client.post("/driver/api/trip/pause")
    assert pause.status_code == 200
    assert pause.get_json()["trip"]["status"] == "paused"
    resume = client.post("/driver/api/trip/resume")
    assert resume.status_code == 200
    assert resume.get_json()["trip"]["status"] == "active"
    assert client.post("/driver/api/trip/end", json={"latitude": 12.9716, "longitude": 77.5946}).status_code == 200

    # Logout and check parent/student JSON overviews using Bearer auth
    client.post("/api/auth/logout")
    par_login = client.post("/api/auth/login", json={"identifier": "parent1@test.edu", "password": "Parent@123"})
    assert par_login.status_code == 200
    par_token = par_login.get_json()["token"]
    client.post("/api/auth/logout")

    par_ov = client.get("/api/portal/parent/overview", headers={"Authorization": f"Bearer {par_token}"})
    assert par_ov.status_code == 200
    assert len(par_ov.get_json()["students"]) == 1

    stu_login = client.post("/api/auth/login", json={"identifier": "student1@test.edu", "password": "Student@123"})
    assert stu_login.status_code == 200
    stu_ov = client.get("/api/portal/student/overview")
    assert stu_ov.status_code == 200
    assert stu_ov.get_json()["student"]["student_code"] == "STU-001"
