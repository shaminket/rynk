import { initializeApp } from 'https://www.gstatic.com/firebasejs/13.5.1/firebase-app.js';
import {
  getFirestore,
  doc,
  getDoc,
  setDoc,
  updateDoc,
  arrayUnion,
  increment,
  collection,
  query,
  where,
  getDocs
} from 'https://www.gstatic.com/firebasejs/13.5.1/firebase-firestore.js';

const firebaseConfig = {
  apiKey: "AIzaSyB_dbqW6mVbhw8Mms5B4pDZQFnmZFgw3q8",
  authDomain: "rynk-d8eb0.firebaseapp.com",
  projectId: "rynk-d8eb0",
  storageBucket: "rynk-d8eb0.firebasestorage.app",
  messagingSenderId: "511009809995",
  appId: "1:511009809995:web:4f1f4c1918fbba28648fce"
};

const app = initializeApp(firebaseConfig);
const db = getFirestore(app);

// 6 colores oficiales sólidos permitidos (cero rojo/verde/naranja/amarillo/rosa)
const ALLOWED_COLORS = [
  { hex: '#7A3DF2', name: 'Morado vibrante' },
  { hex: '#2457E5', name: 'Azul vibrante' },
  { hex: '#1F0D40', name: 'Morado profundo' },
  { hex: '#0F1B42', name: 'Azul profundo' },
  { hex: '#261052', name: 'Morado efímero' },
  { hex: '#D8DFEC', name: 'Plata sólida' }
];

const TOPPERS = ['Estrella', 'Luna', 'Cometa', 'Corona', 'Mini Rynk'];
const CHARM_STYLES = ['Corazones sólidos', 'Cartas selladas', 'Cristales'];

const state = {
  paletteId: null,
  paletteData: null,
  isOwner: false,
  ownerCode: null,
  selectedColor: ALLOWED_COLORS[0].hex,
  selectedTopper: TOPPERS[0],
  selectedStyle: CHARM_STYLES[0],
  msgColor: ALLOWED_COLORS[1].hex,
  activeMessage: null
};

const $ = (sel) => document.querySelector(sel);
const $$ = (sel) => Array.from(document.querySelectorAll(sel));

function getPublicPaletteUrl(id) {
  const cleanPath = window.location.pathname.replace(/\.html$/i, '') || '/paleta';
  const base = window.location.origin && window.location.origin !== 'null'
    ? `${window.location.origin}${cleanPath}`
    : 'https://rynk.shaminket.com/paleta';
  return `${base}?id=${encodeURIComponent(id)}`;
}

// Utilidades de almacenamiento local (solo vista/acceso local)
function saveOwnerLocal(id, code, prefs) {
  try {
    const store = JSON.parse(localStorage.getItem('rynk_paletas_owner') || '{}');
    store[id] = { code, prefs: prefs || store[id]?.prefs || {} };
    localStorage.setItem('rynk_paletas_owner', JSON.stringify(store));
  } catch (_) {}
}

function getOwnerLocal(id) {
  try {
    const store = JSON.parse(localStorage.getItem('rynk_paletas_owner') || '{}');
    return store[id] || null;
  } catch (_) {
    return null;
  }
}

function randomChars(len) {
  const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  let out = '';
  const bytes = new Uint8Array(len);
  crypto.getRandomValues(bytes);
  for (let i = 0; i < len; i++) {
    out += alphabet[bytes[i] % alphabet.length];
  }
  return out;
}

function generatePaletteId() {
  return randomChars(6);
}

function generateSecretCode() {
  return `${randomChars(4)}-${randomChars(4)}`;
}

function showToast(msg) {
  const el = $('[data-toast]');
  if (!el) return;
  el.textContent = msg;
  el.classList.add('is-visible');
  clearTimeout(showToast._t);
  showToast._t = setTimeout(() => el.classList.remove('is-visible'), 2600);
}

// Ventana de desbloqueo: 14 y 15 de febrero (hora local)
function isUnlockWindow(now = new Date()) {
  const m = now.getMonth(); // 1 = febrero
  const d = now.getDate();
  return m === 1 && (d === 14 || d === 15);
}

