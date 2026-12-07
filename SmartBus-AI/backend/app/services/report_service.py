import csv
import io
from datetime import datetime, timedelta
from typing import Dict, List, Tuple

from reportlab.lib import colors
from reportlab.lib.pagesizes import landscape, A4
from reportlab.lib.styles import getSampleStyleSheet
from reportlab.platypus import Paragraph, SimpleDocTemplate, Spacer, Table, TableStyle
from sqlalchemy import func

from backend.app.models.fleet import Bus
from backend.app.models.tracking import BoardingRecord, EmergencyAlert, Trip
from backend.app.models.user import Driver, utcnow


REPORT_TYPES = {
    "daily_trips": "Daily Trip Report",
    "weekly_trips": "Weekly Trip Report",
    "bus_utilization": "Bus Utilization Report",
    "driver_activity": "Driver Activity Report",
    "student_boarding": "Student Boarding Report",
    "delays": "Delay Report",
    "emergencies": "Emergency Alert Report",
}


def build_report_data(report_type: str) -> Tuple[str, List[str], List[List[str]]]:
    title = REPORT_TYPES.get(report_type, "Fleet Operations Report")
    now = utcnow()

    if report_type == "daily_trips":
        cutoff = now - timedelta(days=1)
        trips = Trip.query.filter(Trip.created_at >= cutoff).order_by(Trip.created_at.desc()).all()
        headers = ["Trip Code", "Bus", "Driver", "Route", "Status", "Mode", "Delay (m)", "Distance (km)", "Started At"]
        rows = [
            [
                t.trip_code,
                t.bus.bus_number if t.bus else "-",
                t.driver.user.full_name if t.driver and t.driver.user else "-",
                t.route.name if t.route else "-",
                t.status.upper(),
                "SIMULATED" if t.is_simulated else "LIVE",
                str(t.delay_minutes or 0),
                f"{t.distance_covered_km or 0:.2f}",
                t.started_at.strftime("%Y-%m-%d %H:%M") if t.started_at else "-",
            ]
            for t in trips
        ]
        return title, headers, rows

    if report_type == "weekly_trips":
        cutoff = now - timedelta(days=7)
        trips = Trip.query.filter(Trip.created_at >= cutoff).order_by(Trip.created_at.desc()).all()
        headers = ["Trip Code", "Type", "Bus", "Route", "Status", "Delay (m)", "Distance (km)", "Date"]
        rows = [
            [
                t.trip_code,
                t.trip_type,
                t.bus.bus_number if t.bus else "-",
                t.route.name if t.route else "-",
                t.status.upper(),
                str(t.delay_minutes or 0),
                f"{t.distance_covered_km or 0:.2f}",
                t.created_at.strftime("%Y-%m-%d"),
            ]
            for t in trips
        ]
        return title, headers, rows

    if report_type == "bus_utilization":
        buses = Bus.query.all()
        headers = ["Bus No.", "Registration", "Model", "Capacity", "Assigned Students", "Total Trips", "Status", "Odometer (km)"]
        rows = [
            [
                b.bus_number,
                b.registration_number,
                b.model,
                str(b.capacity),
                str(b.student_assignments.filter_by(is_active=True).count()),
                str(b.trips.count()),
                b.status.upper(),
                f"{b.odometer_km or 0:.1f}",
            ]
            for b in buses
        ]
        return title, headers, rows

    if report_type == "driver_activity":
        drivers = Driver.query.all()
        headers = ["Driver Name", "License No.", "Availability", "Assigned Bus", "Completed Trips", "Active Trips", "Rating"]
        rows = [
            [
                d.user.full_name if d.user else "-",
                d.license_number,
                d.availability_status.upper(),
                d.assigned_buses.first().bus_number if d.assigned_buses.first() else "Unassigned",
                str(d.trips.filter_by(status="completed").count()),
                str(d.trips.filter(Trip.status.in_(["active", "delayed"])).count()),
                f"{d.rating or 0:.1f}",
            ]
            for d in drivers
        ]
        return title, headers, rows

    if report_type == "student_boarding":
        records = BoardingRecord.query.order_by(BoardingRecord.boarded_at.desc()).limit(200).all()
        headers = ["Student Code", "Student Name", "Class", "Bus", "Trip Code", "Status", "Timestamp"]
        rows = [
            [
                r.student.student_code if r.student else "-",
                r.student.full_name if r.student else "-",
                r.student.class_grade if r.student else "-",
                r.bus.bus_number if r.bus else "-",
                r.trip.trip_code if r.trip else "-",
                r.boarding_status.upper(),
                r.boarded_at.strftime("%Y-%m-%d %H:%M"),
            ]
            for r in records
        ]
        return title, headers, rows

    if report_type == "delays":
        delayed = Trip.query.filter((Trip.delay_minutes > 0) | (Trip.status == "delayed")).order_by(Trip.created_at.desc()).all()
        headers = ["Trip Code", "Bus", "Route", "Driver", "Delay (min)", "Status", "Started At"]
        rows = [
            [
                t.trip_code,
                t.bus.bus_number if t.bus else "-",
                t.route.name if t.route else "-",
                t.driver.user.full_name if t.driver and t.driver.user else "-",
                str(t.delay_minutes or 0),
                t.status.upper(),
                t.started_at.strftime("%Y-%m-%d %H:%M") if t.started_at else "-",
            ]
            for t in delayed
        ]
        return title, headers, rows

    if report_type == "emergencies":
        alerts = EmergencyAlert.query.order_by(EmergencyAlert.created_at.desc()).all()
        headers = ["ID", "Triggered By", "Role", "Bus", "Type", "Severity", "Status", "Message", "Created At"]
        rows = [
            [
                str(a.id),
                a.triggered_by.full_name if a.triggered_by else "-",
                a.triggered_by.role if a.triggered_by else "-",
                a.bus.bus_number if a.bus else "-",
                a.alert_type.upper(),
                a.severity.upper(),
                a.status.upper(),
                a.message[:60],
                a.created_at.strftime("%Y-%m-%d %H:%M"),
            ]
            for a in alerts
        ]
        return title, headers, rows

    raise ValueError(f"Unsupported report type: {report_type}")


