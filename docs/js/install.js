/**
 * Hidratación dinámica de instalar.html desde version.json y RYNK_CONFIG
 */
(function () {
  'use strict';

  const cfg = window.RYNK_CONFIG || {};
  const versionBadge = document.querySelector('[data-version-badge]');
  const versionNotes = document.querySelector('[data-version-notes]');
  const apkBtn = document.querySelector('[data-apk-download]');

  if (apkBtn && cfg.apkDownloadUrl) {
    apkBtn.href = cfg.apkDownloadUrl;
  }

  document.querySelectorAll('[data-apk-download], a[href$=".apk"]').forEach((link) => {
    link.addEventListener('click', () => {
      if (typeof gtag === 'function') {
        gtag('event', 'descarga_apk', {
          event_category: 'descargas',
          event_label: 'rynk_v1.0',
          page_location: window.location.pathname
        });
      }
    });
  });

  function applyVersion(data) {
    if (!data) return;
    if (versionBadge && data.latest_version) {
      versionBadge.textContent = `Versión ${data.latest_version}`;
    }
    if (versionNotes && data.notes) {
      versionNotes.textContent = data.notes;
    }
  }

  applyVersion(cfg.fallbackVersion);

  if (cfg.versionEndpoint && window.fetch) {
    fetch(cfg.versionEndpoint, { cache: 'no-store' })
      .then((res) => (res.ok ? res.json() : null))
      .then((data) => {
        if (data) applyVersion(data);
      })
      .catch(() => {
        // Conserva fallbackVersion si se abre como archivo local
      });
  }
})();
