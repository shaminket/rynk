import * as THREE from 'three';
import { OrbitControls } from 'three/addons/controls/OrbitControls.js';

const PALETTE = {
  black: 0x09090e,
  navy: 0x0f1b42,
  blue: 0x2457e5,
  purpleDeep: 0x1f0d40,
  purpleMid: 0x261052,
  purple: 0x7a3df2,
  silver: 0xd8dfec,
  white: 0xffffff
};

const COLOR_IMG_MAP = [
  ['morado_oscuro', '#1F0D40'],
  ['azul_oscuro', '#0F1B42'],
  ['morado', '#7A3DF2'],
  ['azul', '#2457E5'],
  ['plata', '#D8DFEC'],
  ['blanco', '#FFFFFF']
];

const POSE_IMG_MAP = [
  ['celebrando', 'Celebrando'],
  ['esperando', 'Esperando'],
  ['cansado', 'Cansado'],
  ['asustado', 'Asustado']
];

function createStudioEnvironment(renderer) {
  const pmrem = new THREE.PMREMGenerator(renderer);
  const envScene = new THREE.Scene();
  envScene.background = new THREE.Color(PALETTE.black);

  const panels = [
    { pos: [0, 6, 4], rot: [Math.PI / 4, 0, 0], size: [8, 4], color: PALETTE.white, intensity: 2.2 },
    { pos: [-7, 2, 2], rot: [0, Math.PI / 2.2, 0], size: [6, 5], color: PALETTE.purple, intensity: 3.4 },
    { pos: [7, 2, 2], rot: [0, -Math.PI / 2.2, 0], size: [6, 5], color: PALETTE.blue, intensity: 3.2 },
    { pos: [0, 3, -7], rot: [0, 0, 0], size: [8, 4], color: PALETTE.silver, intensity: 2.0 },
    { pos: [0, -6, 0], rot: [-Math.PI / 2, 0, 0], size: [10, 10], color: PALETTE.purpleDeep, intensity: 1.0 }
  ];

  panels.forEach((p) => {
    const geo = new THREE.PlaneGeometry(p.size[0], p.size[1]);
    const mat = new THREE.MeshBasicMaterial({
      color: new THREE.Color(p.color).multiplyScalar(p.intensity),
      side: THREE.DoubleSide
    });
    const mesh = new THREE.Mesh(geo, mat);
    mesh.position.set(...p.pos);
    mesh.rotation.set(...p.rot);
    envScene.add(mesh);
  });

  const envRT = pmrem.fromScene(envScene, 0.04);
  pmrem.dispose();
  return envRT.texture;
}

function createHeartShape() {
  const s = new THREE.Shape();
  s.moveTo(0, 0.24);
  s.bezierCurveTo(0, 0.56, -0.46, 0.68, -0.54, 0.2);
  s.bezierCurveTo(-0.6, -0.26, -0.14, -0.54, 0, -0.78);
  s.bezierCurveTo(0.14, -0.54, 0.6, -0.26, 0.54, 0.2);
  s.bezierCurveTo(0.46, 0.68, 0, 0.56, 0, 0.24);
  return s;
}

function createHeartGeometry(scale = 1, depth = 0.28, bevel = 0.14) {
  const geo = new THREE.ExtrudeGeometry(createHeartShape(), {
    depth,
    bevelEnabled: true,
    bevelSegments: 12,
    curveSegments: 42,
    steps: 2,
    bevelSize: bevel,
    bevelThickness: bevel * 1.1
  });
  geo.center();
  geo.scale(scale, scale, scale);
  geo.computeVertexNormals();
  return geo;
}

/* ==========================================================================
   PROTAGONISTA A: PALETA DE CORAZÓN 3D ULTRA DETALLADA (360° FRENTE + REVERSO)
   ========================================================================== */
