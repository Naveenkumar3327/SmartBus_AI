from backend.app.models.tracking import Notification
from tests.conftest import login_as


def test_geofence_no_duplicate_alerts_and_deviation_detection(client, app):
    login_as(client, "driver1@test.edu", "Driver@123")
    client.post("/driver/api/trip/start", json={})

    # Ping inside Stop A geofence (12.9900, 77.5700) twice
    r1 = client.post("/driver/api/gps", json={"latitude": 12.9900, "longitude": 77.5700, "speed_kmh": 15})
    assert r1.status_code == 200
    assert any(ev["event"] == "enter" for ev in r1.get_json()["snapshot"]["geofence_events"])

    r2 = client.post("/driver/api/gps", json={"latitude": 12.9901, "longitude": 77.5701, "speed_kmh": 14})
    assert r2.status_code == 200
    # Must NOT fire enter again for same stop on repeated GPS pings
    assert not any(ev["event"] == "enter" for ev in r2.get_json()["snapshot"]["geofence_events"])

    # Ping way off route corridor (>350m away) -> deviation detected
    r_dev = client.post("/driver/api/gps", json={"latitude": 12.9500, "longitude": 77.5200, "speed_kmh": 40})
    assert r_dev.status_code == 200
    assert r_dev.get_json()["snapshot"]["latest_gps"]["is_deviation"] is True


def test_notifications_sos_and_demo_simulation(client, app):
    # Driver triggers SOS
    login_as(client, "driver1@test.edu", "Driver@123")
    sos = client.post("/api/emergency/sos", json={"alert_type": "sos", "message": "Engine overheating"})
    assert sos.status_code == 201
    alert_id = sos.get_json()["alert"]["id"]
    client.get("/logout")

    # Admin receives notification, resolves SOS, and runs demo simulation step
    login_as(client, "admin@test.edu", "Admin@123")
    notifs = client.get("/api/notifications").get_json()
    assert notifs["unread_count"] >= 1

    assert client.post("/api/notifications/read-all").status_code == 200
    assert client.get("/api/notifications").get_json()["unread_count"] == 0

    assert client.post(f"/admin/api/emergencies/{alert_id}/resolve", json={"status": "resolved"}).status_code == 200

    sim = client.post("/api/simulation/step", json={})
    assert sim.status_code == 200
    buses = sim.get_json()["buses"]
    assert len(buses) >= 1
    assert all(b["is_simulated"] is True and b["gps_status"] == "simulated" for b in buses)


def test_socketio_auth_and_live_gps_broadcast(app):
    from backend.extensions import socketio

    # Unauthenticated rejected
    unauth = socketio.test_client(app)
    assert not unauth.is_connected()

    # Admin connects and subscribes to bus 1
    admin_http = app.test_client()
    login_as(admin_http, "admin@test.edu", "Admin@123")
    admin_sio = socketio.test_client(app, flask_test_client=admin_http)
    assert admin_sio.is_connected()
    admin_sio.emit("subscribe_bus", {"bus_id": 1})
    assert any(e["name"] == "socket:subscribed" for e in admin_sio.get_received())

    # Driver starts trip and emits GPS over Socket.IO
    drv_http = app.test_client()
    login_as(drv_http, "driver1@test.edu", "Driver@123")
    assert drv_http.post("/driver/api/trip/start", json={}).status_code == 201
    drv_sio = socketio.test_client(app, flask_test_client=drv_http)
    assert drv_sio.is_connected()
    drv_sio.emit("driver:gps_update", {"latitude": 12.982, "longitude": 77.581, "speed_kmh": 31.0})

    drv_events = drv_sio.get_received()
    assert any(e["name"] == "driver:gps_ack" for e in drv_events)
    admin_events = admin_sio.get_received()
    assert any(e["name"] == "bus:location_update" for e in admin_events)

    drv_sio.disconnect()
    admin_sio.disconnect()

