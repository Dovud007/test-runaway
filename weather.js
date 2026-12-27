/* Погода: зимой снегопад и снежки по клику, весной лепестки, светлячки и цветы, летом пузыри, блики на море и пляжный мяч, осенью листопад и жёлуди; салют после входа. */

const rand = (a, b) => a + Math.random() * (b - a);
let wind = 0;   // ветер от движения мыши, сам затихает
addEventListener('pointermove', (e) => { wind = clamp(wind + e.movementX * 0.6, -90, 90); });

/* Холст, который сам подстраивается под размер и чёткость экрана. */
class Sheet {
  constructor(id) {
    this.node = $(id);
    this.g = this.node.getContext('2d');
    this.size = new ResizeObserver(() => this.fit()); this.size.observe(this.node);
    this.fit();
  }
  close() { this.size.disconnect(); }   // холст займёт другая погода
  fit() {
    const k = Math.min(devicePixelRatio || 1, 2);
    this.w = this.node.clientWidth; this.h = this.node.clientHeight;
    this.node.width = Math.round(this.w * k); this.node.height = Math.round(this.h * k);
    this.g.setTransform(k, 0, 0, k, 0, 0);
    this.onfit?.();
  }
  clear() { this.g.clearRect(0, 0, this.w, this.h); }
}

/* Снегопад. density — снежинок на 10 000 точек; crystals — доля узорных. */
class Snowfall extends Sheet {
  constructor(id, o) { super(id); this.o = o; this.onfit = () => this.fill(); this.fill(); }
  fill() {
    const want = Math.round((this.w * this.h / 1e4) * this.o.density);
    this.flakes = Array.from({ length: want }, () => this.flake(rand(-10, this.h)));
  }
  flake(y) {
    const near = Math.random();
    const [r0, r1] = this.o.size, crystal = Math.random() < (this.o.crystals || 0);
    return { x: rand(0, this.w), y, near, crystal, r: lerp(r0, r1, near) * (crystal ? 2.6 : 1), v: lerp(18, 52, near) * this.o.speed, sway: rand(6, 20), phase: rand(0, 6.28), spin: rand(-0.8, 0.8) };
  }
  draw(now, dt) {
    const { g, o } = this;
    this.clear();
    g.fillStyle = g.strokeStyle = o.color;
    g.lineCap = 'round';
    for (const f of this.flakes) {
      f.y += f.v * dt;
      f.x += (wind * (0.3 + f.near) + Math.sin(now / 1100 + f.phase) * f.sway) * dt;
      if (f.y > this.h + 12) Object.assign(f, this.flake(-12));
      if (f.x < -12) f.x = this.w + 12; else if (f.x > this.w + 12) f.x = -12;
      g.globalAlpha = o.alpha * (0.45 + 0.55 * f.near);
      g.beginPath();
      if (f.crystal) {
        g.lineWidth = Math.max(0.8, f.r * 0.16);
        const a0 = f.phase + (now / 1000) * f.spin;
        for (let i = 0; i < 6; i++) {
          const a = a0 + (i * Math.PI) / 3, c = Math.cos(a), s = Math.sin(a), m = f.r * 0.58;
          g.moveTo(f.x, f.y); g.lineTo(f.x + c * f.r, f.y + s * f.r);
          for (const b of [a - 0.8, a + 0.8]) { g.moveTo(f.x + c * m, f.y + s * m); g.lineTo(f.x + c * m + Math.cos(b) * f.r * 0.34, f.y + s * m + Math.sin(b) * f.r * 0.34); }
        }
        g.stroke();
      } else { g.arc(f.x, f.y, f.r, 0, 6.29); g.fill(); }
    }
    g.globalAlpha = 1;
  }
}