function buildDetailedLollipop() {
  const group = new THREE.Group();

  // 1. Cuerpo principal en caramelo cristalino traslúcido (simétrico frente y espalda)
  const candyGeo = createHeartGeometry(1.48, 0.26, 0.14);
  const candyMat = new THREE.MeshPhysicalMaterial({
    color: PALETTE.purple,
    emissive: PALETTE.purpleDeep,
    emissiveIntensity: 0.22,
    roughness: 0.11,
    metalness: 0.04,
    clearcoat: 1.0,
    clearcoatRoughness: 0.05,
    transmission: 0.24,
    thickness: 0.9,
    ior: 1.48,
    envMapIntensity: 1.5
  });
  const candyMesh = new THREE.Mesh(candyGeo, candyMat);
  candyMesh.position.y = 0.62;
  candyMesh.castShadow = true;
  candyMesh.receiveShadow = true;
  group.add(candyMesh);

  // 2. Relieve espiral / veta de caramelo en AMBAS CARAS (frente +Z y reverso -Z)
  const swirlMat = new THREE.MeshPhysicalMaterial({
    color: PALETTE.blue,
    emissive: PALETTE.blue,
    emissiveIntensity: 0.28,
    roughness: 0.12,
    metalness: 0.12,
    clearcoat: 1.0,
    clearcoatRoughness: 0.06
  });

  function makeSwirlRibbon(zSign) {
    const pts = [];
    for (let i = 0; i <= 48; i += 1) {
      const t = i / 48;
      const angle = t * Math.PI * 3.4;
      const r = 0.06 + t * 0.44;
      const x = Math.cos(angle) * r * 1.05;
      const y = 0.66 + Math.sin(angle) * r * 0.88;
      const z = zSign * (0.41 - t * 0.045);
      pts.push(new THREE.Vector3(x, y, z));
    }
    const curve = new THREE.CatmullRomCurve3(pts);
    const tubeGeo = new THREE.TubeGeometry(curve, 56, 0.024, 10, false);
    const mesh = new THREE.Mesh(tubeGeo, swirlMat);
    return mesh;
  }

  const frontSwirl = makeSwirlRibbon(1);
  const backSwirl = makeSwirlRibbon(-1);
  group.add(frontSwirl, backSwirl);

  // 3. Costura lateral biselada de caramelo fundido recorriendo el contorno 360°
  const heartPts2D = createHeartShape().getPoints(64);
  const rimPts3D = heartPts2D.map((p) => new THREE.Vector3(p.x * 1.54, p.y * 1.54 + 0.68, 0));
  const rimCurve = new THREE.CatmullRomCurve3(rimPts3D, true);
  const rimGeo = new THREE.TubeGeometry(rimCurve, 84, 0.032, 10, true);
  const rimMat = new THREE.MeshPhysicalMaterial({
    color: PALETTE.silver,
    emissive: PALETTE.purple,
    emissiveIntensity: 0.18,
    roughness: 0.16,
    metalness: 0.35,
    clearcoat: 1.0
  });
  const rimMesh = new THREE.Mesh(rimGeo, rimMat);
  group.add(rimMesh);

  // 4. Collarín / Moño 3D minimalista en la base (360° completo)
  const collarGroup = new THREE.Group();
  collarGroup.position.set(0, -0.44, 0);

  const collarMat = new THREE.MeshPhysicalMaterial({
    color: PALETTE.silver,
    roughness: 0.28,
    metalness: 0.3,
    clearcoat: 0.5
  });
  const bowAccentMat = new THREE.MeshPhysicalMaterial({
    color: PALETTE.blue,
    emissive: PALETTE.navy,
    emissiveIntensity: 0.25,
    roughness: 0.22,
    metalness: 0.38,
    clearcoat: 0.8
  });

  const ring1 = new THREE.Mesh(new THREE.TorusGeometry(0.14, 0.048, 14, 32), collarMat);
  ring1.rotation.x = Math.PI / 2;
  collarGroup.add(ring1);

  const ring2 = new THREE.Mesh(new THREE.TorusGeometry(0.11, 0.032, 12, 28), bowAccentMat);
  ring2.position.y = -0.06;
  ring2.rotation.x = Math.PI / 2;
  collarGroup.add(ring2);

  // Lazos 3D simétricos del moño (visibles de frente y de espalda)
  [-1, 1].forEach((side) => {
    const loop = new THREE.Mesh(new THREE.TorusGeometry(0.14, 0.042, 12, 24), bowAccentMat);
    loop.position.set(side * 0.19, -0.02, 0);
    loop.scale.set(1.15, 0.72, 0.75);
    loop.rotation.z = side * -0.22;
    collarGroup.add(loop);

    const tailCurve = new THREE.CatmullRomCurve3([
      new THREE.Vector3(side * 0.07, -0.05, 0),
      new THREE.Vector3(side * 0.16, -0.22, side * 0.04),
      new THREE.Vector3(side * 0.22, -0.38, -side * 0.03)
    ]);
    const tail = new THREE.Mesh(new THREE.TubeGeometry(tailCurve, 16, 0.026, 8, false), collarMat);
    collarGroup.add(tail);
  });

  group.add(collarGroup);

  // 5. Palito 3D satinado blanco/plata con punta redondeada
  const stickMat = new THREE.MeshStandardMaterial({
    color: PALETTE.white,
    roughness: 0.28,
    metalness: 0.08
  });
  const stickShaft = new THREE.Mesh(new THREE.CylinderGeometry(0.062, 0.056, 1.85, 24), stickMat);
  stickShaft.position.set(0, -1.36, 0);
  stickShaft.castShadow = true;
  group.add(stickShaft);

  const stickTip = new THREE.Mesh(new THREE.SphereGeometry(0.056, 18, 14), stickMat);
  stickTip.position.set(0, -2.285, 0);
  group.add(stickTip);

  // Anillo metálico sutil cerca de la unión
  const stickSleeve = new THREE.Mesh(
    new THREE.CylinderGeometry(0.072, 0.068, 0.12, 20),
    collarMat
  );
  stickSleeve.position.set(0, -0.52, 0);
  group.add(stickSleeve);

  return {
    group,
    setColor(hex) {
      const c = new THREE.Color(hex || '#7A3DF2');
      candyMat.color.copy(c);
      const isLight = hex.toUpperCase() === '#FFFFFF' || hex.toUpperCase() === '#D8DFEC';
      candyMat.emissive.setHex(isLight ? PALETTE.purpleDeep : c.getHex());
      candyMat.emissiveIntensity = isLight ? 0.1 : 0.24;
      swirlMat.color.setHex(hex.toUpperCase() === '#2457E5' ? PALETTE.purple : PALETTE.blue);
      swirlMat.emissive.setHex(hex.toUpperCase() === '#2457E5' ? PALETTE.purple : PALETTE.blue);
    }
  };
}

/* ==========================================================================
   PROTAGONISTA B: ASTRONAUTA CHIBI 3D «RYNK» (MODELADO COMPLETO FRENTE + ESPALDA)
   ========================================================================== */
