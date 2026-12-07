from backend.app.models.user import Student
from tests.conftest import login_as


def test_role_isolation_between_portals(client):
    # Unauthenticated redirected
    assert client.get("/admin/dashboard").status_code == 302
    assert client.get("/api/tracking/buses").status_code == 401

    # Parent cannot access Admin or Driver
    login_as(client, "parent1@test.edu", "Parent@123")
    assert client.get("/admin/dashboard").status_code == 403
    assert client.get("/admin/api/buses").status_code == 403
    assert client.get("/driver/dashboard").status_code == 403
    assert client.post("/driver/api/trip/start", json={}).status_code == 403
    client.get("/logout")

    # Driver cannot access Admin or Parent
    login_as(client, "driver1@test.edu", "Driver@123")
    assert client.get("/admin/dashboard").status_code == 403
    assert client.get("/parent/dashboard").status_code == 403
    client.get("/logout")


def test_parent_and_student_cannot_view_other_students_data(client, app):
    with app.app_context():
        stu1 = Student.query.filter_by(student_code="STU-001").first()
        stu2 = Student.query.filter_by(student_code="STU-002").first()
        s1_id, s2_id = stu1.id, stu2.id

    login_as(client, "parent1@test.edu", "Parent@123")
    assert client.get(f"/api/portal/student/{s1_id}/tracking").status_code == 200
    assert client.get(f"/api/portal/student/{s2_id}/tracking").status_code == 403
    assert client.get(f"/api/portal/student/{s2_id}/qr.png").status_code == 403

    # Tracking API only shows BUS-01 (Parent1's child's bus), NOT BUS-02
    buses = client.get("/api/tracking/buses").get_json()["buses"]
    assert [b["bus_number"] for b in buses] == ["BUS-01"]
    client.get("/logout")

    # Student1 cannot view Student2
    login_as(client, "student1@test.edu", "Student@123")
    assert client.get(f"/api/portal/student/{s1_id}/tracking").status_code == 200
    assert client.get(f"/api/portal/student/{s2_id}/tracking").status_code == 403