// SVG de Paleta de Corazón geométrica + detalle superior (colores sólidos)
function renderLollipopSVG(colorHex, topper = 'Estrella') {
  const stroke = colorHex === '#D8DFEC' ? '#09090E' : '#FFFFFF';
  let topperSvg = '';
  if (topper === 'Estrella') {
    topperSvg = `<polygon points="100,8 106,22 121,23 110,33 113,47 100,39 87,47 90,33 79,23 94,22" fill="#FFFFFF" stroke="#09090E" stroke-width="2.5"/>`;
  } else if (topper === 'Luna') {
    topperSvg = `<path d="M108,12 A18,18 0 1,0 116,42 A14,14 0 1,1 108,12 Z" fill="#FFFFFF" stroke="#09090E" stroke-width="2.5"/>`;
  } else if (topper === 'Cometa') {
    topperSvg = `<polygon points="116,12 104,30 114,32 94,48 98,32 88,30" fill="#2457E5" stroke="#FFFFFF" stroke-width="2.5"/>`;
  } else if (topper === 'Corona') {
    topperSvg = `<polygon points="78,42 82,18 94,30 100,14 106,30 118,18 122,42" fill="#D8DFEC" stroke="#09090E" stroke-width="2.5"/>`;
  } else {
    topperSvg = `<circle cx="100" cy="28" r="15" fill="#09090E" stroke="#FFFFFF" stroke-width="2.5"/><rect x="90" y="21" width="20" height="12" rx="6" fill="#7A3DF2" stroke="#FFFFFF" stroke-width="2"/>`;
  }

  return `
    <svg class="lollipop-svg" viewBox="0 0 200 240" aria-hidden="true">
      <ellipse cx="100" cy="218" rx="68" ry="12" fill="#09090E" stroke="#FFFFFF" stroke-width="2.5"/>
      <ellipse cx="100" cy="218" rx="42" ry="6" fill="#2457E5"/>
      <rect x="93" y="142" width="14" height="74" rx="7" fill="#FFFFFF" stroke="#09090E" stroke-width="2.5"/>
      <path d="M100 154 L42 100 C24 82 28 50 54 44 C73 40 90 50 100 66 C110 50 127 40 146 44 C172 50 176 82 158 100 Z"
        fill="${colorHex}" stroke="${stroke}" stroke-width="4" stroke-linejoin="round"/>
      <path d="M58 64 C50 70 48 80 54 88" fill="none" stroke="${stroke}" stroke-width="3.5" stroke-linecap="round"/>
      ${topperSvg}
    </svg>
  `;
}

// SVG del ícono de cada mensaje según estilo elegido
function renderCharmSVG(colorHex, styleName) {
  const stroke = colorHex === '#D8DFEC' ? '#09090E' : '#FFFFFF';
  if (styleName === 'Cartas selladas') {
    return `<svg width="32" height="32" viewBox="0 0 32 32" aria-hidden="true"><rect x="3" y="7" width="26" height="18" rx="4" fill="${colorHex}" stroke="${stroke}" stroke-width="2"/><path d="M4 9 L16 18 L28 9" fill="none" stroke="${stroke}" stroke-width="2"/></svg>`;
  }
  if (styleName === 'Cristales') {
    return `<svg width="32" height="32" viewBox="0 0 32 32" aria-hidden="true"><polygon points="16,3 27,13 16,29 5,13" fill="${colorHex}" stroke="${stroke}" stroke-width="2" stroke-linejoin="round"/><line x1="5" y1="13" x2="27" y2="13" stroke="${stroke}" stroke-width="1.8"/></svg>`;
  }
  return `<svg width="32" height="32" viewBox="0 0 32 32" aria-hidden="true"><path d="M16 28s-10-6.4-12.6-12.2C1.4 11.2 4.2 6.6 8.8 6.6c2.7 0 5 1.5 7.2 4 2.2-2.5 4.5-4 7.2-4 4.6 0 7.4 4.6 5.4 9.2C26 21.6 16 28 16 28z" fill="${colorHex}" stroke="${stroke}" stroke-width="2"/></svg>`;
}

