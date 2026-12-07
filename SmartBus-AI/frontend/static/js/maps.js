/* ==========================================================================
   SmartBusMap - Google Maps API + Precision Telemetry Fallback Vector Map
   ========================================================================== */

class SmartBusMap {
  constructor(containerId, options = {}) {
    this.container = document.getElementById(containerId);
    if (!this.container) return;
    this.options = options;
    this.buses = new Map();
    this.routes = [];
    this.selectedBusId = options.selectedBusId || null;
    this.useGoogle = Boolean(window.GOOGLE_MAPS_API_KEY && window.google && window.google.maps);
    this.gmap = null;
    this.gInfoWindow = null;
    this.gMarkers = new Map();
    this.gPolylines = [];
    this.gStopMarkers = [];
    this.gFittedOnce = false;
    this.onBusSelect = options.onBusSelect || null;

    SmartBusMap._instances.add(this);
    this.init();
  }

  init() {
    if (this.useGoogle) {
      try {
        this.gmap = new google.maps.Map(this.container, {
          center: { lat: 12.976, lng: 77.603 },
          zoom: 13,
          mapTypeControl: false,
          streetViewControl: false,
          styles:
            document.documentElement.getAttribute("data-theme") === "dark"
              ? [
                  { elementType: "geometry", stylers: [{ color: "#0f172a" }] },
                  { elementType: "labels.text.fill", stylers: [{ color: "#94a3b8" }] },
                  { featureType: "road", elementType: "geometry", stylers: [{ color: "#1e293b" }] },
                ]
              : [],
        });
        this.gInfoWindow = new google.maps.InfoWindow();
      } catch (err) {
        console.warn("Google Maps init failed, switching to vector map:", err);
        this.useGoogle = false;
        this._renderVectorShell();
      }
    } else {
      this._renderVectorShell();
    }
  }

  _renderVectorShell() {
    this.container.innerHTML = `
      <div class="vector-map-wrap" style="position:relative; width:100%; height:100%; min-height:inherit; background: radial-gradient(circle at 20% 20%, rgba(37,99,235,0.08), transparent 55%), var(--bg-surface-muted); overflow:hidden;">
        <svg id="${this.container.id}_svg" viewBox="0 0 900 500" preserveAspectRatio="xMidYMid meet" style="width:100%; height:100%; display:block;">
          <defs>
            <pattern id="grid_${this.container.id}" width="45" height="45" patternUnits="userSpaceOnUse">
              <path d="M 45 0 L 0 0 0 45" fill="none" stroke="rgba(148,163,184,0.16)" stroke-width="1"/>
            </pattern>
          </defs>
          <rect width="900" height="500" fill="url(#grid_${this.container.id})" />
          <g class="layer-routes"></g>
          <g class="layer-stops"></g>
          <g class="layer-buses"></g>
        </svg>
        <div class="map-overlay-badge" style="left:auto; right:12px;">
          <span class="pulse-dot" style="color:var(--electric-500);"></span>
          <span>Telemetry Map</span>
        </div>
        <div id="${this.container.id}_popover" style="position:absolute; bottom:12px; left:12px; z-index:25; max-width:300px; display:none;" class="card"></div>
      </div>
    `;
    this.svg = document.getElementById(`${this.container.id}_svg`);
    this.popover = document.getElementById(`${this.container.id}_popover`);
  }

  setRoutes(routes) {
    this.routes = routes || [];
    if (this.useGoogle) {
      this._drawGoogleRoutes(this.routes);
      this._fitGoogleBounds();
    } else {
      this._redrawVector();
    }
  }

  _drawGoogleRoutes(routeList) {
    if (!this.gmap) return;
    this.gPolylines.forEach((p) => p.setMap(null));
    this.gStopMarkers.forEach((m) => m.setMap(null));
    this.gPolylines = [];
    this.gStopMarkers = [];
    const colors = ["#2563EB", "#10B981", "#F59E0B", "#6366F1"];
    (routeList || []).forEach((r, idx) => {
      const color = colors[idx % colors.length];
      let pts = (r.polyline_points || []).map((p) => ({ lat: p.lat, lng: p.lng }));
      if (pts.length < 2 && r.stops && r.stops.length >= 2) {
        pts = r.stops.map((s) => ({ lat: s.latitude, lng: s.longitude }));
      }
      if (pts.length >= 2) {
        const line = new google.maps.Polyline({
          path: pts,
          geodesic: true,
          strokeColor: color,
          strokeOpacity: 0.85,
          strokeWeight: 4,
          map: this.gmap,
        });
        this.gPolylines.push(line);
      }
      (r.stops || []).forEach((s) => {
        const mk = new google.maps.Marker({
          position: { lat: s.latitude, lng: s.longitude },
          map: this.gmap,
          title: `${s.stop_name}${r.route_code ? " (" + r.route_code + ")" : ""}`,
          icon: {
            path: google.maps.SymbolPath.CIRCLE,
            scale: 6,
            fillColor: "#FFFFFF",
            fillOpacity: 1,
            strokeColor: color,
            strokeWeight: 3,
          },
        });
        this.gStopMarkers.push(mk);
      });
    });
  }

