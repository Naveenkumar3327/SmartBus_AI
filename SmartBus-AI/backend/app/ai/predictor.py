from datetime import datetime
from pathlib import Path
from typing import Any, Dict, Optional, Tuple

import joblib
import pandas as pd
from flask import current_app

from backend.app.ai.pipeline import get_model_metadata
from backend.app.models.analytics import PredictionRecord
from backend.app.models.fleet import Route
from backend.app.utils.validators import haversine_meters, point_to_segment_distance_meters
from backend.extensions import db


def detect_route_deviation(
    lat: float, lng: float, route: Optional[Route], threshold_meters: float = 350.0
) -> Tuple[bool, float]:
    """Compare current GPS coordinates against assigned route polyline or stops."""
    if not route:
        return False, 0.0

    points = []
    if route.polyline_points and isinstance(route.polyline_points, list):
        for pt in route.polyline_points:
            if isinstance(pt, dict) and "lat" in pt and "lng" in pt:
                points.append((float(pt["lat"]), float(pt["lng"])))

    if len(points) < 2 and route.stops:
        points = [(s.latitude, s.longitude) for s in route.stops]

    if not points:
        return False, 0.0

    if len(points) == 1:
        dist = haversine_meters(lat, lng, points[0][0], points[0][1])
        return dist > threshold_meters, round(dist, 2)

    min_dist = min(
        point_to_segment_distance_meters(lat, lng, points[i][0], points[i][1], points[i + 1][0], points[i + 1][1])
        for i in range(len(points) - 1)
    )
    return min_dist > threshold_meters, round(min_dist, 2)


def calculate_remaining_distance_km(
    current_lat: Optional[float],
    current_lng: Optional[float],
    route: Optional[Route],
    target_lat: Optional[float] = None,
    target_lng: Optional[float] = None,
) -> float:
    if current_lat is None or current_lng is None:
        return float(route.total_distance_km or 8.0) if route else 8.0

    if target_lat is not None and target_lng is not None:
        return round((haversine_meters(current_lat, current_lng, target_lat, target_lng) / 1000.0) * 1.22, 2)

    if route and route.stops:
        last_stop = route.stops[-1]
        return round(
            (haversine_meters(current_lat, current_lng, last_stop.latitude, last_stop.longitude) / 1000.0) * 1.22, 2
        )

    return float(route.total_distance_km or 8.0) if route else 8.0


def predict_trip_eta_and_delay(
    route: Route,
    bus_id: int,
    trip_id: Optional[int] = None,
    remaining_distance_km: Optional[float] = None,
    current_speed_kmh: float = 0.0,
    traffic_level: str = "moderate",
    weather_condition: str = "clear",
    persist: bool = False,
) -> Dict[str, Any]:
    """Predict ETA and delay probability using trained ML models, or clearly labeled baseline fallback."""
    model_dir = current_app.config.get("AI_MODEL_DIR", "backend/app/ai/artifacts")
    meta = get_model_metadata(model_dir)

    total_dist = float(route.total_distance_km or 10.0)
    rem_dist = float(remaining_distance_km if remaining_distance_km is not None else total_dist)
    rem_ratio = min(1.0, max(0.05, rem_dist / max(total_dist, 0.5)))
    scheduled_min = float(route.estimated_duration_min or 30.0)
    stop_count = len(route.stops) if route.stops else 4

    now = datetime.now()
    day_of_week = now.weekday()
    departure_hour = now.hour

    if meta.get("is_trained"):
        eta_model = joblib.load(Path(model_dir) / "eta_model.joblib")
        delay_model = joblib.load(Path(model_dir) / "delay_model.joblib")

        X_pred = pd.DataFrame(
            [
                {
                    "route_id": int(route.id),
                    "day_of_week": day_of_week,
                    "departure_hour": departure_hour,
                    "distance_km": total_dist,
                    "traffic_level": traffic_level,
                    "weather_condition": weather_condition,
                    "stop_count": stop_count,
                    "scheduled_duration_min": scheduled_min,
                }
            ]
        )

        full_duration_pred = float(eta_model.predict(X_pred)[0])
        predicted_eta = max(1.0, round(full_duration_pred * rem_ratio, 1))

        # Adjust slightly for live instantaneous speed if moving steadily
        if current_speed_kmh >= 12.0 and rem_dist > 0.2:
            live_kinematic_eta = (rem_dist / current_speed_kmh) * 60.0 + max(0, int(stop_count * rem_ratio) * 0.5)
            predicted_eta = round(0.65 * predicted_eta + 0.35 * live_kinematic_eta, 1)

        classes = list(delay_model.classes_)
        probs = delay_model.predict_proba(X_pred)[0]
        delay_prob = float(probs[classes.index(1)]) if 1 in classes else 0.0
        is_delayed = delay_prob >= 0.5

        result = {
            "route_id": route.id,
            "route_name": route.name,
            "bus_id": bus_id,
            "trip_id": trip_id,
            "predicted_eta_minutes": predicted_eta,
            "delay_probability": round(delay_prob, 3),
            "is_delayed_predicted": bool(is_delayed),
            "remaining_distance_km": round(rem_dist, 2),
            "method_used": "ml_random_forest",
            "model_trained": True,
            "model_version": meta.get("model_version", "rf-trained"),
            "confidence_score": round(float(meta.get("metrics", {}).get("delay_accuracy", 0.82)), 2),
            "explanation": (
                f"Predicted via trained Scikit-learn RandomForest models ({meta.get('sample_count')} historical trips). "
                f"Factors: {traffic_level} traffic, {weather_condition} weather, {rem_dist:.1f} km remaining."
            ),
        }
    else:
        # Clearly identified baseline method when insufficient training data / untrained model
        assumed_speed = current_speed_kmh if current_speed_kmh >= 10.0 else 28.0
        traffic_factor = {"low": 0.9, "moderate": 1.0, "high": 1.28}.get(traffic_level, 1.0)
        weather_factor = {"clear": 1.0, "rain": 1.15, "fog": 1.22}.get(weather_condition, 1.0)
        base_minutes = (rem_dist / assumed_speed) * 60.0 * traffic_factor * weather_factor + (stop_count * rem_ratio * 0.8)
        predicted_eta = max(1.0, round(base_minutes, 1))

        result = {
            "route_id": route.id,
            "route_name": route.name,
            "bus_id": bus_id,
            "trip_id": trip_id,
            "predicted_eta_minutes": predicted_eta,
            "delay_probability": None,
            "is_delayed_predicted": predicted_eta > (scheduled_min * rem_ratio * 1.18),
            "remaining_distance_km": round(rem_dist, 2),
            "method_used": "baseline_haversine",
            "model_trained": False,
            "model_version": "untrained",
            "confidence_score": 0.55,
            "explanation": (
                "Baseline distance/speed estimation active (ML model not yet trained). "
                "Delay probability requires a trained Scikit-learn classifier."
            ),
        }

    if persist:
        rec = PredictionRecord(
            trip_id=trip_id,
            route_id=route.id,
            bus_id=bus_id,
            prediction_type="eta",
            predicted_eta_minutes=result["predicted_eta_minutes"],
            delay_probability=result["delay_probability"],
            is_delayed_predicted=result["is_delayed_predicted"],
            method_used=result["method_used"],
            model_version=result["model_version"],
            confidence_score=result["confidence_score"],
            details_json={"explanation": result["explanation"], "remaining_distance_km": rem_dist},
        )
        db.session.add(rec)
        db.session.commit()

    return result
