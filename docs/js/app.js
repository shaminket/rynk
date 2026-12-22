/**
 * Interacciones nativas de Rynk en la portada:
 * - Astronauta interactivo con expresiones reales de la app
 * - Navegación en cruz (clic o gesto táctil)
 * - Vista ampliada sólida para capturas reales
 */
(function () {
  'use strict';

  // 1. Astronauta interactivo
  const astroTrigger = document.querySelector('[data-astro-trigger]');
  const astroImg = document.querySelector('[data-astro-img]');
  const astroBubble = document.querySelector('[data-astro-bubble]');

  if (astroTrigger && astroImg && astroBubble) {
    const moods = [
      {
        src: './assets/astronauta/normal.png',
        alt: 'Astronauta de Rynk saludando',
        line: 'Toca mi casco. Si hoy no guardas tu foto, aquí te espero.'
      },
      {
        src: './assets/astronauta/celebrando.png',
        alt: 'Astronauta de Rynk celebrando',
        line: '¡Así se hace! Cada día registrado se convierte en planeta.'
      },
      {
        src: './assets/astronauta/juzgando.png',
        alt: 'Astronauta de Rynk mirando con sospecha',
        line: '¿Seguro que no pasó nada hoy? Hasta un café cuenta como historia.'
      },
      {
        src: './assets/astronauta/dormido.png',
        alt: 'Astronauta de Rynk dormido',
        line: 'Modo ahorro de oxígeno activado mientras tomas tu siguiente momento.'
      },
      {
        src: './assets/astronauta/panico.png',
        alt: 'Astronauta de Rynk en pánico',
        line: '¡Alerta de racha! Activa tu Tanque de Oxígeno antes de medianoche.'
      }
    ];

    let moodIndex = 0;

    astroTrigger.addEventListener('click', () => {
      moodIndex = (moodIndex + 1) % moods.length;
      const current = moods[moodIndex];
      astroImg.src = current.src;
      astroImg.alt = current.alt;
      astroBubble.textContent = current.line;
    });
  }

  // 2. Navegación en cruz (si sabes usar la web, sabes usar Rynk)
  const crossButtons = Array.from(document.querySelectorAll('[data-dir]'));
  const crossImg = document.querySelector('[data-cross-img]');
  const crossTitle = document.querySelector('[data-cross-title]');
  const crossDesc = document.querySelector('[data-cross-desc]');
  const crossFrame = document.querySelector('[data-cross-frame]');

  if (crossButtons.length > 0 && crossImg && crossTitle && crossDesc) {
    const directions = {
      center: {
        img: './assets/capturas/inicio.jpg',
        alt: 'Pantalla de inicio de Rynk con astronauta, racha y Tanque de Oxígeno',
        title: 'Inicio',
        desc: 'Tu astronauta con tu cara o emoji en el casco, tu racha viva, planetas-corazón y tu Tanque de Oxígeno.'
      },
      left: {
        img: './assets/capturas/camara-vertical.jpg',
        alt: 'Cámara de Rynk con guía de corazón e insignia Momento en vivo',
        title: 'Izquierda: Cámara',
        desc: 'Guía de corazón, 12 filtros con deslizar vertical, insignia Momento en vivo y disparo con botón de volumen.'
      },
      right: {
        img: './assets/capturas/galeria.jpg',
        alt: 'Galería de corazones de Rynk',
        title: 'Derecha: Galería',
        desc: 'Todos tus momentos en corazones, fotos selladas en Revelado Espacial y viaje en el tiempo al agitar.'
      },
      down: {
        img: './assets/capturas/calendario.jpg',
        alt: 'Calendario vertical de racha de Rynk',
        title: 'Abajo: Calendario',
        desc: 'Tu racha mes a mes en corazones iluminados y fechas especiales marcadas en tu bitácora.'
      },
      up: {
        img: './assets/capturas/rynkear.jpg',
        alt: 'Resumen RynkWeek, RynkMonth y Rynkear con Timelapse',
        title: 'Arriba: Rynkear',
        desc: 'RynkWeek, RynkMonth y Rynkear con tu Clima Espacial dominante, Timelapse y exportación en 6 formatos.'
      }
    };

    let currentDir = 'center';

    function setDirection(dir) {
      const data = directions[dir];
      if (!data) return;
      currentDir = dir;
      crossImg.src = data.img;
      crossImg.alt = data.alt;
      crossTitle.textContent = data.title;
      crossDesc.textContent = data.desc;
      crossButtons.forEach((btn) => {
        const active = btn.getAttribute('data-dir') === dir;
        btn.classList.toggle('is-selected', active);
        btn.setAttribute('aria-pressed', String(active));
      });
    }

    crossButtons.forEach((btn) => {
      btn.addEventListener('click', () => {
        setDirection(btn.getAttribute('data-dir'));
      });
    });

    // Gestos táctiles sobre el visor para replicar la cruz de la app
    if (crossFrame) {
      let startX = 0;
      let startY = 0;

      crossFrame.addEventListener('touchstart', (e) => {
        const touch = e.changedTouches[0];
        startX = touch.clientX;
        startY = touch.clientY;
      }, { passive: true });

      crossFrame.addEventListener('touchend', (e) => {
        const touch = e.changedTouches[0];
        const dx = touch.clientX - startX;
        const dy = touch.clientY - startY;
        const threshold = 36;

        if (Math.abs(dx) > Math.abs(dy) && Math.abs(dx) > threshold) {
          if (dx > 0) {
            setDirection(currentDir === 'right' ? 'center' : 'left');
          } else {
            setDirection(currentDir === 'left' ? 'center' : 'right');
          }
        }
      }, { passive: true });
    }
  }

  // 3. Lightbox sólido al tocar capturas
  const lightbox = document.querySelector('[data-lightbox]');
  const lightboxImg = document.querySelector('[data-lightbox-img]');
  const lightboxClose = document.querySelector('[data-lightbox-close]');
  const zoomables = Array.from(document.querySelectorAll('[data-zoom]'));

  if (lightbox && lightboxImg && lightboxClose && zoomables.length > 0) {
    function openLightbox(src, alt) {
      lightboxImg.src = src;
      lightboxImg.alt = alt || 'Captura de Rynk';
      lightbox.classList.add('is-open');
      lightbox.setAttribute('aria-hidden', 'false');
      lightboxClose.focus();
    }

    function closeLightbox() {
      lightbox.classList.remove('is-open');
      lightbox.setAttribute('aria-hidden', 'true');
    }

    zoomables.forEach((img) => {
      img.addEventListener('click', () => openLightbox(img.src, img.alt));
    });

    lightboxClose.addEventListener('click', closeLightbox);
    lightbox.addEventListener('click', (e) => {
      if (e.target === lightbox) closeLightbox();
    });
    document.addEventListener('keydown', (e) => {
      if (e.key === 'Escape' && lightbox.classList.contains('is-open')) {
        closeLightbox();
      }
    });
  }

  // 4. Regalo interactivo de Próximas actualizaciones (enero – abril 2027)
  const roadmapSection = document.querySelector('[data-roadmap-section]');
  const giftTrigger = document.querySelector('[data-gift-trigger]');

  if (roadmapSection && giftTrigger) {
    const reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
    let userToggled = false;

    function setUnwrapped(open) {
      roadmapSection.classList.toggle('is-unwrapped', open);
      giftTrigger.setAttribute('aria-expanded', String(open));
      if (open) {
        window.dispatchEvent(new Event('resize'));
      }
    }

    if (reducedMotion) {
      setUnwrapped(true);
    } else if ('IntersectionObserver' in window) {
      const observer = new IntersectionObserver(
        (entries) => {
          entries.forEach((entry) => {
            if (entry.isIntersecting && !userToggled) {
              setUnwrapped(true);
              observer.disconnect();
            }
          });
        },
        { threshold: 0.2 }
      );
      observer.observe(roadmapSection);
    } else {
      setUnwrapped(true);
    }

    giftTrigger.addEventListener('click', () => {
      userToggled = true;
      const isOpen = roadmapSection.classList.contains('is-unwrapped');
      setUnwrapped(!isOpen);
    });
  }
})();