function showView(name) {
  $$('[data-view]').forEach((el) => {
    el.hidden = el.getAttribute('data-view') !== name;
  });
}

function openModal(sel) {
  const m = $(sel);
  if (!m) return;
  m.classList.add('is-open');
  m.setAttribute('aria-hidden', 'false');
}

function closeModal(sel) {
  const m = $(sel);
  if (!m) return;
  m.classList.remove('is-open');
  m.setAttribute('aria-hidden', 'true');
}

function mountSwatches(container, currentHex, onSelect) {
  if (!container) return;
  container.innerHTML = '';
  ALLOWED_COLORS.forEach((c) => {
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = 'swatch-btn' + (c.hex === currentHex ? ' is-selected' : '');
    btn.style.backgroundColor = c.hex;
    btn.setAttribute('aria-label', c.name);
    btn.setAttribute('aria-checked', String(c.hex === currentHex));
    btn.addEventListener('click', () => {
      container.querySelectorAll('.swatch-btn').forEach((b) => {
        b.classList.remove('is-selected');
        b.setAttribute('aria-checked', 'false');
      });
      btn.classList.add('is-selected');
      btn.setAttribute('aria-checked', 'true');
      onSelect(c.hex);
    });
    container.appendChild(btn);
  });
}

function mountChips(container, items, current, onSelect) {
  if (!container) return;
  container.innerHTML = '';
  items.forEach((label) => {
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = 'chip-btn' + (label === current ? ' is-selected' : '');
    btn.textContent = label;
    btn.setAttribute('aria-checked', String(label === current));
    btn.addEventListener('click', () => {
      container.querySelectorAll('.chip-btn').forEach((b) => {
        b.classList.remove('is-selected');
        b.setAttribute('aria-checked', 'false');
      });
      btn.classList.add('is-selected');
      btn.setAttribute('aria-checked', 'true');
      onSelect(label);
    });
    container.appendChild(btn);
  });
}

function updateBuilderPreview() {
  const box = $('[data-builder-lollipop]');
  const nameEl = $('[data-builder-preview-name]');
  const metaEl = $('[data-builder-preview-meta]');
  const rawName = ($('#owner-name')?.value || '').trim();
  if (box) box.innerHTML = renderLollipopSVG(state.selectedColor, state.selectedTopper);
  if (nameEl) nameEl.textContent = rawName ? `La paleta de ${rawName}` : 'La paleta de tu nombre';
  if (metaEl) metaEl.textContent = `${state.selectedTopper} · ${state.selectedStyle}`;
}

// Genera y descarga PNG del Código de Acceso con Canvas
function downloadCodeCardPNG(ownerName, code, publicUrl) {
  const canvas = document.createElement('canvas');
  canvas.width = 1080;
  canvas.height = 1080;
  const ctx = canvas.getContext('2d');

  ctx.fillStyle = '#09090E';
  ctx.fillRect(0, 0, 1080, 1080);

  ctx.fillStyle = '#FFFFFF';
  ctx.fillRect(92, 92, 916, 916);
  ctx.fillStyle = '#1F0D40';
  ctx.fillRect(80, 80, 916, 916);
  ctx.strokeStyle = '#FFFFFF';
  ctx.lineWidth = 6;
  ctx.strokeRect(80, 80, 916, 916);

  ctx.fillStyle = '#D8DFEC';
  ctx.font = '700 34px "Space Grotesk", sans-serif';
  ctx.textAlign = 'center';
  ctx.fillText('RYNK · PALETA DE CORAZÓN', 540, 190);

  ctx.fillStyle = '#FFFFFF';
  ctx.font = '700 54px "Space Grotesk", sans-serif';
  ctx.fillText(`La paleta de ${ownerName}`.slice(0, 32), 540, 290);

  ctx.fillStyle = '#09090E';
  ctx.fillRect(190, 380, 700, 190);
  ctx.strokeStyle = '#FFFFFF';
  ctx.lineWidth = 5;
  ctx.strokeRect(190, 380, 700, 190);

  ctx.fillStyle = '#D8DFEC';
  ctx.font = '700 26px "Plus Jakarta Sans", sans-serif';
  ctx.fillText('CÓDIGO SECRETO DE ACCESO', 540, 440);

  ctx.fillStyle = '#FFFFFF';
  ctx.font = '700 76px "Space Grotesk", sans-serif';
  ctx.fillText(code, 540, 530);

  ctx.fillStyle = '#D8DFEC';
  ctx.font = '600 28px "Plus Jakarta Sans", sans-serif';
  ctx.fillText('No lo compartas. Úsalo el 14 de febrero', 540, 665);
  ctx.fillText('para abrir tus mensajes o guardarlos en Rynk.', 540, 710);

  ctx.fillStyle = '#7A3DF2';
  ctx.fillRect(170, 780, 740, 84);
  ctx.strokeStyle = '#FFFFFF';
  ctx.lineWidth = 4;
  ctx.strokeRect(170, 780, 740, 84);

  ctx.fillStyle = '#FFFFFF';
  ctx.font = '700 26px "Space Grotesk", sans-serif';
  ctx.fillText(publicUrl, 540, 832);

  ctx.fillStyle = '#D8DFEC';
  ctx.font = '700 24px "Space Grotesk", sans-serif';
  ctx.fillText('rynk.shaminket.com · ShaMynKet', 540, 940);

  const link = document.createElement('a');
  link.download = `rynk-codigo-${code}.png`;
  link.href = canvas.toDataURL('image/png');
  link.click();
}

