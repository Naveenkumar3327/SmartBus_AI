/* ==========================================================================
   Real-Time Notification Center + Browser Push Notification Support
   ========================================================================== */

(function () {
  "use strict";

  async function refreshNotifications() {
    const badge = document.getElementById("notifBadge");
    const menuList = document.getElementById("notifDropdownList");
    if (!badge && !menuList) return;

    try {
      const res = await window.apiFetch("/api/notifications");
      if (badge) {
        badge.textContent = res.unread_count;
        badge.style.display = res.unread_count > 0 ? "inline-flex" : "none";
      }
      if (menuList) {
        if (!res.items.length) {
          menuList.innerHTML = `<div class="text-xs text-muted" style="padding:1rem; text-align:center;">No notifications yet.</div>`;
        } else {
          menuList.innerHTML = res.items
            .slice(0, 6)
            .map(
              (n) => `
            <div class="dropdown-item" style="flex-direction:column; align-items:flex-start; gap:2px; ${n.is_read ? "opacity:0.7;" : "background:var(--info-soft);"}">
              <div style="display:flex; width:100%; justify-content:space-between; gap:6px;">
                <strong class="text-xs">${window.escapeHtml(n.title)}</strong>
                ${!n.is_read ? `<span class="badge badge-info" style="font-size:0.65rem;">New</span>` : ""}
              </div>
              <div class="text-xs text-muted">${window.escapeHtml(n.message)}</div>
            </div>
          `
            )
            .join("");
        }
      }
    } catch (_) {}
  }

  window.markAllNotificationsRead = async function () {
    try {
      await window.apiFetch("/api/notifications/read-all", { method: "POST" });
      await refreshNotifications();
      window.showToast("Notifications", "All alerts marked as read.", "success");
    } catch (err) {
      window.showToast("Error", err.message, "danger");
    }
  };

  window.requestBrowserNotificationPermission = async function () {
    if (!("Notification" in window)) {
      window.showToast("Unsupported", "Browser notifications are not supported here.", "warning");
      return;
    }
    const perm = await Notification.requestPermission();
    if (perm === "granted") {
      await window.apiFetch("/api/notifications/preferences", {
        method: "POST",
        body: JSON.stringify({ browser_push: true }),
      });
      window.showToast("Enabled", "Browser push alerts enabled.", "success");
    }
  };

  document.addEventListener("DOMContentLoaded", () => {
    refreshNotifications();
    if (window.io && document.body.dataset.authenticated === "true") {
      const socket = window.smartBusSocket || window.io();
      window.smartBusSocket = socket;
      socket.on("notification:new", (notif) => {
        window.showToast(notif.title, notif.message, notif.severity || "info");
        refreshNotifications();
        if ("Notification" in window && Notification.permission === "granted") {
          new Notification(notif.title, { body: notif.message });
        }
      });
      socket.on("emergency:new", (alert) => {
        window.showToast("EMERGENCY SOS", alert.message, "danger");
        refreshNotifications();
      });
    }
  });

  window.refreshNotifications = refreshNotifications;
})();