function buildDetailedRynkAstronaut() {
  const root = new THREE.Group();

  const suitBlack = new THREE.MeshStandardMaterial({
    color: PALETTE.black,
    roughness: 0.58,
    metalness: 0.16
  });
  const suitPurple = new THREE.MeshStandardMaterial({
    color: PALETTE.purpleDeep,
    roughness: 0.42,
    metalness: 0.24
  });
  const suitMidPurple = new THREE.MeshStandardMaterial({
    color: PALETTE.purpleMid,
    roughness: 0.38,
    metalness: 0.28
  });
  const accentBlue = new THREE.MeshStandardMaterial({
    color: PALETTE.blue,
    emissive: PALETTE.blue,
    emissiveIntensity: 0.22,
    roughness: 0.24,
    metalness: 0.52
  });
  const glowBlue = new THREE.MeshStandardMaterial({
    color: PALETTE.blue,
    emissive: PALETTE.blue,
    emissiveIntensity: 1.35,
    roughness: 0.18
  });
  const glowPurple = new THREE.MeshStandardMaterial({
    color: PALETTE.purple,
    emissive: PALETTE.purple,
    emissiveIntensity: 1.4,
    roughness: 0.18
  });
  const metalSilver = new THREE.MeshStandardMaterial({
    color: PALETTE.silver,
    roughness: 0.26,
    metalness: 0.62
  });
  const visorMat = new THREE.MeshPhysicalMaterial({
    color: PALETTE.black,
    emissive: PALETTE.purpleDeep,
    emissiveIntensity: 0.14,
    roughness: 0.04,
    metalness: 0.22,
    clearcoat: 1.0,
    clearcoatRoughness: 0.03,
    envMapIntensity: 2.2
  });
  const eyeMat = new THREE.MeshBasicMaterial({ color: PALETTE.white });

  // --- CABEZA / CASCO CHIBI ---
  const headGroup = new THREE.Group();
  headGroup.position.set(0, 0.72, 0);
  root.add(headGroup);

  const helmetShell = new THREE.Mesh(new THREE.SphereGeometry(0.54, 36, 28), suitBlack);
  helmetShell.castShadow = true;
  helmetShell.receiveShadow = true;
  headGroup.add(helmetShell);

  // Panel superior y trasero del casco en morado profundo
  const crownCap = new THREE.Mesh(
    new THREE.SphereGeometry(0.555, 28, 20, 0, Math.PI * 2, 0, Math.PI * 0.44),
    suitPurple
  );
  crownCap.rotation.x = -0.32;
  headGroup.add(crownCap);

  // Cresta trasera del casco (detalle 360°)
  const rearFin = new THREE.Mesh(new THREE.BoxGeometry(0.14, 0.34, 0.26), suitMidPurple);
  rearFin.position.set(0, 0.18, -0.44);
  rearFin.rotation.x = 0.28;
  headGroup.add(rearFin);

  const rearHelmetLight = new THREE.Mesh(new THREE.BoxGeometry(0.08, 0.14, 0.05), glowPurple);
  rearHelmetLight.position.set(0, 0.16, -0.56);
  headGroup.add(rearHelmetLight);

  // Visor panorámico curvo súper reflejante
  const visorDome = new THREE.Mesh(
    new THREE.SphereGeometry(0.47, 32, 24, -Math.PI * 0.42, Math.PI * 0.84, Math.PI * 0.24, Math.PI * 0.48),
    visorMat
  );
  visorDome.rotation.y = Math.PI / 2;
  visorDome.position.set(0, -0.02, 0.14);
  headGroup.add(visorDome);

  // Aro metálico azul vibrante rodeando el visor
  const visorRing = new THREE.Mesh(new THREE.TorusGeometry(0.39, 0.036, 14, 42), accentBlue);
  visorRing.position.set(0, -0.02, 0.39);
  visorRing.scale.set(1.06, 0.84, 1);
  headGroup.add(visorRing);

  // Ojos chibi luminosos dentro del visor (cambia con la pose)
  const leftEye = new THREE.Mesh(new THREE.SphereGeometry(0.048, 14, 12), eyeMat);
  const rightEye = new THREE.Mesh(new THREE.SphereGeometry(0.048, 14, 12), eyeMat);
  leftEye.position.set(-0.14, 0.01, 0.545);
  rightEye.position.set(0.14, 0.01, 0.545);
  leftEye.scale.set(1, 1.15, 0.35);
  rightEye.scale.set(1, 1.15, 0.35);
  headGroup.add(leftEye, rightEye);

  // Orejeras y antenas laterales detalladas
  [-1, 1].forEach((side) => {
    const earPod = new THREE.Group();
    earPod.position.set(side * 0.52, -0.02, -0.02);

    const earBase = new THREE.Mesh(new THREE.CylinderGeometry(0.15, 0.16, 0.12, 22), suitPurple);
    earBase.rotation.z = Math.PI / 2;
    earPod.add(earBase);

    const earGlowRing = new THREE.Mesh(
      new THREE.TorusGeometry(0.11, 0.018, 10, 24),
      side < 0 ? glowPurple : glowBlue
    );
    earGlowRing.position.x = side * 0.065;
    earGlowRing.rotation.y = Math.PI / 2;
    earPod.add(earGlowRing);

    const earCap = new THREE.Mesh(new THREE.CylinderGeometry(0.06, 0.06, 0.04, 16), metalSilver);
    earCap.position.x = side * 0.07;
    earCap.rotation.z = Math.PI / 2;
    earPod.add(earCap);

    // Antena lateral con punta luminosa
    const antennaStem = new THREE.Mesh(new THREE.CylinderGeometry(0.014, 0.02, 0.28, 10), metalSilver);
    antennaStem.position.set(side * 0.04, 0.22, -0.02);
    antennaStem.rotation.z = side * -0.18;
    earPod.add(antennaStem);

    const antennaTip = new THREE.Mesh(
      new THREE.SphereGeometry(0.036, 12, 10),
      side < 0 ? glowPurple : glowBlue
    );
    antennaTip.position.set(side * 0.068, 0.36, -0.02);
    earPod.add(antennaTip);

    headGroup.add(earPod);
  });

  // Cuello / aro hermético
  const neckRing = new THREE.Mesh(new THREE.TorusGeometry(0.27, 0.045, 12, 28), accentBlue);
  neckRing.position.set(0, 0.23, 0);
  neckRing.rotation.x = Math.PI / 2;
  root.add(neckRing);

  // --- TORSO ESPACIAL ---
  const torsoGroup = new THREE.Group();
  torsoGroup.position.set(0, -0.16, 0);
  root.add(torsoGroup);

  const torsoCore = new THREE.Mesh(new THREE.CapsuleGeometry(0.32, 0.3, 14, 24), suitBlack);
  torsoCore.castShadow = true;
  torsoCore.receiveShadow = true;
  torsoGroup.add(torsoCore);

  // Hombreras / armadura morada profunda
  [-1, 1].forEach((side) => {
    const pauldron = new THREE.Mesh(new THREE.SphereGeometry(0.17, 18, 14), suitPurple);
    pauldron.position.set(side * 0.31, 0.22, 0);
    pauldron.scale.set(1.1, 0.82, 1.05);
    torsoGroup.add(pauldron);
  });

  // Módulo de control frontal en el pecho
  const chestModule = new THREE.Group();
  chestModule.position.set(0, 0.06, 0.3);
  torsoGroup.add(chestModule);

  const chestBox = new THREE.Mesh(new THREE.BoxGeometry(0.32, 0.24, 0.1), suitPurple);
  chestModule.add(chestBox);

  const chestFrame = new THREE.Mesh(new THREE.BoxGeometry(0.34, 0.26, 0.04), metalSilver);
  chestFrame.position.z = -0.02;
  chestModule.add(chestFrame);

  // Botones/indicadores luminosos en el pecho
  const led1 = new THREE.Mesh(new THREE.SphereGeometry(0.024, 10, 10), glowBlue);
  led1.position.set(-0.08, 0.04, 0.055);
  const led2 = new THREE.Mesh(new THREE.SphereGeometry(0.024, 10, 10), glowPurple);
  led2.position.set(0, 0.04, 0.055);
  const led3 = new THREE.Mesh(new THREE.BoxGeometry(0.08, 0.032, 0.02), glowBlue);
  led3.position.set(0.075, 0.04, 0.055);
  const chestBar = new THREE.Mesh(new THREE.BoxGeometry(0.2, 0.026, 0.02), metalSilver);
  chestBar.position.set(0, -0.05, 0.055);
  chestModule.add(led1, led2, led3, chestBar);

  // Cinturón técnico + hebilla plateada + bolsillos laterales
  const belt = new THREE.Mesh(new THREE.CylinderGeometry(0.335, 0.335, 0.1, 28), suitMidPurple);
  belt.position.set(0, -0.22, 0);
  torsoGroup.add(belt);

  const buckle = new THREE.Mesh(new THREE.BoxGeometry(0.14, 0.11, 0.07), metalSilver);
  buckle.position.set(0, -0.22, 0.32);
  torsoGroup.add(buckle);

  [-1, 1].forEach((side) => {
    const pouch = new THREE.Mesh(new THREE.BoxGeometry(0.08, 0.12, 0.13), suitPurple);
    pouch.position.set(side * 0.34, -0.22, 0.04);
    torsoGroup.add(pouch);
  });

  // --- ESPALDA COMPLETA: MOCHILA ESPACIAL (TANQUE DE OXÍGENO 360°) ---
  const backpack = new THREE.Group();
  backpack.position.set(0, 0.04, -0.34);
  torsoGroup.add(backpack);

  // Carcasa principal biselada
  const packHousing = new THREE.Mesh(new THREE.BoxGeometry(0.5, 0.56, 0.24), suitPurple);
  packHousing.castShadow = true;
  backpack.add(packHousing);

  const packFrame = new THREE.Mesh(new THREE.BoxGeometry(0.54, 0.6, 0.14), suitBlack);
  packFrame.position.z = 0.05;
  backpack.add(packFrame);

  // Dos cilindros verticales de oxígeno con abrazaderas en #D8DFEC
  [-0.14, 0.14].forEach((xOff) => {
    const tank = new THREE.Mesh(new THREE.CylinderGeometry(0.095, 0.095, 0.46, 20), accentBlue);
    tank.position.set(xOff, 0.02, -0.11);
    tank.material = new THREE.MeshStandardMaterial({
      color: PALETTE.navy,
      roughness: 0.3,
      metalness: 0.48
    });
    backpack.add(tank);

    const tankTop = new THREE.Mesh(new THREE.SphereGeometry(0.095, 16, 12), accentBlue);
    tankTop.position.set(xOff, 0.25, -0.11);
    backpack.add(tankTop);

    [-0.1, 0.1].forEach((strapY) => {
      const strap = new THREE.Mesh(new THREE.TorusGeometry(0.102, 0.014, 8, 22), metalSilver);
      strap.position.set(xOff, strapY, -0.11);
      strap.rotation.x = Math.PI / 2;
      backpack.add(strap);
    });
  });

  // Indicador luminoso de nivel de oxígeno en la espalda
  const o2GaugeBg = new THREE.Mesh(new THREE.BoxGeometry(0.09, 0.28, 0.05), suitBlack);
  o2GaugeBg.position.set(0, 0.04, -0.16);
  backpack.add(o2GaugeBg);

  const o2Bar1 = new THREE.Mesh(new THREE.BoxGeometry(0.05, 0.09, 0.03), glowPurple);
  o2Bar1.position.set(0, 0.1, -0.185);
  const o2Bar2 = new THREE.Mesh(new THREE.BoxGeometry(0.05, 0.09, 0.03), glowBlue);
  o2Bar2.position.set(0, -0.02, -0.185);
  backpack.add(o2Bar1, o2Bar2);

  // Propulsores traseros detallados
  [-0.14, 0.14].forEach((xOff) => {
    const nozzle = new THREE.Mesh(new THREE.CylinderGeometry(0.05, 0.075, 0.12, 16), metalSilver);
    nozzle.position.set(xOff, -0.32, -0.06);
    backpack.add(nozzle);

    const nozzleCore = new THREE.Mesh(new THREE.SphereGeometry(0.042, 12, 10), glowBlue);
    nozzleCore.position.set(xOff, -0.37, -0.06);
    backpack.add(nozzleCore);
  });

  // Mangueras corrugadas curvas conectando mochila -> torso/pecho (360°)
  [-1, 1].forEach((side) => {
    const hoseCurve = new THREE.CatmullRomCurve3([
      new THREE.Vector3(side * 0.22, 0.16, -0.34),
      new THREE.Vector3(side * 0.39, 0.04, -0.12),
      new THREE.Vector3(side * 0.36, -0.04, 0.16),
      new THREE.Vector3(side * 0.15, 0.02, 0.3)
    ]);
    const hose = new THREE.Mesh(new THREE.TubeGeometry(hoseCurve, 28, 0.024, 10, false), suitBlack);
    torsoGroup.add(hose);

    // Anillos segmentados sobre la manguera
    for (let k = 1; k <= 6; k += 1) {
      const pt = hoseCurve.getPoint(k / 7);
      const tangent = hoseCurve.getTangent(k / 7);
      const rib = new THREE.Mesh(new THREE.TorusGeometry(0.027, 0.006, 6, 12), metalSilver);
      rib.position.copy(pt);
      rib.quaternion.setFromUnitVectors(new THREE.Vector3(0, 0, 1), tangent);
      torsoGroup.add(rib);
    }
  });

  // --- BRAZOS ARTICULADOS + GUANTES ---
  function buildArm(side) {
    const armPivot = new THREE.Group();
    armPivot.position.set(side * 0.36, 0.14, 0);

    const upperArm = new THREE.Mesh(new THREE.CapsuleGeometry(0.105, 0.22, 10, 16), suitBlack);
    upperArm.position.set(side * 0.08, -0.14, 0);
    upperArm.rotation.z = side * 0.32;
    upperArm.castShadow = true;
    armPivot.add(upperArm);

    const elbowPad = new THREE.Mesh(new THREE.SphereGeometry(0.11, 14, 12), suitPurple);
    elbowPad.position.set(side * 0.14, -0.26, 0);
    armPivot.add(elbowPad);

    const wristCuff = new THREE.Mesh(new THREE.TorusGeometry(0.095, 0.022, 10, 20), accentBlue);
    wristCuff.position.set(side * 0.18, -0.36, 0.04);
    wristCuff.rotation.x = Math.PI / 2;
    armPivot.add(wristCuff);

    const glove = new THREE.Mesh(new THREE.SphereGeometry(0.115, 16, 14), suitPurple);
    glove.position.set(side * 0.2, -0.46, 0.06);
    glove.scale.set(0.95, 1.05, 0.9);
    armPivot.add(glove);

    const thumb = new THREE.Mesh(new THREE.SphereGeometry(0.048, 12, 10), suitPurple);
    thumb.position.set(side * 0.12, -0.45, 0.13);
    armPivot.add(thumb);

    return armPivot;
  }

  const leftArm = buildArm(-1);
  const rightArm = buildArm(1);
  torsoGroup.add(leftArm, rightArm);

  // --- PIERNAS + RODILLERAS + BOTAS CON SUELA DETALLADA ---
  function buildLeg(side) {
    const legPivot = new THREE.Group();
    legPivot.position.set(side * 0.16, -0.42, 0);

    const legShaft = new THREE.Mesh(new THREE.CapsuleGeometry(0.115, 0.28, 10, 18), suitBlack);
    legShaft.position.set(0, -0.18, 0);
    legShaft.castShadow = true;
    legPivot.add(legShaft);

    const kneePad = new THREE.Mesh(new THREE.SphereGeometry(0.095, 14, 12), suitPurple);
    kneePad.position.set(0, -0.18, 0.09);
    kneePad.scale.set(1, 0.88, 0.6);
    legPivot.add(kneePad);

    const ankleRing = new THREE.Mesh(new THREE.TorusGeometry(0.11, 0.02, 10, 20), accentBlue);
    ankleRing.position.set(0, -0.34, 0);
    ankleRing.rotation.x = Math.PI / 2;
    legPivot.add(ankleRing);

    // Bota espacial con suela moldeada (también detallada por debajo)
    const bootUpper = new THREE.Mesh(new THREE.CapsuleGeometry(0.115, 0.12, 10, 16), suitPurple);
    bootUpper.position.set(0, -0.42, 0.06);
    bootUpper.rotation.x = Math.PI / 2;
    bootUpper.castShadow = true;
    legPivot.add(bootUpper);

    const bootSole = new THREE.Mesh(new THREE.BoxGeometry(0.24, 0.07, 0.34), metalSilver);
    bootSole.position.set(0, -0.5, 0.06);
    legPivot.add(bootSole);

    // Relieve de suela por debajo (visible al inclinar la cámara)
    [-0.08, 0.06, 0.18].forEach((zRidge) => {
      const tread = new THREE.Mesh(new THREE.BoxGeometry(0.21, 0.025, 0.05), suitBlack);
      tread.position.set(0, -0.54, zRidge);
      legPivot.add(tread);
    });

    return legPivot;
  }

  const leftLeg = buildLeg(-1);
  const rightLeg = buildLeg(1);
  torsoGroup.add(leftLeg, rightLeg);

  let currentPose = 'Celebrando';

  function applyPose(poseName, t) {
    currentPose = poseName || 'Celebrando';
    const sway = Math.sin(t * 2.1) * 0.08;

    if (currentPose === 'Celebrando') {
      leftArm.rotation.set(-0.35, 0, -2.35 + sway);
      rightArm.rotation.set(-0.35, 0, 2.35 - sway);
      headGroup.rotation.set(-0.06, -0.18 + Math.sin(t * 1.3) * 0.08, 0.06);
      leftEye.scale.set(1.15, 0.65, 0.35);
      rightEye.scale.set(1.15, 0.65, 0.35);
    } else if (currentPose === 'Esperando') {
      leftArm.rotation.set(-0.65, 0.2, -0.35 + sway * 0.4);
      rightArm.rotation.set(-0.65, -0.2, 0.35 - sway * 0.4);
      headGroup.rotation.set(0.05, -0.22 + Math.sin(t * 0.9) * 0.06, -0.04);
      leftEye.scale.set(1, 1.1, 0.35);
      rightEye.scale.set(1, 1.1, 0.35);
    } else if (currentPose === 'Cansado') {
      leftArm.rotation.set(0.12, 0, -0.12 + sway * 0.25);
      rightArm.rotation.set(0.12, 0, 0.12 - sway * 0.25);
      headGroup.rotation.set(0.24, -0.12, 0.08);
      leftEye.scale.set(1.15, 0.42, 0.35);
      rightEye.scale.set(1.15, 0.42, 0.35);
    } else {
      // Asustado
      leftArm.rotation.set(-0.9, 0.3, -1.65 + Math.sin(t * 9) * 0.06);
      rightArm.rotation.set(-0.9, -0.3, 1.65 - Math.sin(t * 9) * 0.06);
      headGroup.rotation.set(-0.12, -0.1 + Math.sin(t * 8) * 0.05, 0);
      leftEye.scale.set(1.25, 1.45, 0.35);
      rightEye.scale.set(1.25, 1.45, 0.35);
    }

    leftLeg.rotation.x = Math.sin(t * 1.6) * 0.12;
    rightLeg.rotation.x = -Math.sin(t * 1.6) * 0.12;
  }

  return {
    root,
    setPose(poseName) {
      currentPose = poseName || 'Celebrando';
      applyPose(currentPose, 0);
    },
    update(elapsed) {
      applyPose(currentPose, elapsed);
    }
  };
}

