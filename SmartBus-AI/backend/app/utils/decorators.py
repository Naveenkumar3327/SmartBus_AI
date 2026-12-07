from functools import wraps
from flask import abort, jsonify, redirect, request, url_for
from flask_login import current_user


def _is_api_request() -> bool:
    return (
        request.path.startswith("/api/")
        or "/api/" in request.path
        or request.accept_mimetypes.best == "application/json"
    )


def role_required(*roles):
    """Restrict access to authenticated users with one of the specified roles."""
    allowed = set(roles)

    def decorator(func):
        @wraps(func)
        def wrapper(*args, **kwargs):
            if not current_user.is_authenticated:
                if _is_api_request():
                    return jsonify({"error": "Authentication required", "code": "unauthorized"}), 401
                return redirect(url_for("auth.login", next=request.url))

            if not current_user.is_active:
                if _is_api_request():
                    return jsonify({"error": "Account is deactivated", "code": "account_inactive"}), 403
                abort(403)

            if current_user.role not in allowed:
                if _is_api_request():
                    return (
                        jsonify(
                            {
                                "error": "You do not have permission to access this resource",
                                "code": "forbidden",
                                "required_roles": sorted(allowed),
                            }
                        ),
                        403,
                    )
                abort(403)
            return func(*args, **kwargs)

        return wrapper

    return decorator


def dashboard_url_for_role(role: str) -> str:
    mapping = {
        "admin": "admin.dashboard",
        "driver": "driver.dashboard",
        "parent": "parent.dashboard",
        "student": "parent.student_dashboard",
    }
    return url_for(mapping.get(role, "main.index"))