/* Лепестки вишни: кружатся и переворачиваются. Рисунок один, готовится заранее. */
const petalArt = (() => {
  const c = document.createElement('canvas'), g = c.getContext('2d'); c.width = c.height = 64;
  g.beginPath(); g.moveTo(32, 61); g.bezierCurveTo(8, 46, 4, 18, 21, 5); g.quadraticCurveTo(28, 3, 32, 12); g.quadraticCurveTo(36, 3, 43, 5); g.bezierCurveTo(60, 18, 56, 46, 32, 61);
  const t = g.createLinearGradient(20, 4, 40, 62); t.addColorStop(0, '#fff3f6'); t.addColorStop(0.55, '#ffc9d9'); t.addColorStop(1, '#f58fb1'); g.fillStyle = t; g.fill();
  g.clip(); const s = g.createLinearGradient(32, 0, 60, 0); s.addColorStop(0, 'rgba(214, 84, 130, 0)'); s.addColorStop(1, 'rgba(214, 84, 130, .34)'); g.fillStyle = s; g.fillRect(32, 0, 32, 64);
  return c;
})();
function drawPetal(g, x, y, r, turn, flip) {
  g.save(); g.translate(x, y); g.rotate(turn); g.scale(1, 0.25 + 0.75 * Math.abs(flip)); g.drawImage(petalArt, -r, -r, r * 2, r * 2); g.restore();
}
class Petals extends Snowfall {
  draw(now, dt) {
    const { g, o } = this;
    this.clear();
    for (const f of this.flakes) {
      f.y += f.v * dt;
      f.x += (wind * (0.4 + f.near) + 9 + Math.sin(now / 1400 + f.phase) * f.sway * 1.8) * dt;
      if (f.y > this.h + 16) Object.assign(f, this.flake(-16));
      if (f.x < -16) f.x = this.w + 16; else if (f.x > this.w + 16) f.x = -16;
      g.globalAlpha = o.alpha * (0.55 + 0.45 * f.near);
      drawPetal(g, f.x, f.y, f.r, f.phase + (now / 1000) * f.spin, Math.sin(now / 700 + f.phase * 3));
    }
    g.globalAlpha = 1;
    if (o.glow) this.fireflies(now, dt);
  }
  /* светлячки: видны только ночью, плавают над травой и мерцают */
  fireflies(now, dt) {
    const { g } = this, u = this.w / 411, want = root.dataset.theme === 'night' ? 1 : 0;
    this.dusk = clamp((this.dusk || 0) + Math.sign(want - (this.dusk || 0)) * dt * 1.2, 0, 1);
    if (this.dusk < 0.02) return;
    this.bugs ||= Array.from({ length: 13 }, () => ({ x: rand(0.03, 0.97), y: rand(0.52, 0.94), a: rand(0, 6.28), b: rand(0, 6.28), v: rand(0.5, 1) }));
    g.globalCompositeOperation = 'lighter';
    for (const b of this.bugs) {
      const t = now / 1000 * b.v, x = (b.x + 0.035 * Math.sin(t * 0.7 + b.a) + 0.02 * Math.sin(t * 1.7 + b.b)) * this.w, y = (b.y + 0.03 * Math.sin(t * 0.9 + b.b)) * this.h, k = this.dusk * (0.25 + 0.75 * Math.max(0, Math.sin(t * 1.6 + b.a)) ** 1.5), r = 7 * u;
      const glow = g.createRadialGradient(x, y, 0, x, y, r); glow.addColorStop(0, `rgba(255, 246, 170, ${k})`); glow.addColorStop(0.16, `rgba(226, 240, 110, ${k * 0.6})`); glow.addColorStop(1, 'rgba(190, 230, 90, 0)');
      g.fillStyle = glow; g.fillRect(x - r, y - r, r * 2, r * 2);
    }
    g.globalCompositeOperation = 'source-over';
  }
}