  _fitGoogleBounds() {
    if (!this.gmap || this.gFittedOnce) return;
    const bounds = new google.maps.LatLngBounds();
    let count = 0;
    this.gStopMarkers.forEach((m) => {
      bounds.extend(m.getPosition());
      count++;
    });
    this.gMarkers.forEach((m) => {
      bounds.extend(m.getPosition());
      count++;
    });
    if (count >= 2) {
      this.gmap.fitBounds(bounds, 48);
      this.gFittedOnce = true;
    } else if (count === 1) {
      this.gmap.setCenter(bounds.getCenter());
      this.gmap.setZoom(14);
      this.gFittedOnce = true;
    }
  }

  updateBuses(busSnapshots) {
    this.buses.clear();
    (busSnapshots || []).forEach((b) => this.buses.set(b.bus_id, b));

    if (this.useGoogle) {
      if (!this.routes.length) {
        const inferred = Array.from(this.buses.values())
          .filter((b) => b.route_stops && b.route_stops.length)
          .map((b) => ({
            id: b.route_id,
            route_code: b.route_code,
            stops: b.route_stops,
            polyline_points: b.polyline_points,
          }));
        if (inferred.length) this._drawGoogleRoutes(inferred);
      }

      const seen = new Set();
      this.buses.forEach((b) => {
        let lat = b.latest_gps ? b.latest_gps.latitude : null;
        let lng = b.latest_gps ? b.latest_gps.longitude : null;
        if (lat === null && b.route_stops && b.route_stops.length) {
          lat = b.route_stops[0].latitude;
          lng = b.route_stops[0].longitude;
        }
        if (lat === null || lng === null) return;

        seen.add(b.bus_id);
        const pos = { lat, lng };
        const color =
          b.gps_status === "live"
            ? "#10B981"
            : b.gps_status === "simulated"
            ? "#2563EB"
            : b.gps_status === "stale"
            ? "#F59E0B"
            : "#64748B";
        const iconSpec = {
          path: google.maps.SymbolPath.CIRCLE,
          scale: this.selectedBusId === b.bus_id ? 17 : 14,
          fillColor: color,
          fillOpacity: 1,
          strokeColor: "#ffffff",
          strokeWeight: 2.5,
        };

        if (this.gMarkers.has(b.bus_id)) {
          const existing = this.gMarkers.get(b.bus_id);
          existing.setPosition(pos);
          existing.setIcon(iconSpec);
          existing._busData = b;
        } else {
          const mk = new google.maps.Marker({
            position: pos,
            map: this.gmap,
            title: `${b.bus_number} - ${b.route_name}`,
            label: { text: b.bus_number.replace("BUS-", "B"), color: "#fff", fontWeight: "700", fontSize: "11px" },
            icon: iconSpec,
          });
          mk._busData = b;
          mk.addListener("click", () => {
            const cur = mk._busData || b;
            this.selectedBusId = cur.bus_id;
            if (this.gInfoWindow) {
              const gps = cur.latest_gps;
              this.gInfoWindow.setContent(`
                <div style="color:#0f172a; font-family:Inter,sans-serif; min-width:190px; line-height:1.45;">
                  <strong>${window.escapeHtml(cur.bus_number)}</strong> (${window.escapeHtml(cur.registration_number)})<br/>
                  <span style="font-size:12px;">Status: <b>${window.escapeHtml(cur.gps_status.toUpperCase())}</b></span><br/>
                  <span style="font-size:12px;">Driver: ${window.escapeHtml(cur.driver_name)}</span><br/>
                  <span style="font-size:12px;">Route: ${window.escapeHtml(cur.route_name)}</span><br/>
                  <span style="font-size:12px;">Speed: ${gps ? gps.speed_kmh + " km/h" : "0 km/h"}</span><br/>
                  <span style="font-size:12px;">ETA: ${cur.eta_prediction ? cur.eta_prediction.predicted_eta_minutes + " min" : "N/A"}</span>
                </div>
              `);
              this.gInfoWindow.open(this.gmap, mk);
            }
            if (this.onBusSelect) this.onBusSelect(cur);
          });
          this.gMarkers.set(b.bus_id, mk);
        }
      });
      this.gMarkers.forEach((mk, id) => {
        if (!seen.has(id)) {
          mk.setMap(null);
          this.gMarkers.delete(id);
        }
      });
      this._fitGoogleBounds();
    } else {
      this._redrawVector();
    }
  }