/* ==========================================================================
   CHARMS 3D ORBITANDO EN 360° (CORAZONES / CARTAS / CRISTALES)
   ========================================================================== */
function createCharmMesh(styleName, hexColor, isUnlocked) {
  const safeColor = new THREE.Color(hexColor || '#7A3DF2');
  const group = new THREE.Group();

  if (styleName === 'Cartas') {
    const envMat = new THREE.MeshPhysicalMaterial({
      color: PALETTE.navy,
      emissive: isUnlocked ? PALETTE.purple : PALETTE.navy,
      emissiveIntensity: isUnlocked ? 0.32 : 0.12,
      roughness: 0.24,
      metalness: 0.22,
      clearcoat: 0.7
    });
    const body = new THREE.Mesh(new THREE.BoxGeometry(0.36, 0.24, 0.07), envMat);
    group.add(body);

    const trimMat = new THREE.MeshStandardMaterial({ color: PALETTE.silver, roughness: 0.3, metalness: 0.4 });
    const trim = new THREE.Mesh(new THREE.BoxGeometry(0.38, 0.26, 0.04), trimMat);
    group.add(trim);

    // Sello por frente y espalda
    const sealMat = new THREE.MeshStandardMaterial({
      color: safeColor,
      emissive: safeColor,
      emissiveIntensity: 0.55,
      roughness: 0.2
    });
    [-0.04, 0.04].forEach((zOff) => {
      const seal = new THREE.Mesh(new THREE.CylinderGeometry(0.048, 0.048, 0.02, 16), sealMat);
      seal.rotation.x = Math.PI / 2;
      seal.position.z = zOff;
      group.add(seal);
    });
  } else if (styleName === 'Cristales') {
    const crystalMat = new THREE.MeshPhysicalMaterial({
      color: safeColor,
      emissive: safeColor,
      emissiveIntensity: isUnlocked ? 0.45 : 0.24,
      roughness: 0.08,
      metalness: 0.15,
      clearcoat: 1.0,
      transmission: 0.32,
      thickness: 0.5
    });
    const oct = new THREE.Mesh(new THREE.OctahedronGeometry(0.22, 0), crystalMat);
    oct.scale.set(0.85, 1.35, 0.85);
    group.add(oct);

    const edges = new THREE.LineSegments(
      new THREE.EdgesGeometry(oct.geometry),
      new THREE.LineBasicMaterial({ color: PALETTE.white, transparent: true, opacity: 0.55 })
    );
    edges.scale.copy(oct.scale);
    group.add(edges);
  } else {
    // Corazones 3D con anillo orbital
    const heartGeo = createHeartGeometry(0.26, 0.14, 0.07);
    const heartMat = new THREE.MeshPhysicalMaterial({
      color: safeColor,
      emissive: safeColor,
      emissiveIntensity: isUnlocked ? 0.45 : 0.25,
      roughness: 0.14,
      metalness: 0.12,
      clearcoat: 1.0
    });
    const heart = new THREE.Mesh(heartGeo, heartMat);
    group.add(heart);

    const orbit = new THREE.Mesh(
      new THREE.TorusGeometry(0.26, 0.012, 8, 30),
      new THREE.MeshBasicMaterial({ color: PALETTE.silver, transparent: true, opacity: 0.7 })
    );
    orbit.rotation.x = Math.PI / 2.4;
    group.add(orbit);
  }

  return group;
}