/* Мыльные пузыри: всплывают, покачиваются, переливаются. Рисунок готовится заранее. */
const bubbleArt = (() => {
  const c = document.createElement('canvas'), g = c.getContext('2d'); c.width = c.height = 128;
  const ring = g.createRadialGradient(64, 64, 34, 64, 64, 62); ring.addColorStop(0, 'rgba(255, 255, 255, .03)'); ring.addColorStop(0.62, 'rgba(190, 225, 255, .12)'); ring.addColorStop(0.86, 'rgba(160, 210, 255, .42)'); ring.addColorStop(0.95, 'rgba(255, 255, 255, .85)'); ring.addColorStop(1, 'rgba(255, 255, 255, 0)');
  g.fillStyle = ring; g.beginPath(); g.arc(64, 64, 62, 0, 6.29); g.fill();
  g.lineCap = 'round'; g.lineWidth = 7; g.filter = 'blur(3px)';
  for (const [a, b, color] of [[0.2, 1.3, 'rgba(255, 130, 200, .55)'], [1.5, 2.5, 'rgba(120, 220, 255, .60)'], [3.3, 4.0, 'rgba(255, 225, 120, .50)'], [5.0, 6.0, 'rgba(150, 255, 200, .45)']]) { g.strokeStyle = color; g.beginPath(); g.arc(64, 64, 54, a, b); g.stroke(); }
  g.filter = 'blur(1px)'; g.fillStyle = 'rgba(255, 255, 255, .95)'; g.beginPath(); g.ellipse(44, 38, 11, 6.5, -0.7, 0, 6.29); g.fill(); g.fillStyle = 'rgba(255, 255, 255, .6)'; g.beginPath(); g.ellipse(86, 92, 6, 3.5, -0.7, 0, 6.29); g.fill();
  return c;
})();
class Bubbles extends Snowfall {
  draw(now, dt) {
    const { g, o } = this;
    this.clear();
    if (o.sea) { this.glitter(now); this.meteor(dt); }
    for (const f of this.flakes) {
      f.y -= f.v * dt;
      f.x += (wind * (0.3 + f.near) + Math.sin(now / 1500 + f.phase) * f.sway) * dt;
      if (f.y < -f.r * 2) Object.assign(f, this.flake(this.h + f.r * 2));
      if (f.x < -24) f.x = this.w + 24; else if (f.x > this.w + 24) f.x = -24;
      const k = 1 + 0.05 * Math.sin(now / 420 + f.phase * 2);
      g.globalAlpha = o.alpha * (0.6 + 0.4 * f.near) * clamp((this.h - f.y) / (this.h * 0.12), 0, 1);
      g.save(); g.translate(f.x, f.y); g.rotate(f.phase * 0.2 + Math.sin(now / 1900 + f.phase) * 0.25); g.drawImage(bubbleArt, -f.r * k, -f.r / k, f.r * 2 * k, (f.r * 2) / k); g.restore();
    }
    g.globalAlpha = 1;
  }
  /* искры на воде: гуще под солнцем днём и под луной ночью */
  glitter(now) {
    const { g } = this, view = $('scene').getScreenCTM(), box = this.node.getBoundingClientRect(), X = (x) => view.a * x + view.e - box.left, Y = (y) => view.d * y + view.f - box.top, night = root.dataset.theme === 'night', from = night ? 340 : 78;
    this.stars ||= Array.from({ length: 90 }, (_, i) => ({ near: i < 52, u: (Math.random() + Math.random() + Math.random() - 1.5) / 1.5, w: Math.random(), d: Math.random() ** 1.4, a: rand(0, 6.28), v: rand(0.7, 1.7) }));
    g.fillStyle = night ? '#eaf0ff' : '#ffffff';
    for (const s of this.stars) {
      const k = Math.max(0, Math.sin(now / 520 * s.v + s.a)) ** 6; if (k < 0.04) continue;
      const x = X(s.near ? from + s.u * (26 + 34 * s.d) : -80 + 575 * s.w), y = Y(448.5 + 50 * s.d), r = view.a * (0.9 + 1.5 * s.d) * (s.near ? 1 : 0.7);
      g.globalAlpha = k * (s.near ? 0.95 : 0.6); g.beginPath(); g.ellipse(x, y, r * 2.1, r * 0.42, 0, 0, 6.29); g.ellipse(x, y, r * 0.42, r * 1.2, 0, 0, 6.29); g.fill();
    }
    g.globalAlpha = 1;
  }
  /* ночью изредка падает звезда */
  meteor(dt) {
    this.wait = (this.wait ?? 3) - dt;
    if (this.wait < 0) { this.wait = rand(6, 13); if (root.dataset.theme === 'night') this.shot = { x: rand(0.15, 0.6) * this.w, y: rand(0.05, 0.2) * this.h, t: 0 }; }
    const m = this.shot; if (!m) return;
    m.t += dt / 0.8; if (m.t >= 1) { this.shot = null; return; }
    const { g } = this, L = this.w * 0.42, x = m.x + L * m.t, y = m.y + L * 0.42 * m.t, tail = this.w * 0.16 * Math.sin(Math.PI * m.t), glow = g.createLinearGradient(x, y, x - tail, y - tail * 0.42);
    glow.addColorStop(0, `rgba(255, 255, 255, ${0.95 * Math.sin(Math.PI * m.t)})`); glow.addColorStop(1, 'rgba(180, 210, 255, 0)');
    g.strokeStyle = glow; g.lineWidth = this.w / 250; g.lineCap = 'round'; g.beginPath(); g.moveTo(x, y); g.lineTo(x - tail, y - tail * 0.42); g.stroke();
  }
}

