from datetime import date, timedelta

from backend.app.models.analytics import HistoricalTripData
from backend.app.models.fleet import Bus, Route
from backend.extensions import db
from tests.conftest import login_as


def test_ai_untrained_baseline_then_trained_prediction(client, app):
    login_as(client, "admin@test.edu", "Admin@123")
    with app.app_context():
        bus = Bus.query.filter_by(bus_number="BUS-01").first()
        bus_id = bus.id
        route = Route.query.first()
        route_id = route.id

    # Before training: clearly reports baseline_haversine and model_trained=False
    pred1 = client.get(f"/api/ai/predict?bus_id={bus_id}").get_json()["prediction"]
    assert pred1["model_trained"] is False
    assert pred1["method_used"] == "baseline_haversine"

    # Attempt train with insufficient samples -> 400
    assert client.post("/admin/api/ai/train").status_code == 400

    # Add 30 historical trip records and train Scikit-learn pipeline
    with app.app_context():
        for i in range(30):
            db.session.add(
                HistoricalTripData(
                    route_id=route_id,
                    bus_id=bus_id,
                    day_of_week=i % 5,
                    departure_hour=7 + (i % 3),
                    distance_km=10.0,
                    traffic_level="high" if i % 2 == 0 else "low",
                    weather_condition="rain" if i % 4 == 0 else "clear",
                    stop_count=2,
                    scheduled_duration_min=30.0,
                    actual_duration_min=38.0 if i % 2 == 0 else 28.0,
                    delay_minutes=8.0 if i % 2 == 0 else 0.0,
                    was_delayed=(i % 2 == 0),
                    recorded_date=date.today() - timedelta(days=i),
                )
            )
        db.session.commit()

    train_res = client.post("/admin/api/ai/train")
    assert train_res.status_code == 200
    assert train_res.get_json()["is_trained"] is True

    pred2 = client.get(f"/api/ai/predict?bus_id={bus_id}&persist=true").get_json()["prediction"]
    assert pred2["model_trained"] is True
    assert pred2["method_used"] == "ml_random_forest"
    assert pred2["delay_probability"] is not None


def test_csv_and_pdf_report_exports(client):
    login_as(client, "admin@test.edu", "Admin@123")
    for rtype in ["daily_trips", "weekly_trips", "bus_utilization", "driver_activity", "student_boarding", "delays", "emergencies"]:
        csv_resp = client.get(f"/api/reports/export?type={rtype}&format=csv")
        assert csv_resp.status_code == 200
        assert "text/csv" in csv_resp.content_type

        pdf_resp = client.get(f"/api/reports/export?type={rtype}&format=pdf")
        assert pdf_resp.status_code == 200
        assert pdf_resp.data.startswith(b"%PDF-")
