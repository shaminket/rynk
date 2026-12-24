(() => {
  'use strict';

  const PLAY_SHORT_URL = 'https://rynk.shaminket.com/googleplay';
  const reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;

  // --- Eventos GA4 (descarga_google_play) ---
  document.querySelectorAll('[data-ga-location]').forEach((el) => {
    el.addEventListener('click', () => {
      const ubicacion = el.getAttribute('data-ga-location') || 'desconocida';
      if (typeof window.gtag === 'function') {
        window.gtag('event', 'descarga_google_play', {
          ubicacion,
          destination: 'google_play'
        });
      }
    });
  });

  // --- Copiar enlace corto rynk.shaminket.com/googleplay ---
  const copyBtn = document.getElementById('copyShortLink');
  if (copyBtn) {
    const defaultLabel = copyBtn.textContent.trim();
    copyBtn.addEventListener('click', async () => {
      try {
        await navigator.clipboard.writeText(PLAY_SHORT_URL);
        copyBtn.textContent = 'Enlace copiado';
      } catch {
        const temp = document.createElement('input');
        temp.value = PLAY_SHORT_URL;
        document.body.appendChild(temp);
        temp.select();
        document.execCommand('copy');
        document.body.removeChild(temp);
        copyBtn.textContent = 'Enlace copiado';
      }
      setTimeout(() => {
        copyBtn.textContent = defaultLabel;
      }, 2200);
    });
  }

  // --- Memoria persistente en localStorage para el cierre ---
  const greetingEl = document.getElementById('closingGreeting');
  if (greetingEl) {
    try {
      const key = 'rynk_web_visits';
      const visits = parseInt(localStorage.getItem(key) || '0', 10) + 1;
      localStorage.setItem(key, String(visits));
      if (visits === 2) {
        greetingEl.textContent = 'Qué bueno verte por segunda vez por acá.';
      } else if (visits >= 3) {
        greetingEl.textContent = `Visita #${visits}. Rynk te sigue esperando.`;
      }
    } catch {
      // Silencio si localStorage no está disponible
    }
  }

  // --- Recorrido interactivo de la interfaz (Sección 5) ---
  const uiSteps = Array.from(document.querySelectorAll('.ui-step'));
  const phoneScreens = Array.from(document.querySelectorAll('.phone-screen'));

  function setActiveScreen(index) {
    uiSteps.forEach((step, i) => step.classList.toggle('is-active', i === index));
    phoneScreens.forEach((img, i) => img.classList.toggle('is-active', i === index));
  }

  uiSteps.forEach((step, index) => {
    step.addEventListener('click', () => setActiveScreen(index));
    step.addEventListener('keydown', (e) => {
      if (e.key === 'Enter' || e.key === ' ') {
        e.preventDefault();
        setActiveScreen(index);
      }
    });
  });

  if ('IntersectionObserver' in window && uiSteps.length > 0) {
    const uiObserver = new IntersectionObserver(
      (entries) => {
        let bestEntry = null;
        for (const entry of entries) {
          if (entry.isIntersecting) {
            if (!bestEntry || entry.intersectionRatio > bestEntry.intersectionRatio) {
              bestEntry = entry;
            }
          }
        }
        if (bestEntry) {
          const idx = uiSteps.indexOf(bestEntry.target);
          if (idx !== -1) setActiveScreen(idx);
        }
      },
      { rootMargin: '-38% 0px -38% 0px', threshold: [0.1, 0.5, 0.9] }
    );
    uiSteps.forEach((step) => uiObserver.observe(step));
  }

  if (reducedMotion) return;

  // --- Revelar hitos de la línea del tiempo ---
  const timelineItems = Array.from(document.querySelectorAll('.timeline-item'));
  if ('IntersectionObserver' in window && timelineItems.length > 0) {
    const tlObserver = new IntersectionObserver(
      (entries) => {
        for (const entry of entries) {
          if (entry.isIntersecting) {
            entry.target.classList.add('is-visible');
          }
        }
      },
      { rootMargin: '0px 0px -15% 0px', threshold: 0.15 }
    );
    timelineItems.forEach((item) => tlObserver.observe(item));
  } else {
    timelineItems.forEach((item) => item.classList.add('is-visible'));
  }

  // --- Motor de scroll ultracompacto con requestAnimationFrame ---
  const heroAstronaut = document.querySelector('.hero-astronaut-frame');
  const dripDividers = Array.from(document.querySelectorAll('.drip-divider'));
  const timelineEl = document.querySelector('.timeline');
  const timelineProgress = document.querySelector('.timeline-progress');
  const deckSection = document.getElementById('filosofia');
  const deckCards = Array.from(document.querySelectorAll('.deck-card'));
  const deckPips = Array.from(document.querySelectorAll('.deck-pip'));
  const closingSection = document.getElementById('cierre');
  const closingCircle = document.querySelector('.closing-circle');
  const closingContent = document.querySelector('.closing-content');

  const clamp01 = (v) => (v < 0 ? 0 : v > 1 ? 1 : v);

  let ticking = false;

  function updateScroll() {
    ticking = false;
    const vh = window.innerHeight || document.documentElement.clientHeight || 800;
    const scrollY = window.scrollY || window.pageYOffset || 0;

    // 1. Flotación vertical sutil del astronauta en el héroe
    if (heroAstronaut && scrollY < vh * 1.4) {
      const y = Math.min(scrollY * 0.14, 72);
      heroAstronaut.style.transform = `translate3d(0, ${y.toFixed(1)}px, 0)`;
    }

    // 2. Divisores SVG por gravedad (slime vertical escalonado)
    for (const div of dripDividers) {
      const rect = div.getBoundingClientRect();
      if (rect.bottom < -120 || rect.top > vh + 120) continue;
      const p = clamp01((vh - rect.top) / (vh * 0.72));
      const drops = div.querySelectorAll('.drip-drop');
      drops.forEach((drop, i) => {
        const stagger = i * 0.08;
        const local = clamp01((p - stagger) / (1 - stagger * 0.5));
        const scale = 0.25 + local * 0.75;
        drop.style.setProperty('--drip-scale', scale.toFixed(3));
      });
    }

    // 3. Línea del tiempo de la historia (scaleY progresivo)
    if (timelineEl && timelineProgress) {
      const rect = timelineEl.getBoundingClientRect();
      const total = Math.max(rect.height - vh * 0.25, 1);
      const passed = vh * 0.65 - rect.top;
      const p = clamp01(passed / total);
      timelineProgress.style.setProperty('--timeline-p', p.toFixed(3));
    }

    // 4. Mazo pegajoso (sticky scroll) de "Para quién es" y Filosofía
    if (deckSection && deckCards.length > 0) {
      const rect = deckSection.getBoundingClientRect();
      const scrollable = Math.max(rect.height - vh, 1);
      const p = clamp01(-rect.top / scrollable);
      const total = deckCards.length;
      const rawIdx = p * (total - 0.001);
      const activeIdx = Math.min(total - 1, Math.floor(rawIdx));

      deckCards.forEach((card, i) => {
        const diff = i - activeIdx;
        if (diff === 0) {
          card.style.opacity = '1';
          card.style.transform = 'translate3d(0, 0, 0) scale(1)';
          card.style.zIndex = String(total + 2);
          card.style.pointerEvents = 'auto';
        } else if (diff < 0) {
          const depth = Math.min(-diff, 3);
          card.style.opacity = depth === 1 ? '0.2' : '0';
          card.style.transform = `translate3d(0, ${-18 * depth}px, 0) scale(${1 - depth * 0.04})`;
          card.style.zIndex = String(total - depth);
          card.style.pointerEvents = 'none';
        } else {
          const depth = Math.min(diff, 3);
          card.style.opacity = depth === 1 ? '0.55' : '0.18';
          card.style.transform = `translate3d(0, ${18 * depth}px, 0) scale(${1 - depth * 0.035})`;
          card.style.zIndex = String(total - depth);
          card.style.pointerEvents = 'none';
        }
      });

      deckPips.forEach((pip, i) => pip.classList.toggle('is-active', i === activeIdx));
    }

    // 5. Cierre circular blanco sorpresa
    if (closingSection && closingCircle && closingContent) {
      const rect = closingSection.getBoundingClientRect();
      const scrollable = Math.max(rect.height - vh, 1);
      const p = clamp01(-rect.top / scrollable);
      const scale = 0.02 + Math.pow(p, 1.35) * 1.1;
      const textP = clamp01((p - 0.36) / 0.44);
      const textY = (1 - textP) * 28;
      closingCircle.style.setProperty('--circle-scale', scale.toFixed(4));
      closingContent.style.setProperty('--closing-opacity', textP.toFixed(3));
      closingContent.style.setProperty('--closing-y', `${textY.toFixed(1)}px`);
    }
  }

  function requestTick() {
    if (!ticking) {
      ticking = true;
      window.requestAnimationFrame(updateScroll);
    }
  }

  window.addEventListener('scroll', requestTick, { passive: true });
  window.addEventListener('resize', requestTick, { passive: true });
  updateScroll();
})();