/* Листопад: листья качаются в воздухе, кружатся и переворачиваются. Четыре 3D-картинки, для ночи — они же потемнее. */
let leafArt = null;
const loadLeaves = () => (leafArt ||= [0, 1, 2, 3].map((k) => {
  const art = { day: null, night: null }, i = new Image();
  i.onload = () => {
    for (const t of ['day', 'night']) {
      const c = document.createElement('canvas'), g = c.getContext('2d'); c.width = c.height = 128; g.drawImage(i, 0, 0, 128, 128);
      if (t === 'night') { g.globalCompositeOperation = 'source-atop'; g.fillStyle = 'rgba(92, 36, 84, .24)'; g.fillRect(0, 0, 128, 128); }
      art[t] = c;
    }
  };
  i.src = `img/autumn/leaf-${k}.webp`;
  return art;
}));
function drawLeaf(g, kind, x, y, r, turn, flip) {
  const art = leafArt?.[kind][root.dataset.theme]; if (!art) return;
  g.save(); g.translate(x, y); g.rotate(turn); g.scale(1, 0.22 + 0.78 * Math.abs(flip)); g.drawImage(art, -r, -r, r * 2, r * 2); g.restore();
}
class Leaves extends Snowfall {
  draw(now, dt) {
    const { g, o } = this;
    this.clear();
    for (const f of this.flakes) {
      f.kind ??= Math.floor(Math.random() * 4);
      const swing = now / 1000 * (0.9 + 0.5 * f.near) + f.phase, side = Math.sin(swing);
      f.y += f.v * (0.75 + 0.5 * Math.abs(side)) * dt;   // в середине качания лист проваливается быстрее, по краям зависает
      f.x += (wind * (0.5 + f.near) + 7 + Math.cos(swing) * f.sway * 3.2) * dt;
      if (f.y > this.h + f.r) Object.assign(f, this.flake(-f.r), { kind: Math.floor(Math.random() * 4) });
      if (f.x < -f.r) f.x = this.w + f.r; else if (f.x > this.w + f.r) f.x = -f.r;
      g.globalAlpha = o.alpha * (0.65 + 0.35 * f.near);
      drawLeaf(g, f.kind, f.x, f.y, f.r, f.phase + side * 0.7 + (now / 1000) * f.spin * 0.45, Math.cos(swing * 1.3 + f.phase));
    }
    g.globalAlpha = 1;
  }
}