/* ==========================================================================
   INICIALIZADOR PRINCIPAL + PUENTE AUTOMÁTICO CON docs/js/paleta.js
   ========================================================================== */
function initPaleta3D() {
  const container = document.getElementById('paletaCanvasHost');
  const stageFrame = document.getElementById('stage3dFrame');
  const fallbackEl = document.getElementById('stageFallback');
  const toggleBtn = document.getElementById('stageInteractionToggle');
  const resetBtn = document.getElementById('stageResetCamera');
  const stageHint = document.getElementById('stageHint');

  if (!container) return;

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
    if (fallbackEl) fallbackEl.classList.add('is-visible');
    return;
  }

  renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
  renderer.setSize(container.clientWidth || 360, container.clientHeight || 420);
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = 1.18;
  renderer.outputColorSpace = THREE.SRGBColorSpace;
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFSoftShadowMap;
  container.appendChild(renderer.domElement);

  const scene = new THREE.Scene();
  scene.environment = createStudioEnvironment(renderer);

  const width = container.clientWidth || 360;
  const height = container.clientHeight || 420;
  const camera = new THREE.PerspectiveCamera(38, width / height, 0.1, 60);
  const defaultCamPos = new THREE.Vector3(0, 0.55, 6.1);
  camera.position.copy(defaultCamPos);

  const controls = new OrbitControls(camera, renderer.domElement);
  controls.enableDamping = true;
  controls.dampingFactor = 0.06;
  controls.enablePan = false;
  controls.minDistance = 3.8;
  controls.maxDistance = 8.4;
  controls.minPolarAngle = Math.PI * 0.22;
  controls.maxPolarAngle = Math.PI * 0.72;
  controls.target.set(0, -0.05, 0);
  controls.autoRotate = !reducedMotion;
  controls.autoRotateSpeed = 0.85;

  // Iluminación cinematográfica 360° (frente, laterales y espalda)
  const hemi = new THREE.HemisphereLight(PALETTE.silver, PALETTE.purpleDeep, 0.72);
  scene.add(hemi);

  const keyLight = new THREE.DirectionalLight(PALETTE.white, 1.75);
  keyLight.position.set(2.5, 4.5, 4.5);
  keyLight.castShadow = true;
  keyLight.shadow.mapSize.set(1024, 1024);
  keyLight.shadow.bias = -0.0005;
  scene.add(keyLight);

  const rimLeftPurple = new THREE.PointLight(PALETTE.purple, 22, 16, 1.5);
  rimLeftPurple.position.set(-3.8, 1.8, 1.2);
  scene.add(rimLeftPurple);

  const rimRightBlue = new THREE.PointLight(PALETTE.blue, 20, 16, 1.5);
  rimRightBlue.position.set(3.8, 1.4, 1.6);
  scene.add(rimRightBlue);

  const backFill = new THREE.DirectionalLight(PALETTE.silver, 1.25);
  backFill.position.set(-1.5, 2.2, -4.8);
  scene.add(backFill);

  const backAccentPurple = new THREE.PointLight(PALETTE.purple, 14, 14, 1.6);
  backAccentPurple.position.set(1.8, -0.4, -3.6);
  scene.add(backAccentPurple);

  // Grupo principal (Paleta + Astronauta Rynk)
  const heroGroup = new THREE.Group();
  scene.add(heroGroup);

  const lollipop = buildDetailedLollipop();
  lollipop.group.position.set(-0.62, 0.28, 0);
  lollipop.group.rotation.z = 0.14;
  heroGroup.add(lollipop.group);

  const rynk = buildDetailedRynkAstronaut();
  rynk.root.position.set(0.95, -0.42, 0.22);
  rynk.root.rotation.y = -0.34;
  rynk.root.scale.setScalar(0.92);
  heroGroup.add(rynk.root);

  // Plataforma orbital espacial sutil debajo de ambos protagonistas
  const baseDisc = new THREE.Mesh(
    new THREE.RingGeometry(1.55, 1.64, 64),
    new THREE.MeshBasicMaterial({
      color: PALETTE.purple,
      side: THREE.DoubleSide,
      transparent: true,
      opacity: 0.36
    })
  );
  baseDisc.rotation.x = Math.PI / 2;
  baseDisc.position.y = -2.02;
  heroGroup.add(baseDisc);

  const innerRing = new THREE.Mesh(
    new THREE.RingGeometry(1.12, 1.16, 64),
    new THREE.MeshBasicMaterial({
      color: PALETTE.blue,
      side: THREE.DoubleSide,
      transparent: true,
      opacity: 0.34
    })
  );
  innerRing.rotation.x = Math.PI / 2;
  innerRing.position.y = -2.02;
  heroGroup.add(innerRing);

  // Estrellas 3D en profundidad
  const starCount = 190;
  const starPositions = new Float32Array(starCount * 3);
  for (let i = 0; i < starCount; i += 1) {
    const r = 6.2 + Math.random() * 10;
    const theta = Math.random() * Math.PI * 2;
    const phi = Math.acos(2 * Math.random() - 1);
    starPositions[i * 3] = r * Math.sin(phi) * Math.cos(theta);
    starPositions[i * 3 + 1] = r * Math.cos(phi);
    starPositions[i * 3 + 2] = r * Math.sin(phi) * Math.sin(theta);
  }
  const starGeo = new THREE.BufferGeometry();
  starGeo.setAttribute('position', new THREE.BufferAttribute(starPositions, 3));
  const starPoints = new THREE.Points(
    starGeo,
    new THREE.PointsMaterial({
      color: PALETTE.silver,
      size: 0.055,
      transparent: true,
      opacity: 0.78
    })
  );
  scene.add(starPoints);

  // Charms 3D interactivos en 360° alrededor de la paleta
  const charmsGroup = new THREE.Group();
  heroGroup.add(charmsGroup);
  let charmEntries = [];
  let clickableMeshes = [];
  let currentStyle = 'Corazones';

  function rebuildCharms3D(items) {
    while (charmsGroup.children.length) {
      charmsGroup.remove(charmsGroup.children[0]);
    }
    charmEntries = [];
    clickableMeshes = [];

    const sourceList =
      items && items.length > 0
        ? items
        : [
            { color: '#7A3DF2', unlocked: false, button: null },
            { color: '#2457E5', unlocked: false, button: null },
            { color: '#D8DFEC', unlocked: false, button: null },
            { color: '#7A3DF2', unlocked: false, button: null },
            { color: '#2457E5', unlocked: false, button: null }
          ];

    const count = Math.min(sourceList.length, 16);
    for (let i = 0; i < count; i += 1) {
      const item = sourceList[i];
      const meshGroup = createCharmMesh(currentStyle, item.color, item.unlocked);
      const angle = (i / count) * Math.PI * 2 + 0.4;
      const radius = 2.08 + (i % 2) * 0.28;
      const baseY = -0.35 + ((i % 3) - 1) * 0.72;
      meshGroup.position.set(Math.cos(angle) * radius, baseY, Math.sin(angle) * radius);
      meshGroup.userData.charmIndex = i;
      meshGroup.traverse((obj) => {
        if (obj.isMesh) {
          obj.userData.charmIndex = i;
          clickableMeshes.push(obj);
        }
      });
      charmsGroup.add(meshGroup);
      charmEntries.push({
        group: meshGroup,
        baseY,
        phase: i * 0.9,
        button: item.button || null
      });
    }
  }

  // Raycaster para tocar cualquier charm 3D en 360°
  const raycaster = new THREE.Raycaster();
  const pointer = new THREE.Vector2();
  let pointerStart = null;

  function setPointer(e) {
    const rect = renderer.domElement.getBoundingClientRect();
    pointer.x = ((e.clientX - rect.left) / rect.width) * 2 - 1;
    pointer.y = -((e.clientY - rect.top) / rect.height) * 2 + 1;
  }

  renderer.domElement.addEventListener('pointerdown', (e) => {
    pointerStart = { x: e.clientX, y: e.clientY };
  });

  renderer.domElement.addEventListener('pointerup', (e) => {
    if (!pointerStart) return;
    const dist = Math.hypot(e.clientX - pointerStart.x, e.clientY - pointerStart.y);
    pointerStart = null;
    if (dist > 10) return;

    setPointer(e);
    raycaster.setFromCamera(pointer, camera);
    const hits = raycaster.intersectObjects(clickableMeshes, false);
    if (hits.length > 0) {
      const idx = hits[0].object.userData.charmIndex;
      const entry = charmEntries[idx];
      if (entry) {
        entry.group.scale.setScalar(1.32);
        if (entry.button) {
          entry.button.click();
        }
      }
    }
  });

  // Sincronización en vivo con docs/js/paleta.js (sin modificar paleta.js)
  const legacyPaletaImg = document.querySelector('[data-lollipop-img]');
  const legacyRynkImg = document.querySelector('[data-astro-img]');
  const legacyOrbitPreview = document.querySelector('[data-orbit-preview]');
  const legacyCharmsGrid = document.querySelector('[data-charms-grid]');

  function syncColorFromLegacy() {
    const src = (legacyPaletaImg?.getAttribute('src') || '').toLowerCase();
    for (const [token, hex] of COLOR_IMG_MAP) {
      if (src.includes(token)) {
        lollipop.setColor(hex);
        return;
      }
    }
    lollipop.setColor('#7A3DF2');
  }

  function syncPoseFromLegacy() {
    const src = (legacyRynkImg?.getAttribute('src') || '').toLowerCase();
    for (const [token, pose] of POSE_IMG_MAP) {
      if (src.includes(token)) {
        rynk.setPose(pose);
        return;
      }
    }
    rynk.setPose('Celebrando');
  }

  function syncStyleAndCharms() {
    if (legacyOrbitPreview && legacyOrbitPreview.innerHTML) {
      if (legacyOrbitPreview.innerHTML.includes('<rect')) currentStyle = 'Cartas';
      else if (legacyOrbitPreview.innerHTML.includes('<polygon')) currentStyle = 'Cristales';
      else currentStyle = 'Corazones';
    }
    const buttons = legacyCharmsGrid
      ? Array.from(legacyCharmsGrid.querySelectorAll('.charm-pill'))
      : [];
    const items = buttons.map((btn) => {
      const fillMatch = btn.innerHTML.match(/fill="(#[0-9A-Fa-f]{6})"/);
      return {
        color: fillMatch ? fillMatch[1] : '#7A3DF2',
        unlocked: btn.classList.contains('is-unlocked'),
        button: btn
      };
    });
    rebuildCharms3D(items);
  }

  syncColorFromLegacy();
  syncPoseFromLegacy();
  syncStyleAndCharms();

  if (legacyPaletaImg) {
    new MutationObserver(syncColorFromLegacy).observe(legacyPaletaImg, {
      attributes: true,
      attributeFilter: ['src']
    });
  }
  if (legacyRynkImg) {
    new MutationObserver(syncPoseFromLegacy).observe(legacyRynkImg, {
      attributes: true,
      attributeFilter: ['src']
    });
  }
  if (legacyOrbitPreview) {
    new MutationObserver(syncStyleAndCharms).observe(legacyOrbitPreview, {
      childList: true,
      subtree: true
    });
  }
  if (legacyCharmsGrid) {
    new MutationObserver(syncStyleAndCharms).observe(legacyCharmsGrid, {
      childList: true,
      subtree: true
    });
  }

  // Botón táctil anti-bloqueo de scroll en móvil + botón centrar vista
  if (toggleBtn && stageFrame) {
    let interactive3d = true;
    toggleBtn.addEventListener('click', () => {
      interactive3d = !interactive3d;
      toggleBtn.setAttribute('aria-pressed', String(interactive3d));
      toggleBtn.textContent = interactive3d ? '3D 360°' : 'Desplazar';
      stageFrame.classList.toggle('is-scroll-mode', !interactive3d);
      controls.enabled = interactive3d;
      if (stageHint) {
        stageHint.textContent = interactive3d
          ? 'Gira 360° para ver frente y espalda · Toca un mensaje 3D'
          : 'Desplazamiento libre · Toca «Desplazar» para girar el 3D';
      }
    });
  }

  if (resetBtn) {
    resetBtn.addEventListener('click', () => {
      camera.position.copy(defaultCamPos);
      controls.target.set(0, -0.05, 0);
      controls.update();
    });
  }

  // Loop de animación 60fps con pausa en segundo plano y soporte reduced-motion
  const clock = new THREE.Clock();
  let rafId = null;
  let paused = false;

  function renderOnce(elapsed) {
    if (!reducedMotion) {
      rynk.root.position.y = -0.42 + Math.sin(elapsed * 1.9) * 0.09;
      lollipop.group.position.y = 0.28 + Math.sin(elapsed * 1.4 + 0.6) * 0.05;
      rynk.update(elapsed);
      starPoints.rotation.y = elapsed * 0.025;

      charmEntries.forEach((entry) => {
        entry.group.position.y = entry.baseY + Math.sin(elapsed * 1.6 + entry.phase) * 0.08;
        entry.group.rotation.y = elapsed * 0.65 + entry.phase;
        const sc = entry.group.scale.x;
        if (sc > 1.001) {
          entry.group.scale.setScalar(sc + (1 - sc) * 0.14);
        }
      });
    }
    controls.update();
    renderer.render(scene, camera);
  }

  function animate() {
    if (paused) return;
    rafId = window.requestAnimationFrame(animate);
    renderOnce(clock.getElapsedTime());
  }

  function start() {
    if (reducedMotion) {
      renderOnce(0);
      return;
    }
    if (!rafId) {
      paused = false;
      clock.start();
      animate();
    }
  }

  function stop() {
    paused = true;
    if (rafId) {
      window.cancelAnimationFrame(rafId);
      rafId = null;
    }
  }

  document.addEventListener('visibilitychange', () => {
    if (document.hidden) stop();
    else start();
  });

  if (reducedMotion) {
    controls.addEventListener('change', () => renderOnce(0));
  }

  const ro = new ResizeObserver(() => {
    const w = container.clientWidth;
    const h = container.clientHeight;
    if (!w || !h) return;
    camera.aspect = w / h;
    camera.updateProjectionMatrix();
    renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
    renderer.setSize(w, h);
    if (reducedMotion) renderOnce(0);
  });
  ro.observe(container);

  start();
}

