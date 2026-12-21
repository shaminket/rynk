/**
 * Motor de scroll vertical de Rynk
 * Controla: divisores por gravedad, mazo pegajoso, línea del tiempo
 * y cierre blanco circular sorpresa. Respeta prefers-reduced-motion.
 */
(function () {
  'use strict';

  const reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  const clamp = (value, min, max) => Math.min(max, Math.max(min, value));

  const dividers = Array.from(document.querySelectorAll('.gravity-divider'));
  const deckTrack = document.querySelector('[data-deck-track]');
  const deckCards = deckTrack ? Array.from(deckTrack.querySelectorAll('.deck-card')) : [];
  const deckFill = deckTrack ? deckTrack.querySelector('.deck-progress-fill') : null;
  const timelines = Array.from(document.querySelectorAll('[data-timeline]'));
  const closingTrack = document.querySelector('[data-closing-track]');
  const closingCircle = closingTrack ? closingTrack.querySelector('.closing-circle') : null;
  const closingContent = closingTrack ? closingTrack.querySelector('.closing-content') : null;

  // Memoria persistente de visitas para el cierre blanco circular
  const closingPhraseEl = document.querySelector('[data-closing-phrase]');
  if (closingPhraseEl) {
    const key = 'rynk_web_visits';
    let visits = 1;
    try {
      visits = (parseInt(localStorage.getItem(key) || '0', 10) || 0) + 1;
      localStorage.setItem(key, String(visits));
    } catch (_) {
      visits = 1;
    }

    const phrases = [
      'Un corazón al día basta para no olvidar cómo se sintió este año.',
      'Volviste. El astronauta ya tiene listo tu casco para el primer recuerdo.',
      'Tercera visita por aquí: ya casi cuenta como racha oficial en Rynk.',
      'Tu yo del futuro sigue esperando esas fotos que hoy crees cotidianas.'
    ];
    const index = Math.min(visits - 1, phrases.length - 1);
    closingPhraseEl.textContent = phrases[index];
  }

  if (reducedMotion) {
    return;
  }

  let ticking = false;

  function updateDividers(vh) {
    for (const divider of dividers) {
      const rect = divider.getBoundingClientRect();
      const progress = clamp((vh - rect.top) / (vh + rect.height), 0, 1);
      const scale = 0.68 + progress * 0.44;
      divider.style.setProperty('--drip-scale', scale.toFixed(3));

      const drops = divider.querySelectorAll('.gravity-divider__drop');
      drops.forEach((drop, idx) => {
        const stagger = clamp(progress * 1.25 - idx * 0.08, 0, 1);
        const stretch = 0.85 + stagger * 0.35;
        drop.style.setProperty('--drop-stretch', stretch.toFixed(3));
      });
    }
  }

  function updateDeck(vh) {
    if (!deckTrack || deckCards.length === 0) return;
    const rect = deckTrack.getBoundingClientRect();
    const scrollable = Math.max(1, deckTrack.offsetHeight - vh);
    const progress = clamp(-rect.top / scrollable, 0, 1);

    if (deckFill) {
      const barScale = clamp((1 / deckCards.length) + progress * (1 - 1 / deckCards.length), 0, 1);
      deckFill.style.setProperty('--deck-progress', barScale.toFixed(3));
    }

    const activeIndex = Math.min(
      deckCards.length - 1,
      Math.floor(progress * deckCards.length)
    );

    deckCards.forEach((card, index) => {
      card.classList.toggle('is-active', index === activeIndex);
      card.classList.toggle('is-past', index < activeIndex);
      card.classList.toggle('is-next', index === activeIndex + 1);
    });
  }

  function updateTimelines(vh) {
    for (const timeline of timelines) {
      const rect = timeline.getBoundingClientRect();
      const startOffset = vh * 0.72;
      const progress = clamp((startOffset - rect.top) / Math.max(1, rect.height), 0, 1);
      timeline.style.setProperty('--timeline-progress', progress.toFixed(3));

      const items = timeline.querySelectorAll('.timeline__item');
      items.forEach((item) => {
        const itemRect = item.getBoundingClientRect();
        item.classList.toggle('is-reached', itemRect.top <= vh * 0.78);
      });
    }
  }

  function updateClosing(vh) {
    if (!closingTrack || !closingCircle || !closingContent) return;
    const rect = closingTrack.getBoundingClientRect();
    const scrollable = Math.max(1, closingTrack.offsetHeight - vh);
    const progress = clamp(-rect.top / scrollable, 0, 1);

    const radius = progress * 115;
    const contentOpacity = clamp((progress - 0.42) / 0.36, 0, 1);
    const contentShift = (1 - contentOpacity) * 24;

    closingCircle.style.setProperty('--circle-radius', `${radius.toFixed(2)}%`);
    closingContent.style.setProperty('--closing-opacity', contentOpacity.toFixed(3));
    closingContent.style.setProperty('--closing-shift', `${contentShift.toFixed(1)}px`);
  }

  function onFrame() {
    const vh = window.innerHeight || 800;
    updateDividers(vh);
    updateDeck(vh);
    updateTimelines(vh);
    updateClosing(vh);
    ticking = false;
  }

  function requestUpdate() {
    if (!ticking) {
      ticking = true;
      window.requestAnimationFrame(onFrame);
    }
  }

  window.addEventListener('scroll', requestUpdate, { passive: true });
  window.addEventListener('resize', requestUpdate, { passive: true });
  requestUpdate();
})();
