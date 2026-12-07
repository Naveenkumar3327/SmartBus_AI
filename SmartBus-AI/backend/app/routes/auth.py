import secrets
from datetime import timedelta
from urllib.parse import urlparse

from flask import Blueprint, current_app, flash, jsonify, redirect, render_template, request, url_for
from flask_login import current_user, login_required, login_user, logout_user
from flask_wtf.csrf import generate_csrf
from itsdangerous import URLSafeTimedSerializer

from backend.app.models.user import Parent, Student, User, utcnow
from backend.app.utils.decorators import dashboard_url_for_role
from backend.app.utils.rate_limiter import limit_requests
from backend.app.utils.validators import sanitize_text, validate_email
from backend.extensions import db

auth_bp = Blueprint("auth", __name__)


def _safe_next_url(next_url: str) -> str:
    if not next_url:
        return ""
    parsed = urlparse(next_url)
    if parsed.netloc == "" and next_url.startswith("/"):
        return next_url
    return ""


@auth_bp.route("/login", methods=["GET", "POST"])
@limit_requests(max_attempts=25, window_seconds=60, scope="login")
def login():
    if current_user.is_authenticated:
        return redirect(dashboard_url_for_role(current_user.role))

    if request.method == "POST":
        identifier = sanitize_text(request.form.get("identifier") or request.form.get("email"), 150).lower()
        password = request.form.get("password") or ""
        remember = bool(request.form.get("remember"))

        if not identifier or not password:
            flash("Please enter both your email/username and password.", "danger")
            return render_template("auth/login.html"), 400

        user = User.query.filter((User.email == identifier) | (User.username == identifier)).first()
        if not user or not user.check_password(password):
            flash("Invalid credentials. Please check your email/username and password.", "danger")
            return render_template("auth/login.html"), 401

        if not user.is_active:
            flash("Your account has been deactivated. Contact fleet administration.", "danger")
            return render_template("auth/login.html"), 403

        user.last_login_at = utcnow()
        db.session.commit()
        login_user(user, remember=remember)

        next_url = _safe_next_url(request.args.get("next", ""))
        flash(f"Welcome back, {user.full_name}!", "success")
        return redirect(next_url or dashboard_url_for_role(user.role))

    return render_template("auth/login.html")


@auth_bp.route("/register", methods=["GET", "POST"])
@limit_requests(max_attempts=15, window_seconds=60, scope="register")
def register():
    if current_user.is_authenticated:
        return redirect(dashboard_url_for_role(current_user.role))

    if request.method == "POST":
        full_name = sanitize_text(request.form.get("full_name"), 150)
        username = sanitize_text(request.form.get("username"), 80).lower()
        email = sanitize_text(request.form.get("email"), 150).lower()
        phone = sanitize_text(request.form.get("phone"), 30)
        role = sanitize_text(request.form.get("role"), 30).lower()
        password = request.form.get("password") or ""
        confirm_password = request.form.get("confirm_password") or ""

        # Security: public registration is strictly restricted to Parent and Student roles.
        if role not in ("parent", "student"):
            flash("Self-registration is permitted for Parent and Student accounts only.", "danger")
            return render_template("auth/register.html"), 403

        if not full_name or not username or not validate_email(email):
            flash("Please provide a valid full name, username, and email address.", "danger")
            return render_template("auth/register.html"), 400

        if len(password) < 8:
            flash("Password must be at least 8 characters long.", "danger")
            return render_template("auth/register.html"), 400

        if password != confirm_password:
            flash("Password confirmation does not match.", "danger")
            return render_template("auth/register.html"), 400

        if User.query.filter((User.email == email) | (User.username == username)).first():
            flash("An account with that email or username already exists.", "danger")
            return render_template("auth/register.html"), 409

        user = User(
            full_name=full_name,
            username=username,
            email=email,
            phone=phone,
            role=role,
            avatar_color="#2563EB" if role == "parent" else "#059669",
        )
        user.set_password(password)
        db.session.add(user)
        db.session.flush()

        if role == "parent":
            parent = Parent(
                user_id=user.id,
                address=sanitize_text(request.form.get("address"), 255),
                relationship_type=sanitize_text(request.form.get("relationship_type") or "Parent", 40),
            )
            db.session.add(parent)
            # Optionally link by student code if provided
            student_code = sanitize_text(request.form.get("student_code"), 50)
            if student_code:
                stu = Student.query.filter_by(student_code=student_code).first()
                if stu and stu.parent_id is None:
                    db.session.flush()
                    stu.parent_id = parent.id
        elif role == "student":
            student_code = sanitize_text(request.form.get("student_code"), 50) or f"STU-{secrets.token_hex(3).upper()}"
            existing_stu = Student.query.filter_by(student_code=student_code).first()
            if existing_stu and existing_stu.user_id is None:
                existing_stu.user_id = user.id
                existing_stu.full_name = full_name
            elif existing_stu:
                db.session.rollback()
                flash("This Student ID is already linked to an account.", "danger")
                return render_template("auth/register.html"), 409
            else:
                stu = Student(
                    user_id=user.id,
                    student_code=student_code,
                    full_name=full_name,
                    class_grade=sanitize_text(request.form.get("class_grade") or "General", 80),
                    department=sanitize_text(request.form.get("department") or "Transport", 100),
                    qr_token=secrets.token_urlsafe(18),
                )
                db.session.add(stu)

        db.session.commit()
        login_user(user)
        flash("Account created successfully! Welcome to SmartBus AI.", "success")
        return redirect(dashboard_url_for_role(user.role))

    return render_template("auth/register.html")


