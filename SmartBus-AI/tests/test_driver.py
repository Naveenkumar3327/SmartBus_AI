from backend.app.models.analytics import HistoricalTripData
from tests.conftest import login_as


def test_driver_trip_lifecycle_gps_and_qr_boarding(client, app):
    login_as(client, "driver1@test.edu", "Driver@123")
    assert client.get("/driver/dashboard").status_code == 200

    # Start trip
    start = client.post("/driver/api/trip/start", json={"latitude": 12.9900, "longitude": 77.5700})
    assert start.status_code == 201

    # Duplicate active trip blocked
    dup = client.post("/driver/api/trip/start", json={})
    assert dup.status_code == 409

    # Invalid GPS rejected
    bad_gps = client.post("/driver/api/gps", json={"latitude": 999, "longitude": 77.57})
    assert bad_gps.status_code == 400

    # Valid GPS accepted
    good_gps = client.post("/driver/api/gps", json={"latitude": 12.9850, "longitude": 77.5760, "speed_kmh": 34.5})
    assert good_gps.status_code == 200
    assert good_gps.get_json()["snapshot"]["gps_status"] == "live"

    # QR Boarding verify STU-001 (assigned to BUS-01)
    qr_ok = client.post("/driver/api/boarding/verify", json={"qr_payload": "SMARTBUS:STU:STU-001:QR-TOK-1", "boarding_status": "boarded"})
    assert qr_ok.status_code == 201

    # Duplicate boarding prevented
    qr_dup = client.post("/driver/api/boarding/verify", json={"qr_payload": "QR-TOK-1", "boarding_status": "boarded"})
    assert qr_dup.status_code == 409

    # Wrong bus student rejected (STU-002 is on BUS-02)
    qr_wrong = client.post("/driver/api/boarding/verify", json={"qr_payload": "QR-TOK-2", "boarding_status": "boarded"})
    assert qr_wrong.status_code == 409

    # End trip
    end = client.post("/driver/api/trip/end", json={"latitude": 12.9716, "longitude": 77.5946})
    assert end.status_code == 200
    assert end.get_json()["trip"]["status"] == "completed"

    with app.app_context():
        assert HistoricalTripData.query.count() == 1

    # Demo GPS simulation step when no real trip is active
    sim_res = client.post("/driver/api/demo-gps", json={})
    assert sim_res.status_code == 200
    assert sim_res.get_json()["snapshot"]["is_simulated"] is True