def export_report_csv(report_type: str) -> Tuple[str, bytes]:
    title, headers, rows = build_report_data(report_type)
    buf = io.StringIO()
    writer = csv.writer(buf)
    writer.writerow([title, f"Generated: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}"])
    writer.writerow([])
    writer.writerow(headers)
    writer.writerows(rows)
    return f"{report_type}_report.csv", buf.getvalue().encode("utf-8-sig")


def export_report_pdf(report_type: str) -> Tuple[str, bytes]:
    title, headers, rows = build_report_data(report_type)
    buf = io.BytesIO()
    doc = SimpleDocTemplate(buf, pagesize=landscape(A4), leftMargin=28, rightMargin=28, topMargin=28, bottomMargin=28)
    styles = getSampleStyleSheet()
    elements = [
        Paragraph(f"<b>{title}</b>", styles["Title"]),
        Paragraph(
            f"AI Smart College & School Bus Tracking System &bull; Generated {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}",
            styles["Normal"],
        ),
        Spacer(1, 14),
    ]

    if not rows:
        rows = [["No records found for this report period."] + [""] * (len(headers) - 1)]

    table_data = [headers] + rows
    table = Table(table_data, repeatRows=1)
    table.setStyle(
        TableStyle(
            [
                ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#0F172A")),
                ("TEXTCOLOR", (0, 0), (-1, 0), colors.white),
                ("FONTNAME", (0, 0), (-1, 0), "Helvetica-Bold"),
                ("FONTSIZE", (0, 0), (-1, -1), 8.5),
                ("ALIGN", (0, 0), (-1, -1), "LEFT"),
                ("GRID", (0, 0), (-1, -1), 0.4, colors.HexColor("#CBD5E1")),
                ("ROWBACKGROUNDS", (0, 1), (-1, -1), [colors.white, colors.HexColor("#F8FAFC")]),
                ("TOPPADDING", (0, 0), (-1, -1), 6),
                ("BOTTOMPADDING", (0, 0), (-1, -1), 6),
            ]
        )
    )
    elements.append(table)
    doc.build(elements)
    return f"{report_type}_report.pdf", buf.getvalue()