@auth_bp.route("/logout", methods=["POST", "GET"])
@login_required
def logout():
    logout_user()
    flash("You have been signed out securely.", "info")
    return redirect(url_for("auth.login"))


@auth_bp.route("/forgot-password", methods=["GET", "POST"])
@limit_requests(max_attempts=10, window_seconds=60, scope="forgot_password")
def forgot_password():
    reset_url = None
    if request.method == "POST":
        email = sanitize_text(request.form.get("email"), 150).lower()
        user = User.query.filter_by(email=email).first()
        if user:
            token = secrets.token_urlsafe(24)
            user.reset_token = token
            user.reset_token_expires_at = utcnow() + timedelta(minutes=30)
            db.session.commit()
            if current_app.config.get("FLASK_ENV", "development") == "development" or current_app.debug:
                reset_url = url_for("auth.reset_password", token=token, _external=False)
        flash(
            "If an account exists for that email, a password reset link has been generated.",
            "info",
        )
    return render_template("auth/forgot_password.html", reset_url=reset_url)


@auth_bp.route("/reset-password/<token>", methods=["GET", "POST"])
def reset_password(token: str):
    user = User.query.filter_by(reset_token=token).first()
    if not user or not user.reset_token_expires_at or user.reset_token_expires_at < utcnow():
        flash("This password reset link is invalid or has expired.", "danger")
        return redirect(url_for("auth.forgot_password"))

    if request.method == "POST":
        new_password = request.form.get("password") or ""
        confirm = request.form.get("confirm_password") or ""
        if len(new_password) < 8:
            flash("New password must be at least 8 characters long.", "danger")
            return render_template("auth/reset_password.html", token=token), 400
        if new_password != confirm:
            flash("Passwords do not match.", "danger")
            return render_template("auth/reset_password.html", token=token), 400

        user.set_password(new_password)
        user.reset_token = None
        user.reset_token_expires_at = None
        db.session.commit()
        flash("Password updated successfully. You may now sign in.", "success")
        return redirect(url_for("auth.login"))

    return render_template("auth/reset_password.html", token=token)


@auth_bp.route("/profile", methods=["GET", "POST"])
@login_required
def profile():
    if request.method == "POST":
        action = request.form.get("action", "update_profile")
        if action == "update_profile":
            full_name = sanitize_text(request.form.get("full_name"), 150)
            phone = sanitize_text(request.form.get("phone"), 30)
            if not full_name:
                flash("Full name cannot be empty.", "danger")
                return redirect(url_for("auth.profile"))
            current_user.full_name = full_name
            current_user.phone = phone

            if current_user.role == "parent" and current_user.parent_profile:
                current_user.parent_profile.address = sanitize_text(request.form.get("address"), 255)
                current_user.parent_profile.secondary_phone = sanitize_text(request.form.get("secondary_phone"), 30)
            elif current_user.role == "driver" and current_user.driver_profile:
                current_user.driver_profile.emergency_contact = sanitize_text(
                    request.form.get("emergency_contact"), 30
                )

            db.session.commit()
            flash("Profile updated successfully.", "success")
        elif action == "change_password":
            current_pw = request.form.get("current_password") or ""
            new_pw = request.form.get("new_password") or ""
            confirm_pw = request.form.get("confirm_password") or ""
            if not current_user.check_password(current_pw):
                flash("Current password is incorrect.", "danger")
                return redirect(url_for("auth.profile"))
            if len(new_pw) < 8:
                flash("New password must be at least 8 characters long.", "danger")
                return redirect(url_for("auth.profile"))
            if new_pw != confirm_pw:
                flash("New password and confirmation do not match.", "danger")
                return redirect(url_for("auth.profile"))
            current_user.set_password(new_pw)
            db.session.commit()
            flash("Password changed securely.", "success")

        return redirect(url_for("auth.profile"))

    return render_template("auth/profile.html")


