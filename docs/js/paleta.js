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

// 6 colores oficiales con tonos de luz y sombra para el render 3D
const PALETTE_COLORS = [
  { hex: '#7A3DF2', name: 'Morado vibrante', hi: '#B794FF', mid: '#7A3DF2', low: '#34137A', glow: 'rgba(122, 61, 242, 0.45)' },
  { hex: '#2457E5', name: 'Azul rey',        hi: '#7AA3FF', mid: '#2457E5', low: '#0D236B', glow: 'rgba(36, 87, 229, 0.45)' },
  { hex: '#1F0D40', name: 'Morado profundo', hi: '#6B3FD1', mid: '#1F0D40', low: '#090418', glow: 'rgba(122, 61, 242, 0.34)' },
  { hex: '#0F1B42', name: 'Azul espacial',   hi: '#4570E6', mid: '#0F1B42', low: '#060C24', glow: 'rgba(36, 87, 229, 0.36)' },
  { hex: '#D8DFEC', name: 'Plata lunar',     hi: '#FFFFFF', mid: '#D8DFEC', low: '#7D8AA8', glow: 'rgba(216, 223, 236, 0.36)' },
  { hex: '#FFFFFF', name: 'Blanco estelar',  hi: '#FFFFFF', mid: '#EEF2FA', low: '#9AA7C4', glow: 'rgba(255, 255, 255, 0.36)' }
];

const TOPPERS = [
  { id: 'Estrella', icon: '✦', label: 'Estrella' },
  { id: 'Luna',     icon: '🌙', label: 'Luna' },
  { id: 'Cometa',   icon: '☄️', label: 'Cometa' },
  { id: 'Corona',   icon: '👑', label: 'Corona' },
  { id: 'Mini Rynk', icon: '🧑‍🚀', label: 'Mini Rynk' }
];

const CHARM_STYLES = [
  { id: 'Corazones sólidos', icon: '💖', label: 'Corazones sólidos' },
  { id: 'Cartas selladas',   icon: '✉️', label: 'Cartas selladas' },
  { id: 'Cristales',         icon: '💎', label: 'Cristales' }
];

// Posiciones orbitales para los encantos flotantes alrededor de la paleta 3D
const ORBIT_SLOTS = [
  { left: '12%', top: '24%', dur: '4.1s', delay: '0s' },
  { left: '76%', top: '16%', dur: '4.8s', delay: '0.5s' },
  { left: '8%',  top: '52%', dur: '4.5s', delay: '0.9s' },
  { left: '22%', top: '12%', dur: '5.1s', delay: '0.3s' },
  { left: '72%', top: '44%', dur: '4.3s', delay: '1.1s' },
  { left: '16%', top: '68%', dur: '4.9s', delay: '0.6s' },
  { left: '66%', top: '66%', dur: '4.6s', delay: '0.2s' },
  { left: '34%', top: '76%', dur: '5.3s', delay: '0.8s' }
];

const state = {
  paletteId: null,
  paletteData: null,
  isOwner: false,
  ownerCode: null,
  selectedColor: PALETTE_COLORS[0].hex,
  selectedTopper: TOPPERS[0].id,
  selectedStyle: CHARM_STYLES[0].id,
  msgColor: PALETTE_COLORS[1].hex,
  activeMessage: null
};

const $ = (sel) => document.querySelector(sel);
const $$ = (sel) => Array.from(document.querySelectorAll(sel));

