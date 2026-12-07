# AI Smart College & School Bus Tracking & Alert System

A production-quality, commercial-grade SaaS fleet telemetry, student safety, and AI transit intelligence platform built with **Flask**, **Flask-SocketIO**, **SQLAlchemy**, **MySQL**, **Scikit-learn**, **Chart.js**, and **Google Maps JavaScript API**.

---

## Key Features

### 1. Role-Based Portals & Authentication
- **4 Roles**: Administrator, Driver, Parent, Student (strict RBAC and route protection).
- PBKDF2 password hashing via Werkzeug, CSRF protection (`Flask-WTF`), sliding-window rate limiting on auth endpoints, password visibility toggle, profile management, change password, and time-limited password reset tokens.
- Public registration is restricted to **Parent** and **Student** accounts; Admin & Driver accounts are provisioned by Fleet Administration.

### 2. Administrator Command Suite (`/admin/dashboard`)
- **Overview**: 8 live database-computed KPI cards, weekly activity Chart.js visualization, live fleet preview map, route performance metrics, delayed bus table, emergency alerts, and recent trip history.
- **Live Fleet Tracking** (`/admin/live-tracking`): Google Maps JavaScript API integration (with automatic Precision Vector Telemetry Map fallback when no API key is configured), route filtering, bus search, active/inactive filters, real-time Socket.IO marker updates, and clearly labeled **Demo Simulation Mode**.
- **Full CRUD Modules** (MySQL via SQLAlchemy):
  - **Bus Management**: Search, sort, status filtering, pagination, capacity/driver/route assignment, and **Maintenance Records & Service Reminders**.
  - **Driver Management**: License tracking, availability status, bus assignment, and trip history.
  - **Student Management**: Student ID, class/department, parent linking, bus/stop assignment, and **QR Boarding Pass** modal.
  - **Parent Management**: Multi-student linking and contact management.
  - **Route Management**: Route creation, ordered stops, geofence radii, route map preview, and automatic Haversine corridor distance calculation.
  - **Trip Management**, **Notifications & Emergency SOS Resolution**, **AI Insights**, **Analytics & CSV/PDF Reports**, and **Settings**.

### 3. Mobile-First Driver Cockpit (`/driver/dashboard`)
- One-tap **Start Trip** and **End Trip** lifecycle with duplicate-trip protection.
- Continuous mobile browser **Geolocation API** streaming over Socket.IO (with HTTP fallback, permission-denied handling, and stale-signal handling).
- **QR Student Boarding Verification**: Camera `BarcodeDetector` scanner + manual token/ID fallback + quick manifest check-in with duplicate boarding & wrong-bus rejection.
- **Emergency SOS** panic button with GPS coordinates.

### 4. Parent & Student Portals (`/parent/dashboard`, `/student/dashboard`)
- Parents monitor only their linked students; students view only their own transportation data.
- Impressive **AI ETA Hero Card**, live bus map, driver details, pickup/drop-off stops, offline/stale/simulated telemetry clarity indicator, QR Boarding Pass viewer, notification center, and Parent SOS button.

### 5. AI Prediction Module (`backend/app/ai/`)
- **Training Pipeline** (`pipeline.py`): Uses **Pandas**, **NumPy**, and **Scikit-learn** (`RandomForestRegressor` for ETA duration + `RandomForestClassifier` for delay probability) trained on `historical_trip_data`.
- **Transparent Fallback**: Explicitly reports `model_trained: false` and `baseline_haversine` when insufficient training samples exist (<25 records).
- **Route Deviation Detection**: Point-to-segment distance checks against assigned route polylines (`ROUTE_DEVIATION_THRESHOLD_METERS`).

---

## Project Structure

```text
backend/
  app/
    ai/             # Scikit-learn training pipeline & ETA/delay/deviation predictors
    models/         # Normalized SQLAlchemy models (MySQL)
    routes/         # Auth, Admin, Driver, Parent/Student, Shared APIs
    services/       # Tracking, Geofencing, Notifications, QR, Reports, Demo Simulation
    sockets/        # Authenticated Socket.IO room handlers
    utils/          # RBAC decorators, validators, Haversine math, rate limiter
  config.py
  extensions.py
  run.py
database/
  migrations/       # Flask-Migrate / Alembic migrations
  seed.py           # Realistic demo data + AI model training (--reset supported)
frontend/
  static/
    css/            # design-system.css (Light/Dark), animations.css, dashboard.css
    js/             # app.js, maps.js, tracking.js, charts.js, driver.js, notifications.js
  templates/        # auth/, admin/, driver/, parent/, student/, components/, errors/
tests/              # Pytest automated test suite
.env.example
requirements.txt
```

