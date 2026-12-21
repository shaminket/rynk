/**
 * Memoria persistente en 404.html con humor del astronauta de Rynk
 */
(function () {
  'use strict';

  const img = document.querySelector('[data-lost-img]');
  const msg = document.querySelector('[data-lost-msg]');
  if (!img || !msg) return;

  const key = 'rynk_404_visits';
  let count = 1;
  try {
    count = (parseInt(localStorage.getItem(key) || '0', 10) || 0) + 1;
    localStorage.setItem(key, String(count));
  } catch (_) {
    count = 1;
  }

  if (count === 1) {
    img.src = './assets/astronauta/panico.png';
    msg.textContent = 'Te saliste de la órbita de Rynk. Esta ruta no existe en ningún planeta.';
  } else if (count === 2) {
    img.src = './assets/astronauta/juzgando.png';
    msg.textContent = 'Otra vez por aquí. El astronauta ya sospecha que buscas secretos.';
  } else {
    img.src = './assets/astronauta/dormido.png';
    msg.textContent = `Visita #${count} al vacío espacial. Cuando quieras volver, el enlace sigue abajo.`;
  }
})();
