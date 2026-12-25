import * as THREE from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';
// Opcional para futuras versiones con modelo .glb del astronauta o núcleo Rynk:
// import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';

const PALETTE = {
  space: 0x09090e,
  purpleDeep: 0x1f0d40,
  purpleEphemeral: 0x261052,
  purpleVibrant: 0x7a3df2,
  blueDeep: 0x0f1b42,
  blueVibrant: 0x2457e5,
  silver: 0xd8dfec,
  white: 0xffffff
};

const ALLOWED_CAPSULE_HEX = new Set(['#7A3DF2', '#2457E5', '#D8DFEC']);

function normalizeCapsuleHex(hex) {
  const upper = String(hex || '#7A3DF2').toUpperCase();
  return ALLOWED_CAPSULE_HEX.has(upper) ? upper : '#7A3DF2';
}

function createHeartGeometry(scale = 0.24, depth = 0.14) {
  const shape = new THREE.Shape();
  shape.moveTo(0, 0.25);
  shape.bezierCurveTo(0, 0.55, -0.45, 0.65, -0.5, 0.2);
  shape.bezierCurveTo(-0.55, -0.25, -0.1, -0.5, 0, -0.72);
  shape.bezierCurveTo(0.1, -0.5, 0.55, -0.25, 0.5, 0.2);
  shape.bezierCurveTo(0.45, 0.65, 0, 0.55, 0, 0.25);

  const geo = new THREE.ExtrudeGeometry(shape, {
    depth,
    bevelEnabled: true,
    bevelSegments: 4,
    steps: 1,
    bevelSize: 0.06,
    bevelThickness: 0.06
  });
  geo.center();
  geo.scale(scale, scale, scale);
  return geo;
}