function getColorMeta(hex) {
  return PALETTE_COLORS.find((c) => c.hex.toUpperCase() === (hex || '').toUpperCase()) || PALETTE_COLORS[0];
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
  showToast._t = setTimeout(() => el.classList.remove('is-visible'), 2700);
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

// ---------- RENDER 3D SVG: PLATAFORMA LUNAR + PEDESTAL ORBITAL + PALETA DE CORAZÓN TRANSLÚCIDA ----------
function renderTopperSVG(topperId) {
  if (topperId === 'Mini Rynk') return '';
  if (topperId === 'Luna') {
    return `
      <g class="topper-bob">
        <path d="M250,58 A24,24 0 1,0 262,102 A19,19 0 1,1 250,58 Z"
          fill="url(#silverGrad)" stroke="#FFFFFF" stroke-width="2.5" filter="url(#softGlow)"/>
        <circle cx="222" cy="72" r="3" fill="#FFFFFF"/>
      </g>`;
  }
  if (topperId === 'Cometa') {
    return `
      <g class="topper-bob">
        <path d="M266,64 L224,98 L236,80 L214,82 L254,54 Z"
          fill="url(#cometGrad)" stroke="#FFFFFF" stroke-width="2" filter="url(#softGlow)"/>
        <circle cx="256" cy="64" r="9" fill="#FFFFFF"/>
      </g>`;
  }
  if (topperId === 'Corona') {
    return `
      <g class="topper-bob">
        <path d="M210,100 L216,66 L230,82 L240,60 L250,82 L264,66 L270,100 Z"
          fill="url(#silverGrad)" stroke="#FFFFFF" stroke-width="2.5" stroke-linejoin="round" filter="url(#softGlow)"/>
        <circle cx="240" cy="60" r="4" fill="#7A3DF2" stroke="#FFFFFF" stroke-width="1.5"/>
      </g>`;
  }
  // Estrella por defecto
  return `
    <g class="topper-bob">
      <polygon points="240,52 248,72 270,74 253,88 258,108 240,97 222,108 227,88 210,74 232,72"
        fill="url(#silverGrad)" stroke="#FFFFFF" stroke-width="2.5" stroke-linejoin="round" filter="url(#softGlow)"/>
    </g>`;
}

function renderScene3DSVG(colorHex, topperId) {
  const c = getColorMeta(colorHex);
  const stroke = (c.hex === '#FFFFFF' || c.hex === '#D8DFEC') ? '#7A3DF2' : '#FFFFFF';

  return `
    <svg class="scene-svg" viewBox="0 0 480 500" aria-hidden="true">
      <defs>
        <filter id="softGlow" x="-30%" y="-30%" width="160%" height="160%">
          <feGaussianBlur stdDeviation="6" result="blur"/>
          <feMerge>
            <feMergeNode in="blur"/>
            <feMergeNode in="SourceGraphic"/>
          </feMerge>
        </filter>

        <radialGradient id="heart3dGrad" cx="34%" cy="28%" r="72%">
          <stop offset="0%" stop-color="${c.hi}" stop-opacity="0.98"/>
          <stop offset="48%" stop-color="${c.mid}" stop-opacity="0.92"/>
          <stop offset="100%" stop-color="${c.low}" stop-opacity="0.98"/>
        </radialGradient>

        <linearGradient id="heartGloss" x1="0%" y1="0%" x2="100%" y2="100%">
          <stop offset="0%" stop-color="#FFFFFF" stop-opacity="0.72"/>
          <stop offset="45%" stop-color="#FFFFFF" stop-opacity="0.12"/>
          <stop offset="100%" stop-color="#FFFFFF" stop-opacity="0"/>
        </linearGradient>

        <linearGradient id="lunarTop" x1="0%" y1="0%" x2="100%" y2="100%">
          <stop offset="0%" stop-color="#352070"/>
          <stop offset="55%" stop-color="#1A1548"/>
          <stop offset="100%" stop-color="#0F1B42"/>
        </linearGradient>

        <linearGradient id="lunarBody" x1="0%" y1="0%" x2="0%" y2="100%">
          <stop offset="0%" stop-color="#261052"/>
          <stop offset="100%" stop-color="#0B0E24"/>
        </linearGradient>

        <linearGradient id="pedestalMetal" x1="0%" y1="0%" x2="100%" y2="0%">
          <stop offset="0%" stop-color="#1B2859"/>
          <stop offset="35%" stop-color="#D8DFEC"/>
          <stop offset="65%" stop-color="#6F7FA8"/>
          <stop offset="100%" stop-color="#0F1B42"/>
        </linearGradient>

        <linearGradient id="stickGrad" x1="0%" y1="0%" x2="100%" y2="0%">
          <stop offset="0%" stop-color="#9AA8C7"/>
          <stop offset="45%" stop-color="#FFFFFF"/>
          <stop offset="100%" stop-color="#7584A8"/>
        </linearGradient>

        <linearGradient id="orbitRingGrad" x1="0%" y1="0%" x2="100%" y2="0%">
          <stop offset="0%" stop-color="#7A3DF2" stop-opacity="0.25"/>
          <stop offset="50%" stop-color="#FFFFFF" stop-opacity="0.95"/>
          <stop offset="100%" stop-color="#2457E5" stop-opacity="0.35"/>
        </linearGradient>

        <linearGradient id="silverGrad" x1="0%" y1="0%" x2="100%" y2="100%">
          <stop offset="0%" stop-color="#FFFFFF"/>
          <stop offset="100%" stop-color="#B9C7E6"/>
        </linearGradient>

        <linearGradient id="cometGrad" x1="0%" y1="0%" x2="100%" y2="100%">
          <stop offset="0%" stop-color="#FFFFFF"/>
          <stop offset="55%" stop-color="#7A3DF2"/>
          <stop offset="100%" stop-color="#2457E5"/>
        </linearGradient>
      </defs>

      <!-- Sombra espacial debajo de la plataforma lunar -->
      <ellipse cx="240" cy="458" rx="158" ry="22" fill="#000000" opacity="0.55"/>

      <!-- Plataforma lunar flotante 3D con cráteres suaves -->
      <g>
        <path d="M70,392 C70,442 146,464 240,464 C334,464 410,442 410,392 L410,374 C410,412 334,434 240,434 C146,434 70,412 70,374 Z"
          fill="url(#lunarBody)" stroke="rgba(255,255,255,0.28)" stroke-width="1.5"/>
        <ellipse cx="240" cy="376" rx="170" ry="48" fill="url(#lunarTop)" stroke="rgba(216,223,236,0.55)" stroke-width="2"/>
        <!-- Cráteres suaves -->
        <ellipse cx="146" cy="382" rx="26" ry="9" fill="#0F1233" stroke="rgba(216,223,236,0.22)" stroke-width="1.5"/>
        <ellipse cx="338" cy="372" rx="20" ry="7" fill="#0F1233" stroke="rgba(216,223,236,0.22)" stroke-width="1.5"/>
        <ellipse cx="192" cy="404" rx="14" ry="5" fill="#130A2B" stroke="rgba(216,223,236,0.18)" stroke-width="1.2"/>
        <ellipse cx="308" cy="400" rx="16" ry="5.5" fill="#130A2B" stroke="rgba(216,223,236,0.18)" stroke-width="1.2"/>
      </g>

      <!-- Pedestal orbital metálico iluminado -->
      <g>
        <ellipse cx="240" cy="374" rx="74" ry="18" fill="#09090E" stroke="#7A3DF2" stroke-width="2.5" filter="url(#softGlow)"/>
        <path d="M188,366 L204,334 L276,334 L292,366 C292,376 268,384 240,384 C212,384 188,376 188,366 Z"
          fill="url(#pedestalMetal)" stroke="rgba(255,255,255,0.65)" stroke-width="1.5"/>
        <ellipse cx="240" cy="334" rx="36" ry="10" fill="#2457E5" stroke="#FFFFFF" stroke-width="2"/>
        <ellipse cx="240" cy="334" rx="18" ry="5" fill="#FFFFFF" opacity="0.85"/>
      </g>

      <!-- Mitad trasera del anillo orbital giratorio -->
      <g class="orbit-ring-spin">
        <path d="M108,214 A132,38 0 0,1 372,214"
          fill="none" stroke="url(#orbitRingGrad)" stroke-width="4" stroke-linecap="round" opacity="0.5"/>
      </g>

      <!-- Paleta de Corazón 3D translúcida y brillante -->
      <g class="heart-bob">
        <!-- Bastón metálico/blanco brillante -->
        <rect x="230" y="254" width="20" height="86" rx="10" fill="url(#stickGrad)" stroke="rgba(255,255,255,0.85)" stroke-width="1.5"/>
        <!-- Collarín luminoso en la base del corazón -->
        <ellipse cx="240" cy="264" rx="18" ry="6" fill="#FFFFFF" opacity="0.9"/>

        <!-- Cuerpo principal del Corazón 3D -->
        <path d="M240 274 L152 192 C122 162 128 110 172 100 C202 93 226 110 240 134 C254 110 278 93 308 100 C352 110 358 162 328 192 Z"
          fill="url(#heart3dGrad)" stroke="${stroke}" stroke-width="3.5" stroke-linejoin="round" filter="url(#softGlow)"/>

        <!-- Brillo cristalino superior (efecto 3D translúcido) -->
        <path d="M240 264 L160 188 C136 164 140 120 176 112 C202 106 224 122 240 144 C256 122 278 106 304 112 C340 120 344 164 320 188 Z"
          fill="url(#heartGloss)"/>

        <!-- Reflejo especular curvo en el lóbulo izquierdo -->
        <path d="M172 132 C156 144 156 164 168 178" fill="none" stroke="#FFFFFF" stroke-width="6" stroke-linecap="round" opacity="0.72"/>
        <circle cx="184" cy="122" r="4.5" fill="#FFFFFF" opacity="0.88"/>
      </g>

      <!-- Mitad frontal del anillo orbital + destello orbitando -->
      <g class="orbit-ring-spin">
        <path d="M108,214 A132,38 0 0,0 372,214"
          fill="none" stroke="url(#orbitRingGrad)" stroke-width="5" stroke-linecap="round" filter="url(#softGlow)"/>
        <circle cx="352" cy="226" r="6" fill="#FFFFFF" filter="url(#softGlow)"/>
      </g>

      <!-- Detalle superior (Estrella / Luna / Cometa / Corona) -->
      ${renderTopperSVG(topperId)}
    </svg>
  `;
}

// SVG del encanto (Corazón, Carta sellada o Cristal)
function renderCharmIcon(colorHex, styleId, size = 24) {
  const stroke = (colorHex === '#FFFFFF' || colorHex === '#D8DFEC') ? '#0F1B42' : '#FFFFFF';
  if (styleId === 'Cartas selladas') {
    return `<svg width="${size}" height="${size}" viewBox="0 0 32 32" aria-hidden="true"><rect x="3" y="7" width="26" height="18" rx="4" fill="${colorHex}" stroke="${stroke}" stroke-width="2"/><path d="M4 9 L16 18 L28 9" fill="none" stroke="${stroke}" stroke-width="2"/></svg>`;
  }
  if (styleId === 'Cristales') {
    return `<svg width="${size}" height="${size}" viewBox="0 0 32 32" aria-hidden="true"><polygon points="16,3 27,13 16,29 5,13" fill="${colorHex}" stroke="${stroke}" stroke-width="2" stroke-linejoin="round"/><line x1="5" y1="13" x2="27" y2="13" stroke="${stroke}" stroke-width="1.8"/></svg>`;
  }
  return `<svg width="${size}" height="${size}" viewBox="0 0 32 32" aria-hidden="true"><path d="M16 28s-10-6.4-12.6-12.2C1.4 11.2 4.2 6.6 8.8 6.6c2.7 0 5 1.5 7.2 4 2.2-2.5 4.5-4 7.2-4 4.6 0 7.4 4.6 5.4 9.2C26 21.6 16 28 16 28z" fill="${colorHex}" stroke="${stroke}" stroke-width="2"/></svg>`;
}

// ---------- ACTUALIZACIÓN DE LA ESCENA 3D ----------
function renderSceneStage({ colorHex, topperId, styleId, ownerName, messages, unlocked, isPreview }) {
  const c = getColorMeta(colorHex);
  const aura = $('[data-scene-aura]');
  if (aura) {
    aura.style.background = `radial-gradient(circle, ${c.glow} 0%, rgba(36, 87, 229, 0.16) 48%, rgba(9, 9, 14, 0) 74%)`;
  }

  $('[data-scene-svg]').innerHTML = renderScene3DSVG(c.hex, topperId);

  const miniRynk = $('[data-mini-rynk-topper]');
  if (miniRynk) {
    miniRynk.hidden = topperId !== 'Mini Rynk';
  }

  const titleEl = $('[data-stage-title]');
  const countEl = $('[data-stage-count]');
  const cleanName = (ownerName || '').trim();
  titleEl.textContent = cleanName ? `La paleta de ${cleanName}` : 'La paleta de tu nombre';

  const msgList = Array.isArray(messages) ? messages : [];
  const total = msgList.length;
  countEl.textContent = unlocked
    ? `${total} ${total === 1 ? 'mensaje desbloqueado' : 'mensajes desbloqueados'}`
    : `${total} ${total === 1 ? 'mensaje recibido' : 'mensajes recibidos'}`;

  // Encantos flotando en órbita
  const orbitLayer = $('[data-orbit-charms]');
  orbitLayer.innerHTML = '';

  const previewDemo = isPreview
    ? [
        { color: '#7A3DF2', de: 'Demo' },
        { color: '#2457E5', de: 'Demo' },
        { color: '#D8DFEC', de: 'Demo' },
        { color: '#FFFFFF', de: 'Demo' }
      ]
    : msgList.slice(0, ORBIT_SLOTS.length);

  previewDemo.forEach((msg, idx) => {
    const slot = ORBIT_SLOTS[idx % ORBIT_SLOTS.length];
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = 'orbit-charm' + (unlocked ? ' is-unlocked' : '');
    btn.style.left = slot.left;
    btn.style.top = slot.top;
    btn.style.setProperty('--dur', slot.dur);
    btn.style.setProperty('--delay', slot.delay);
    btn.setAttribute('aria-label', isPreview ? 'Vista previa de mensaje' : (unlocked ? `Abrir mensaje de ${msg.de}` : 'Mensaje sellado'));
    btn.innerHTML = renderCharmIcon(getColorMeta(msg.color).hex, styleId, 24);

    if (isPreview) {
      btn.addEventListener('click', () => {
        showToast('Aquí flotarán los mensajes secretos de tus amigos.');
      });
    } else {
      btn.addEventListener('click', () => handleCharmClick(msg, btn, unlocked));
    }

    orbitLayer.appendChild(btn);
  });

  // Bandeja interactiva debajo en vista real (?id=) si hay mensajes
  const tray = $('[data-charms-tray]');
  tray.innerHTML = '';
  if (!isPreview && msgList.length > 0) {
    tray.hidden = false;
    msgList.forEach((msg) => {
      const chip = document.createElement('button');
      chip.type = 'button';
      chip.className = 'tray-charm' + (unlocked ? ' is-unlocked' : '');
      chip.innerHTML = `${renderCharmIcon(getColorMeta(msg.color).hex, styleId, 18)}<span>${unlocked ? (msg.de || 'Amigo') : 'Sellado'}</span>`;
      chip.addEventListener('click', () => handleCharmClick(msg, chip, unlocked));
      tray.appendChild(chip);
    });
  } else {
    tray.hidden = true;
  }
}

function handleCharmClick(msg, btnEl, unlocked) {
  if (unlocked && state.paletteData) {
    state.activeMessage = msg;
    $('[data-opened-badge]').textContent = `De la paleta de ${state.paletteData.nombre_dueno}`;
    $('[data-opened-text]').textContent = msg.texto;
    $('[data-opened-from]').textContent = `— ${msg.de}`;
    openModal('[data-msg-modal]');
  } else {
    btnEl.classList.remove('is-shaking');
    void btnEl.offsetWidth;
    btnEl.classList.add('is-shaking');
    if (navigator.vibrate) navigator.vibrate(40);
    showToast('Este mensaje está sellado. Se abre el 14 de febrero.');
  }
}

// ---------- CONTROLES DE PERSONALIZACIÓN ----------
function mountSwatches(container, currentHex, onSelect) {
  if (!container) return;
  container.innerHTML = '';
  PALETTE_COLORS.forEach((c) => {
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

function mountPills(container, items, currentId, onSelect) {
  if (!container) return;
  container.innerHTML = '';
  items.forEach((item) => {
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = 'pill-btn' + (item.id === currentId ? ' is-selected' : '');
    btn.innerHTML = `<span aria-hidden="true">${item.icon}</span><span>${item.label}</span>`;
    btn.setAttribute('aria-checked', String(item.id === currentId));
    btn.addEventListener('click', () => {
      container.querySelectorAll('.pill-btn').forEach((b) => {
        b.classList.remove('is-selected');
        b.setAttribute('aria-checked', 'false');
      });
      btn.classList.add('is-selected');
      btn.setAttribute('aria-checked', 'true');
      onSelect(item.id);
    });
    container.appendChild(btn);
  });
}

function refreshBuilderScene() {
  renderSceneStage({
    colorHex: state.selectedColor,
    topperId: state.selectedTopper,
    styleId: state.selectedStyle,
    ownerName: $('#owner-name')?.value || '',
    messages: [],
    unlocked: false,
    isPreview: true
  });
}

// ---------- CANVAS PNG: TARJETA DEL CÓDIGO DE ACCESO ----------
function downloadCodeCardPNG(ownerName, code, publicUrl) {
  const canvas = document.createElement('canvas');
  canvas.width = 1080;
  canvas.height = 1080;
  const ctx = canvas.getContext('2d');

  ctx.fillStyle = '#09090E';
  ctx.fillRect(0, 0, 1080, 1080);

  const grad = ctx.createRadialGradient(540, 320, 40, 540, 540, 540);
  grad.addColorStop(0, 'rgba(122, 61, 242, 0.32)');
  grad.addColorStop(1, 'rgba(9, 9, 14, 0)');
  ctx.fillStyle = grad;
  ctx.fillRect(0, 0, 1080, 1080);

  ctx.fillStyle = '#0F1B42';
  ctx.fillRect(84, 84, 912, 912);
  ctx.strokeStyle = '#FFFFFF';
  ctx.lineWidth = 5;
  ctx.strokeRect(84, 84, 912, 912);

  ctx.fillStyle = '#D8DFEC';
  ctx.font = '700 30px "Space Grotesk", sans-serif';
  ctx.textAlign = 'center';
  ctx.fillText('RYNK · PALETA DE CORAZÓN', 540, 192);

  ctx.fillStyle = '#FFFFFF';
  ctx.font = '700 52px "Space Grotesk", sans-serif';
  ctx.fillText(`La paleta de ${ownerName}`.slice(0, 30), 540, 290);

  ctx.fillStyle = '#09090E';
  ctx.fillRect(190, 370, 700, 195);
  ctx.strokeStyle = '#FFFFFF';
  ctx.lineWidth = 4;
  ctx.strokeRect(190, 370, 700, 195);

  ctx.fillStyle = '#D8DFEC';
  ctx.font = '700 24px "Plus Jakarta Sans", sans-serif';
  ctx.fillText('CÓDIGO SECRETO DE ACCESO', 540, 430);

  ctx.fillStyle = '#FFFFFF';
  ctx.font = '700 78px "Space Grotesk", sans-serif';
  ctx.fillText(code, 540, 522);

  ctx.fillStyle = '#D8DFEC';
  ctx.font = '600 27px "Plus Jakarta Sans", sans-serif';
  ctx.fillText('No lo compartas. Úsalo el 14 de febrero', 540, 656);
  ctx.fillText('para abrir tus mensajes y guardarlos en Rynk.', 540, 700);

  ctx.fillStyle = '#7A3DF2';
  ctx.fillRect(160, 774, 760, 82);
  ctx.strokeStyle = '#FFFFFF';
  ctx.lineWidth = 3;
  ctx.strokeRect(160, 774, 760, 82);

  ctx.fillStyle = '#FFFFFF';
  ctx.font = '700 25px "Space Grotesk", sans-serif';
  ctx.fillText(publicUrl, 540, 824);

  ctx.fillStyle = '#D8DFEC';
  ctx.font = '700 24px "Space Grotesk", sans-serif';
  ctx.fillText('rynk.shaminket.com · ShaMynKet', 540, 938);

  const link = document.createElement('a');
  link.download = `rynk-codigo-${code}.png`;
  link.href = canvas.toDataURL('image/png');
  link.click();
}

// ---------- CANVAS PNG 9:16 (1080x1920) PARA HISTORIAS DE INSTAGRAM ----------
function downloadStoryCardPNG(ownerName, msgObj, paletteColor) {
  const canvas = document.createElement('canvas');
  canvas.width = 1080;
  canvas.height = 1920;
  const ctx = canvas.getContext('2d');

  ctx.fillStyle = '#09090E';
  ctx.fillRect(0, 0, 1080, 1920);

  const glow = ctx.createRadialGradient(540, 760, 60, 540, 860, 720);
  glow.addColorStop(0, 'rgba(122, 61, 242, 0.36)');
  glow.addColorStop(0.55, 'rgba(36, 87, 229, 0.16)');
  glow.addColorStop(1, 'rgba(9, 9, 14, 0)');
  ctx.fillStyle = glow;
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
  ctx.fillStyle = '#0F1B42';
  ctx.fillRect(cardX, cardY, cardW, cardH);
  ctx.strokeStyle = '#FFFFFF';
  ctx.lineWidth = 5;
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
  ctx.lineWidth = 4.5;
  ctx.strokeStyle = (heartColor === '#FFFFFF' || heartColor === '#D8DFEC') ? '#7A3DF2' : '#FFFFFF';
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
  ctx.fillText('rynk.shaminket.com/paleta', 540, 1742);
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
  const topper = data.detalle_superior || prefs.topper || 'Estrella';
  const styleName = data.estilo_mensajes || prefs.style || 'Corazones sólidos';
  const unlocked = state.isOwner && isUnlockWindow();
  const messages = Array.isArray(data.mensajes) ? data.mensajes : [];
  const total = typeof data.total_mensajes === 'number' ? data.total_mensajes : messages.length;

  renderSceneStage({
    colorHex: data.color_paleta || PALETTE_COLORS[0].hex,
    topperId: topper,
    styleId: styleName,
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
      statusEl.innerHTML = '<strong>¡Candado abierto!</strong> Toca cualquier corazón flotante o ficha de abajo para leer el mensaje completo y exportarlo para tus historias.';
      unlockBanner.hidden = false;
      startFeb15Countdown();
    } else {
      statusEl.innerHTML = `Tienes <strong>${total} ${total === 1 ? 'mensaje sellado' : 'mensajes sellados'}</strong> flotando en órbita. Se desbloquean el <strong>14 de febrero</strong> con tu código de acceso.`;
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
  mountSwatches($('[data-color-swatches]'), state.selectedColor, (hex) => {
    state.selectedColor = hex;
    refreshBuilderScene();
  });

  mountPills($('[data-topper-pills]'), TOPPERS, state.selectedTopper, (id) => {
    state.selectedTopper = id;
    refreshBuilderScene();
  });

  mountPills($('[data-style-pills]'), CHARM_STYLES, state.selectedStyle, (id) => {
    state.selectedStyle = id;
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

    const submitBtn = $('[data-create-submit]');
    submitBtn.disabled = true;
    submitBtn.textContent = 'Creando tu paleta...';

    try {
      const id = generatePaletteId();
      const code = generateSecretCode();
      const payload = {
        nombre_dueno: nombre,
        color_paleta: state.selectedColor,
        detalle_superior: state.selectedTopper,
        estilo_mensajes: state.selectedStyle,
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

      window.history.replaceState({}, '', `${getCleanPath()}?id=${id}`);
      renderPaletteView();
      populateCodeModal(id, code);
    } catch (_) {
      showToast('No se pudo crear la paleta. Revisa tu conexión e intenta de nuevo.');
    } finally {
      submitBtn.disabled = false;
      submitBtn.textContent = '💜 Crear mi paleta';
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
      showPanel('sent');
      showToast('¡Mensaje sellado para el 14 de febrero!');
    } catch (_) {
      showToast('No se pudo enviar el mensaje. Intenta de nuevo.');
    } finally {
      sendBtn.disabled = false;
      sendBtn.textContent = '💜 Sellar mensaje secreto';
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
