from flask import Blueprint, jsonify, redirect, render_template
from flask_login import current_user, login_required

from backend.app.models.fleet import Bus, Route
from backend.app.models.tracking import Trip
from backend.app.models.user import Student
from backend.app.utils.decorators import dashboard_url_for_role

main_bp = Blueprint("main", __name__)


@main_bp.route("/")
def index():
    if current_user.is_authenticated:
        return redirect(dashboard_url_for_role(current_user.role))
    stats = {
        "buses": Bus.query.count(),
        "routes": Route.query.count(),
        "students": Student.query.count(),
        "active_trips": Trip.query.filter(Trip.status.in_(["active", "delayed"])).count(),
    }
    return render_template("landing.html", stats=stats)


@main_bp.route("/dashboard")
@login_required
def dashboard_redirect():
    return redirect(dashboard_url_for_role(current_user.role))


@main_bp.route("/health")
def health():
    return jsonify({"status": "ok", "service": "AI Smart Bus Tracking System"}), 200
