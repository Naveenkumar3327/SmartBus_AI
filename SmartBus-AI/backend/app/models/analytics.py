from backend.extensions import db
from backend.app.models.user import utcnow


class HistoricalTripData(db.Model):
    __tablename__ = "historical_trip_data"

    id = db.Column(db.Integer, primary_key=True)
    route_id = db.Column(db.Integer, db.ForeignKey("routes.id", ondelete="CASCADE"), nullable=False, index=True)
    bus_id = db.Column(db.Integer, db.ForeignKey("buses.id", ondelete="SET NULL"), nullable=True)
    trip_id = db.Column(db.Integer, db.ForeignKey("trips.id", ondelete="SET NULL"), nullable=True)
    day_of_week = db.Column(db.Integer, nullable=False)  # 0=Mon .. 6=Sun
    departure_hour = db.Column(db.Integer, nullable=False)
    distance_km = db.Column(db.Float, nullable=False)
    traffic_level = db.Column(db.String(20), default="moderate", nullable=False)  # low, moderate, high
    weather_condition = db.Column(db.String(20), default="clear", nullable=False)  # clear, rain, fog
    stop_count = db.Column(db.Integer, default=4)
    scheduled_duration_min = db.Column(db.Float, nullable=False)
    actual_duration_min = db.Column(db.Float, nullable=False)
    delay_minutes = db.Column(db.Float, default=0.0)
    was_delayed = db.Column(db.Boolean, default=False, nullable=False)
    recorded_date = db.Column(db.Date, nullable=False, index=True)
    created_at = db.Column(db.DateTime, default=utcnow, nullable=False)

    route = db.relationship("Route")

    def to_dict(self) -> dict:
        return {
            "id": self.id,
            "route_id": self.route_id,
            "route_name": self.route.name if self.route else None,
            "day_of_week": self.day_of_week,
            "departure_hour": self.departure_hour,
            "distance_km": self.distance_km,
            "traffic_level": self.traffic_level,
            "weather_condition": self.weather_condition,
            "stop_count": self.stop_count,
            "scheduled_duration_min": self.scheduled_duration_min,
            "actual_duration_min": self.actual_duration_min,
            "delay_minutes": self.delay_minutes,
            "was_delayed": self.was_delayed,
            "recorded_date": self.recorded_date.isoformat() if self.recorded_date else None,
        }


class PredictionRecord(db.Model):
    __tablename__ = "prediction_records"

    id = db.Column(db.Integer, primary_key=True)
    trip_id = db.Column(db.Integer, db.ForeignKey("trips.id", ondelete="SET NULL"), nullable=True, index=True)
    route_id = db.Column(db.Integer, db.ForeignKey("routes.id", ondelete="CASCADE"), nullable=False, index=True)
    bus_id = db.Column(db.Integer, db.ForeignKey("buses.id", ondelete="CASCADE"), nullable=False, index=True)
    prediction_type = db.Column(db.String(30), default="eta", nullable=False)  # eta, delay, deviation
    predicted_eta_minutes = db.Column(db.Float, nullable=True)
    delay_probability = db.Column(db.Float, nullable=True)
    is_delayed_predicted = db.Column(db.Boolean, default=False)
    deviation_detected = db.Column(db.Boolean, default=False)
    deviation_meters = db.Column(db.Float, default=0.0)
    method_used = db.Column(db.String(60), nullable=False)  # ml_random_forest, baseline_haversine
    model_version = db.Column(db.String(40), default="untrained")
    confidence_score = db.Column(db.Float, default=0.0)
    details_json = db.Column(db.JSON, default=dict)
    created_at = db.Column(db.DateTime, default=utcnow, nullable=False, index=True)

    route = db.relationship("Route")
    bus = db.relationship("Bus")

    def to_dict(self) -> dict:
        return {
            "id": self.id,
            "trip_id": self.trip_id,
            "route_id": self.route_id,
            "route_name": self.route.name if self.route else None,
            "bus_id": self.bus_id,
            "bus_number": self.bus.bus_number if self.bus else None,
            "prediction_type": self.prediction_type,
            "predicted_eta_minutes": round(self.predicted_eta_minutes, 1)
            if self.predicted_eta_minutes is not None
            else None,
            "delay_probability": round(self.delay_probability, 3) if self.delay_probability is not None else None,
            "is_delayed_predicted": self.is_delayed_predicted,
            "deviation_detected": self.deviation_detected,
            "deviation_meters": round(self.deviation_meters or 0.0, 1),
            "method_used": self.method_used,
            "model_version": self.model_version,
            "confidence_score": round(self.confidence_score or 0.0, 2),
            "details": self.details_json or {},
            "created_at": self.created_at.isoformat() if self.created_at else None,
        }
