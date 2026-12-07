import math
import re
from typing import Optional, Tuple


EMAIL_REGEX = re.compile(r"^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$")


def validate_email(email: str) -> bool:
    return bool(email and EMAIL_REGEX.match(email.strip()))


def validate_coordinates(lat, lng) -> Tuple[bool, Optional[str]]:
    try:
        lat_f = float(lat)
        lng_f = float(lng)
    except (TypeError, ValueError):
        return False, "Coordinates must be valid numeric values."

    if math.isnan(lat_f) or math.isnan(lng_f) or math.isinf(lat_f) or math.isinf(lng_f):
        return False, "Coordinates cannot be NaN or Infinite."

    if not (-90.0 <= lat_f <= 90.0) or not (-180.0 <= lng_f <= 180.0):
        return False, "Latitude must be between -90 and 90, and longitude between -180 and 180."

    if lat_f == 0.0 and lng_f == 0.0:
        return False, "Invalid null-island (0, 0) coordinates."

    return True, None


def haversine_meters(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    """Calculate great-circle distance between two points in meters."""
    r = 6371000.0
    phi1 = math.radians(lat1)
    phi2 = math.radians(lat2)
    d_phi = math.radians(lat2 - lat1)
    d_lambda = math.radians(lon2 - lon1)
    a = math.sin(d_phi / 2.0) ** 2 + math.cos(phi1) * math.cos(phi2) * math.sin(d_lambda / 2.0) ** 2
    c = 2.0 * math.atan2(math.sqrt(a), math.sqrt(1.0 - a))
    return r * c


def point_to_segment_distance_meters(
    px: float, py: float, ax: float, ay: float, bx: float, by: float
) -> float:
    """Approximate shortest distance in meters from point P(lat,lng) to segment AB."""
    if ax == bx and ay == by:
        return haversine_meters(px, py, ax, ay)

    # Local equirectangular projection around segment midpoint
    mid_lat = math.radians((ax + bx) / 2.0)
    cos_lat = math.cos(mid_lat) or 1e-6
    m_per_deg_lat = 111132.92
    m_per_deg_lng = 111412.84 * cos_lat

    p_x = (py - ay) * m_per_deg_lng
    p_y = (px - ax) * m_per_deg_lat
    b_x = (by - ay) * m_per_deg_lng
    b_y = (bx - ax) * m_per_deg_lat

    seg_len_sq = b_x * b_x + b_y * b_y
    if seg_len_sq == 0:
        return math.hypot(p_x, p_y)

    t = max(0.0, min(1.0, (p_x * b_x + p_y * b_y) / seg_len_sq))
    proj_x = t * b_x
    proj_y = t * b_y
    return math.hypot(p_x - proj_x, p_y - proj_y)


def sanitize_text(value: Optional[str], max_len: int = 255) -> str:
    if not value:
        return ""
    cleaned = str(value).strip()
    return cleaned[:max_len]