// Cuenta regresiva visual hacia el 1 de febrero (o 14 de febrero durante ventana activa)
function initFebCountdown() {
  const labelEl = document.getElementById('febCountdownLabel');
  const dEl = document.getElementById('febDays');
  const hEl = document.getElementById('febHours');
  const mEl = document.getElementById('febMins');
  const sEl = document.getElementById('febSecs');
  if (!dEl || !hEl || !mEl || !sEl) return;

  function getTarget() {
    const now = new Date();
    const year = now.getFullYear();
    const feb1 = new Date(year, 1, 1, 0, 0, 0);
    const feb14 = new Date(year, 1, 14, 0, 0, 0);
    const feb16 = new Date(year, 1, 16, 0, 0, 0);

    if (now < feb1) {
      return { date: feb1, label: 'Apertura de Paleta de Corazón · 1 de febrero' };
    }
    if (now < feb14) {
      return { date: feb14, label: 'Desbloqueo de mensajes · 14 de febrero' };
    }
    if (now < feb16) {
      return { date: feb16, label: '¡Mensajes desbloqueados! Cierre el 15 de febrero' };
    }
    return {
      date: new Date(year + 1, 1, 1, 0, 0, 0),
      label: 'Próxima apertura de Paleta de Corazón · 1 de febrero'
    };
  }

  function tick() {
    const { date, label } = getTarget();
    if (labelEl) labelEl.textContent = label;
    const diff = Math.max(0, date.getTime() - Date.now());
    const days = Math.floor(diff / 86400000);
    const hours = Math.floor((diff % 86400000) / 3600000);
    const mins = Math.floor((diff % 3600000) / 60000);
    const secs = Math.floor((diff % 60000) / 1000);
    dEl.textContent = String(days).padStart(2, '0');
    hEl.textContent = String(hours).padStart(2, '0');
    mEl.textContent = String(mins).padStart(2, '0');
    sEl.textContent = String(secs).padStart(2, '0');
  }

  tick();
  window.setInterval(tick, 1000);
}

initPaleta3D();
initFebCountdown();