// Genera y descarga tarjeta 9:16 (1080x1920) para Historias con fuente adaptable
function downloadStoryCardPNG(ownerName, msgObj, paletteColor) {
  const canvas = document.createElement('canvas');
  canvas.width = 1080;
  canvas.height = 1920;
  const ctx = canvas.getContext('2d');

  ctx.fillStyle = '#09090E';
  ctx.fillRect(0, 0, 1080, 1920);

  const stars = [
    [120, 180, 4, '#D8DFEC'], [940, 260, 5, '#7A3DF2'], [220, 420, 3, '#2457E5'],
    [880, 1520, 4, '#FFFFFF'], [150, 1680, 5, '#7A3DF2'], [920, 1740, 4, '#2457E5']
  ];
  stars.forEach(([x, y, r, c]) => {
    ctx.fillStyle = c;
    ctx.beginPath();
    ctx.arc(x, y, r, 0, Math.PI * 2);
    ctx.fill();
  });

  const badgeText = `De la paleta de ${ownerName}`.slice(0, 34);
  ctx.fillStyle = '#7A3DF2';
  ctx.fillRect(180, 190, 720, 84);
  ctx.strokeStyle = '#FFFFFF';
  ctx.lineWidth = 5;
  ctx.strokeRect(180, 190, 720, 84);
  ctx.fillStyle = '#FFFFFF';
  ctx.font = '700 34px "Space Grotesk", sans-serif';
  ctx.textAlign = 'center';
  ctx.fillText(badgeText, 540, 244);

  const cardX = 96;
  const cardY = 360;
  const cardW = 888;
  const cardH = 1140;
  ctx.fillStyle = '#FFFFFF';
  ctx.fillRect(cardX + 16, cardY + 16, cardW, cardH);
  ctx.fillStyle = '#1F0D40';
  ctx.fillRect(cardX, cardY, cardW, cardH);
  ctx.strokeStyle = '#FFFFFF';
  ctx.lineWidth = 6;
  ctx.strokeRect(cardX, cardY, cardW, cardH);

  const heartFill = ALLOWED_COLORS.some((c) => c.hex === msgObj.color) ? msgObj.color : paletteColor;
  ctx.save();
  ctx.translate(540, 470);
  ctx.beginPath();
  ctx.moveTo(0, 50);
  ctx.lineTo(-46, 6);
  ctx.bezierCurveTo(-64, -14, -56, -44, -32, -48);
  ctx.bezierCurveTo(-16, -50, -4, -38, 0, -26);
  ctx.bezierCurveTo(4, -38, 16, -50, 32, -48);
  ctx.bezierCurveTo(56, -44, 64, -14, 46, 6);
  ctx.closePath();
  ctx.fillStyle = heartFill;
  ctx.fill();
  ctx.lineWidth = 5;
  ctx.strokeStyle = heartFill === '#D8DFEC' ? '#09090E' : '#FFFFFF';
  ctx.stroke();
  ctx.restore();

  const text = (msgObj.texto || '').trim();
  let fontSize = 54;
  if (text.length > 260) fontSize = 36;
  else if (text.length > 160) fontSize = 42;
  else if (text.length > 90) fontSize = 48;

  ctx.fillStyle = '#FFFFFF';
  ctx.font = `600 ${fontSize}px "Plus Jakarta Sans", sans-serif`;
  ctx.textAlign = 'center';

  const maxWidth = 760;
  const lineHeight = Math.round(fontSize * 1.38);
  const words = text.split(/\s+/);
  const lines = [];
  let line = '';

  for (const w of words) {
    const test = line ? `${line} ${w}` : w;
    if (ctx.measureText(test).width > maxWidth && line) {
      lines.push(line);
      line = w;
    } else {
      line = test;
    }
  }
  if (line) lines.push(line);

  const totalHeight = lines.length * lineHeight;
  let startY = 920 - totalHeight / 2 + fontSize / 2;
  if (startY < 610) startY = 610;

  lines.slice(0, 14).forEach((ln, i) => {
    ctx.fillText(ln, 540, startY + i * lineHeight);
  });

  ctx.fillStyle = '#D8DFEC';
  ctx.font = '700 42px "Space Grotesk", sans-serif';
  ctx.fillText(`— ${msgObj.de || 'Alguien especial'}`, 540, 1420);

  ctx.fillStyle = '#D8DFEC';
  ctx.font = '700 32px "Space Grotesk", sans-serif';
  ctx.fillText('rynk.shaminket.com', 540, 1740);
  ctx.fillStyle = '#7A3DF2';
  ctx.font = '700 24px "Plus Jakarta Sans", sans-serif';
  ctx.fillText('RYNK APP · SHAMYNKET', 540, 1790);

  const link = document.createElement('a');
  link.download = `rynk-paleta-${(msgObj.de || 'mensaje').toLowerCase().replace(/[^a-z0-9]+/g, '-')}.png`;
  link.href = canvas.toDataURL('image/png');
  link.click();
}

