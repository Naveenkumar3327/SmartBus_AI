import math
import threading
import time
import uuid
from typing import Any, Dict, List

from flask import Flask

from backend.app.models.fleet import Bus
from backend.app.models.tracking import Trip
from backend.app.models.user import utcnow
from backend.app.services.notification_service import notify_bus_stakeholders
from backend.app.services.tracking_service import record_gps_update
from backend.extensions import db


class DemoSimulationManager:
    """Manages clearly labeled DEMO SIMULATION MODE bus movement for presentations."""

    def __init__(self):
        self._running = False
        self._thread: threading.Thread | None = None
        self._lock = threading.Lock()
        self._progress: Dict[int, float] = {}  # trip_id -> normalized progress [0, 1]

    @property
    def is_running(self) -> bool:
        return self._running

    def _get_route_waypoints(self, bus: Bus) -> List[tuple]:
        if not bus.route:
            return []
        pts = []
        if bus.route.polyline_points:
            for pt in bus.route.polyline_points:
                if isinstance(pt, dict) and "lat" in pt and "lng" in pt:
                    pts.append((float(pt["lat"]), float(pt["lng"])))
        if len(pts) < 2 and bus.route.stops:
            pts = [(s.latitude, s.longitude) for s in bus.route.stops]
        return pts

    def _interpolate_point(self, waypoints: List[tuple], t: float) -> tuple:
        if len(waypoints) == 1:
            return waypoints[0][0], waypoints[0][1], 0.0
        total_segs = len(waypoints) - 1
        scaled = max(0.0, min(0.9999, t)) * total_segs
        idx = int(scaled)
        frac = scaled - idx
        lat1, lng1 = waypoints[idx]
        lat2, lng2 = waypoints[idx + 1]
        lat = lat1 + (lat2 - lat1) * frac
        lng = lng1 + (lng2 - lng1) * frac
        dy = lat2 - lat1
        dx = lng2 - lng1
        heading = (math.degrees(math.atan2(dx, dy)) + 360.0) % 360.0
        return lat, lng, heading

    def start_demo_trip_for_bus(self, bus: Bus) -> Trip:
        existing = Trip.query.filter(Trip.bus_id == bus.id, Trip.status.in_(["active", "delayed"])).first()
        if existing:
            return existing
        if not bus.driver_id or not bus.route_id:
            raise ValueError(f"Bus {bus.bus_number} must have both an assigned driver and route to simulate.")

        trip = Trip(
            trip_code=f"SIM-{bus.bus_number}-{uuid.uuid4().hex[:6].upper()}",
            bus_id=bus.id,
            driver_id=bus.driver_id,
            route_id=bus.route_id,
            trip_type="morning_pickup",
            status="active",
            is_simulated=True,
            started_at=utcnow(),
            scheduled_start=utcnow(),
        )
        bus.status = "active"
        if bus.driver:
            bus.driver.availability_status = "on_trip"
        db.session.add(trip)
        db.session.commit()

        notify_bus_stakeholders(
            bus_id=bus.id,
            title=f"[DEMO SIM] {bus.bus_number} Started Simulated Trip",
            message=f"Simulated tracking session started on {bus.route.name}. Coordinates are demo-generated.",
            notification_type="bus_started",
            severity="info",
            trip_id=trip.id,
            is_simulated=True,
        )
        return trip

    def step_all_simulated_trips(self, step_delta: float = 0.08) -> List[Dict[str, Any]]:
        """Advance all simulated active trips one step along their route."""
        sim_trips = Trip.query.filter(Trip.status.in_(["active", "delayed"]), Trip.is_simulated.is_(True)).all()
        if not sim_trips:
            # Start simulated trips for up to 3 idle buses that have driver+route and no active real trip
            candidate_buses = Bus.query.filter(Bus.driver_id.isnot(None), Bus.route_id.isnot(None)).limit(3).all()
            for bus in candidate_buses:
                has_real = Trip.query.filter(Trip.bus_id == bus.id, Trip.status.in_(["active", "delayed"])).first()
                if not has_real:
                    sim_trips.append(self.start_demo_trip_for_bus(bus))

        snapshots = []
        for trip in sim_trips:
            waypoints = self._get_route_waypoints(trip.bus)
            if not waypoints:
                continue
            t = self._progress.get(trip.id, 0.05) + step_delta
            if t >= 1.0:
                t = 0.05
            self._progress[trip.id] = t
            lat, lng, heading = self._interpolate_point(waypoints, t)
            speed = 28.0 + (hash(trip.id + int(t * 100)) % 14)
            snap = record_gps_update(
                trip=trip,
                latitude=lat,
                longitude=lng,
                speed_kmh=speed,
                heading=heading,
                accuracy_m=5.0,
                is_simulated=True,
            )
            snapshots.append(snap)
        return snapshots

    def start_background_loop(self, app: Flask, interval_seconds: float = 4.0) -> Dict[str, Any]:
        with self._lock:
            if self._running:
                return {"running": True, "message": "Demo Simulation Mode is already running."}
            self._running = True

        def _worker():
            with app.app_context():
                while self._running:
                    try:
                        self.step_all_simulated_trips(step_delta=0.06)
                    except Exception as exc:
                        app.logger.error("Demo simulation loop error: %s", exc)
                    time.sleep(interval_seconds)

        self._thread = threading.Thread(target=_worker, daemon=True, name="DemoSimLoop")
        self._thread.start()
        return {"running": True, "message": "Demo Simulation Mode started."}

    def stop_background_loop(self) -> Dict[str, Any]:
        with self._lock:
            self._running = False
        return {"running": False, "message": "Demo Simulation Mode stopped."}


simulation_manager = DemoSimulationManager()
