/* ==========================================================================
   Chart.js Analytics Helpers (Light/Dark Theme Aware)
   ========================================================================== */

(function () {
  "use strict";

  function chartColors() {
    const isDark = document.documentElement.getAttribute("data-theme") === "dark";
    return {
      text: isDark ? "#cbd5e1" : "#475569",
      grid: isDark ? "rgba(148, 163, 184, 0.12)" : "rgba(15, 23, 42, 0.06)",
    };
  }

  window.renderWeeklyTripsChart = function (canvasId, chartData) {
    const ctx = document.getElementById(canvasId);
    if (!ctx || !window.Chart || !chartData) return null;
    const c = chartColors();
    return new Chart(ctx, {
      type: "bar",
      data: {
        labels: chartData.labels || [],
        datasets: [
          {
            label: "On-Time Trips",
            data: chartData.on_time || [],
            backgroundColor: "rgba(37, 99, 235, 0.85)",
            borderRadius: 8,
            barPercentage: 0.6,
          },
          {
            label: "Delayed Trips",
            data: chartData.delayed || [],
            backgroundColor: "rgba(245, 158, 11, 0.85)",
            borderRadius: 8,
            barPercentage: 0.6,
          },
        ],
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        animation: { duration: 750, easing: "easeOutQuart" },
        plugins: {
          legend: { labels: { color: c.text, usePointStyle: true } },
        },
        scales: {
          x: { ticks: { color: c.text }, grid: { display: false } },
          y: { beginAtZero: true, ticks: { color: c.text, precision: 0 }, grid: { color: c.grid } },
        },
      },
    });
  };

  window.renderRoutePerformanceChart = function (canvasId, routeStats) {
    const ctx = document.getElementById(canvasId);
    if (!ctx || !window.Chart || !routeStats) return null;
    const c = chartColors();
    return new Chart(ctx, {
      type: "line",
      data: {
        labels: routeStats.map((r) => r.route_name),
        datasets: [
          {
            label: "Scheduled (min)",
            data: routeStats.map((r) => r.scheduled_min ?? r.scheduled),
            borderColor: "#38BDF8",
            backgroundColor: "rgba(56, 189, 248, 0.14)",
            tension: 0.35,
            fill: true,
          },
          {
            label: "Actual Avg (min)",
            data: routeStats.map((r) => r.avg_actual_min ?? r.avg_duration),
            borderColor: "#2563EB",
            backgroundColor: "rgba(37, 99, 235, 0.14)",
            tension: 0.35,
            fill: true,
          },
        ],
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: { legend: { labels: { color: c.text } } },
        scales: {
          x: { ticks: { color: c.text }, grid: { display: false } },
          y: { beginAtZero: true, ticks: { color: c.text }, grid: { color: c.grid } },
        },
      },
    });
  };

  window.renderBusOccupancyChart = function (canvasId, occData) {
    const ctx = document.getElementById(canvasId);
    if (!ctx || !window.Chart || !occData) return null;
    const c = chartColors();
    return new Chart(ctx, {
      type: "bar",
      data: {
        labels: occData.labels || [],
        datasets: [
          {
            label: "Currently Boarded",
            data: occData.boarded || [],
            backgroundColor: "rgba(16, 185, 129, 0.85)",
            borderRadius: 6,
          },
          {
            label: "Assigned Students",
            data: occData.assigned || [],
            backgroundColor: "rgba(56, 189, 248, 0.72)",
            borderRadius: 6,
          },
          {
            label: "Seat Capacity",
            data: occData.capacity || [],
            backgroundColor: "rgba(148, 163, 184, 0.25)",
            borderRadius: 6,
          },
        ],
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: { legend: { labels: { color: c.text, usePointStyle: true } } },
        scales: {
          x: { ticks: { color: c.text }, grid: { display: false } },
          y: { beginAtZero: true, ticks: { color: c.text, precision: 0 }, grid: { color: c.grid } },
        },
      },
    });
  };
})();