  focusBus(busId) {
    this.selectedBusId = busId;
    const b = this.buses.get(busId);
    if (!b) return;
    if (this.useGoogle && this.gmap) {
      const mk = this.gMarkers.get(busId);
      const lat = b.latest_gps ? b.latest_gps.latitude : (b.route_stops && b.route_stops[0] ? b.route_stops[0].latitude : null);
      const lng = b.latest_gps ? b.latest_gps.longitude : (b.route_stops && b.route_stops[0] ? b.route_stops[0].longitude : null);
      if (lat !== null && lng !== null) {
        this.gmap.panTo({ lat, lng });
        this.gmap.setZoom(14);
      }
      if (mk) google.maps.event.trigger(mk, "click");
    } else if (!this.useGoogle) {
      this._redrawVector();
      this._showVectorPopover(b);
    }
  }

  _computeBounds() {
    const lats = [];
    const lngs = [];
    this.routes.forEach((r) => {
      (r.stops || []).forEach((s) => {
        lats.push(s.latitude);
        lngs.push(s.longitude);
      });
    });
    this.buses.forEach((b) => {
      if (b.latest_gps) {
        lats.push(b.latest_gps.latitude);
        lngs.push(b.latest_gps.longitude);
      }
      (b.route_stops || []).forEach((s) => {
        lats.push(s.latitude);
        lngs.push(s.longitude);
      });
    });
    if (!lats.length) {
      return { minLat: 12.95, maxLat: 13.0, minLng: 77.56, maxLng: 77.65 };
    }
    const minLat = Math.min(...lats) - 0.005;
    const maxLat = Math.max(...lats) + 0.005;
    const minLng = Math.min(...lngs) - 0.007;
    const maxLng = Math.max(...lngs) + 0.007;
    return { minLat, maxLat, minLng, maxLng };
  }

  _project(lat, lng, bounds) {
    const padX = 70;
    const padY = 55;
    const w = 900 - padX * 2;
    const h = 500 - padY * 2;
    const x = padX + ((lng - bounds.minLng) / Math.max(0.001, bounds.maxLng - bounds.minLng)) * w;
    const y = padY + (1 - (lat - bounds.minLat) / Math.max(0.001, bounds.maxLat - bounds.minLat)) * h;
    return { x, y };
  }