/* погода каждого времени года: чем летит и сколько на каждом из четырёх холстов */
const AIR = {
  winter: { of: Snowfall, body: { density: 0.5, size: [0.8, 2.4], speed: 1, alpha: 0.7, color: '#fff' }, back: { density: 1.3, size: [0.7, 1.8], speed: 0.7, alpha: 0.85, color: '#fff' }, front: { density: 0.42, size: [1.4, 3.4], speed: 1.35, alpha: 0.95, color: '#fff', crystals: 0.22 }, panel: { density: 0.45, size: [1, 2.6], speed: 0.85, alpha: 0.9, color: '#cfe1f3', crystals: 0.2 } },
  spring: { of: Petals, body: { density: 0.16, size: [3.5, 7.5], speed: 0.8, alpha: 0.9 }, back: { density: 0.34, size: [3.2, 6], speed: 0.6, alpha: 0.85 }, front: { density: 0.2, size: [5.5, 10], speed: 0.95, alpha: 0.97, glow: true }, panel: { density: 0.16, size: [3, 6], speed: 0.7, alpha: 0.8 } },
  summer: { of: Bubbles, body: { density: 0.05, size: [5, 15], speed: 0.55, alpha: 0.75 }, back: { density: 0.09, size: [4, 11], speed: 0.5, alpha: 0.75, sea: true }, front: { density: 0.07, size: [8, 21], speed: 0.8, alpha: 0.95 }, panel: { density: 0.06, size: [5, 13], speed: 0.5, alpha: 0.7 } },
  autumn: { of: Leaves, body: { density: 0.10, size: [6, 12], speed: 0.9, alpha: 0.95 }, back: { density: 0.22, size: [5, 9], speed: 0.65, alpha: 0.9 }, front: { density: 0.13, size: [9, 16], speed: 1.05, alpha: 1 }, panel: { density: 0.10, size: [5, 10], speed: 0.75, alpha: 0.85 } },
};
const layers = {};
function setAir() {
  const air = AIR[SEASON]; if (AUTUMN) loadLeaves();
  for (const [name, id] of [['body', 'snowBody'], ['back', 'snowBack'], ['front', 'snowFront'], ['panel', 'snowPanel']]) { layers[name]?.close(); layers[name] = new air.of(id, { ...air[name] }); }
}
setAir();

/* ---------- день / ночь ---------- */
const root = document.documentElement, themeSwitch = $('theme');
function applyTheme(theme) {
  root.dataset.theme = theme;
  themeSwitch.setAttribute('aria-checked', theme === 'night');
  layers.panel.o.color = theme === 'night' ? '#6078b4' : '#cfe1f3';
}
applyTheme(root.dataset.theme);
themeSwitch.addEventListener('click', () => {
  const theme = root.dataset.theme === 'night' ? 'day' : 'night';
  applyTheme(theme);
  try { localStorage.setItem('login.theme', theme); } catch { /* не запомнится, но переключится */ }
  Object.values(cast).forEach((c, i) => blinkSoon(c, performance.now() + 120 + i * 70));   // все моргают от перемены света
});

/* ---------- снежки, весной — цветы, летом — мяч, осенью — жёлудь: клик по сцене ---------- */
const balls = [], puffs = [], splats = [];
const unit = () => layers.front.w / 411;

$('stage').addEventListener('mousedown', (e) => e.preventDefault());   // бросок не выделяет текст и не сбивает ввод в поле
$('stage').addEventListener('pointerdown', (e) => {
  if (e.button) return;
  const box = layers.front.node.getBoundingClientRect(), x = e.clientX - box.left, y = e.clientY - box.top;
  const from = x + rand(-0.3, 0.3) * layers.front.w;
  balls.push({ x0: from, y0: layers.front.h + 20, x, y, cx: e.clientX, cy: e.clientY, dir: Math.sign(x - from) || 1, t: 0 });
});

/* ---------- объёмная земля: показываем, когда загружены картинки, иначе остаётся плоская ---------- */
/* на кнопке: зимой нарисованный снег, весной травка с ромашками, летом песок с ракушками, осенью листья с грибами */
$('submit').insertAdjacentHTML('beforeend', '<span class="turf" aria-hidden="true"><img data-art="cap-day" alt=""><img data-art="cap-night" class="dark" alt=""></span>');
const wanted = (i) => SEASON !== 'winter' || !i.dataset.art.startsWith('cap');   // зимней картинки для кнопки нет
const loadArt = (i, season) => { i.src = `img/${season}/${i.dataset.art}.webp`; return i.decode(); };
const seen = (i) => i.dataset.art.endsWith(root.dataset.theme);
{
  const all = [...document.querySelectorAll('[data-art]')].filter(wanted), first = all.filter(seen);   // сначала то, что видно сейчас, потом другая тема
  Promise.all(first.map((i) => loadArt(i, SEASON))).then(() => $('stage').classList.add('snow-on'), () => {}).then(() => all.filter((i) => !first.includes(i)).forEach((i) => { if (i.isConnected) loadArt(i, SEASON).catch(() => {}); }));
}

