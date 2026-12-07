/* ==========================================================================
   SmartBus AI - Core UI Framework, CSRF Fetch, Modals, Toasts, Theme, Tilt
   ========================================================================== */

(function () {
  "use strict";

  const prefersReducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;

  // 1. Theme Initialization (Dark Navy Default / Light Toggle)
  const savedTheme = localStorage.getItem("smartbus_theme") || "dark";
  document.documentElement.setAttribute("data-theme", savedTheme);

  window.toggleTheme = function () {
    const current = document.documentElement.getAttribute("data-theme") || "light";
    const next = current === "dark" ? "light" : "dark";
    document.documentElement.setAttribute("data-theme", next);
    localStorage.setItem("smartbus_theme", next);
    window.dispatchEvent(new CustomEvent("smartbus:theme-changed", { detail: { theme: next } }));
  };

  // 2. Custom Preloader Dismissal
  window.addEventListener("load", () => {
    const loader = document.getElementById("appPreloader");
    if (loader) {
      setTimeout(() => loader.classList.add("hidden"), 180);
    }
  });

  // 3. CSRF-safe Fetch Wrapper
  window.getCsrfToken = function () {
    const meta = document.querySelector('meta[name="csrf-token"]');
    return meta ? meta.getAttribute("content") : "";
  };

  window.apiFetch = async function (url, options = {}) {
    const opts = Object.assign({ headers: {} }, options);
    const method = (opts.method || "GET").toUpperCase();
    if (["POST", "PUT", "PATCH", "DELETE"].includes(method)) {
      opts.headers["X-CSRFToken"] = window.getCsrfToken();
      if (opts.body && !(opts.body instanceof FormData) && !opts.headers["Content-Type"]) {
        opts.headers["Content-Type"] = "application/json";
      }
    }
    const resp = await fetch(url, opts);
    const contentType = resp.headers.get("content-type") || "";
    let data = {};
    if (contentType.includes("application/json")) {
      data = await resp.json();
    } else {
      data = { message: await resp.text() };
    }
    if (!resp.ok) {
      const err = new Error(data.error || data.message || `Request failed (${resp.status})`);
      err.status = resp.status;
      err.payload = data;
      throw err;
    }
    return data;
  };

  // 4. Toast Notification Stack
  window.showToast = function (title, message = "", type = "info") {
    let stack = document.getElementById("toastStack");
    if (!stack) {
      stack = document.createElement("div");
      stack.id = "toastStack";
      stack.className = "toast-stack";
      document.body.appendChild(stack);
    }
    const toast = document.createElement("div");
    toast.className = `toast-item toast-${type}`;
    toast.innerHTML = `
      <div style="flex:1; min-width:0;">
        <div style="font-weight:700; font-size:0.88rem; margin-bottom:2px;">${escapeHtml(title)}</div>
        ${message ? `<div class="text-xs text-secondary">${escapeHtml(message)}</div>` : ""}
      </div>
      <button type="button" class="btn-ghost btn-sm" style="padding:2px 6px;" aria-label="Dismiss">&times;</button>
      <div class="toast-progress"></div>
    `;
    toast.querySelector("button").addEventListener("click", () => toast.remove());
    stack.appendChild(toast);
    setTimeout(() => {
      toast.style.opacity = "0";
      toast.style.transform = "translateX(20px)";
      toast.style.transition = "all 0.25s ease";
      setTimeout(() => toast.remove(), 260);
    }, 4500);
  };

  window.escapeHtml = function (str) {
    return String(str ?? "")
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;")
      .replace(/'/g, "&#39;");
  };

  // 5. Modal System
  window.openModal = function (id) {
    const el = document.getElementById(id);
    if (el) {
      el.classList.add("open");
      el.setAttribute("aria-hidden", "false");
    }
  };

  window.closeModal = function (id) {
    const el = document.getElementById(id);
    if (el) {
      el.classList.remove("open");
      el.setAttribute("aria-hidden", "true");
    }
  };

  document.addEventListener("click", (e) => {
    if (e.target.classList.contains("modal-backdrop")) {
      e.target.classList.remove("open");
    }
    // Dropdown handling
    const toggleBtn = e.target.closest("[data-dropdown-toggle]");
    if (toggleBtn) {
      const parent = toggleBtn.closest(".dropdown");
      document.querySelectorAll(".dropdown.open").forEach((d) => {
        if (d !== parent) d.classList.remove("open");
      });
      if (parent) parent.classList.toggle("open");
      return;
    }
    if (!e.target.closest(".dropdown")) {
      document.querySelectorAll(".dropdown.open").forEach((d) => d.classList.remove("open"));
    }
  });

  document.addEventListener("keydown", (e) => {
    if (e.key === "Escape") {
      document.querySelectorAll(".modal-backdrop.open").forEach((m) => m.classList.remove("open"));
      document.querySelectorAll(".dropdown.open").forEach((d) => d.classList.remove("open"));
    }
  });

  // 6. Sidebar Collapse & Mobile Drawer
  document.addEventListener("DOMContentLoaded", () => {
    const savedCollapse = localStorage.getItem("smartbus_sidebar_collapsed") === "true";
    if (savedCollapse && window.innerWidth > 960) {
      document.body.classList.add("sidebar-collapsed");
    }

    const collapseBtn = document.getElementById("sidebarCollapseBtn");
    if (collapseBtn) {
      collapseBtn.addEventListener("click", () => {
        document.body.classList.toggle("sidebar-collapsed");
        localStorage.setItem("smartbus_sidebar_collapsed", document.body.classList.contains("sidebar-collapsed"));
      });
    }

    const mobileBtn = document.getElementById("mobileMenuBtn");
    const backdrop = document.getElementById("sidebarBackdrop");
    if (mobileBtn) {
      mobileBtn.addEventListener("click", () => document.body.classList.toggle("mobile-sidebar-open"));
    }
    if (backdrop) {
      backdrop.addEventListener("click", () => document.body.classList.remove("mobile-sidebar-open"));
    }

    // 7. Smooth Tab Switching
    document.querySelectorAll("[data-tab-group]").forEach((group) => {
      const buttons = group.querySelectorAll("[data-tab-target]");
      buttons.forEach((btn) => {
        btn.addEventListener("click", () => {
          const targetId = btn.getAttribute("data-tab-target");
          buttons.forEach((b) => b.classList.remove("active"));
          btn.classList.add("active");
          const container = group.parentElement;
          container.querySelectorAll(".tab-panel").forEach((panel) => {
            panel.classList.toggle("active", panel.id === targetId);
          });
        });
      });
    });

    // 8. Animated Counters
    document.querySelectorAll(".stat-counter").forEach((el) => {
      const target = parseFloat(el.getAttribute("data-target") || el.textContent || "0");
      if (isNaN(target) || prefersReducedMotion) return;
      const decimals = (el.getAttribute("data-target") || "").includes(".") ? 1 : 0;
      const duration = 650;
      const start = performance.now();
      const step = (now) => {
        const progress = Math.min(1, (now - start) / duration);
        const eased = 1 - Math.pow(1 - progress, 3);
        el.textContent = (target * eased).toFixed(decimals);
        if (progress < 1) requestAnimationFrame(step);
        else el.textContent = target.toFixed(decimals);
      };
      requestAnimationFrame(step);
    });

    // 9. Subtle 3D Card Tilt
    if (!prefersReducedMotion && window.matchMedia("(pointer: fine)").matches) {
      document.querySelectorAll(".tilt-card").forEach((card) => {
        card.addEventListener("mousemove", (e) => {
          const rect = card.getBoundingClientRect();
          const x = (e.clientX - rect.left) / rect.width - 0.5;
          const y = (e.clientY - rect.top) / rect.height - 0.5;
          card.style.transform = `perspective(900px) rotateX(${(-y * 4.5).toFixed(2)}deg) rotateY(${(x * 4.5).toFixed(2)}deg) translateY(-2px)`;
        });
        card.addEventListener("mouseleave", () => {
          card.style.transform = "";
        });
      });
    }

    // 10. Password Visibility Toggle
    document.querySelectorAll("[data-toggle-password]").forEach((btn) => {
      btn.addEventListener("click", () => {
        const input = document.getElementById(btn.getAttribute("data-toggle-password"));
        if (!input) return;
        input.type = input.type === "password" ? "text" : "password";
        btn.setAttribute("aria-label", input.type === "password" ? "Show password" : "Hide password");
      });
    });
  });
})();