export function initRynkScene({ container, initialCapsules = [], onSelectCapsule }) {
  if (!container) return null;

  const reducedMotion =
    window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;

  let renderer;
  try {
    renderer = new THREE.WebGLRenderer({
      antialias: true,
      alpha: true,
      powerPreference: 'high-performance'
    });
  } catch {
    return null;
  }

  renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
  renderer.setSize(container.clientWidth || 360, container.clientHeight || 420);
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = 1.15;
  container.appendChild(renderer.domElement);

  const scene = new THREE.Scene();
  scene.fog = new THREE.FogExp2(PALETTE.space, 0.055);

  const width = container.clientWidth || 360;
  const height = container.clientHeight || 420;
  const camera = new THREE.PerspectiveCamera(42, width / height, 0.1, 60);
  camera.position.set(0, 1.35, 6.2);

  const controls = new OrbitControls(camera, renderer.domElement);
  controls.enableDamping = true;
  controls.dampingFactor = 0.06;
  controls.enablePan = false;
  controls.minDistance = 4.2;
  controls.maxDistance = 8.6;
  controls.minPolarAngle = Math.PI * 0.24;
  controls.maxPolarAngle = Math.PI * 0.64;
  controls.target.set(0, 0.15, 0);
  controls.autoRotate = !reducedMotion;
  controls.autoRotateSpeed = 0.75;

  // Iluminación fría + acentos oficiales #7A3DF2 y #2457E5
  const ambientLight = new THREE.AmbientLight(PALETTE.silver, 0.62);
  scene.add(ambientLight);

  const hemiLight = new THREE.HemisphereLight(PALETTE.white, PALETTE.purpleDeep, 0.55);
  scene.add(hemiLight);

  const purpleLight = new THREE.PointLight(PALETTE.purpleVibrant, 18, 16, 1.6);
  purpleLight.position.set(2.8, 2.4, 3.2);
  scene.add(purpleLight);

  const blueLight = new THREE.PointLight(PALETTE.blueVibrant, 16, 16, 1.6);
  blueLight.position.set(-3.1, -0.6, 2.6);
  scene.add(blueLight);

  const rimLight = new THREE.PointLight(PALETTE.silver, 8, 14, 1.8);
  rimLight.position.set(0, 3.8, -3.2);
  scene.add(rimLight);

  // Grupo central: Constelación / Árbol orbital minimalista de Rynk
  const constellationGroup = new THREE.Group();
  scene.add(constellationGroup);

  const tiers = [
    { radius: 1.55, height: 1.18, y: -1.15, color: PALETTE.blueDeep, ringColor: PALETTE.blueVibrant },
    { radius: 1.18, height: 1.06, y: -0.22, color: PALETTE.purpleDeep, ringColor: PALETTE.purpleVibrant },
    { radius: 0.82, height: 0.94, y: 0.62, color: PALETTE.purpleEphemeral, ringColor: PALETTE.silver }
  ];

  const haloRings = [];

  tiers.forEach((tier, index) => {
    const coneGeo = new THREE.ConeGeometry(tier.radius, tier.height, 8, 1);
    const coneMat = new THREE.MeshStandardMaterial({
      color: tier.color,
      roughness: 0.36,
      metalness: 0.32,
      flatShading: true
    });
    const coneMesh = new THREE.Mesh(coneGeo, coneMat);
    coneMesh.position.y = tier.y;
    coneMesh.rotation.y = index * (Math.PI / 8);
    constellationGroup.add(coneMesh);

    const edgesGeo = new THREE.EdgesGeometry(coneGeo);
    const edgesMat = new THREE.LineBasicMaterial({
      color: tier.ringColor,
      transparent: true,
      opacity: 0.48
    });
    const edges = new THREE.LineSegments(edgesGeo, edgesMat);
    coneMesh.add(edges);

    const ringGeo = new THREE.TorusGeometry(tier.radius + 0.24, 0.014, 10, 72);
    const ringMat = new THREE.MeshBasicMaterial({
      color: tier.ringColor,
      transparent: true,
      opacity: 0.38
    });
    const ring = new THREE.Mesh(ringGeo, ringMat);
    ring.position.y = tier.y - tier.height * 0.38;
    ring.rotation.x = Math.PI / 2 + (index % 2 === 0 ? 0.08 : -0.08);
    constellationGroup.add(ring);
    haloRings.push(ring);
  });

  // Base orbital discreta
  const baseRingGeo = new THREE.TorusGeometry(1.92, 0.02, 12, 80);
  const baseRingMat = new THREE.MeshBasicMaterial({
    color: PALETTE.purpleVibrant,
    transparent: true,
    opacity: 0.28
  });
  const baseRing = new THREE.Mesh(baseRingGeo, baseRingMat);
  baseRing.position.y = -1.78;
  baseRing.rotation.x = Math.PI / 2;
  constellationGroup.add(baseRing);

  // Coronación: Corazón cristalino brillante de Rynk (#7A3DF2)
  const crownHeartGeo = createHeartGeometry(0.42, 0.22);
  const crownHeartMat = new THREE.MeshStandardMaterial({
    color: PALETTE.purpleVibrant,
    emissive: PALETTE.purpleVibrant,
    emissiveIntensity: 0.65,
    roughness: 0.16,
    metalness: 0.25
  });
  const crownHeart = new THREE.Mesh(crownHeartGeo, crownHeartMat);
  crownHeart.position.set(0, 1.56, 0);
  constellationGroup.add(crownHeart);

  const crownHaloGeo = new THREE.TorusGeometry(0.46, 0.014, 10, 48);
  const crownHaloMat = new THREE.MeshBasicMaterial({
    color: PALETTE.silver,
    transparent: true,
    opacity: 0.62
  });
  const crownHalo = new THREE.Mesh(crownHaloGeo, crownHaloMat);
  crownHalo.position.copy(crownHeart.position);
  crownHalo.rotation.x = Math.PI / 2.6;
  constellationGroup.add(crownHalo);

  // Campo de estrellas sutiles en #D8DFEC
  const starCount = 220;
  const starPositions = new Float32Array(starCount * 3);
  for (let i = 0; i < starCount; i += 1) {
    const r = 6.5 + Math.random() * 11;
    const theta = Math.random() * Math.PI * 2;
    const phi = Math.acos(2 * Math.random() - 1);
    starPositions[i * 3] = r * Math.sin(phi) * Math.cos(theta);
    starPositions[i * 3 + 1] = r * Math.cos(phi);
    starPositions[i * 3 + 2] = r * Math.sin(phi) * Math.sin(theta);
  }
  const starGeo = new THREE.BufferGeometry();
  starGeo.setAttribute('position', new THREE.BufferAttribute(starPositions, 3));
  const starMat = new THREE.PointsMaterial({
    color: PALETTE.silver,
    size: 0.055,
    transparent: true,
    opacity: 0.78,
    sizeAttenuation: true
  });
  const starField = new THREE.Points(starGeo, starMat);
  scene.add(starField);

  // Cápsulas / Planetas-Corazón interactivos
  const sharedCapsuleHeartGeo = createHeartGeometry(0.24, 0.14);
  const sharedCapsuleOrbitGeo = new THREE.TorusGeometry(0.26, 0.012, 8, 36);
  const capsulesGroup = new THREE.Group();
  scene.add(capsulesGroup);

  const capsuleEntries = [];
  const clickableMeshes = [];
  let selectedEntry = null;

  function computeSlotPosition(index, totalHint) {
    const goldenAngle = 2.3999632297;
    const angle = index * goldenAngle + 0.45;
    const layer = index % 3;
    const baseRadius = layer === 0 ? 1.88 : layer === 1 ? 1.48 : 1.12;
    const extraOffset = Math.floor(index / Math.max(totalHint, 8)) * 0.22;
    const radius = baseRadius + extraOffset;
    const y = layer === 0 ? -1.05 + (index % 2) * 0.22 : layer === 1 ? -0.14 + (index % 2) * 0.2 : 0.68;
    return {
      x: Math.cos(angle) * radius,
      y,
      z: Math.sin(angle) * radius,
      phase: index * 0.9
    };
  }

  function addCapsuleMesh(capsule, index, totalHint = 8, animatePop = false) {
    const safeHex = normalizeCapsuleHex(capsule.color);
    const colorNum = new THREE.Color(safeHex).getHex();

    const holder = new THREE.Group();
    const slot = computeSlotPosition(index, totalHint);
    holder.position.set(slot.x, slot.y, slot.z);

    const heartMat = new THREE.MeshStandardMaterial({
      color: colorNum,
      emissive: colorNum,
      emissiveIntensity: 0.32,
      roughness: 0.22,
      metalness: 0.28
    });

    const heartMesh = new THREE.Mesh(sharedCapsuleHeartGeo, heartMat);
    heartMesh.userData.capsuleId = capsule.id;
    holder.add(heartMesh);

    const ringMat = new THREE.MeshBasicMaterial({
      color: colorNum === PALETTE.silver ? PALETTE.purpleVibrant : PALETTE.silver,
      transparent: true,
      opacity: 0.68
    });
    const ringMesh = new THREE.Mesh(sharedCapsuleOrbitGeo, ringMat);
    ringMesh.rotation.x = Math.PI / 2.4;
    ringMesh.rotation.y = (index % 4) * 0.45;
    ringMesh.userData.capsuleId = capsule.id;
    holder.add(ringMesh);

    if (animatePop && !reducedMotion) {
      holder.scale.setScalar(0.15);
    }

    capsulesGroup.add(holder);

    const entry = {
      id: capsule.id,
      data: capsule,
      holder,
      heartMesh,
      ringMesh,
      baseY: slot.y,
      phase: slot.phase,
      targetScale: 1
    };

    capsuleEntries.push(entry);
    clickableMeshes.push(heartMesh, ringMesh);
    return entry;
  }

  initialCapsules.forEach((cap, idx) => addCapsuleMesh(cap, idx, initialCapsules.length, false));

  function highlightEntry(entry) {
    if (selectedEntry && selectedEntry !== entry) {
      selectedEntry.heartMesh.material.emissiveIntensity = 0.32;
      selectedEntry.targetScale = 1;
    }
    selectedEntry = entry || null;
    if (selectedEntry) {
      selectedEntry.heartMesh.material.emissiveIntensity = 0.95;
      selectedEntry.targetScale = 1.24;
    }
    if (reducedMotion) {
      renderFrame(0);
    }
  }

  // Raycasting táctil y de mouse (distingue toque limpio de arrastre)
  const raycaster = new THREE.Raycaster();
  const pointer = new THREE.Vector2();
  let pointerDownPos = null;

  function updatePointer(event) {
    const rect = renderer.domElement.getBoundingClientRect();
    pointer.x = ((event.clientX - rect.left) / rect.width) * 2 - 1;
    pointer.y = -((event.clientY - rect.top) / rect.height) * 2 + 1;
  }

  renderer.domElement.addEventListener('pointerdown', (e) => {
    pointerDownPos = { x: e.clientX, y: e.clientY };
  });

  renderer.domElement.addEventListener('pointerup', (e) => {
    if (!pointerDownPos) return;
    const dx = e.clientX - pointerDownPos.x;
    const dy = e.clientY - pointerDownPos.y;
    pointerDownPos = null;
    if (Math.hypot(dx, dy) > 10) return;

    updatePointer(e);
    raycaster.setFromCamera(pointer, camera);
    const hits = raycaster.intersectObjects(clickableMeshes, false);
    if (hits.length > 0) {
      const hitId = hits[0].object.userData.capsuleId;
      const found = capsuleEntries.find((item) => item.id === hitId);
      if (found) {
        highlightEntry(found);
        if (typeof onSelectCapsule === 'function') {
          onSelectCapsule(found.data);
        }
      }
    }
  });

  // Cursor pointer al pasar sobre una cápsula en escritorio
  renderer.domElement.addEventListener('pointermove', (e) => {
    if (e.pointerType !== 'mouse') return;
    updatePointer(e);
    raycaster.setFromCamera(pointer, camera);
    const hits = raycaster.intersectObjects(clickableMeshes, false);
    renderer.domElement.style.cursor = hits.length > 0 ? 'pointer' : 'grab';
  });

  /*
   * Función opcional lista para cargar un modelo .glb externo en el futuro
   * (por ejemplo, el astronauta Rynk o un núcleo personalizado):
   *
   * async function loadCustomGlbModel(url) {
   *   const loader = new GLTFLoader();
   *   const gltf = await loader.loadAsync(url);
   *   gltf.scene.position.set(0, -1.2, 0);
   *   gltf.scene.scale.setScalar(1);
   *   constellationGroup.add(gltf.scene);
   * }
   */

  // Ciclo de render con pausa automática al ocultar la pestaña
  const clock = new THREE.Clock();
  let rafId = null;
  let isPaused = false;

  function renderFrame(elapsed) {
    if (!reducedMotion) {
      crownHeart.rotation.y = elapsed * 0.65;
      crownHeart.position.y = 1.56 + Math.sin(elapsed * 1.8) * 0.06;
      crownHalo.rotation.z = elapsed * 0.45;
      starField.rotation.y = elapsed * 0.025;

      haloRings.forEach((ring, i) => {
        ring.rotation.z = elapsed * (i % 2 === 0 ? 0.16 : -0.14);
      });

      capsuleEntries.forEach((entry) => {
        entry.holder.position.y = entry.baseY + Math.sin(elapsed * 1.5 + entry.phase) * 0.07;
        entry.heartMesh.rotation.y = elapsed * 0.55 + entry.phase;
        entry.ringMesh.rotation.z = elapsed * 0.8 + entry.phase;
        const current = entry.holder.scale.x;
        const next = current + (entry.targetScale - current) * 0.12;
        entry.holder.scale.setScalar(next);
      });
    } else {
      capsuleEntries.forEach((entry) => {
        entry.holder.scale.setScalar(entry.targetScale);
      });
    }

    controls.update();
    renderer.render(scene, camera);
  }

  function animate() {
    if (isPaused) return;
    rafId = window.requestAnimationFrame(animate);
    renderFrame(clock.getElapsedTime());
  }

  function startLoop() {
    if (reducedMotion) {
      renderFrame(0);
      return;
    }
    if (!rafId) {
      isPaused = false;
      clock.start();
      animate();
    }
  }

  function stopLoop() {
    isPaused = true;
    if (rafId) {
      window.cancelAnimationFrame(rafId);
      rafId = null;
    }
  }

  document.addEventListener('visibilitychange', () => {
    if (document.hidden) {
      stopLoop();
    } else {
      startLoop();
    }
  });

  if (reducedMotion) {
    controls.addEventListener('change', () => renderFrame(0));
  }

  // Redimensionamiento responsivo sin distorsión
  const resizeObserver = new ResizeObserver(() => {
    const w = container.clientWidth;
    const h = container.clientHeight;
    if (!w || !h) return;
    camera.aspect = w / h;
    camera.updateProjectionMatrix();
    renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
    renderer.setSize(w, h);
    if (reducedMotion) renderFrame(0);
  });
  resizeObserver.observe(container);

  startLoop();

  return {
    addCapsule(capsule) {
      const entry = addCapsuleMesh(capsule, capsuleEntries.length, capsuleEntries.length + 1, true);
      highlightEntry(entry);
      return entry;
    },
    clearHighlight() {
      highlightEntry(null);
    },
    setInteractive(enabled) {
      controls.enabled = Boolean(enabled);
    }
  };
}