  _redrawVector() {
    if (!this.svg) return;
    const bounds = this._computeBounds();
    const layerRoutes = this.svg.querySelector(".layer-routes");
    const layerStops = this.svg.querySelector(".layer-stops");
    const layerBuses = this.svg.querySelector(".layer-buses");
    const palette = ["#2563EB", "#10B981", "#F59E0B", "#8B5CF6"];

    // Merge routes from this.routes or bus snapshots
    const routeList = this.routes.length
      ? this.routes
      : Array.from(this.buses.values())
          .filter((b) => b.route_stops && b.route_stops.length)
          .map((b) => ({ id: b.route_id, route_code: b.route_code, stops: b.route_stops, polyline_points: b.polyline_points }));

    let routeSvg = "";
    let stopSvg = "";
    const seenStops = new Set();

    routeList.forEach((r, idx) => {
      const color = palette[idx % palette.length];
      const pts = (r.stops || []).map((s) => this._project(s.latitude, s.longitude, bounds));
      if (pts.length >= 2) {
        const d = pts.map((p, i) => `${i === 0 ? "M" : "L"} ${p.x.toFixed(1)} ${p.y.toFixed(1)}`).join(" ");
        routeSvg += `<path d="${d}" fill="none" stroke="${color}" stroke-width="4" stroke-opacity="0.7" stroke-linecap="round" stroke-linejoin="round" stroke-dasharray="8 6" />`;
      }
      (r.stops || []).forEach((s) => {
        const key = `${s.stop_name}_${s.latitude}`;
        if (seenStops.has(key)) return;
        seenStops.add(key);
        const p = this._project(s.latitude, s.longitude, bounds);
        stopSvg += `
          <g class="stop-node">
            <circle cx="${p.x.toFixed(1)}" cy="${p.y.toFixed(1)}" r="15" fill="${color}" fill-opacity="0.08" stroke="${color}" stroke-opacity="0.25" stroke-dasharray="3 3" />
            <circle cx="${p.x.toFixed(1)}" cy="${p.y.toFixed(1)}" r="5.5" fill="#ffffff" stroke="${color}" stroke-width="2.5" />
            <text x="${(p.x + 9).toFixed(1)}" y="${(p.y + 4).toFixed(1)}" font-size="10.5" font-weight="600" fill="currentColor" style="fill: var(--text-secondary);">${window.escapeHtml(s.stop_name)}</text>
          </g>
        `;
      });
    });

    let busSvg = "";
    this.buses.forEach((b) => {
      let lat = b.latest_gps ? b.latest_gps.latitude : null;
      let lng = b.latest_gps ? b.latest_gps.longitude : null;
      if (lat === null && b.route_stops && b.route_stops.length) {
        lat = b.route_stops[0].latitude;
        lng = b.route_stops[0].longitude;
      }
      if (lat === null) return;
      const p = this._project(lat, lng, bounds);
      const color =
        b.gps_status === "live"
          ? "#10B981"
          : b.gps_status === "simulated"
          ? "#2563EB"
          : b.gps_status === "stale"
          ? "#F59E0B"
          : "#64748B";
      const isSelected = this.selectedBusId === b.bus_id;
      const pulseCircle =
        b.gps_status === "live" || b.gps_status === "simulated"
          ? `<circle cx="${p.x.toFixed(1)}" cy="${p.y.toFixed(1)}" r="22" fill="${color}" fill-opacity="0.22"><animate attributeName="r" values="14;28;14" dur="2.2s" repeatCount="indefinite"/><animate attributeName="opacity" values="0.6;0;0.6" dur="2.2s" repeatCount="indefinite"/></circle>`
          : "";

      busSvg += `
        <g data-bus-marker="${b.bus_id}" style="cursor:pointer;">
          ${pulseCircle}
          <circle cx="${p.x.toFixed(1)}" cy="${p.y.toFixed(1)}" r="${isSelected ? 17 : 14}" fill="${color}" stroke="#ffffff" stroke-width="3" />
          <text x="${p.x.toFixed(1)}" y="${(p.y + 4).toFixed(1)}" text-anchor="middle" font-size="10" font-weight="800" fill="#ffffff">${window.escapeHtml(b.bus_number.replace("BUS-", "B"))}</text>
          <rect x="${(p.x - 36).toFixed(1)}" y="${(p.y - 34).toFixed(1)}" width="72" height="18" rx="9" fill="#0F172A" fill-opacity="0.88" />
          <text x="${p.x.toFixed(1)}" y="${(p.y - 21).toFixed(1)}" text-anchor="middle" font-size="9.5" font-weight="700" fill="#ffffff">${window.escapeHtml(b.bus_number)}${b.is_simulated ? " · SIM" : ""}</text>
        </g>
      `;
    });

    layerRoutes.innerHTML = routeSvg;
    layerStops.innerHTML = stopSvg;
    layerBuses.innerHTML = busSvg;

    layerBuses.querySelectorAll("[data-bus-marker]").forEach((el) => {
      el.addEventListener("click", () => {
        const id = parseInt(el.getAttribute("data-bus-marker"), 10);
        const bus = this.buses.get(id);
        this.selectedBusId = id;
        this._showVectorPopover(bus);
        this._redrawVector();
        if (this.onBusSelect) this.onBusSelect(bus);
      });
    });
  }

  _showVectorPopover(bus) {
    if (!this.popover || !bus) return;
    this.popover.style.display = "block";
    const gps = bus.latest_gps;
    const badgeClass =
      bus.gps_status === "live"
        ? "badge-success"
        : bus.gps_status === "simulated"
        ? "badge-info"
        : bus.gps_status === "stale"
        ? "badge-warning"
        : "badge-neutral";
    this.popover.innerHTML = `
      <div style="display:flex; justify-content:space-between; align-items:center; margin-bottom:6px;">
        <strong>${window.escapeHtml(bus.bus_number)} <span class="text-xs text-muted">(${window.escapeHtml(bus.registration_number)})</span></strong>
        <span class="badge ${badgeClass}">${window.escapeHtml(bus.gps_status.toUpperCase())}</span>
      </div>
      <div class="text-xs text-secondary" style="display:grid; gap:3px;">
        <div><strong>Driver:</strong> ${window.escapeHtml(bus.driver_name)}</div>
        <div><strong>Route:</strong> ${window.escapeHtml(bus.route_name)}</div>
        <div><strong>Speed:</strong> <span class="mono">${gps ? gps.speed_kmh + " km/h" : "N/A"}</span></div>
        <div><strong>Coords:</strong> <span class="mono">${gps ? gps.latitude.toFixed(4) + ", " + gps.longitude.toFixed(4) : "No GPS signal"}</span></div>
        <div><strong>ETA:</strong> ${bus.eta_prediction ? bus.eta_prediction.predicted_eta_minutes + " min" : "N/A"}</div>
      </div>
    `;
  }
}

SmartBusMap._instances = new Set();
window.gm_authFailure = function () {
  SmartBusMap._instances.forEach((inst) => {
    inst.useGoogle = false;
    inst._renderVectorShell();
    inst._redrawVector();
  });
  if (window.showToast) {
    window.showToast("Google Maps Notice", "Google Maps authorization failed; switched to Precision Vector Telemetry Map.", "warning");
  }
};

window.SmartBusMap = SmartBusMap;
