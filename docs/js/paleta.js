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

// 6 colores oficiales con su asset PNG 3D transparente real en docs/assets/paleta/

// 6 paletas en acabado mate (docs/assets/paleta/)
const PALETTE_COLORS = [
  { hex: '#7A3DF2', name: 'Morado vibrante', img: './assets/paleta/paleta_mate_morado.png' },
  { hex: '#2457E5', name: 'Azul vibrante',   img: './assets/paleta/paleta_mate_azul.png' },
  { hex: '#1F0D40', name: 'Morado oscuro',   img: './assets/paleta/paleta_mate_morado_oscuro.png' },
  { hex: '#0F1B42', name: 'Azul oscuro',     img: './assets/paleta/paleta_mate_azul_oscuro.png' },
  { hex: '#D8DFEC', name: 'Plata sólida',    img: './assets/paleta/paleta_mate_plata.png' },
  { hex: '#FFFFFF', name: 'Blanco puro',     img: './assets/paleta/paleta_mate_blanco.png' }
];

// 4 actitudes reales del astronauta Rynk
const RYNK_POSES = [
  { id: 'Celebrando', img: './assets/paleta/rynk_celebrando.png' },
  { id: 'Esperando',  img: './assets/paleta/rynk_esperando.png' },
  { id: 'Cansado',    img: './assets/paleta/rynk_cansado.png' },
  { id: 'Asustado',   img: './assets/paleta/rynk_asustado.png' }
];

const CHARM_STYLES = ['Corazones', 'Cartas', 'Cristales'];

const PREF_KEY = 'rynk_paleta_prefs';

function loadSavedPrefs() {
  try {
    return JSON.parse(localStorage.getItem(PREF_KEY) || '{}');
  } catch (_) {
    return {};
  }
}

function savePrefs(partial) {
  try {
    const next = { ...loadSavedPrefs(), ...partial };
    localStorage.setItem(PREF_KEY, JSON.stringify(next));
  } catch (_) {}
}

const initialPrefs = loadSavedPrefs();

const state = {
  paletteId: null,
  paletteData: null,
  isOwner: false,
  ownerCode: null,
  selectedColor: PALETTE_COLORS[0].hex,
  selectedPose: RYNK_POSES.some((p) => p.id === initialPrefs.pose) ? initialPrefs.pose : RYNK_POSES[0].id,
  selectedStyle: CHARM_STYLES.includes(initialPrefs.style) ? initialPrefs.style : CHARM_STYLES[0],
  msgColor: PALETTE_COLORS[1].hex,
  activeMessage: null
};

const $ = (sel) => document.querySelector(sel);
const $$ = (sel) => Array.from(document.querySelectorAll(sel));

function getColorMeta(hex) {
  return PALETTE_COLORS.find((c) => c.hex.toUpperCase() === (hex || '').toUpperCase()) || PALETTE_COLORS[0];
}

function getPoseMeta(poseId) {
  return RYNK_POSES.find((p) => p.id === poseId) || RYNK_POSES[0];
}

function getCleanPath() {
  return window.location.pathname.replace(/\.html$/i, '') || '/paleta';
}

function getPublicPaletteUrl(id) {
  const base = window.location.origin && window.location.origin !== 'null'
    ? `${window.location.origin}${getCleanPath()}`
    : 'https://rynk.shaminket.com/paleta';
  return `${base}?id=${encodeURIComponent(id)}`;
}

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
  showToast._t = setTimeout(() => el.classList.remove('is-visible'), 2800);
}

function isWriteWindow(now = new Date()) {
  const m = now.getMonth(); // 1 = febrero
  const d = now.getDate();
  return m === 1 && d >= 1 && d <= 13;
}

function isUnlockWindow(now = new Date()) {
  const m = now.getMonth(); // 1 = febrero
  const d = now.getDate();
  return m === 1 && (d === 14 || d === 15);
}

