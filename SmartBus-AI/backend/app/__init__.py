import os
from pathlib import Path
from flask import Flask, jsonify, render_template, request
from flask_login import current_user

from backend.config import Config
from backend.extensions import csrf, db, login_manager, migrate, socketio


def create_app(config_class=Config) -> Flask:
    root_dir = Path(__file__).resolve().parent.parent.parent
    template_dir = str(root_dir / "frontend" / "templates")
    static_dir = str(root_dir / "frontend" / "static")

    app = Flask(
        __name__,
        template_folder=template_dir,
        static_folder=static_dir,
    )
    app.config.from_object(config_class)

    # Ensure AI artifact directory exists
    os.makedirs(app.config["AI_MODEL_DIR"], exist_ok=True)

    # Initialize extensions
    db.init_app(app)
    migrate.init_app(app, db, directory=str(root_dir / "database" / "migrations"))
    login_manager.init_app(app)
    csrf.init_app(app)
    socketio.init_app(app)

    from backend.app.models.user import User
    from backend.app.models.tracking import Notification

    from flask import redirect, url_for

    @login_manager.user_loader
    def load_user(user_id: str):
        try:
            return db.session.get(User, int(user_id))
        except (TypeError, ValueError):
            return None

    @login_manager.request_loader
    def load_user_from_request(req):
        auth_header = req.headers.get("Authorization", "")
        if auth_header.startswith("Bearer "):
            token = auth_header[7:].strip()
            if token:
                from itsdangerous import BadSignature, SignatureExpired, URLSafeTimedSerializer

                s = URLSafeTimedSerializer(app.config["SECRET_KEY"], salt="smartbus-mobile-auth")
                try:
                    data = s.loads(token, max_age=7 * 24 * 3600)
                    user = db.session.get(User, int(data.get("uid", 0)))
                    if user and user.is_active:
                        return user
                except (BadSignature, SignatureExpired, TypeError, ValueError):
                    return None
        return None

    @login_manager.unauthorized_handler
    def unauthorized():
        if request.path.startswith("/api/") or "/api/" in request.path:
            return jsonify({"error": "Authentication required", "code": "unauthorized"}), 401
        return redirect(url_for("auth.login", next=request.url))

    # Register blueprints
    from backend.app.routes.main import main_bp
    from backend.app.routes.auth import auth_bp
    from backend.app.routes.admin import admin_bp
    from backend.app.routes.driver import driver_bp
    from backend.app.routes.parent import parent_bp
    from backend.app.routes.api import api_bp

    app.register_blueprint(main_bp)
    app.register_blueprint(auth_bp)
    app.register_blueprint(admin_bp)
    app.register_blueprint(driver_bp)
    app.register_blueprint(parent_bp)
    app.register_blueprint(api_bp)

    # Register Socket.IO event handlers
    from backend.app.sockets.events import register_socket_handlers
    register_socket_handlers(socketio)

    @app.context_processor
    def inject_globals():
        api_key = app.config.get("GOOGLE_MAPS_API_KEY", "")
        has_maps_key = bool(api_key and not api_key.startswith("your_"))
        unread_count = 0
        if current_user.is_authenticated:
            try:
                unread_count = Notification.query.filter_by(user_id=current_user.id, is_read=False).count()
            except Exception:
                unread_count = 0
        return {
            "google_maps_api_key": api_key if has_maps_key else "",
            "has_google_maps_key": has_maps_key,
            "unread_notifications_count": unread_count,
        }

    # Error handlers
    @app.errorhandler(403)
    def forbidden(err):
        if request.path.startswith("/api/") or "/api/" in request.path:
            return jsonify({"error": "Access forbidden for your role."}), 403
        return render_template("errors/error.html", code=403, title="Access Restricted", message="You do not have permission to view this portal."), 403

    @app.errorhandler(404)
    def not_found(err):
        if request.path.startswith("/api/") or "/api/" in request.path:
            return jsonify({"error": "Requested resource not found."}), 404
        return render_template("errors/error.html", code=404, title="Page Not Found", message="The requested route or resource could not be located."), 404

    @app.errorhandler(500)
    def internal_error(err):
        db.session.rollback()
        if request.path.startswith("/api/") or "/api/" in request.path:
            return jsonify({"error": "An internal server error occurred."}), 500
        return render_template("errors/error.html", code=500, title="Server Error", message="An unexpected error occurred while processing your request."), 500

    return app
