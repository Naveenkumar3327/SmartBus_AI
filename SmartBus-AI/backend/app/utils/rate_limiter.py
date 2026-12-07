import time
from collections import defaultdict, deque
from functools import wraps
from threading import Lock
from flask import jsonify, request


class SlidingWindowRateLimiter:
    """Thread-safe in-memory sliding window rate limiter for sensitive endpoints."""

    def __init__(self):
        self._hits = defaultdict(deque)
        self._lock = Lock()

    def is_allowed(self, key: str, max_attempts: int, window_seconds: int) -> bool:
        now = time.monotonic()
        cutoff = now - window_seconds
        with self._lock:
            dq = self._hits[key]
            while dq and dq[0] < cutoff:
                dq.popleft()
            if len(dq) >= max_attempts:
                return False
            dq.append(now)
            return True

    def reset(self, key_prefix: str = "") -> None:
        with self._lock:
            if not key_prefix:
                self._hits.clear()
            else:
                for k in list(self._hits.keys()):
                    if k.startswith(key_prefix):
                        del self._hits[k]


rate_limiter = SlidingWindowRateLimiter()


def limit_requests(max_attempts: int = 20, window_seconds: int = 60, scope: str = "default"):
    def decorator(func):
        @wraps(func)
        def wrapper(*args, **kwargs):
            from flask import current_app

            if current_app.config.get("TESTING") and not current_app.config.get("ENABLE_RATELIMIT_IN_TESTS"):
                return func(*args, **kwargs)

            ip = request.headers.get("X-Forwarded-For", request.remote_addr or "unknown").split(",")[0].strip()
            key = f"{scope}:{ip}"
            if not rate_limiter.is_allowed(key, max_attempts, window_seconds):
                return (
                    jsonify(
                        {
                            "error": "Too many requests. Please wait a moment and try again.",
                            "code": "rate_limited",
                        }
                    ),
                    429,
                )
            return func(*args, **kwargs)

        return wrapper

    return decorator