function showPanel(name) {
  $$('[data-panel]').forEach((el) => {
    el.hidden = el.getAttribute('data-panel') !== name;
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

function preloadAssets() {
  [...PALETTE_COLORS, ...RYNK_POSES].forEach((item) => {
    const img = new Image();
    img.src = item.img;
  });
}

function swapImageSmooth(imgEl, nextSrc, nextAlt) {
  if (!imgEl || imgEl.getAttribute('src') === nextSrc) return;
  imgEl.classList.add('is-swapping');
  setTimeout(() => {
    imgEl.setAttribute('src', nextSrc);
    if (nextAlt) imgEl.setAttribute('alt', nextAlt);
    imgEl.classList.remove('is-swapping');
  }, 110);
}

function renderCharmSvg(colorHex, styleName) {
  const stroke = (colorHex === '#FFFFFF' || colorHex === '#D8DFEC') ? '#09090E' : '#FFFFFF';
  if (styleName === 'Cartas' || styleName === 'Cartas selladas') {
    return `<svg width="18" height="18" viewBox="0 0 32 32" aria-hidden="true"><rect x="3" y="7" width="26" height="18" rx="4" fill="${colorHex}" stroke="${stroke}" stroke-width="2"/><path d="M4 9 L16 18 L28 9" fill="none" stroke="${stroke}" stroke-width="2"/></svg>`;
  }
  if (styleName === 'Cristales') {
    return `<svg width="18" height="18" viewBox="0 0 32 32" aria-hidden="true"><polygon points="16,3 27,13 16,29 5,13" fill="${colorHex}" stroke="${stroke}" stroke-width="2" stroke-linejoin="round"/></svg>`;
  }
  return `<svg width="18" height="18" viewBox="0 0 32 32" aria-hidden="true"><path d="M16 28s-10-6.4-12.6-12.2C1.4 11.2 4.2 6.6 8.8 6.6c2.7 0 5 1.5 7.2 4 2.2-2.5 4.5-4 7.2-4 4.6 0 7.4 4.6 5.4 9.2C26 21.6 16 28 16 28z" fill="${colorHex}" stroke="${stroke}" stroke-width="2"/></svg>`;
}

function updateScene({ colorHex, poseId, styleName, ownerName, messages, unlocked, isPreview }) {
  const colorMeta = getColorMeta(colorHex);
  const poseMeta = getPoseMeta(poseId);

  swapImageSmooth(
    $('[data-lollipop-img]'),
    colorMeta.img,
    `Paleta de Corazón mate color ${colorMeta.name}`
  );
  swapImageSmooth(
    $('[data-astro-img]'),
    poseMeta.img,
    `Astronauta Rynk en actitud ${poseMeta.id}`
  );

  const cleanName = (ownerName || '').trim();
  $('[data-stage-title]').textContent = cleanName ? `La paleta de ${cleanName}` : 'Tu paleta';

  const previewHost = $('[data-orbit-preview]');
  if (previewHost) {
    const previewColors = ['#7A3DF2', '#2457E5', '#FFFFFF'];
    previewHost.innerHTML = previewColors
      .map((col, i) => `<span class="orbit-chip orbit-chip--${i + 1}">${renderCharmSvg(col, styleName)}</span>`)
      .join('');
  }

  const list = Array.isArray(messages) ? messages : [];
  const total = list.length;
  $('[data-stage-count]').textContent = unlocked
    ? `${total} ${total === 1 ? 'mensaje desbloqueado' : 'mensajes desbloqueados'}`
    : `${total} ${total === 1 ? 'mensaje recibido' : 'mensajes recibidos'}`;

  const grid = $('[data-charms-grid]');
  grid.innerHTML = '';

  if (!isPreview && list.length > 0) {
    grid.hidden = false;
    list.forEach((msg) => {
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = 'charm-pill' + (unlocked ? ' is-unlocked' : '');
      const color = getColorMeta(msg.color).hex;
      btn.innerHTML = `${renderCharmSvg(color, styleName)}<span>${unlocked ? (msg.de || 'Amigo') : 'Sellado'}</span>`;

      btn.addEventListener('click', () => {
        if (unlocked && state.paletteData) {
          state.activeMessage = msg;
          $('[data-opened-badge]').textContent = `De la paleta de ${state.paletteData.nombre_dueno}`;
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
  } else {
    grid.hidden = true;
  }
}

function mountSwatches(container, activeHex, onSelect) {
  if (!container) return;
  container.innerHTML = '';
  PALETTE_COLORS.forEach((c) => {
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = 'swatch-btn' + (c.hex === activeHex ? ' is-active' : '');
    btn.style.backgroundColor = c.hex;
    btn.setAttribute('aria-label', c.name);
    btn.setAttribute('aria-checked', String(c.hex === activeHex));
    btn.addEventListener('click', () => {
      container.querySelectorAll('.swatch-btn').forEach((b) => {
        b.classList.remove('is-active');
        b.setAttribute('aria-checked', 'false');
      });
      btn.classList.add('is-active');
      btn.setAttribute('aria-checked', 'true');
      onSelect(c.hex);
    });
    container.appendChild(btn);
  });
}

function mountOptions(container, items, activeLabel, onSelect) {
  if (!container) return;
  container.innerHTML = '';
  items.forEach((label) => {
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = 'option-btn' + (label === activeLabel ? ' is-active' : '');
    btn.textContent = label;
    btn.setAttribute('aria-checked', String(label === activeLabel));
    btn.addEventListener('click', () => {
      container.querySelectorAll('.option-btn').forEach((b) => {
        b.classList.remove('is-active');
        b.setAttribute('aria-checked', 'false');
      });
      btn.classList.add('is-active');
      btn.setAttribute('aria-checked', 'true');
      onSelect(label);
    });
    container.appendChild(btn);
  });
}

function refreshBuilderScene() {
  updateScene({
    colorHex: state.selectedColor,
    poseId: state.selectedPose,
    styleName: state.selectedStyle,
    ownerName: $('#owner-name')?.value || '',
    messages: [],
    unlocked: false,
    isPreview: true
  });
}

// ---------- CANVAS PNG: CÓDIGO DE ACCESO ----------
function downloadCodeCardPNG(ownerName, code, publicUrl) {
  const canvas = document.createElement('canvas');
  canvas.width = 1080;
  canvas.height = 1080;
  const ctx = canvas.getContext('2d');

  ctx.fillStyle = '#09090E';
  ctx.fillRect(0, 0, 1080, 1080);

  ctx.fillStyle = '#7A3DF2';
  ctx.fillRect(96, 96, 912, 912);
  ctx.fillStyle = '#0F1B42';
  ctx.fillRect(80, 80, 912, 912);
  ctx.strokeStyle = '#FFFFFF';
  ctx.lineWidth = 6;
  ctx.strokeRect(80, 80, 912, 912);

  ctx.fillStyle = '#D8DFEC';
  ctx.font = '700 32px "Space Grotesk", sans-serif';
  ctx.textAlign = 'center';
  ctx.fillText('RYNK · PALETA DE CORAZÓN', 536, 190);

  ctx.fillStyle = '#FFFFFF';
  ctx.font = '700 52px "Space Grotesk", sans-serif';
  ctx.fillText(`La paleta de ${ownerName}`.slice(0, 30), 536, 286);

  ctx.fillStyle = '#09090E';
  ctx.fillRect(186, 366, 700, 194);
  ctx.strokeStyle = '#FFFFFF';
  ctx.lineWidth = 4;
  ctx.strokeRect(186, 366, 700, 194);

  ctx.fillStyle = '#D8DFEC';
  ctx.font = '700 24px "Plus Jakarta Sans", sans-serif';
  ctx.fillText('CÓDIGO SECRETO DE ACCESO', 536, 426);

  ctx.fillStyle = '#FFFFFF';
  ctx.font = '700 78px "Space Grotesk", sans-serif';
  ctx.fillText(code, 536, 518);

  ctx.fillStyle = '#D8DFEC';
  ctx.font = '600 27px "Plus Jakarta Sans", sans-serif';
  ctx.fillText('No lo compartas. Úsalo el 14 de febrero', 536, 650);
  ctx.fillText('para abrir tus mensajes y guardarlos en Rynk.', 536, 694);

  ctx.fillStyle = '#7A3DF2';
  ctx.fillRect(156, 766, 760, 84);
  ctx.strokeStyle = '#FFFFFF';
  ctx.lineWidth = 4;
  ctx.strokeRect(156, 766, 760, 84);

  ctx.fillStyle = '#FFFFFF';
  ctx.font = '700 25px "Space Grotesk", sans-serif';
  ctx.fillText(publicUrl, 536, 818);

  ctx.fillStyle = '#D8DFEC';
  ctx.font = '700 24px "Space Grotesk", sans-serif';
  ctx.fillText('rynk.shaminket.com · ShaMynKet', 536, 932);

  const link = document.createElement('a');
  link.download = `rynk-codigo-${code}.png`;
  link.href = canvas.toDataURL('image/png');
  link.click();
}

// ---------- CANVAS PNG 9:16 (1080x1920): HISTORIAS ----------
function downloadStoryCardPNG(ownerName, msgObj, paletteColor) {
  const canvas = document.createElement('canvas');
  canvas.width = 1080;
  canvas.height = 1920;
  const ctx = canvas.getContext('2d');

  ctx.fillStyle = '#09090E';
  ctx.fillRect(0, 0, 1080, 1920);

  const stars = [
    [130, 190, 4, '#FFFFFF'], [930, 270, 5, '#7A3DF2'], [210, 430, 3, '#D8DFEC'],
    [890, 1540, 4, '#FFFFFF'], [160, 1690, 5, '#2457E5'], [910, 1750, 4, '#D8DFEC']
  ];
  stars.forEach(([x, y, r, col]) => {
    ctx.fillStyle = col;
    ctx.beginPath();
    ctx.arc(x, y, r, 0, Math.PI * 2);
    ctx.fill();
  });

  const badgeText = `De la paleta de ${ownerName}`.slice(0, 34);
  ctx.fillStyle = '#7A3DF2';
  ctx.fillRect(170, 190, 740, 86);
  ctx.strokeStyle = '#FFFFFF';
  ctx.lineWidth = 4;
  ctx.strokeRect(170, 190, 740, 86);
  ctx.fillStyle = '#FFFFFF';
  ctx.font = '700 34px "Space Grotesk", sans-serif';
  ctx.textAlign = 'center';
  ctx.fillText(badgeText, 540, 246);

  const cardX = 96;
  const cardY = 360;
  const cardW = 888;
  const cardH = 1150;
  ctx.fillStyle = '#7A3DF2';
  ctx.fillRect(cardX + 16, cardY + 16, cardW, cardH);
  ctx.fillStyle = '#0F1B42';
  ctx.fillRect(cardX, cardY, cardW, cardH);
  ctx.strokeStyle = '#FFFFFF';
  ctx.lineWidth = 6;
  ctx.strokeRect(cardX, cardY, cardW, cardH);

  const heartColor = getColorMeta(msgObj.color || paletteColor).hex;
  ctx.save();
  ctx.translate(540, 476);
  ctx.beginPath();
  ctx.moveTo(0, 50);
  ctx.lineTo(-46, 6);
  ctx.bezierCurveTo(-64, -14, -56, -44, -32, -48);
  ctx.bezierCurveTo(-16, -50, -4, -38, 0, -26);
  ctx.bezierCurveTo(4, -38, 16, -50, 32, -48);
  ctx.bezierCurveTo(56, -44, 64, -14, 46, 6);
  ctx.closePath();
  ctx.fillStyle = heartColor;
  ctx.fill();
  ctx.lineWidth = 5;
  ctx.strokeStyle = (heartColor === '#FFFFFF' || heartColor === '#D8DFEC') ? '#09090E' : '#FFFFFF';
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
  let startY = 930 - totalHeight / 2 + fontSize / 2;
  if (startY < 610) startY = 610;
  lines.slice(0, 14).forEach((ln, i) => {
    ctx.fillText(ln, 540, startY + i * lineHeight);
  });

  ctx.fillStyle = '#D8DFEC';
  ctx.font = '700 42px "Space Grotesk", sans-serif';
  ctx.fillText(`— ${msgObj.de || 'Alguien especial'}`, 540, 1430);

  ctx.fillStyle = '#FFFFFF';
  ctx.font = '700 32px "Space Grotesk", sans-serif';
  ctx.fillText('rynk.shaminket.com', 540, 1742);
  ctx.fillStyle = '#D8DFEC';
  ctx.font = '700 24px "Plus Jakarta Sans", sans-serif';
  ctx.fillText('RYNK APP · SHAMYNKET', 540, 1790);

  const link = document.createElement('a');
  link.download = `rynk-historia-${(msgObj.de || 'mensaje').toLowerCase().replace(/[^a-z0-9]+/g, '-')}.png`;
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
    el.textContent = `${hrs}h ${mins}m ${secs}s para el cierre del 15 de febrero`;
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
  const poseId = data.actitud_rynk || prefs.pose || state.selectedPose || 'Celebrando';
  const styleName = data.estilo_mensajes || prefs.style || 'Corazones';
  const unlocked = state.isOwner && isUnlockWindow();
  const messages = Array.isArray(data.mensajes) ? data.mensajes : [];
  const total = typeof data.total_mensajes === 'number' ? data.total_mensajes : messages.length;

  updateScene({
    colorHex: data.color_paleta || PALETTE_COLORS[0].hex,
    poseId,
    styleName,
    ownerName: data.nombre_dueno,
    messages,
    unlocked,
    isPreview: false
  });

  if (state.isOwner) {
    showPanel('owner');
    $('[data-owner-heading]').textContent = `La paleta de ${data.nombre_dueno}`;
    const statusEl = $('[data-owner-status]');
    const unlockBanner = $('[data-unlock-banner]');

    if (unlocked) {
      statusEl.innerHTML = '<strong>¡Candado abierto!</strong> Toca cualquier mensaje debajo de tu paleta para leerlo y compartirlo en tus historias.';
      unlockBanner.hidden = false;
      startFeb15Countdown();
    } else {
      statusEl.innerHTML = `Tienes <strong>${total} ${total === 1 ? 'mensaje sellado' : 'mensajes sellados'}</strong>. Se abren el <strong>14 de febrero</strong> con tu código de acceso.`;
      unlockBanner.hidden = true;
    }
  } else {
    showPanel('visitor');
    $('[data-visitor-heading]').textContent = `Deja un mensaje para ${data.nombre_dueno}`;
  }
}

async function loadPaletteById(id) {
  state.paletteId = id;
  try {
    const snap = await getDoc(doc(db, 'paletas', id));
    if (!snap.exists()) {
      showPanel('error');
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
    $('[data-error-title]').textContent = 'Error de conexión';
    $('[data-error-text]').textContent = 'No pudimos conectar con el servidor temporal. Intenta de nuevo en unos segundos.';
    showPanel('error');
  }
}

function init() {
  preloadAssets();

  mountSwatches($('[data-color-swatches]'), state.selectedColor, (hex) => {
    state.selectedColor = hex;
    refreshBuilderScene();
  });

  mountOptions($('[data-pose-options]'), RYNK_POSES.map((p) => p.id), state.selectedPose, (poseId) => {
    state.selectedPose = poseId;
    savePrefs({ pose: poseId });
    refreshBuilderScene();
  });

  mountOptions($('[data-style-options]'), CHARM_STYLES, state.selectedStyle, (styleName) => {
    state.selectedStyle = styleName;
    savePrefs({ style: styleName });
    refreshBuilderScene();
  });

  mountSwatches($('[data-msg-color-swatches]'), state.msgColor, (hex) => {
    state.msgColor = hex;
  });

  $('#owner-name')?.addEventListener('input', (e) => {
    $('[data-owner-counter]').textContent = `${e.target.value.length} / 40`;
    refreshBuilderScene();
  });

  $('#sender-name')?.addEventListener('input', (e) => {
    $('[data-sender-counter]').textContent = `${e.target.value.length} / 40`;
  });

  $('#sender-message')?.addEventListener('input', (e) => {
    $('[data-msg-counter]').textContent = `${e.target.value.length} / 400`;
  });

  $('[data-builder-form]')?.addEventListener('submit', async (e) => {
    e.preventDefault();
    const nombre = ($('#owner-name').value || '').trim();
    if (!nombre) return;

    if (!isWriteWindow()) {
      showToast('La Paleta de Corazón abre el 1 de febrero.');
      return;
    }

    const submitBtn = $('[data-create-submit]');
    submitBtn.disabled = true;
    submitBtn.textContent = 'Creando paleta...';

    try {
      const id = generatePaletteId();
      const code = generateSecretCode();
      const payload = {
        nombre_dueno: nombre,
        color_paleta: state.selectedColor,
        actitud_rynk: state.selectedPose,
        estilo_mensajes: state.selectedStyle,
        llave_dueno: code,
        creada_en: new Date().toISOString(),
        total_mensajes: 0,
        mensajes: []
      };

      await setDoc(doc(db, 'paletas', id), payload);
      saveOwnerLocal(id, code, {
        pose: state.selectedPose,
        style: state.selectedStyle
      });

      state.paletteId = id;
      state.paletteData = payload;
      state.isOwner = true;
      state.ownerCode = code;

      window.history.replaceState({}, '', `${getCleanPath()}?id=${id}`);
      renderPaletteView();
      populateCodeModal(id, code);
    } catch (err) {
      if (err?.code === 'permission-denied' || !isWriteWindow()) {
        showToast('La Paleta de Corazón abre el 1 de febrero.');
      } else {
        showToast('No se pudo crear la paleta. Revisa tu conexión e intenta de nuevo.');
      }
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

    if (!isWriteWindow()) {
      showToast('La Paleta de Corazón abre el 1 de febrero.');
      return;
    }

    const sendBtn = $('[data-send-submit]');
    sendBtn.disabled = true;
    sendBtn.textContent = 'Enviando...';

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
      showPanel('sent');
      showToast('¡Mensaje sellado para el 14 de febrero!');
    } catch (err) {
      if (err?.code === 'permission-denied' || !isWriteWindow()) {
        showToast('La Paleta de Corazón abre el 1 de febrero.');
      } else {
        showToast('No se pudo enviar el mensaje. Intenta de nuevo.');
      }
    } finally {
      sendBtn.disabled = false;
      sendBtn.textContent = 'Enviar mensaje secreto';
    }
  });

  $('[data-copy-code]')?.addEventListener('click', () => {
    navigator.clipboard?.writeText($('[data-modal-secret-code]').textContent);
    showToast('Código copiado');
  });

  $('[data-copy-link]')?.addEventListener('click', () => {
    navigator.clipboard?.writeText($('[data-modal-public-link]').textContent);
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
      window.history.replaceState({}, '', `${getCleanPath()}?id=${docSnap.id}`);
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
      state.paletteData.color_paleta || PALETTE_COLORS[0].hex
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
    showPanel('builder');
    refreshBuilderScene();
  }
}

init();
