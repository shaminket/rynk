import { initRynkScene } from './scene3d.js';

(() => {
  'use strict';

  const cfg = window.RYNK_CONFIG || {};
  const dynamicCfg = cfg.dynamic3d || {};

  // 1. Contadores vivos y Modo Aniversario del 20 de mayo (?aniversario=1)
  function fullYearsSince(isoDate) {
    if (!isoDate) return 0;
    const [y, m, d] = isoDate.split('-').map(Number);
    const now = new Date();
    let years = now.getFullYear() - y;
    const before =
      now.getMonth() + 1 < m || (now.getMonth() + 1 === m && now.getDate() < d);
    if (before) years -= 1;
    return Math.max(0, years);
  }

  const dates = cfg.dates || {};
  const shamynketYears = fullYearsSince(dates.shamynketFounded || '2021-05-20');

  const annBar = document.getElementById('anniversaryBar');
  if (annBar) {
    const params = new URLSearchParams(window.location.search);
    const preview = params.get('aniversario') === '1';
    const now = new Date();
    const isMay20 = now.getMonth() === 4 && now.getDate() === 20;
    if (isMay20 || preview) {
      annBar.classList.add('is-active');
      const yearsEl = annBar.querySelector('[data-anniversary-years]');
      if (yearsEl) yearsEl.textContent = String(shamynketYears);
    }
  }

  // 2. Enlaces de descarga desde site-config.js (Google Play + bandera AppGallery)
  const playUrl = cfg.googlePlayUrl || './googleplay';
  document.querySelectorAll('[data-play-link]').forEach((link) => {
    link.setAttribute('href', playUrl);
    link.addEventListener('click', () => {
      const ubicacion = link.getAttribute('data-ga-location') || 'web_3d';
      if (typeof window.gtag === 'function') {
        window.gtag('event', 'descarga_google_play', { ubicacion });
      }
    });
  });

  const appGalleryBtn = document.getElementById('appGalleryDownloadBtn');
  if (appGalleryBtn && cfg.appGalleryDisponible === true && cfg.appGalleryUrl) {
    appGalleryBtn.setAttribute('href', cfg.appGalleryUrl);
    appGalleryBtn.classList.remove('is-hidden');
  }

  // 3. Estado local en memoria de cápsulas (desacoplado para futuro backend)
  const capsulesState = Array.isArray(dynamicCfg.mockCapsules)
    ? dynamicCfg.mockCapsules.map((item) => ({ ...item }))
    : [];

  const capsuleCountEl = document.getElementById('capsuleCount');
  function syncCapsuleCount() {
    if (capsuleCountEl) {
      capsuleCountEl.textContent = String(capsulesState.length);
    }
  }
  syncCapsuleCount();

  // 4. Cuenta regresiva visual (solo frontend)
  const unlockTargetMs = Date.parse(dynamicCfg.unlockDateIso || '2026-12-31T23:59:59-06:00');
  const cdDays = document.getElementById('cdDays');
  const cdHours = document.getElementById('cdHours');
  const cdMins = document.getElementById('cdMins');
  const cdSecs = document.getElementById('cdSecs');
  const modalCountdownEl = document.getElementById('capsuleModalTimer');

  function formatCountdownParts() {
    const diff = Math.max(0, unlockTargetMs - Date.now());
    const days = Math.floor(diff / 86400000);
    const hours = Math.floor((diff % 86400000) / 3600000);
    const mins = Math.floor((diff % 3600000) / 60000);
    const secs = Math.floor((diff % 60000) / 1000);
    return {
      days: String(days).padStart(2, '0'),
      hours: String(hours).padStart(2, '0'),
      mins: String(mins).padStart(2, '0'),
      secs: String(secs).padStart(2, '0')
    };
  }

  function updateCountdownUI() {
    const t = formatCountdownParts();
    if (cdDays) cdDays.textContent = t.days;
    if (cdHours) cdHours.textContent = t.hours;
    if (cdMins) cdMins.textContent = t.mins;
    if (cdSecs) cdSecs.textContent = t.secs;
    if (modalCountdownEl && !modalCountdownEl.classList.contains('is-hidden')) {
      modalCountdownEl.textContent = `${t.days}d : ${t.hours}h : ${t.mins}m : ${t.secs}s`;
    }
  }

  updateCountdownUI();
  window.setInterval(updateCountdownUI, 1000);

  // 5. Utilidades de modales y toast
  const toastEl = document.getElementById('toastNotice');
  let toastTimer = null;
  function showToast(text) {
    if (!toastEl) return;
    toastEl.textContent = text;
    toastEl.classList.add('is-visible');
    window.clearTimeout(toastTimer);
    toastTimer = window.setTimeout(() => {
      toastEl.classList.remove('is-visible');
    }, 3200);
  }

  function openModal(modalEl, focusEl) {
    if (!modalEl) return;
    modalEl.classList.add('is-open');
    modalEl.setAttribute('aria-hidden', 'false');
    document.body.style.overflow = 'hidden';
    if (focusEl) focusEl.focus();
  }

  function closeModal(modalEl, onClose) {
    if (!modalEl) return;
    modalEl.classList.remove('is-open');
    modalEl.setAttribute('aria-hidden', 'true');
    document.body.style.overflow = '';
    if (typeof onClose === 'function') onClose();
  }

  // 6. Modal de inspección de cápsula 3D
  const viewModal = document.getElementById('capsuleViewModal');
  const viewCloseBtn = document.getElementById('closeCapsuleViewModal');
  const viewAuthorEl = document.getElementById('capsuleModalAuthor');
  const viewStatusEl = document.getElementById('capsuleModalStatus');
  const viewDotEl = document.getElementById('capsuleModalDot');
  const viewDateEl = document.getElementById('capsuleModalDate');
  const viewMessageEl = document.getElementById('capsuleModalMessage');
  const viewLockedNoteEl = document.getElementById('capsuleModalLockedNote');

  let sceneApi = null;

  function openCapsuleDetail(capsule) {
    if (!viewModal || !capsule) return;
    const isLocked = Boolean(capsule.locked);
    if (viewAuthorEl) viewAuthorEl.textContent = capsule.author || 'Viajero espacial';
    if (viewStatusEl) {
      viewStatusEl.textContent = isLocked ? 'Cápsula sellada' : 'Desbloqueada (Demo)';
    }
    if (viewDotEl) {
      viewDotEl.style.backgroundColor = capsule.color || '#7A3DF2';
    }
    if (viewDateEl) {
      viewDateEl.textContent = capsule.createdLabel || 'Guardada en demo local';
    }

    if (isLocked) {
      if (viewMessageEl) viewMessageEl.classList.add('is-hidden');
      if (viewLockedNoteEl) viewLockedNoteEl.classList.remove('is-hidden');
      if (modalCountdownEl) {
        modalCountdownEl.classList.remove('is-hidden');
        updateCountdownUI();
      }
    } else {
      if (viewMessageEl) {
        viewMessageEl.textContent = capsule.message || '';
        viewMessageEl.classList.remove('is-hidden');
      }
      if (viewLockedNoteEl) viewLockedNoteEl.classList.add('is-hidden');
      if (modalCountdownEl) modalCountdownEl.classList.add('is-hidden');
    }

    openModal(viewModal, viewCloseBtn);

    if (typeof window.gtag === 'function') {
      window.gtag('event', 'abrir_capsula_3d', { estado: isLocked ? 'sellada' : 'demo' });
    }
  }

  if (viewCloseBtn) {
    viewCloseBtn.addEventListener('click', () => {
      closeModal(viewModal, () => sceneApi && sceneApi.clearHighlight());
    });
  }

  if (viewModal) {
    viewModal.addEventListener('click', (e) => {
      if (e.target === viewModal) {
        closeModal(viewModal, () => sceneApi && sceneApi.clearHighlight());
      }
    });
  }

  // 7. Inicializar escena 3D en Three.js + control táctil anti-bloqueo de scroll
  const canvasHost = document.getElementById('rynkCanvasHost');
  const stageCard = document.getElementById('stageCard');
  const stageFallback = document.getElementById('stageFallback');
  const stageToggleBtn = document.getElementById('stageInteractionToggle');
  const stageHint = document.getElementById('stageHint');

  sceneApi = initRynkScene({
    container: canvasHost,
    initialCapsules: capsulesState,
    onSelectCapsule: openCapsuleDetail
  });

  if (!sceneApi && stageFallback) {
    stageFallback.classList.add('is-visible');
    if (stageToggleBtn) stageToggleBtn.classList.add('is-hidden');
    if (stageHint) stageHint.classList.add('is-hidden');
  }

  if (stageToggleBtn && stageCard && sceneApi) {
    let interactive3d = true;
    stageToggleBtn.addEventListener('click', () => {
      interactive3d = !interactive3d;
      stageToggleBtn.setAttribute('aria-pressed', String(interactive3d));
      stageToggleBtn.textContent = interactive3d ? '3D activo' : 'Modo desplazar';
      stageCard.classList.toggle('is-scroll-mode', !interactive3d);
      sceneApi.setInteractive(interactive3d);
      if (stageHint) {
        stageHint.textContent = interactive3d
          ? 'Arrastra para girar · Toca un corazón 3D'
          : 'Desplazamiento libre · Toca «Modo desplazar» para girar el 3D';
      }
    });
  }

  // 8. Modal frontend de demostración: «Dejar un recuerdo»
  const createModal = document.getElementById('createCapsuleModal');
  const openCreateBtn = document.getElementById('openCreateCapsuleBtn');
  const closeCreateBtn = document.getElementById('closeCreateCapsuleModal');
  const createForm = document.getElementById('createCapsuleForm');
  const authorInput = document.getElementById('capsuleAuthorInput');
  const messageInput = document.getElementById('capsuleMessageInput');
  const lockedCheckbox = document.getElementById('capsuleLockedInput');
  const colorButtons = document.querySelectorAll('[data-capsule-color]');
  const createFeedback = document.getElementById('createCapsuleFeedback');

  let selectedColor = '#7A3DF2';

  colorButtons.forEach((btn) => {
    btn.addEventListener('click', () => {
      selectedColor = btn.getAttribute('data-capsule-color') || '#7A3DF2';
      colorButtons.forEach((b) => {
        const active = b === btn;
        b.classList.toggle('is-selected', active);
        b.setAttribute('aria-pressed', String(active));
      });
    });
  });

  if (openCreateBtn) {
    openCreateBtn.addEventListener('click', () => {
      if (createFeedback) createFeedback.classList.add('is-hidden');
      openModal(createModal, authorInput);
    });
  }

  if (closeCreateBtn) {
    closeCreateBtn.addEventListener('click', () => closeModal(createModal));
  }

  if (createModal) {
    createModal.addEventListener('click', (e) => {
      if (e.target === createModal) closeModal(createModal);
    });
  }

  if (createForm && authorInput && messageInput && lockedCheckbox) {
    createForm.addEventListener('submit', (e) => {
      e.preventDefault();
      const author = authorInput.value.trim() || 'Anónimo';
      const message = messageInput.value.trim();

      if (!message) {
        if (createFeedback) {
          createFeedback.textContent = 'Escribe un mensaje breve antes de lanzar tu cápsula.';
          createFeedback.classList.remove('is-hidden');
        }
        messageInput.focus();
        return;
      }

      const newCapsule = {
        id: `demo-${Date.now()}`,
        author,
        message,
        color: selectedColor,
        locked: lockedCheckbox.checked,
        createdLabel: 'Agregada ahora (demo local)'
      };

      capsulesState.push(newCapsule);
      syncCapsuleCount();

      if (sceneApi) {
        sceneApi.addCapsule(newCapsule);
      }

      createForm.reset();
      selectedColor = '#7A3DF2';
      colorButtons.forEach((b) => {
        const isDefault = b.getAttribute('data-capsule-color') === '#7A3DF2';
        b.classList.toggle('is-selected', isDefault);
        b.setAttribute('aria-pressed', String(isDefault));
      });

      closeModal(createModal);
      showToast('¡Tu corazón 3D ya orbita en la escena! (Vista demo local)');

      if (typeof window.gtag === 'function') {
        window.gtag('event', 'crear_capsula_demo_3d', {
          color: newCapsule.color,
          sellada: newCapsule.locked
        });
      }
    });
  }

  // Cerrar cualquier modal con Escape
  document.addEventListener('keydown', (e) => {
    if (e.key !== 'Escape') return;
    if (viewModal && viewModal.classList.contains('is-open')) {
      closeModal(viewModal, () => sceneApi && sceneApi.clearHighlight());
    } else if (createModal && createModal.classList.contains('is-open')) {
      closeModal(createModal);
    }
  });
})();
