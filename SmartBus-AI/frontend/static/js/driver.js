/* ==========================================================================
   Driver Mobile-First Cockpit: GPS Watch, Trip Lifecycle, QR Scan, SOS
   ========================================================================== */

(function () {
  "use strict";

  let watchId = null;
  let lastCoords = null;

  function setGpsBadge(label, badgeClass) {
    const el = document.getElementById("driverGpsStatus");
    if (!el) return;
    el.className = `badge ${badgeClass}`;
    el.textContent = label;
  }

  function sendGpsToBackend(pos) {
    const coords = pos.coords;
    lastCoords = {
      latitude: coords.latitude,
      longitude: coords.longitude,
      speed_kmh: coords.speed ? Math.max(0, coords.speed * 3.6) : 0,
      heading: coords.heading || 0,
      accuracy_m: coords.accuracy || null,
    };

    const coordEl = document.getElementById("driverLiveCoords");
    if (coordEl) {
      coordEl.textContent = `${lastCoords.latitude.toFixed(5)}, ${lastCoords.longitude.toFixed(5)}`;
    }

    if (window.smartBusSocket && window.smartBusSocket.connected) {
      window.smartBusSocket.emit("driver:gps_update", lastCoords);
      setGpsBadge("GPS LIVE (SOCKET)", "badge-success");
    } else {
      window.apiFetch("/driver/api/gps", { method: "POST", body: JSON.stringify(lastCoords) })
        .then(() => setGpsBadge("GPS LIVE (HTTP)", "badge-success"))
        .catch(() => setGpsBadge("GPS RECONNECTING", "badge-warning"));
    }
  }

  function startGpsWatch() {
    if (!("geolocation" in navigator)) {
      setGpsBadge("GPS UNAVAILABLE", "badge-danger");
      window.showToast("GPS Unavailable", "This browser/device does not support Geolocation.", "warning");
      return;
    }
    setGpsBadge("REQUESTING GPS...", "badge-info");
    watchId = navigator.geolocation.watchPosition(
      sendGpsToBackend,
      (err) => {
        if (err.code === err.PERMISSION_DENIED) {
          setGpsBadge("PERMISSION DENIED", "badge-danger");
          window.showToast("Location Permission Denied", "Enable GPS permissions in your browser to share live location.", "danger");
        } else {
          setGpsBadge("GPS SIGNAL WEAK", "badge-warning");
        }
      },
      { enableHighAccuracy: true, maximumAge: 5000, timeout: 12000 }
    );
  }

  function stopGpsWatch() {
    if (watchId !== null && "geolocation" in navigator) {
      navigator.geolocation.clearWatch(watchId);
      watchId = null;
    }
    setGpsBadge("GPS STOPPED", "badge-neutral");
  }

  window.initDriverCockpit = function (hasActiveTrip) {
    if (hasActiveTrip) {
      startGpsWatch();
    }

    const startBtn = document.getElementById("startTripBtn");
    const endBtn = document.getElementById("endTripBtn");
    const sosBtn = document.getElementById("driverSosBtn");

    if (startBtn) {
      startBtn.addEventListener("click", async () => {
        startBtn.disabled = true;
        try {
          let initialPos = {};
          if ("geolocation" in navigator) {
            try {
              const p = await new Promise((res, rej) =>
                navigator.geolocation.getCurrentPosition(res, rej, { timeout: 4500 })
              );
              initialPos = { latitude: p.coords.latitude, longitude: p.coords.longitude };
            } catch (_) {
              /* Start trip even if browser GPS takes longer; watchPosition will handle updates */
            }
          }
          const res = await window.apiFetch("/driver/api/trip/start", {
            method: "POST",
            body: JSON.stringify(initialPos),
          });
          window.showToast("Trip Started", res.message, "success");
          startGpsWatch();
          setTimeout(() => window.location.reload(), 650);
        } catch (err) {
          startBtn.disabled = false;
          window.showToast("Cannot Start Trip", err.message, "danger");
        }
      });
    }

    if (endBtn) {
      endBtn.addEventListener("click", async () => {
        if (!confirm("End the current active trip and stop GPS sharing?")) return;
        endBtn.disabled = true;
        stopGpsWatch();
        try {
          const res = await window.apiFetch("/driver/api/trip/end", {
            method: "POST",
            body: JSON.stringify(lastCoords || {}),
          });
          window.showToast("Trip Completed", res.message, "success");
          setTimeout(() => window.location.reload(), 650);
        } catch (err) {
          endBtn.disabled = false;
          window.showToast("Error Ending Trip", err.message, "danger");
        }
      });
    }

    if (sosBtn) {
      sosBtn.addEventListener("click", async () => {
        const msg = prompt("Describe the emergency (or press OK to send immediate SOS alert):", "Immediate driver SOS assistance requested!");
        if (msg === null) return;
        try {
          await window.apiFetch("/api/emergency/sos", {
            method: "POST",
            body: JSON.stringify({
              alert_type: "sos",
              message: msg || "Driver SOS triggered",
              latitude: lastCoords ? lastCoords.latitude : null,
              longitude: lastCoords ? lastCoords.longitude : null,
            }),
          });
          window.showToast("SOS Transmitted", "Fleet administrators have been alerted immediately.", "danger");
        } catch (err) {
          window.showToast("SOS Error", err.message, "danger");
        }
      });
    }

    // QR Boarding Form & Camera Scan
    const qrForm = document.getElementById("qrVerifyForm");
    if (qrForm) {
      qrForm.addEventListener("submit", async (e) => {
        e.preventDefault();
        const payload = document.getElementById("qrPayloadInput").value.trim();
        const status = document.getElementById("qrBoardingStatus").value;
        await submitQrVerification(payload, status);
      });
    }

    const startCamBtn = document.getElementById("startQrCameraBtn");
    if (startCamBtn) {
      startCamBtn.addEventListener("click", startCameraScanner);
    }
  };

  window.submitQrVerification = async function (payload, status = "boarded") {
    try {
      const res = await window.apiFetch("/driver/api/boarding/verify", {
        method: "POST",
        body: JSON.stringify({
          qr_payload: payload,
          boarding_status: status,
          latitude: lastCoords ? lastCoords.latitude : null,
          longitude: lastCoords ? lastCoords.longitude : null,
        }),
      });
      window.showToast("Boarding Verified", `${res.record.student_name} marked ${res.record.boarding_status}.`, "success");
      const badge = document.querySelector(`[data-student-badge="${res.record.student_id}"]`);
      if (badge) {
        badge.className = "badge badge-success";
        badge.textContent = "BOARDED";
      }
    } catch (err) {
      window.showToast("Verification Failed", err.message, "danger");
    }
  };

  async function startCameraScanner() {
    const video = document.getElementById("qrCameraPreview");
    if (!video || !navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) {
      window.showToast("Camera Unavailable", "Use manual Student ID / QR token entry below.", "warning");
      return;
    }
    try {
      const stream = await navigator.mediaDevices.getUserMedia({ video: { facingMode: "environment" } });
      video.srcObject = stream;
      video.style.display = "block";
      await video.play();
      if ("BarcodeDetector" in window) {
        const detector = new BarcodeDetector({ formats: ["qr_code"] });
        const scanLoop = async () => {
          if (video.paused || video.ended) return;
          try {
            const codes = await detector.detect(video);
            if (codes.length > 0) {
              document.getElementById("qrPayloadInput").value = codes[0].rawValue;
              stream.getTracks().forEach((t) => t.stop());
              video.style.display = "none";
              await window.submitQrVerification(codes[0].rawValue, "boarded");
              return;
            }
          } catch (_) {}
          requestAnimationFrame(scanLoop);
        };
        requestAnimationFrame(scanLoop);
      } else {
        window.showToast("Camera Active", "Browser BarcodeDetector not supported; enter code manually if needed.", "info");
      }
    } catch (err) {
      window.showToast("Camera Blocked", "Allow camera access or use quick verify below.", "warning");
    }
  }
})();
