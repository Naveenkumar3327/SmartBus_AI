/* ==========================================================================
   Real-Time Socket.IO Fleet Tracking & Demo Simulation Controls
   ========================================================================== */

(function () {
  "use strict";

  window.initLiveTracking = function (config = {}) {
    const map = new window.SmartBusMap(config.mapId || "liveFleetMap", {
      selectedBusId: config.selectedBusId || null,
      onBusSelect: (bus) => renderSelectedDetail(bus),
    });

    if (config.routes) {
      map.setRoutes(config.routes);
    }

    let currentBuses = config.initialBuses || [];
    map.updateBuses(currentBuses);
    renderBusFeed(currentBuses);

    const searchInput = document.getElementById("trackSearch");
    const routeSelect = document.getElementById("trackRouteFilter");
    const statusSelect = document.getElementById("trackStatusFilter");

    async function refreshFromApi() {
      const params = new URLSearchParams();
      if (searchInput && searchInput.value.trim()) params.set("search", searchInput.value.trim());
      if (routeSelect && routeSelect.value) params.set("route_id", routeSelect.value);
      if (statusSelect && statusSelect.value) params.set("status", statusSelect.value);
      try {
        const res = await window.apiFetch(`/api/tracking/buses?${params.toString()}`);
        currentBuses = res.buses || [];
        map.updateBuses(currentBuses);
        renderBusFeed(currentBuses);
      } catch (err) {
        console.error("Failed to fetch bus snapshots:", err);
      }
    }

    [searchInput, routeSelect, statusSelect].forEach((el) => {
      if (el) el.addEventListener("input", refreshFromApi);
      if (el && el.tagName === "SELECT") el.addEventListener("change", refreshFromApi);
    });

    function renderBusFeed(buses) {
      const list = document.getElementById("busFeedList");
      if (!list) return;
      if (!buses.length) {
        list.innerHTML = `<div class="empty-state"><div class="empty-state-icon">&#128652;</div><div>No buses match the current filters.</div></div>`;
        return;
      }
      list.innerHTML = buses
        .map((b) => {
          const gps = b.latest_gps;
          const badgeCls =
            b.gps_status === "live"
              ? "badge-success"
              : b.gps_status === "simulated"
              ? "badge-info"
              : b.gps_status === "stale"
              ? "badge-warning"
              : "badge-neutral";
          const statusLabel = b.is_simulated ? "SIMULATED DEMO" : b.gps_status.toUpperCase();
          return `
            <div class="bus-feed-item ${map.selectedBusId === b.bus_id ? "selected" : ""}" data-focus-bus="${b.bus_id}">
              <div style="display:flex; justify-content:space-between; align-items:center; margin-bottom:6px;">
                <div>
                  <strong>${window.escapeHtml(b.bus_number)}</strong>
                  <span class="text-xs text-muted mono">${window.escapeHtml(b.registration_number)}</span>
                </div>
                <span class="badge ${badgeCls}">
                  ${b.gps_status === "live" || b.gps_status === "simulated" ? '<span class="pulse-dot"></span>' : ""}
                  ${window.escapeHtml(statusLabel)}
                </span>
              </div>
              <div class="text-xs text-secondary">${window.escapeHtml(b.route_name)} &bull; ${window.escapeHtml(b.driver_name)}</div>
              <div style="display:flex; justify-content:space-between; margin-top:8px;" class="text-xs mono text-muted">
                <span>${gps ? gps.speed_kmh + " km/h" : "0.0 km/h"}</span>
                <span>ETA: ${b.eta_prediction ? b.eta_prediction.predicted_eta_minutes + " min" : "--"}</span>
                <span>${gps ? new Date(gps.recorded_at + "Z").toLocaleTimeString() : "Offline"}</span>
              </div>
            </div>
          `;
        })
        .join("");

      list.querySelectorAll("[data-focus-bus]").forEach((item) => {
        item.addEventListener("click", () => {
          const id = parseInt(item.getAttribute("data-focus-bus"), 10);
          map.focusBus(id);
          const selected = currentBuses.find((x) => x.bus_id === id);
          renderSelectedDetail(selected);
          list.querySelectorAll(".bus-feed-item").forEach((el) => el.classList.remove("selected"));
          item.classList.add("selected");
        });
      });
    }

    function renderSelectedDetail(bus) {
      const box = document.getElementById("selectedBusDetail");
      if (!box || !bus) return;
      const gps = bus.latest_gps;
      box.innerHTML = `
        <div style="display:flex; justify-content:space-between; align-items:center; flex-wrap:wrap; gap:0.5rem;">
          <div>
            <h3>${window.escapeHtml(bus.bus_number)} (${window.escapeHtml(bus.registration_number)})</h3>
            <div class="text-xs text-muted">${window.escapeHtml(bus.model)} &bull; Driver: ${window.escapeHtml(bus.driver_name)} ${bus.driver_phone ? "(" + window.escapeHtml(bus.driver_phone) + ")" : ""}</div>
          </div>
          ${bus.is_simulated ? `<span class="badge badge-info">DEMO SIMULATION MODE</span>` : ""}
        </div>
        <div class="form-grid" style="margin-top:0.9rem;">
          <div><div class="text-xs text-muted">Assigned Route</div><div class="text-sm"><strong>${window.escapeHtml(bus.route_name)}</strong></div></div>
          <div><div class="text-xs text-muted">GPS Coordinates</div><div class="text-sm mono">${gps ? gps.latitude.toFixed(5) + ", " + gps.longitude.toFixed(5) : "Unavailable"}</div></div>
          <div><div class="text-xs text-muted">Speed / Next Stop</div><div class="text-sm">${gps ? gps.speed_kmh + " km/h" : "0 km/h"} &bull; ${bus.next_stop ? window.escapeHtml(bus.next_stop.stop_name) : "Terminal"}</div></div>
          <div><div class="text-xs text-muted">AI Predicted ETA</div><div class="text-sm"><strong>${bus.eta_prediction ? bus.eta_prediction.predicted_eta_minutes + " min" : "N/A"}</strong> <span class="text-xs text-muted">(${bus.eta_prediction ? bus.eta_prediction.method_used : ""})</span></div></div>
        </div>
      `;
    }

    // Socket.IO Real-time Subscription
    if (window.io) {
      const socket = window.smartBusSocket || window.io();
      window.smartBusSocket = socket;
      socket.on("bus:location_update", (snap) => {
        const idx = currentBuses.findIndex((b) => b.bus_id === snap.bus_id);
        if (idx >= 0) currentBuses[idx] = snap;
        else currentBuses.push(snap);
        map.updateBuses(currentBuses);
        renderBusFeed(currentBuses);
        if (map.selectedBusId === snap.bus_id) renderSelectedDetail(snap);
        if (typeof config.onLiveUpdate === "function") config.onLiveUpdate(snap);
      });
    }

    // Demo Simulation Mode Buttons (Admin only)
    const simToggleBtn = document.getElementById("simToggleBtn");
    const simStepBtn = document.getElementById("simStepBtn");
    if (simToggleBtn) {
      simToggleBtn.addEventListener("click", async () => {
        try {
          const res = await window.apiFetch("/api/simulation/toggle", { method: "POST", body: JSON.stringify({}) });
          simToggleBtn.textContent = res.running ? "Stop Demo Simulation" : "Start Demo Simulation";
          simToggleBtn.className = res.running ? "btn btn-danger btn-sm" : "btn btn-primary btn-sm";
          window.showToast("Demo Simulation Mode", res.message, res.running ? "info" : "warning");
          await refreshFromApi();
        } catch (err) {
          window.showToast("Simulation Error", err.message, "danger");
        }
      });
    }
    if (simStepBtn) {
      simStepBtn.addEventListener("click", async () => {
        try {
          await window.apiFetch("/api/simulation/step", { method: "POST", body: JSON.stringify({}) });
          window.showToast("Simulated Step", "Moved demo buses one telemetry step along routes.", "info");
          await refreshFromApi();
        } catch (err) {
          window.showToast("Simulation Error", err.message, "danger");
        }
      });
    }

    return { map, refreshFromApi };
  };
})();
