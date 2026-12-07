import json
import os
from datetime import datetime, timezone
from pathlib import Path
from typing import Dict, Any

import joblib
import numpy as np
import pandas as pd
from sklearn.compose import ColumnTransformer
from sklearn.ensemble import RandomForestClassifier, RandomForestRegressor
from sklearn.metrics import accuracy_score, mean_absolute_error, r2_score
from sklearn.model_selection import train_test_split
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import OneHotEncoder, StandardScaler

from backend.app.models.analytics import HistoricalTripData

MIN_TRAINING_SAMPLES = 25


def _build_dataframe(records) -> pd.DataFrame:
    rows = [
        {
            "route_id": int(r.route_id),
            "day_of_week": int(r.day_of_week),
            "departure_hour": int(r.departure_hour),
            "distance_km": float(r.distance_km),
            "traffic_level": r.traffic_level or "moderate",
            "weather_condition": r.weather_condition or "clear",
            "stop_count": int(r.stop_count or 4),
            "scheduled_duration_min": float(r.scheduled_duration_min),
            "actual_duration_min": float(r.actual_duration_min),
            "was_delayed": int(bool(r.was_delayed)),
        }
        for r in records
    ]
    return pd.DataFrame(rows)


def _create_preprocessor() -> ColumnTransformer:
    numeric_features = ["day_of_week", "departure_hour", "distance_km", "stop_count", "scheduled_duration_min"]
    categorical_features = ["route_id", "traffic_level", "weather_condition"]
    return ColumnTransformer(
        transformers=[
            ("num", StandardScaler(), numeric_features),
            ("cat", OneHotEncoder(handle_unknown="ignore"), categorical_features),
        ]
    )


def get_model_metadata(model_dir: str) -> Dict[str, Any]:
    meta_path = Path(model_dir) / "model_metadata.json"
    if not meta_path.exists():
        return {
            "is_trained": False,
            "model_version": "untrained",
            "message": "No trained Scikit-learn model found. Using baseline distance/speed estimation.",
        }
    try:
        with open(meta_path, "r", encoding="utf-8") as fh:
            data = json.load(fh)
        eta_exists = (Path(model_dir) / "eta_model.joblib").exists()
        delay_exists = (Path(model_dir) / "delay_model.joblib").exists()
        data["is_trained"] = bool(data.get("is_trained") and eta_exists and delay_exists)
        return data
    except (OSError, json.JSONDecodeError):
        return {
            "is_trained": False,
            "model_version": "untrained",
            "message": "Model metadata unreadable. Using baseline estimation.",
        }


def train_models(model_dir: str) -> Dict[str, Any]:
    """Prepare historical trip dataset and train Scikit-learn ETA & Delay models."""
    records = HistoricalTripData.query.all()
    sample_count = len(records)

    if sample_count < MIN_TRAINING_SAMPLES:
        return {
            "is_trained": False,
            "status": "insufficient_data",
            "sample_count": sample_count,
            "required_samples": MIN_TRAINING_SAMPLES,
            "message": (
                f"Insufficient historical trip records ({sample_count}/{MIN_TRAINING_SAMPLES}). "
                "Baseline Haversine speed estimation remains active until enough trips are recorded."
            ),
        }

    df = _build_dataframe(records)
    feature_cols = [
        "route_id",
        "day_of_week",
        "departure_hour",
        "distance_km",
        "traffic_level",
        "weather_condition",
        "stop_count",
        "scheduled_duration_min",
    ]
    X = df[feature_cols]
    y_eta = df["actual_duration_min"]
    y_delay = df["was_delayed"]

    X_train, X_test, y_eta_train, y_eta_test, y_del_train, y_del_test = train_test_split(
        X, y_eta, y_delay, test_size=0.2, random_state=42
    )

    eta_pipeline = Pipeline(
        steps=[
            ("prep", _create_preprocessor()),
            ("model", RandomForestRegressor(n_estimators=120, max_depth=10, random_state=42)),
        ]
    )
    eta_pipeline.fit(X_train, y_eta_train)
    eta_preds = eta_pipeline.predict(X_test)
    mae = float(mean_absolute_error(y_eta_test, eta_preds))
    r2 = float(r2_score(y_eta_test, eta_preds)) if len(y_eta_test) > 1 else 0.0

    # Handle single-class edge case cleanly
    unique_classes = np.unique(y_del_train)
    delay_pipeline = Pipeline(
        steps=[
            ("prep", _create_preprocessor()),
            ("model", RandomForestClassifier(n_estimators=120, max_depth=8, random_state=42)),
        ]
    )
    delay_pipeline.fit(X_train, y_del_train)
    delay_preds = delay_pipeline.predict(X_test)
    delay_acc = float(accuracy_score(y_del_test, delay_preds))

    out_dir = Path(model_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    joblib.dump(eta_pipeline, out_dir / "eta_model.joblib")
    joblib.dump(delay_pipeline, out_dir / "delay_model.joblib")

    version = datetime.now(timezone.utc).strftime("rf-v%Y%m%d%H%M%S")
    metadata = {
        "is_trained": True,
        "status": "trained",
        "model_version": version,
        "algorithm_eta": "RandomForestRegressor (Scikit-learn)",
        "algorithm_delay": "RandomForestClassifier (Scikit-learn)",
        "trained_at": datetime.now(timezone.utc).isoformat(),
        "sample_count": sample_count,
        "train_count": len(X_train),
        "test_count": len(X_test),
        "metrics": {
            "eta_mae_minutes": round(mae, 2),
            "eta_r2_score": round(r2, 3),
            "delay_accuracy": round(delay_acc, 3),
            "delay_classes_present": [int(c) for c in unique_classes],
        },
        "message": "Scikit-learn ETA and delay models trained successfully.",
    }
    with open(out_dir / "model_metadata.json", "w", encoding="utf-8") as fh:
        json.dump(metadata, fh, indent=2)

    return metadata