def _issue_mobile_token(user: User) -> str:
    s = URLSafeTimedSerializer(current_app.config["SECRET_KEY"], salt="smartbus-mobile-auth")
    return s.dumps({"uid": user.id, "role": user.role})


def _serialize_user_profile(user: User) -> dict:
    profile = {}
    if user.role == "admin" and user.admin_profile:
        profile = {
            "employee_code": user.admin_profile.employee_code,
            "department": user.admin_profile.department,
            "designation": user.admin_profile.designation,
        }
    elif user.role == "driver" and user.driver_profile:
        profile = user.driver_profile.to_dict()
    elif user.role == "parent" and user.parent_profile:
        profile = user.parent_profile.to_dict()
    elif user.role == "student" and user.student_profile:
        profile = user.student_profile.to_dict()
    return profile


@auth_bp.route("/api/auth/csrf-token")
def api_csrf_token():
    return jsonify({"csrf_token": generate_csrf()})


@auth_bp.route("/api/auth/login", methods=["POST"])
@limit_requests(max_attempts=25, window_seconds=60, scope="login")
def api_login():
    data = request.get_json(silent=True) or {}
    identifier = sanitize_text(data.get("identifier") or data.get("email"), 150).lower()
    password = data.get("password") or ""
    remember = bool(data.get("remember", True))

    if not identifier or not password:
        return jsonify({"error": "Please enter both your email/username and password."}), 400

    user = User.query.filter((User.email == identifier) | (User.username == identifier)).first()
    if not user or not user.check_password(password):
        return jsonify({"error": "Invalid credentials. Please check your email/username and password."}), 401

    if not user.is_active:
        return jsonify({"error": "Your account has been deactivated. Contact fleet administration."}), 403

    user.last_login_at = utcnow()
    db.session.commit()
    login_user(user, remember=remember)

    return jsonify(
        {
            "message": f"Welcome back, {user.full_name}!",
            "user": user.to_dict(),
            "profile": _serialize_user_profile(user),
            "token": _issue_mobile_token(user),
            "csrf_token": generate_csrf(),
        }
    )


@auth_bp.route("/api/auth/register", methods=["POST"])
@limit_requests(max_attempts=15, window_seconds=60, scope="register")
def api_register():
    data = request.get_json(silent=True) or {}
    full_name = sanitize_text(data.get("full_name"), 150)
    username = sanitize_text(data.get("username"), 80).lower()
    email = sanitize_text(data.get("email"), 150).lower()
    phone = sanitize_text(data.get("phone"), 30)
    role = sanitize_text(data.get("role"), 30).lower()
    password = data.get("password") or ""
    confirm_password = data.get("confirm_password") or password

    if role not in ("parent", "student"):
        return jsonify({"error": "Self-registration is permitted for Parent and Student accounts only."}), 403
    if not full_name or not username or not validate_email(email):
        return jsonify({"error": "Please provide a valid full name, username, and email address."}), 400
    if len(password) < 8:
        return jsonify({"error": "Password must be at least 8 characters long."}), 400
    if password != confirm_password:
        return jsonify({"error": "Password confirmation does not match."}), 400
    if User.query.filter((User.email == email) | (User.username == username)).first():
        return jsonify({"error": "An account with that email or username already exists."}), 409

    user = User(
        full_name=full_name,
        username=username,
        email=email,
        phone=phone,
        role=role,
        avatar_color="#2563EB" if role == "parent" else "#059669",
    )
    user.set_password(password)
    db.session.add(user)
    db.session.flush()

    if role == "parent":
        parent = Parent(
            user_id=user.id,
            address=sanitize_text(data.get("address"), 255),
            relationship_type=sanitize_text(data.get("relationship_type") or "Parent", 40),
        )
        db.session.add(parent)
        student_code = sanitize_text(data.get("student_code"), 50)
        if student_code:
            stu = Student.query.filter_by(student_code=student_code).first()
            if stu and stu.parent_id is None:
                db.session.flush()
                stu.parent_id = parent.id
    elif role == "student":
        student_code = sanitize_text(data.get("student_code"), 50) or f"STU-{secrets.token_hex(3).upper()}"
        existing_stu = Student.query.filter_by(student_code=student_code).first()
        if existing_stu and existing_stu.user_id is None:
            existing_stu.user_id = user.id
            existing_stu.full_name = full_name
        elif existing_stu:
            db.session.rollback()
            return jsonify({"error": "This Student ID is already linked to an account."}), 409
        else:
            stu = Student(
                user_id=user.id,
                student_code=student_code,
                full_name=full_name,
                class_grade=sanitize_text(data.get("class_grade") or "General", 80),
                department=sanitize_text(data.get("department") or "Transport", 100),
                qr_token=secrets.token_urlsafe(18),
            )
            db.session.add(stu)

    db.session.commit()
    login_user(user, remember=True)
    return (
        jsonify(
            {
                "message": "Account created successfully! Welcome to SmartBus AI.",
                "user": user.to_dict(),
                "profile": _serialize_user_profile(user),
                "token": _issue_mobile_token(user),
                "csrf_token": generate_csrf(),
            }
        ),
        201,
    )


