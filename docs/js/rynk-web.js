(() => {
  'use strict';

  const cfg = window.RYNK_CONFIG || {};

  // 1. Contadores vivos automáticos desde fechas base
  function fullYearsSince(isoDate) {
    if (!isoDate) return 0;
    const [y, m, d] = isoDate.split('-').map(Number);
    const now = new Date();
    let years = now.getFullYear() - y;
    const beforeBirthday =
      now.getMonth() + 1 < m || (now.getMonth() + 1 === m && now.getDate() < d);
    if (beforeBirthday) years -= 1;
    return Math.max(0, years);
  }

  const dates = cfg.dates || {};
  const map = {
    diegoAge: fullYearsSince(dates.diegoBirth || '2011-02-12'),
    shamynketYears: fullYearsSince(dates.shamynketFounded || '2021-05-20'),
    aiYears: fullYearsSince(dates.aiStart || '2022-11-30')
  };

  document.querySelectorAll('[data-live-counter]').forEach((el) => {
    const key = el.getAttribute('data-live-counter');
    if (key && Object.prototype.hasOwnProperty.call(map, key)) {
      el.textContent = String(map[key]);
    }
  });

  // 2. Modo Aniversario automático (20 de mayo o ?aniversario=1)
  const annBar = document.getElementById('anniversaryBar');
  if (annBar) {
    const params = new URLSearchParams(window.location.search);
    const preview = params.get('aniversario') === '1';
    const now = new Date();
    const isMay20 = now.getMonth() === 4 && now.getDate() === 20;
    if (isMay20 || preview) {
      annBar.classList.add('is-active');
      const yearsEl = annBar.querySelector('[data-anniversary-years]');
      if (yearsEl) yearsEl.textContent = String(map.shamynketYears);
    }
  }

  // 3. Enlaces dinámicos desde site-config.js + eventos GA4
  const playUrl = cfg.googlePlayUrl || './googleplay';
  document.querySelectorAll('[data-play-link]').forEach((link) => {
    link.setAttribute('href', playUrl);
    link.addEventListener('click', () => {
      const ubicacion = link.getAttribute('data-ga-location') || 'web';
      if (typeof window.gtag === 'function') {
        window.gtag('event', 'descarga_google_play', { ubicacion });
      }
    });
  });

  // 4. Modal de aviso para Huawei AppGallery (Google Sheets + Apps Script)
  const modal = document.getElementById('appGalleryModal');
  const openBtns = document.querySelectorAll('[data-open-appgallery]');
  const closeBtn = document.getElementById('closeAppGalleryModal');
  const form = document.getElementById('appGalleryForm');
  const emailInput = document.getElementById('notifyEmail');
  const consentInput = document.getElementById('notifyConsent');
  const submitBtn = document.getElementById('notifySubmit');
  const feedbackEl = document.getElementById('notifyFeedback');

  let lastTrigger = null;

  function openModal(trigger) {
    if (!modal) return;
    lastTrigger = trigger || null;
    modal.classList.add('is-open');
    modal.setAttribute('aria-hidden', 'false');
    document.body.style.overflow = 'hidden';
    if (emailInput) emailInput.focus();
    if (typeof window.gtag === 'function') {
      window.gtag('event', 'abrir_aviso_appgallery');
    }
  }

  function closeModal() {
    if (!modal) return;
    modal.classList.remove('is-open');
    modal.setAttribute('aria-hidden', 'true');
    document.body.style.overflow = '';
    if (lastTrigger) lastTrigger.focus();
  }

  openBtns.forEach((btn) => {
    btn.addEventListener('click', () => openModal(btn));
  });

  if (closeBtn) closeBtn.addEventListener('click', closeModal);

  if (modal) {
    modal.addEventListener('click', (e) => {
      if (e.target === modal) closeModal();
    });
    document.addEventListener('keydown', (e) => {
      if (e.key === 'Escape' && modal.classList.contains('is-open')) {
        closeModal();
      }
    });
  }

  if (form && emailInput && consentInput && submitBtn && feedbackEl) {
    form.addEventListener('submit', async (e) => {
      e.preventDefault();
      feedbackEl.className = 'form-feedback';
      feedbackEl.textContent = '';

      const email = emailInput.value.trim();
      if (!email || !emailInput.checkValidity()) {
        feedbackEl.className = 'form-feedback is-error';
        feedbackEl.textContent = 'Escribe un correo electrónico válido.';
        emailInput.focus();
        return;
      }

      if (!consentInput.checked) {
        feedbackEl.className = 'form-feedback is-error';
        feedbackEl.textContent =
          'Debes aceptar el Aviso de Privacidad de la Web y los Términos de Uso para continuar.';
        consentInput.focus();
        return;
      }

      const endpoint = cfg.notifyEndpoint;
      const projectKey = cfg.appGalleryKey || 'rynk-appgallery';

      if (!endpoint) {
        feedbackEl.className = 'form-feedback is-error';
        feedbackEl.textContent = 'El servicio de avisos no está configurado todavía.';
        return;
      }

      const originalText = submitBtn.textContent;
      submitBtn.disabled = true;
      submitBtn.textContent = 'Guardando aviso…';

      try {
        const body = new URLSearchParams({
          email,
          project: projectKey,
          proyecto: projectKey,
          source: 'rynk.shaminket.com',
          consent: 'true'
        });

        await fetch(endpoint, {
          method: 'POST',
          mode: 'no-cors',
          headers: { 'Content-Type': 'application/x-www-form-urlencoded;charset=UTF-8' },
          body: body.toString()
        });

        feedbackEl.className = 'form-feedback is-ok';
        feedbackEl.textContent =
          '¡Listo! Guardamos tu correo. Te avisaremos en cuanto Rynk salga en Huawei AppGallery.';
        form.reset();

        if (typeof window.gtag === 'function') {
          window.gtag('event', 'registro_aviso_appgallery', { project: projectKey });
        }
      } catch {
        feedbackEl.className = 'form-feedback is-error';
        feedbackEl.textContent =
          'No pudimos enviar tu solicitud en este momento. Intenta de nuevo en unos segundos.';
      } finally {
        submitBtn.disabled = false;
        submitBtn.textContent = originalText;
      }
    });
  }

  // 5. Astronauta Rynk interactivo en el Hero -> buzón de ideas
  const rynkTrigger = document.getElementById('rynkHeroTrigger');
  const rynkImg = document.getElementById('rynkHeroImg');
  const rynkBubble = document.getElementById('rynkHeroBubble');

  if (rynkTrigger && rynkImg && rynkBubble) {
    let navigating = false;
    rynkTrigger.addEventListener('click', (e) => {
      if (e.metaKey || e.ctrlKey || e.shiftKey || e.altKey || e.button !== 0) {
        return;
      }
      e.preventDefault();
      if (navigating) return;
      navigating = true;

      const targetHref = rynkTrigger.getAttribute('href') || './ideas.html';
      rynkTrigger.classList.add('is-excited');
      rynkImg.src = './assets/astronauta/celebrando.png';
      rynkBubble.textContent = '¡Vámonos al buzón de ideas!';

      if (typeof window.gtag === 'function') {
        window.gtag('event', 'tocar_rynk_ideas', { ubicacion: 'hero' });
      }

      const prefersReduced =
        window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;
      window.setTimeout(() => {
        window.location.href = targetHref;
      }, prefersReduced ? 0 : 420);
    });
  }
})();