/* то, что летит, — 3D-картинка (исходник — tools/pictures) */
const ballArt = {};
const loadBalls = () => (ballArt[SEASON] ||= Object.fromEntries(['day', 'night'].map((t) => { const i = new Image(); i.src = `img/${SEASON}/ball-${t}.webp`; return [t, i]; })));
loadBalls();
function drawBall(g, x, y, r, turn = 0) {
  const art = ballArt[SEASON][root.dataset.theme];
  if (art.complete && art.naturalWidth) { g.save(); g.translate(x, y); g.rotate(turn); g.drawImage(art, -r * 1.07, -r * 1.07, r * 2.14, r * 2.14); g.restore(); }
  else { g.fillStyle = SPRING ? '#ffb3c9' : SUMMER ? '#ff6b5e' : AUTUMN ? '#9c5f2c' : '#fff'; g.beginPath(); g.arc(x, y, r, 0, 6.29); g.fill(); }
}

function burst(x, y, u) {
  for (let i = 0; i < 16; i++) {
    const a = rand(0, 6.28), v = rand(30, 130) * u;
    puffs.push({ x, y, vx: Math.cos(a) * v, vy: Math.sin(a) * v - 40 * u, r: rand(1, 3.4) * u, life: rand(0.35, 0.75), t: 0, ...(SPRING && { r: rand(2.6, 5) * u, life: rand(0.7, 1.3), turn: rand(0, 6.28), spin: rand(-7, 7) }), ...(SUMMER && { r: rand(0.9, 2.4) * u }), ...(AUTUMN && { r: rand(4, 7.5) * u, life: rand(0.8, 1.4), turn: rand(0, 6.28), spin: rand(-6, 6), kind: Math.floor(rand(0, 4)) }) });
  }
}

