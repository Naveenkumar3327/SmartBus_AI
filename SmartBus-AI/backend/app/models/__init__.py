from backend.app.models.user import User, Administrator, Driver, Parent, Student, utcnow
from backend.app.models.fleet import Route, RouteStop, Bus, StudentBusAssignment, MaintenanceRecord
from backend.app.models.tracking import (
    Trip,
    GpsLocation,
    GeofenceEvent,
    BoardingRecord,
    EmergencyAlert,
    Notification,
)
from backend.app.models.analytics import HistoricalTripData, PredictionRecord

__all__ = [
    "User",
    "Administrator",
    "Driver",
    "Parent",
    "Student",
    "Route",
    "RouteStop",
    "Bus",
    "StudentBusAssignment",
    "MaintenanceRecord",
    "Trip",
    "GpsLocation",
    "GeofenceEvent",
    "BoardingRecord",
    "EmergencyAlert",
    "Notification",
    "HistoricalTripData",
    "PredictionRecord",
    "utcnow",
]
