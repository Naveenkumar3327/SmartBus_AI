from backend.app.models.user import User
from tests.conftest import login_as


def test_landing_and_health(client):
    assert client.get("/").status_code == 200
    resp = client.get("/health")
    assert resp.status_code == 200
    assert resp.get_json()["status"] == "ok"


def test_password_is_hashed_not_plaintext(app):
    with app.app_context():
        u = User.query.filter_by(email="admin@test.edu").first()
        assert u is not None
        assert u.password_hash != "Admin@123"
        assert u.check_password("Admin@123")
        assert not u.check_password("wrong")


def test_login_roles_and_logout(client):
    bad = login_as(client, "admin@test.edu", "WrongPassword")
    assert bad.status_code == 401

    ok = login_as(client, "admin@test.edu", "Admin@123")
    assert ok.status_code == 302
    assert "/admin/dashboard" in ok.location

    me = client.get("/api/auth/me")
    assert me.status_code == 200
    assert me.get_json()["user"]["role"] == "admin"

    out = client.get("/logout", follow_redirects=False)
    assert out.status_code == 302


def test_public_registration_allows_parent_blocks_admin(client):
    blocked = client.post(
        "/register",
        data={
            "role": "admin",
            "full_name": "Evil Admin",
            "username": "eviladmin",
            "email": "evil@test.edu",
            "password": "Password123",
            "confirm_password": "Password123",
        },
    )
    assert blocked.status_code == 403

    ok = client.post(
        "/register",
        data={
            "role": "parent",
            "full_name": "New Parent",
            "username": "newparent",
            "email": "newparent@test.edu",
            "password": "Password123",
            "confirm_password": "Password123",
        },
        follow_redirects=False,
    )
    assert ok.status_code == 302
    assert "/parent/dashboard" in ok.location


def test_forgot_and_reset_password_flow(client, app):
    client.post("/forgot-password", data={"email": "parent1@test.edu"})
    with app.app_context():
        u = User.query.filter_by(email="parent1@test.edu").first()
        assert u.reset_token is not None
        token = u.reset_token

    res = client.post(
        f"/reset-password/{token}",
        data={"password": "NewSecure99!", "confirm_password": "NewSecure99!"},
        follow_redirects=False,
    )
    assert res.status_code == 302
    login_resp = login_as(client, "parent1@test.edu", "NewSecure99!")
    assert login_resp.status_code == 302