function drawSnowballs(now, dt) {
  const { g, h } = layers.front, u = unit();
  for (let i = balls.length - 1; i >= 0; i--) {
    const b = balls[i];
    b.t += dt / 0.4;
    if (b.t >= 1) {
      balls.splice(i, 1);
      burst(b.x, b.y, u);
      const who = whoIsAt(b.cx, b.cy);
      if (SUMMER || AUTUMN) { splats.push({ x: b.x, y: b.y, t: 0, bounce: true, vx: (who ? -b.dir : b.dir) * rand(70, 120) * u, vy: -rand(210, 260) * u, turn: b.dir * 5, spin: -b.dir * rand(5, 9) }); if (who) flinch(who, b.dir, now); continue; }   // мяч и жёлудь отскакивают
      if (who) {
        flinch(who, b.dir, now);
        splats.push({ x: b.x, y: b.y, t: 0, turn: b.dir * 4.4, lumps: Array.from({ length: 7 }, (_, k) => ({ a: k * 0.9 + rand(-0.3, 0.3), d: rand(3, 7.5), r: rand(2.4, 5) })) });
      }
      continue;
    }
    const x = lerp(b.x0, b.x, b.t), y = lerp(b.y0, b.y, b.t) - Math.sin(b.t * Math.PI) * h * 0.1, r = lerp(15, 8, b.t) * u;
    drawBall(g, x, y, SUMMER || AUTUMN ? r * 1.25 : r, SPRING ? b.dir * b.t * 4.4 : SUMMER || AUTUMN ? b.dir * b.t * 5 : 0);
  }
  g.fillStyle = '#fff';
  for (let i = splats.length - 1; i >= 0; i--) {
    const s = splats[i];
    s.t += dt / 1.5;
    if (s.t >= 1) { splats.splice(i, 1); continue; }
    if (s.bounce) { s.vy += 620 * u * dt; s.x += s.vx * dt; s.y += s.vy * dt; s.turn += s.spin * dt; g.globalAlpha = 1 - Math.max(0, s.t - 0.6) / 0.4; drawBall(g, s.x, s.y, 11 * u, s.turn); g.globalAlpha = 1; continue; }
    const grow = Math.min(1, s.t * 14), slide = Math.max(0, s.t - 0.3) * 26 * u;
    g.globalAlpha = 1 - Math.max(0, s.t - 0.55) / 0.45;
    if (SPRING) { g.shadowColor = 'rgba(30, 20, 60, .4)'; g.shadowBlur = 4 * u; g.shadowOffsetY = 2 * u; drawBall(g, s.x, s.y + slide, 9.5 * u * (0.8 + 0.2 * grow), s.turn + slide * 0.03); g.shadowColor = 'transparent'; g.shadowBlur = g.shadowOffsetY = 0; continue; }   // цветок прилип и медленно сползает
    const night = root.dataset.theme === 'night', lit = night ? 1 : -1, tone = g.createRadialGradient(s.x + lit * 5 * u, s.y + slide - 6 * u, u, s.x, s.y + slide, 14 * u);
    tone.addColorStop(0.2, night ? '#eaf1fc' : '#ffffff'); tone.addColorStop(1, night ? '#9db6df' : '#c3d6ea');   // объём: свет с той же стороны, что солнце или луна
    g.fillStyle = tone; g.shadowColor = 'rgba(20, 40, 90, .45)'; g.shadowBlur = 5 * u; g.shadowOffsetX = -lit * 1.5 * u; g.shadowOffsetY = 2 * u;
    g.beginPath();
    g.arc(s.x, s.y + slide, 6 * u * grow, 0, 6.29);
    for (const l of s.lumps) { const x = s.x + Math.cos(l.a) * l.d * u * grow, y = s.y + slide * (0.8 + l.r * 0.1) + Math.sin(l.a) * l.d * u * grow; g.moveTo(x, y); g.arc(x, y, l.r * u * grow, 0, 6.29); }
    g.fill();
    g.shadowColor = 'transparent';
  }
  g.fillStyle = SUMMER ? (root.dataset.theme === 'night' ? '#d9e6ff' : '#f0d29a') : '#fff';   // летом с мяча сыплется песок
  for (let i = puffs.length - 1; i >= 0; i--) {
    const p = puffs[i];
    p.t += dt / p.life;
    if (p.t >= 1) { puffs.splice(i, 1); continue; }
    const light = SPRING || AUTUMN;   // лепестки и листья разлетаются и планируют, снег и песок падают
    p.vy += (light ? 90 : 260) * u * dt; if (light) { p.vx *= Math.exp(-1.6 * dt); p.vy *= Math.exp(-1.6 * dt); } p.x += p.vx * dt; p.y += p.vy * dt;
    g.globalAlpha = 1 - p.t ** (light ? 3 : 1);
    if (AUTUMN) { drawLeaf(g, p.kind, p.x, p.y, p.r, p.turn + p.t * p.spin, Math.cos(p.t * 8 + p.turn)); continue; }
    if (SPRING) { drawPetal(g, p.x, p.y, p.r, p.turn + p.t * p.spin, Math.cos(p.t * 9 + p.turn)); continue; }
    g.beginPath(); g.arc(p.x, p.y, p.r, 0, 6.29); g.fill();
  }
  g.globalAlpha = 1;
}

/* ---------- салют после удачного входа ---------- */
const sparks = [];
const FIRE = {
  winter: ['#ffd34d', '#ff5a4f', '#7dffb0', '#ff9df0', '#ffffff', '#8fd3ff'], spring: ['#ff8fb8', '#ffd76a', '#b79bff', '#8ee6a0', '#ffffff', '#8fd3ff'],
  summer: ['#ffd34d', '#ff7a59', '#5fe0e6', '#ff8fc4', '#ffffff', '#8fd3ff'], autumn: ['#ffb62e', '#ff6a2b', '#ffd97a', '#e8433a', '#ffffff', '#ff9f6b'],
};
function fireworks() {
  if (calm) return;
  for (let i = 0; i < 7; i++) {
    setTimeout(() => {
      const { w, h } = layers.back, x = rand(0.1, 0.92) * w, y = rand(0.08, 0.34) * h, fire = FIRE[SEASON], color = fire[i % fire.length], u = unit();
      for (let k = 0; k < 72; k++) {
        const a = (k / 72) * 6.283, v = (k % 3 ? rand(0.85, 1) : rand(0.35, 0.6)) * 150 * u;
        sparks.push({ x, y, px: x, py: y, vx: Math.cos(a) * v, vy: Math.sin(a) * v, color: k % 5 ? color : '#fff', life: rand(1.1, 1.8), t: 0 });
      }
    }, i * 330);
  }
}
function drawSparks(dt) {
  const { g } = layers.back, u = unit();
  g.lineCap = 'round';
  for (let i = sparks.length - 1; i >= 0; i--) {
    const s = sparks[i];
    s.t += dt / s.life;
    if (s.t >= 1) { sparks.splice(i, 1); continue; }
    const drag = Math.exp(-1.9 * dt);
    s.vx *= drag; s.vy = s.vy * drag + 34 * u * dt;
    s.x += s.vx * dt; s.y += s.vy * dt;
    g.globalAlpha = 1 - s.t ** 4;
    g.strokeStyle = s.color;
    g.lineWidth = 2.8 * u * (1 - s.t * 0.6);
    g.beginPath(); g.moveTo(s.x - s.vx * 0.13, s.y - s.vy * 0.13); g.lineTo(s.x, s.y); g.stroke();
  }
  g.globalAlpha = 1;
}