@auth_bp.route("/api/auth/logout", methods=["POST"])
@login_required
def api_logout():
    logout_user()
    return jsonify({"message": "You have been signed out securely."})


@auth_bp.route("/api/auth/forgot-password", methods=["POST"])
@limit_requests(max_attempts=10, window_seconds=60, scope="forgot_password")
def api_forgot_password():
    data = request.get_json(silent=True) or {}
    email = sanitize_text(data.get("email"), 150).lower()
    if not email:
        return jsonify({"error": "Email address is required."}), 400
    reset_token = None
    user = User.query.filter_by(email=email).first()
    if user:
        token = secrets.token_urlsafe(24)
        user.reset_token = token
        user.reset_token_expires_at = utcnow() + timedelta(minutes=30)
        db.session.commit()
        if current_app.config.get("FLASK_ENV", "development") == "development" or current_app.debug or current_app.testing:
            reset_token = token
    return jsonify(
        {
            "message": "If an account exists for that email, a password reset token has been generated.",
            "reset_token": reset_token,
        }
    )


@auth_bp.route("/api/auth/reset-password", methods=["POST"])
def api_reset_password():
    data = request.get_json(silent=True) or {}
    token = sanitize_text(data.get("token"), 120)
    new_password = data.get("password") or ""
    confirm = data.get("confirm_password") or new_password
    if not token:
        return jsonify({"error": "Reset token is required."}), 400
    user = User.query.filter_by(reset_token=token).first()
    if not user or not user.reset_token_expires_at or user.reset_token_expires_at < utcnow():
        return jsonify({"error": "This password reset token is invalid or has expired."}), 400
    if len(new_password) < 8:
        return jsonify({"error": "New password must be at least 8 characters long."}), 400
    if new_password != confirm:
        return jsonify({"error": "Passwords do not match."}), 400

    user.set_password(new_password)
    user.reset_token = None
    user.reset_token_expires_at = None
    db.session.commit()
    return jsonify({"message": "Password updated successfully. You may now sign in."})


@auth_bp.route("/api/auth/profile", methods=["PUT"])
@login_required
def api_update_profile():
    data = request.get_json(silent=True) or {}
    full_name = sanitize_text(data.get("full_name"), 150)
    if not full_name:
        return jsonify({"error": "Full name cannot be empty."}), 400
    current_user.full_name = full_name
    if "phone" in data:
        current_user.phone = sanitize_text(data.get("phone"), 30)

    if current_user.role == "parent" and current_user.parent_profile:
        if "address" in data:
            current_user.parent_profile.address = sanitize_text(data.get("address"), 255)
        if "secondary_phone" in data:
            current_user.parent_profile.secondary_phone = sanitize_text(data.get("secondary_phone"), 30)
    elif current_user.role == "driver" and current_user.driver_profile:
        if "emergency_contact" in data:
            current_user.driver_profile.emergency_contact = sanitize_text(data.get("emergency_contact"), 30)

    db.session.commit()
    return jsonify(
        {
            "message": "Profile updated successfully.",
            "user": current_user.to_dict(),
            "profile": _serialize_user_profile(current_user),
        }
    )


@auth_bp.route("/api/auth/change-password", methods=["POST"])
@login_required
def api_change_password():
    data = request.get_json(silent=True) or {}
    current_pw = data.get("current_password") or ""
    new_pw = data.get("new_password") or ""
    confirm_pw = data.get("confirm_password") or new_pw
    if not current_user.check_password(current_pw):
        return jsonify({"error": "Current password is incorrect."}), 400
    if len(new_pw) < 8:
        return jsonify({"error": "New password must be at least 8 characters long."}), 400
    if new_pw != confirm_pw:
        return jsonify({"error": "New password and confirmation do not match."}), 400
    current_user.set_password(new_pw)
    db.session.commit()
    return jsonify({"message": "Password changed securely."})


@auth_bp.route("/api/auth/me")
@login_required
def api_me():
    return jsonify({"user": current_user.to_dict(), "profile": _serialize_user_profile(current_user)})