function populateCodeModal(id, code) {
  const publicUrl = getPublicPaletteUrl(id);
  $('[data-modal-secret-code]').textContent = code;
  $('[data-modal-public-link]').textContent = publicUrl;
  openModal('[data-code-modal]');
}

function startFeb15Countdown() {
  const el = $('[data-feb15-countdown]');
  if (!el) return;

  function tick() {
    const now = new Date();
    const target = new Date(now.getFullYear(), 1, 15, 23, 59, 59);
    const diff = target - now;
    if (diff <= 0) {
      el.textContent = 'Últimas horas antes de la limpieza del servidor.';
      return;
    }
    const hrs = Math.floor(diff / 3600000);
    const mins = Math.floor((diff % 3600000) / 60000);
    const secs = Math.floor((diff % 60000) / 1000);
    el.textContent = `${hrs}h ${mins}m ${secs}s para el 15 de febrero`;
  }

  tick();
  clearInterval(startFeb15Countdown._iv);
  startFeb15Countdown._iv = setInterval(tick, 1000);
}

function renderPaletteView() {
  const data = state.paletteData;
  if (!data) return;

  const ownerInfo = getOwnerLocal(state.paletteId);
  const prefs = ownerInfo?.prefs || {};
  const topper = prefs.topper || 'Estrella';
  const styleName = prefs.style || 'Corazones sólidos';
  const unlocked = state.isOwner && isUnlockWindow();

  $('[data-palette-title]').textContent = `La paleta de ${data.nombre_dueno}`;
  const messages = Array.isArray(data.mensajes) ? data.mensajes : [];
  const total = typeof data.total_mensajes === 'number' ? data.total_mensajes : messages.length;

  $('[data-palette-count]').textContent = unlocked
    ? `${total} ${total === 1 ? 'mensaje desbloqueado' : 'mensajes desbloqueados'}`
    : `${total} ${total === 1 ? 'mensaje esperando' : 'mensajes esperando'} al 14 de febrero`;

  $('[data-palette-lollipop]').innerHTML = renderLollipopSVG(
    data.color_paleta || ALLOWED_COLORS[0].hex,
    topper
  );

  const grid = $('[data-charms-grid]');
  grid.innerHTML = '';

  messages.forEach((msg) => {
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = 'charm-btn' + (unlocked ? ' is-unlocked' : '');
    const color = ALLOWED_COLORS.some((c) => c.hex === msg.color) ? msg.color : '#7A3DF2';
    btn.innerHTML = `${renderCharmSVG(color, styleName)}<span class="charm-btn__name">${unlocked ? (msg.de || 'Amigo') : 'Sellado'}</span>`;

    btn.addEventListener('click', () => {
      if (unlocked) {
        state.activeMessage = msg;
        $('[data-opened-badge]').textContent = `De la paleta de ${data.nombre_dueno}`;
        $('[data-opened-text]').textContent = msg.texto;
        $('[data-opened-from]').textContent = `— ${msg.de}`;
        openModal('[data-msg-modal]');
      } else {
        btn.classList.remove('is-shaking');
        void btn.offsetWidth;
        btn.classList.add('is-shaking');
        if (navigator.vibrate) navigator.vibrate(40);
        showToast('Este mensaje está sellado. Se abre el 14 de febrero.');
      }
    });

    grid.appendChild(btn);
  });

  $('[data-error-panel]').hidden = true;
  $('[data-sent-panel]').hidden = true;

  if (state.isOwner) {
    $('[data-visitor-panel]').hidden = true;
    $('[data-owner-panel]').hidden = false;

    const statusEl = $('[data-owner-status]');
    const unlockBanner = $('[data-unlock-banner]');
    if (unlocked) {
      statusEl.innerHTML = '<strong>¡Candado abierto!</strong> Toca cualquier corazón para leer el mensaje completo y compartirlo en tus historias.';
      unlockBanner.hidden = false;
      startFeb15Countdown();
    } else {
      statusEl.innerHTML = `Tienes <strong>${total} ${total === 1 ? 'mensaje sellado' : 'mensajes sellados'}</strong>. Se desbloquean el <strong>14 de febrero</strong> con tu código de acceso.`;
      unlockBanner.hidden = true;
    }
  } else {
    $('[data-owner-panel]').hidden = true;
    $('[data-visitor-panel]').hidden = false;
    $('[data-visitor-heading]').textContent = `Deja un mensaje para ${data.nombre_dueno}`;
  }
}