/* ---------- переключатель времён года ----------
   Сначала загружаем картинки нового времени года, потом меняем всё разом под плавное растворение. Страница не перезагружается: почта и пароль остаются в полях. */
const seasonSwitch = $('season');
seasonSwitch.elements.season.value = SEASON;
let turn = 0, fade = null;
seasonSwitch.addEventListener('submit', (e) => e.preventDefault());
seasonSwitch.addEventListener('change', async () => {
  const name = seasonSwitch.elements.season.value, mine = ++turn;
  rememberSeason(name);
  if (location.search) history.replaceState(null, '', location.pathname);   // ?season= больше не нужен: выбран другой
  if (name === SEASON) return;
  const shown = () => [...document.querySelectorAll('[data-art]')], fresh = shown().map((i) => { const n = i.cloneNode(); n.removeAttribute('src'); return n; }), needed = fresh.filter((i) => name !== 'winter' || !i.dataset.art.startsWith('cap'));
  const ready = await Promise.all(needed.filter(seen).map((i) => loadArt(i, name))).then(() => true, () => false);
  if (mine !== turn) return;   // пока грузилось, выбрали другое
  const change = () => {
    root.classList.add('switching');
    setSeason(name); $('greeting').textContent = greeting();
    shown().forEach((i, k) => i.replaceWith(fresh[k]));
    $('stage').classList.toggle('snow-on', ready);
    balls.length = puffs.length = splats.length = 0;
    loadBalls(); setAir(); applyTheme(root.dataset.theme);
    Object.values(cast).forEach((c, i) => blinkSoon(c, performance.now() + 420 + i * 70));
    requestAnimationFrame(() => requestAnimationFrame(() => root.classList.remove('switching')));
  };
  if (document.startViewTransition && !calm) {
    const mineFade = fade = document.startViewTransition(change); mineFade.ready.catch(() => {});   // прерванное растворение — не ошибка
    mineFade.finished.catch(() => {}).then(() => { if (fade === mineFade) fade = null; });
  } else change();
  needed.filter((i) => !seen(i)).forEach((i) => loadArt(i, name).catch(() => {}));
});

/* пока старое растворяется, браузер отдаёт все нажатия странице целиком: прерываем растворение и передаём нажатие тому, что под ним */
addEventListener('pointerdown', (e) => {
  if (!fade || e.target !== root) return;
  fade.skipTransition();
  const under = [...document.querySelectorAll('#season input, #theme, #reveal, #submit, #email, #password, .form a')].find((n) => { const b = n.getBoundingClientRect(); return e.clientX >= b.left && e.clientX <= b.right && e.clientY >= b.top && e.clientY <= b.bottom; });
  if (!under) return;
  e.preventDefault(); if (under.type === 'email' || under === $('password')) under.focus(); else under.click();
}, true);

onFrame.push((now, dt) => {
  wind *= Math.exp(-1.6 * dt);
  const step = calm ? 0 : dt;   // «меньше движения» в системе — снег и лепестки висят неподвижно
  Object.values(layers).forEach((l) => l.draw(calm ? 0 : now, step));
  drawSparks(dt);
  drawSnowballs(now, dt);
});