---

## Installation & Setup

### 1. Create Virtual Environment & Install Dependencies
```powershell
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
```

### 2. Configure MySQL & Environment Variables
1. Create a MySQL 8.0 database:
```sql
CREATE DATABASE smart_bus_tracking CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
```
2. Copy `.env.example` to `.env` and fill in your credentials:
```env
SECRET_KEY=your-strong-random-secret
MYSQL_HOST=localhost
MYSQL_PORT=3306
MYSQL_USER=root
MYSQL_PASSWORD=your_mysql_password
MYSQL_DATABASE=smart_bus_tracking
DATABASE_URL=mysql+pymysql://root:your_mysql_password@localhost:3306/smart_bus_tracking?charset=utf8mb4
GOOGLE_MAPS_API_KEY=your_google_maps_api_key_here
```

> **Google Maps API Key**: Enable *Maps JavaScript API* in Google Cloud Console and paste the key into `GOOGLE_MAPS_API_KEY`. When omitted, the application automatically activates its built-in **Precision Vector Telemetry Map** so all routes, geofences, and animated bus markers remain functional.

### 3. Apply Database Migrations & Seed Demo Data
```powershell
$env:FLASK_APP="backend.run:app"
flask db upgrade
python database/seed.py --reset
```

### 4. Run the Application
```powershell
python backend/run.py
```
Open `http://127.0.0.1:5000` in your browser.

---

## Demo Account Credentials

| Role | Email | Username | Password |
| :--- | :--- | :--- | :--- |
| **Administrator** | `admin@smartbus.edu` | `admin` | `Admin@123` |
| **Drivers (8 accounts)** | `driver1@smartbus.edu` .. `driver8@smartbus.edu` | `driver1` .. `driver8` | `Driver@123` |
| **Parents (20 accounts)** | `parent1@smartbus.edu` .. `parent20@smartbus.edu` | `parent1` .. `parent20` | `Parent@123` |
| **Students (30 accounts)** | `student1@smartbus.edu` .. `student30@smartbus.edu` | `student1` .. `student30` | `Student@123` |

To reset demo data at any time:
```powershell
python database/seed.py --reset
```

---

## Running Automated Tests
```powershell
pytest -v
```

---

## Core REST API Reference

| Endpoint | Method | Role | Description |
| :--- | :--- | :--- | :--- |
| `/api/auth/me` | `GET` | Authenticated | Current user profile |
| `/api/tracking/buses` | `GET` | Role-scoped | Live/stale/simulated bus snapshots |
| `/api/tracking/buses/<id>` | `GET` | Role-scoped | Single bus telemetry snapshot |
| `/api/notifications` | `GET` | Authenticated | User notification feed & unread count |
| `/api/notifications/read-all` | `POST` | Authenticated | Mark all notifications read |
| `/api/emergency/sos` | `POST` | Authenticated | Trigger SOS alert with GPS coordinates |
| `/api/ai/predict` | `GET` | Role-scoped | ETA & delay probability prediction |
| `/api/reports/export` | `GET` | Admin | Download CSV or PDF (`type=...&format=csv|pdf`) |
| `/api/simulation/toggle` | `POST` | Admin | Start/stop clearly labeled Demo Simulation Mode |
| `/api/simulation/step` | `POST` | Admin | Advance simulated buses one telemetry step |
| `/admin/api/buses` | `GET, POST` | Admin | Search/filter/paginate or create bus |
| `/admin/api/buses/<id>` | `GET, PUT, DELETE` | Admin | Inspect, update, or delete bus |
| `/admin/api/drivers` | `GET, POST` | Admin | List or create driver |
| `/admin/api/students` | `GET, POST` | Admin | List or create student |
| `/admin/api/parents` | `GET, POST` | Admin | List or create parent with linked students |
| `/admin/api/routes` | `GET, POST` | Admin | List or create route & stops |
| `/admin/api/ai/train` | `POST` | Admin | Train Scikit-learn ETA & delay models |
| `/driver/api/trip/start` | `POST` | Driver | Start active trip & GPS tracking |
| `/driver/api/trip/end` | `POST` | Driver | Complete active trip & record history |
| `/driver/api/gps` | `POST` | Driver | Submit live GPS coordinate |
| `/driver/api/boarding/verify` | `POST` | Driver | Verify student QR boarding/alighting |