async function loadPaletteById(id) {
  state.paletteId = id;
  showView('palette');

  try {
    const snap = await getDoc(doc(db, 'paletas', id));
    if (!snap.exists()) {
      $('[data-palette-title]').textContent = 'Paleta no encontrada';
      $('[data-visitor-panel]').hidden = true;
      $('[data-owner-panel]').hidden = true;
      $('[data-error-panel]').hidden = false;
      return;
    }

    state.paletteData = snap.data();
    const localOwner = getOwnerLocal(id);
    if (localOwner && localOwner.code === state.paletteData.llave_dueno) {
      state.isOwner = true;
      state.ownerCode = localOwner.code;
    } else {
      state.isOwner = false;
      state.ownerCode = null;
    }

    renderPaletteView();
  } catch (_) {
    $('[data-palette-title]').textContent = 'Error de conexión';
    $('[data-error-text]').textContent = 'No pudimos conectar con el servidor temporal. Intenta de nuevo en unos segundos.';
    $('[data-visitor-panel]').hidden = true;
    $('[data-owner-panel]').hidden = true;
    $('[data-error-panel]').hidden = false;
  }
}

function init() {
  const heroBox = $('[data-hero-lollipop]');
  if (heroBox) heroBox.innerHTML = renderLollipopSVG('#7A3DF2', 'Estrella');

  mountSwatches($('[data-color-swatches]'), state.selectedColor, (hex) => {
    state.selectedColor = hex;
    updateBuilderPreview();
  });
  mountChips($('[data-topper-chips]'), TOPPERS, state.selectedTopper, (t) => {
    state.selectedTopper = t;
    updateBuilderPreview();
  });
  mountChips($('[data-style-chips]'), CHARM_STYLES, state.selectedStyle, (s) => {
    state.selectedStyle = s;
    updateBuilderPreview();
  });
  mountSwatches($('[data-msg-color-swatches]'), state.msgColor, (hex) => {
    state.msgColor = hex;
  });

  $('#owner-name')?.addEventListener('input', (e) => {
    $('[data-owner-counter]').textContent = `${e.target.value.length} / 40`;
    updateBuilderPreview();
  });
  $('#sender-name')?.addEventListener('input', (e) => {
    $('[data-sender-counter]').textContent = `${e.target.value.length} / 40`;
  });
  $('#sender-message')?.addEventListener('input', (e) => {
    $('[data-msg-counter]').textContent = `${e.target.value.length} / 400`;
  });

  $('[data-open-builder]')?.addEventListener('click', () => {
    updateBuilderPreview();
    showView('builder');
  });
  $('[data-back-landing]')?.addEventListener('click', () => showView('landing'));

  $('[data-builder-form]')?.addEventListener('submit', async (e) => {
    e.preventDefault();
    const nombre = ($('#owner-name').value || '').trim();
    if (!nombre) return;

    const submitBtn = $('[data-create-submit]');
    submitBtn.disabled = true;
    submitBtn.textContent = 'Creando paleta...';

    try {
      const id = generatePaletteId();
      const code = generateSecretCode();
      const payload = {
        nombre_dueno: nombre,
        color_paleta: state.selectedColor,
        llave_dueno: code,
        creada_en: new Date().toISOString(),
        total_mensajes: 0,
        mensajes: []
      };

      await setDoc(doc(db, 'paletas', id), payload);
      saveOwnerLocal(id, code, {
        topper: state.selectedTopper,
        style: state.selectedStyle
      });

      state.paletteId = id;
      state.paletteData = payload;
      state.isOwner = true;
      state.ownerCode = code;

      window.history.replaceState({}, '', `${window.location.pathname.replace(/\.html$/i, '') || '/paleta'}?id=${id}`);
      renderPaletteView();
      showView('palette');
      populateCodeModal(id, code);
    } catch (_) {
      showToast('No se pudo crear la paleta. Revisa tu conexión e intenta de nuevo.');
    } finally {
      submitBtn.disabled = false;
      submitBtn.textContent = 'Crear mi paleta';
    }
  });

  $('[data-message-form]')?.addEventListener('submit', async (e) => {
    e.preventDefault();
    if (!state.paletteId) return;

    const de = ($('#sender-name').value || '').trim();
    const texto = ($('#sender-message').value || '').trim();
    if (!de || !texto) return;

    const sendBtn = $('[data-send-submit]');
    sendBtn.disabled = true;
    sendBtn.textContent = 'Sellando mensaje...';

    try {
      const newMsg = {
        id: randomChars(8),
        de,
        texto,
        color: state.msgColor,
        fecha: new Date().toISOString()
      };

      await updateDoc(doc(db, 'paletas', state.paletteId), {
        mensajes: arrayUnion(newMsg),
        total_mensajes: increment(1)
      });

      state.paletteData.mensajes = [...(state.paletteData.mensajes || []), newMsg];
      state.paletteData.total_mensajes = (state.paletteData.total_mensajes || 0) + 1;
      renderPaletteView();

      $('[data-visitor-panel]').hidden = true;
      $('[data-sent-panel]').hidden = false;
      showToast('¡Mensaje sellado para el 14 de febrero!');
    } catch (_) {
      showToast('No se pudo enviar el mensaje. Intenta de nuevo.');
    } finally {
      sendBtn.disabled = false;
      sendBtn.textContent = 'Enviar mensaje secreto';
    }
  });

  $('[data-copy-code]')?.addEventListener('click', () => {
    const code = $('[data-modal-secret-code]').textContent;
    navigator.clipboard?.writeText(code);
    showToast('Código copiado');
  });
  $('[data-copy-link]')?.addEventListener('click', () => {
    const url = $('[data-modal-public-link]').textContent;
    navigator.clipboard?.writeText(url);
    showToast('Enlace público copiado');
  });
  $('[data-save-code-png]')?.addEventListener('click', () => {
    if (!state.paletteData || !state.ownerCode) return;
    downloadCodeCardPNG(
      state.paletteData.nombre_dueno,
      state.ownerCode,
      getPublicPaletteUrl(state.paletteId)
    );
    showToast('Imagen del código descargada');
  });
  $('[data-close-code-modal]')?.addEventListener('click', () => closeModal('[data-code-modal]'));

  $('[data-show-my-code]')?.addEventListener('click', () => {
    if (state.paletteId && state.ownerCode) {
      populateCodeModal(state.paletteId, state.ownerCode);
    }
  });
  $('[data-share-palette]')?.addEventListener('click', async () => {
    if (!state.paletteId || !state.paletteData) return;
    const shareUrl = getPublicPaletteUrl(state.paletteId);
    const shareData = {
      title: `La paleta de ${state.paletteData.nombre_dueno} · Rynk`,
      text: 'Déjame un mensaje secreto en mi Paleta de Corazón de Rynk antes del 14 de febrero:',
      url: shareUrl
    };
    if (navigator.share) {
      try {
        await navigator.share(shareData);
        return;
      } catch (_) {}
    }
    navigator.clipboard?.writeText(shareUrl);
    showToast('Enlace público copiado para compartir');
  });

  $$('[data-open-code-login]').forEach((btn) => {
    btn.addEventListener('click', () => {
      $('[data-login-input]').value = '';
      openModal('[data-login-modal]');
      $('[data-login-input]').focus();
    });
  });
  $('[data-close-login-modal]')?.addEventListener('click', () => closeModal('[data-login-modal]'));

  $('[data-login-form]')?.addEventListener('submit', async (e) => {
    e.preventDefault();
    const raw = ($('[data-login-input]').value || '').trim().toUpperCase();
    const formatted = raw.includes('-') ? raw : `${raw.slice(0, 4)}-${raw.slice(4, 8)}`;
    const btn = $('[data-login-submit]');
    btn.disabled = true;
    btn.textContent = 'Buscando...';

    try {
      const q = query(collection(db, 'paletas'), where('llave_dueno', '==', formatted));
      const snap = await getDocs(q);
      if (snap.empty) {
        showToast('Código no encontrado. Revísalo e intenta de nuevo.');
        return;
      }
      const docSnap = snap.docs[0];
      saveOwnerLocal(docSnap.id, formatted);
      closeModal('[data-login-modal]');
      window.history.replaceState({}, '', `${window.location.pathname.replace(/\.html$/i, '') || '/paleta'}?id=${docSnap.id}`);
      await loadPaletteById(docSnap.id);
      showToast('Acceso de dueño activado');
    } catch (_) {
      showToast('Error al validar el código.');
    } finally {
      btn.disabled = false;
      btn.textContent = 'Entrar a mi paleta';
    }
  });

  $('[data-close-msg-modal]')?.addEventListener('click', () => closeModal('[data-msg-modal]'));
  $('[data-export-story]')?.addEventListener('click', () => {
    if (!state.activeMessage || !state.paletteData) return;
    downloadStoryCardPNG(
      state.paletteData.nombre_dueno,
      state.activeMessage,
      state.paletteData.color_paleta || ALLOWED_COLORS[0].hex
    );
    showToast('Tarjeta 9:16 descargada para tus historias');
  });

  document.addEventListener('keydown', (e) => {
    if (e.key === 'Escape') {
      closeModal('[data-code-modal]');
      closeModal('[data-login-modal]');
      closeModal('[data-msg-modal]');
    }
  });

  const params = new URLSearchParams(window.location.search);
  const idParam = (params.get('id') || '').trim();
  if (idParam) {
    loadPaletteById(idParam);
  } else {
    showView('landing');
  }
}

init();
