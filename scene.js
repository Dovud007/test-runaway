/* Сцена с четырьмя персонажами.
   Координаты — пиксели кадра исходного ролика (720×1280), пол на y = 508.
   Каждый параметр (высота, наклон, поворот лица, форма рта…) — отдельная пружина,
   поэтому любые состояния плавно перетекают друг в друга с любого места. */

const FLOOR = 508;
const $ = (id) => document.getElementById(id);
const clamp = (v, a, b) => Math.min(b, Math.max(a, v));
const lerp = (a, b, t) => a + (b - a) * t;
const mix = (a, b, t) => a.map((v, i) => lerp(v, b[i], t));
const RAD = Math.PI / 180;
const n = (v) => Math.round(v * 100) / 100;

/* ---------- пружины ---------- */
class Spring {
  constructor(v, freq = 20, damp = 0.85) { this.v = this.to = v; this.vel = 0; this.freq = freq; this.damp = damp; }
  step(dt) {
    const a = this.freq * this.freq * (this.to - this.v) - 2 * this.damp * this.freq * this.vel;
    this.vel += a * dt;
    this.v += this.vel * dt;
  }
  snap(v) { this.v = this.to = v; this.vel = 0; }
}
const springs = (defs, freq, damp) => Object.fromEntries(Object.entries(defs).map(([k, v]) => [k, new Spring(v, freq, damp)]));

const REST = { purpleH: 234, blackH: 165, yellowH: 120 };

const purple = {
  body: springs({ h: REST.purpleH, shear: 0, bend: 0, kink: 0, hop: 0 }, 23, 0.78),
  face: springs({ x: 208, y: 290.4, r: 0, my: 13.5, mw: 6.5, mc: 2, mt: 4.6 }, 19, 0.9),
  look: springs({ x: 0, y: 0 }, 24, 1), blink: 1,
};
const black = {
  body: springs({ h: REST.blackH, shear: 0, bend: 0, hop: 0 }, 23, 0.78),
  face: springs({ x: 253.5, y: 358.5, r: 0 }, 19, 0.9),
  look: springs({ x: 0, y: 0 }, 24, 1), blink: 1,
};
const orange = {
  body: springs({ lean: 0, h: 90, hop: 0 }, 20, 0.75),
  face: springs({ x: 177.5, y: 470.4, r: 0, my: 10, mw: 9, mtop: 0, mbot: 12, ms: 0, ew: 4.4, et: -5.9, eb: 5.9, es: 0 }, 19, 0.9),
  blink: 1,
};
const yellow = {
  body: springs({ h: REST.yellowH, lean: 0, hop: 0 }, 23, 0.8),
  face: springs({ yaw: 25, ey: 414, x1: 4.7, x2: 51, my: 428, r: 0, wave: 0 }, 19, 0.88),
  blink: 1,
};
const cast = { purple, black, orange, yellow };
const castSprings = Object.values(cast).flatMap((c) => ['body', 'face', 'look'].flatMap((g) => (c[g] ? Object.values(c[g]) : [])));

/* ---------- состояние, которым управляет форма ---------- */
const mood = {
  watch: false,        // курсор ввода в поле: все наклоняются к форме
  peek: false,         // мышь на подсказке почты: жёлтый тянется и задирает клюв
  gossipUntil: 0,      // фиолетовый и чёрный переглядываются
  error: false, errorAt: 0,
  mail: false, mailAt: 0,   // почта не похожа на адрес: смотрят на поле и мотают головой
  revealed: false,     // пароль показан: все отворачиваются и насвистывают
  success: false,
  caret: null,         // {x, y} точки ввода в координатах сцены
};
const pointer = { x: 430, y: 440, seen: false };   // пока мыши не было, смотрят в сторону формы

/* ---------- цели пружин для текущего настроения ---------- */
const set = (group, values) => { for (const k in values) group[k].to = values[k]; };

function gazeFrom(x, y, target, rest) {
  if (target === pointer && !pointer.seen) return rest;
  return { x: Math.tanh((target.x - x) / 110), y: Math.tanh((target.y - y) / 130) };
}

function currentPose(now) {
  if (mood.success) return 'success';
  if (mood.revealed) return 'reveal';
  if (mood.error) return 'error';
  if (mood.mail) return 'mail';
  if (now < mood.gossipUntil) return 'gossip';
  return mood.watch ? 'watch' : 'idle';
}

let lastPose = 'idle';
function aim(now) {
  const pose = currentPose(now);
  if (pose !== lastPose) { blinkSoon(purple, now); blinkSoon(black, now + 40); if (pose !== 'reveal') blinkSoon(yellow, now + 90); lastPose = pose; }

  const target = (pose === 'watch' || pose === 'mail') && mood.caret ? mood.caret : pointer;
  const gp = gazeFrom(193, 300, target, { x: 0.95, y: 0 }), gb = gazeFrom(250, 358, target, { x: 0.2, y: 0 });
  const go = gazeFrom(159, 460, target, { x: 0.5, y: 0.1 }), gy = gazeFrom(304, 420, target, { x: 1, y: 0 });
  const looking = pointer.seen || mood.caret ? 1 : 0;
  const lean = pose === 'watch' || pose === 'gossip';
  const sad = mood.error, puzzled = pose === 'mail';
  const since = now - mood.mailAt, no = puzzled && !calm ? 1.5 * Math.sin(since / 56) * clamp((1150 - since) / 500, 0, 1) : 0;   // «нет-нет»: чуть больше секунды, затихая

  /* фиолетовый */
  set(purple.body, { h: REST.purpleH, shear: pose === 'watch' ? 1 : puzzled ? 0.35 : 0, bend: pose === 'gossip' ? 1 : 0, kink: pose === 'error' ? 1 : 0 });
  if (pose === 'watch') set(purple.face, { x: 254.6, y: 290, r: 0, my: 7, mw: 2.5, mc: 0, mt: 21 });
  else if (pose === 'gossip') set(purple.face, { x: 250, y: 310.8, r: 42.4, my: 3.6, mw: 2.6, mc: 0, mt: 8.5 });
  else if (pose === 'error') set(purple.face, { x: 203 + 4 * gp.x, y: 303 + 3 * gp.y, r: 10, my: 13, mw: 8.5, mc: -8, mt: 4.7 });
  else if (pose === 'reveal') set(purple.face, { x: 166.7, y: 300.7, r: 0, my: 12 });
  else if (puzzled) set(purple.face, { x: 212 + 26 * no, y: 294, r: 9, my: 14, mw: 7, mc: -5, mt: 4.7 });
  else set(purple.face, { x: 193.5 + (gp.x > 0 ? 15 : 22) * gp.x, y: 291 + 5 * gp.y, r: 7 * Math.min(gp.x, 0), my: 13.5 });
  if (pose === 'idle' || pose === 'reveal' || pose === 'success') {
    set(purple.face, sad ? { mw: 8.5, mc: -8, mt: 4.7 } : pose === 'success' ? { mw: 9.5, mc: 10, mt: 4.7 } : { mw: 6.5, mc: 2, mt: 4.6 });
  }

  /* чёрный */
  set(black.body, { h: pose === 'error' ? 125 : REST.blackH, shear: pose === 'watch' ? 1 : puzzled ? 0.35 : 0, bend: pose === 'gossip' ? 1 : 0 });
  if (pose === 'watch') set(black.face, { x: 292, y: 357.5, r: 0 });
  else if (pose === 'gossip') set(black.face, { x: 276.6, y: 359.7, r: -22.5 });
  else if (pose === 'error') set(black.face, { x: 250.7, y: 407, r: 0 });
  else if (pose === 'reveal') set(black.face, { x: 234.5, y: 403.8, r: 0 });
  else if (puzzled) set(black.face, { x: 266 + 15 * no, y: 360, r: -6 });
  else set(black.face, { x: 250.5 + 15 * gb.x, y: 357.5 + 7 * gb.y, r: -9 * Math.min(gb.x, 0) });

  /* зрачки */
  const peeking = pose === 'reveal' && now % 2600 > 1900;   // тайком косятся на пароль
  if (pose === 'gossip') { set(purple.look, { x: 0.55, y: 0.8 }); set(black.look, { x: -0.35, y: -0.95 }); }
  else if (pose === 'reveal') { set(purple.look, { x: peeking ? 1 : 0.5, y: 0 }); set(black.look, peeking ? { x: 0.6, y: -0.8 } : { x: 0, y: 0 }); }
  else if (pose === 'error') { set(purple.look, { x: gp.x, y: gp.y * 0.6 }); set(black.look, { x: 0.65, y: -0.75 }); }
  else { set(purple.look, { x: gp.x * looking, y: gp.y * looking }); set(black.look, { x: gb.x * looking, y: gb.y * looking }); }

  /* оранжевый */
  const slump = pose === 'error' && now - mood.errorAt < 650;  // сначала роняет голову, потом следит за мышью
  set(orange.body, { lean: lean ? 1 : pose === 'reveal' ? -1 : slump ? 0 : puzzled ? 0.35 + 0.3 * no : 0.5 * go.x });
  if (pose === 'watch') set(orange.face, { x: 209.2, y: 448.6, r: -10.7, my: 6 });
  else if (pose === 'gossip') set(orange.face, { x: 210, y: 443, r: 4, my: 7 });
  else if (pose === 'reveal') set(orange.face, { x: 111.3, y: 456.8, r: 7, my: 6 });
  else if (puzzled) set(orange.face, { x: 184 + 24 * no, y: 462, r: -8, my: 10 });
  else if (slump) set(orange.face, { x: 193.5, y: 482.2, r: 6.5, my: 10 });
  else set(orange.face, { x: 158.7 + 34 * go.x, y: 466 + 28 * Math.min(go.y, 0.3), r: -12 * go.x, my: pose === 'error' ? 11 : 10 });
  if (pose === 'reveal') {
    const r = 3 + 3 * Math.pow(Math.max(0, Math.sin(now / 190)), 2);
    set(orange.face, { mw: r, mtop: -r * 1.33, mbot: r * 1.33, ms: 0, ew: 6.4, et: -5.2, eb: -4.4, es: 2.2 });
  } else {
    const happy = pose === 'success';
    set(orange.face, happy ? { ew: 6.4, et: -5.2, eb: -4.4, es: 2.2 } : { ew: 4.4, et: -5.9, eb: 5.9, es: 0 });
    if (sad) set(orange.face, { mw: 6.4, mtop: -5.6, mbot: -4.6, ms: 2.2 });
    else if (puzzled) set(orange.face, { mw: 5.8, mtop: -3.6, mbot: -2.8, ms: 2.2 });
    else if (lean) set(orange.face, { mw: 4.4, mtop: -5.9, mbot: 5.9, ms: 0 });
    else set(orange.face, { mw: happy ? 11 : 9, mtop: 0, mbot: happy ? 15 : 12, ms: 0 });
  }

  /* жёлтый */
  const stretch = mood.peek && lean;
  set(yellow.body, { h: REST.yellowH + (stretch ? 10 : 0), lean: lean ? 20 : 0 });
  if (lean) set(yellow.face, { yaw: 70, ey: 406 - (stretch ? 9 : 0), x1: 19, x2: 45, my: 418 - (stretch ? 7 : 0), r: stretch ? -24 : 0, wave: 0 });
  else if (pose === 'error') set(yellow.face, { yaw: 46, ey: 424.8, x1: 8.8, x2: 38.3, my: 434.5, r: -5, wave: 1 });
  else if (puzzled) { const k = clamp(0.75 + 1.3 * no, -1, 1), s = 28 * k; set(yellow.face, { yaw: (k > 0 ? 30 : 45) * k, ey: 416, x1: s - 23.5, x2: s + 23.5, my: 430, r: -4, wave: 0.6 }); }
  else if (pose === 'reveal') set(yellow.face, { yaw: -45, ey: 416.7, x1: -50, x2: -3.5, my: 430, r: 0, wave: 0 });
  else {
    const s = 28 * gy.x, up = 16 * Math.min(gy.y, 0.2);
    set(yellow.face, { yaw: (gy.x > 0 ? 25.5 : 45) * gy.x, ey: 414 + up, x1: s - 23.5, x2: s + 23.5, my: 427.8 + up * 1.05, r: pose === 'success' ? -14 : 0, wave: 0 });
  }
}

/* ---------- моргание ---------- */
function blinkSoon(c, at) { c.blinkAt = Math.min(c.blinkAt ?? Infinity, at); }
function updateBlinks(now) {
  for (const c of Object.values(cast)) {
    if (now < c.dazedUntil) { c.blink = 0; continue; }   // зажмурился от снежка
    if (c.blinkAt === undefined) c.blinkAt = now + 900 + Math.random() * 3500;
    const t = (now - c.blinkAt) / 150;
    if (t >= 1) { c.blinkAt = now + 1800 + Math.random() * 4200; c.blink = 1; }
    else c.blink = t > 0 ? Math.abs(1 - 2 * t) : 1;
  }
}

/* Сюда каждая функция рисования кладёт готовую позу: по ней plush.js строит объёмных персонажей.
   SVG-версия остаётся запасной — если в браузере нет WebGL. */
const pose3d = {};

/* ---------- геометрия тел ---------- */
/* Бок тела — две квадратичные дуги: низ, c1, середина, c2, верх. */
const straight = (b, t) => [...b, ...mix(b, t, 0.25), ...mix(b, t, 0.5), ...mix(b, t, 0.75), ...t];
const curved = (b, c, t) => { const p = mix(b, c, 0.5), q = mix(c, t, 0.5); return [...b, ...p, ...mix(p, q, 0.5), ...q, ...t]; };
const broken = (b, m, t) => [...b, ...mix(b, m, 0.5), ...m, ...mix(m, t, 0.5), ...t];

const PURPLE_BEND = [curved([137, 508], [131, 338], [223, 244]), curved([247, 508], [217, 396], [290, 315])];
const PURPLE_KINK = [broken([190, 508], [121.5, 355.5], [141.5, 265.5]), broken([306, 508], [233.5, 344], [245.3, 288])];
const BLACK_BEND = [curved([217, 508], [266, 430], [243, 365]), curved([284, 508], [328, 425], [307, 339.5])];

const quadBody = (l, r) => {
  const p = (a, i) => `${n(a[i])},${n(a[i + 1])}`;
  return `M${p(l, 0)}Q${p(l, 2)} ${p(l, 4)}Q${p(l, 6)} ${p(l, 8)}L${p(r, 8)}Q${p(r, 6)} ${p(r, 4)}Q${p(r, 2)} ${p(r, 0)}Z`;
};

/* Сомкнутая линза: из неё получаются точка, улыбка, хмурый рот, прищур. */
/* k — насколько круглы плечи: 1 — точка, меньше — мягкая дуга. */
const lens = (w, t, b, k = 1) => `M${n(-w)},0C${n(-w * k)},${n(t)} ${n(w * k)},${n(t)} ${n(w)},0C${n(w * k)},${n(b)} ${n(-w * k)},${n(b)} ${n(-w)},0Z`;
const softness = (stroke) => 1 - 0.55 * clamp(stroke / 2.2, 0, 1);

/* ---------- наряды ---------- */
const wear = { santa: $('santa'), cap: $('santaCap'), fold: $('santaFold'), pom: $('santaPom'), beanie: $('beanie'), antlers: $('antlers'), scarf: $('scarf'), band: $('scarfBand'), tail: $('scarfTail'), stripes: $('scarfStripes') };
/* кончик колпака — слабая пружина: болтается и всегда падает вниз, куда бы ни наклонилась голова */
const capTip = springs({ x: -33, y: -22 }, 13, 0.32);

function drawSanta(l, r, size) {
  const rot = Math.atan2(r[9] - l[9], r[8] - l[8]);
  at(wear.santa, lerp(l[8], r[8], 0.44), lerp(l[9], r[9], 0.44), rot / RAD, size);
  wear.santa.style.display = size < 0.05 ? 'none' : '';
  const s = Math.sin(rot);
  set(capTip, { x: s > 0.35 ? 36 : -35 + 30 * Math.max(0, s), y: -20 - 6 * Math.abs(s) + purple.body.hop.vel * 0.03 });
  const x = capTip.x.v, y = capTip.y.v;
  const dir = x < 0 ? 1 : -1,   // свисает влево или, зеркально, вправо
    q = (px, py) => `${n(px * dir)},${n(py)}`;
  wear.cap.setAttribute('d', `M${q(-32, -4)}C${q(-31, -18)} ${q(-27, -28)} ${q(-20, -34)}C${q(-24, -32)} ${n(x + 7 * dir)},${n(y - 6)} ${n(x)},${n(y)}C${n(x - 2 * dir)},${n(y - 18)} ${q(-14, -56)} ${q(2, -54)}C${q(18, -52)} ${q(30, -30)} ${q(32, -4)}Z`);
  wear.fold.setAttribute('d', `M${q(-19, -34)}C${q(-12, -39)} ${q(-4, -40)} ${q(3, -37)}`);
  at(wear.pom, x, y + 1);
  pose3d.santa = { x: lerp(l[8], r[8], 0.44), y: lerp(l[9], r[9], 0.44), rot, size, tipX: x, tipY: y };
}

/* шарф точно по ширине тела: край ищется на той же кривой, что и бок */
function drawScarf(x0, x1, L, cy, m, base, size) {
  wear.scarf.style.display = size < 0.05 ? 'none' : '';
  const y = cy + 25, bez = (a, b, c, d, u) => { const v = 1 - u; return v * v * v * a + 3 * v * v * u * b + 3 * v * u * u * c + u * u * u * d; };
  const shift = (h) => {
    let lo = 0, hi = 1;
    for (let i = 0; i < 14; i++) { const u = (lo + hi) / 2; if (bez(base, base - 0.4 * m, cy + 0.3 * m, cy, u) > h) lo = u; else hi = u; }
    return bez(0, 0.45 * L, L, L, lo);
  };
  const a = x0 + shift(y) + 1, b = x1 + shift(y) - 1, w = b - a;
  const P = (u) => [a + w * u, y + 7 * 4 * u * (1 - u) * 0.5];
  wear.band.setAttribute('d', `M${n(a)},${n(y)}Q${n(a + w / 2)},${n(y + 7)} ${n(b)},${n(y)}`);
  const [tx, ty] = P(0.24), sw = -L * 0.25;
  pose3d.scarf = { a, b, y, tx, ty, sw, size };
  wear.tail.setAttribute('d', `M${n(tx)},${n(ty)}Q${n(tx + 1)},${n(ty + 14)} ${n(tx + sw)},${n(ty + 30)}`);
  wear.stripes.setAttribute('d', [0.08, 0.42, 0.62, 0.82].map((u) => { const [px, py] = P(u); return `M${n(px)},${n(py - 6)}v12`; }).join('') + `M${n(tx + sw * 0.55 - 6)},${n(ty + 19)}h12M${n(tx + sw * 0.9 - 6)},${n(ty + 26)}h12`);
}

/* ---------- отрисовка ---------- */
const el = {
  pBody: $('pBody'), pFace: $('pFace'), pEyes: $('pFace').querySelectorAll('.eye'), pMouth: $('pMouth'), purple: $('purple'),
  bBody: $('bBody'), bStrip: $('bStrip'), bFace: $('bFace'), bEyes: $('bFace').querySelectorAll('.eye'), black: $('black'),
  oBody: $('oBody'), oBean: $('oBean'), oFace: $('oFace'), oEyes: $('oFace').querySelectorAll('.eye'), oMouth: $('oMouth'), orange: $('orange'),
  yBody: $('yBody'), yEyes: $('yellow').querySelectorAll('.eye'), yMouth: $('yMouth'), yClip: $('yMouthClip'), yellow: $('yellow'),
};
const at = (node, x, y, r = 0, sx = 1, sy = sx) => node.setAttribute('transform', `translate(${n(x)} ${n(y)}) rotate(${n(r)}) scale(${n(sx)} ${n(sy)})`);

function drawEyes(eyes, gap, reach, rot, look, blink, scale = 1) {
  const c = Math.cos(-rot * RAD), s = Math.sin(-rot * RAD);
  const len = Math.max(1, Math.hypot(look.x.v, look.y.v));
  const px = (look.x.v / len) * reach, py = (look.y.v / len) * reach;
  eyes.forEach((eye, i) => {
    at(eye, i ? gap : -gap, 0, 0, scale, scale * Math.max(blink, 0.04));
    at(eye.lastElementChild, px * c - py * s, px * s + py * c);
  });
}

function drawPurple(o = {}) {
  const b = purple.body, f = purple.face, h = b.h.v, sh = 41 * b.shear.v * (h / 234), w = o.widen || 0;
  let l = straight([140 - w / 2, FLOOR], [140 - w / 2 + sh, FLOOR - h]);
  let r = straight([247 + w / 2, FLOOR], [247 + w / 2 + sh, FLOOR - h]);
  if (Math.abs(b.bend.v) > 0.001) { l = mix(l, PURPLE_BEND[0], b.bend.v); r = mix(r, PURPLE_BEND[1], b.bend.v); }
  if (Math.abs(b.kink.v) > 0.001) { l = mix(l, PURPLE_KINK[0], b.kink.v); r = mix(r, PURPLE_KINK[1], b.kink.v); }
  el.pBody.setAttribute('d', quadBody(l, r));
  drawSanta(l, r, o.eyes ?? 1);
  el.purple.setAttribute('transform', o.group || `translate(0 ${n(-b.hop.v)})`);
  const drop = (REST.purpleH - h) * (1 - b.kink.v) + (o.faceDrop || 0);
  at(el.pFace, f.x.v, f.y.v + drop, f.r.v);
  drawEyes(el.pEyes, 15.7, 1.6, f.r.v, purple.look, purple.blink, o.eyes ?? 1);
  const mw = f.mw.v, mc = f.mc.v * (1 - clamp((f.mt.v - 5) / 4, 0, 1));   // пока рот вытянут, он не гнётся
  el.pMouth.setAttribute('d', `M${n(-mw)},${n(-mc / 4)}Q0,${n(mc * 0.75)} ${n(mw)},${n(-mc / 4)}`);
  el.pMouth.setAttribute('stroke-width', n(Math.max(0, f.mt.v)));
  at(el.pMouth, 0, f.my.v, 0, o.eyes ?? 1);
  pose3d.purple = { left: l, right: r, roll: o.roll, hop: b.hop.v, size: o.eyes ?? 1, x: f.x.v, y: f.y.v + drop, r: f.r.v, my: f.my.v, mw, mc, mt: f.mt.v };
}

function drawBlack(o = {}) {
  const b = black.body, f = black.face, h = b.h.v, sh = 29 * b.shear.v * (h / 165);
  el.black.setAttribute('transform', `translate(0 ${n(-b.hop.v)})`);
  if (o.strip) {
    const [tx, ty, cx, cy, hx, hy] = o.strip;
    el.bStrip.setAttribute('d', `M${n(tx)},${n(ty)}Q${n(cx)},${n(cy)} ${n(hx)},${n(hy)}`);
    el.bBody.setAttribute('d', '');
    const a = Math.atan2(hy - cy, hx - cx);
    const r = a / RAD + 90;
    at(wear.beanie, hx, hy, r);
    at(el.bFace, hx - 15.5 * Math.cos(a), hy - 15.5 * Math.sin(a), r);
    drawEyes(el.bEyes, 8.6, 2.6, r, black.look, black.blink);
    pose3d.black = { strip: o.strip, hop: b.hop.v, x: hx - 15.5 * Math.cos(a), y: hy - 15.5 * Math.sin(a), r, hat: [hx, hy, r] };
    return;
  }
  el.bStrip.setAttribute('d', '');
  let l = straight([217, FLOOR], [217 + sh, FLOOR - h]);
  let r = straight([284, FLOOR], [284 + sh, FLOOR - h]);
  if (Math.abs(b.bend.v) > 0.001) { l = mix(l, BLACK_BEND[0], b.bend.v); r = mix(r, BLACK_BEND[1], b.bend.v); }
  el.bBody.setAttribute('d', quadBody(l, r));
  at(wear.beanie, (l[8] + r[8]) / 2, (l[9] + r[9]) / 2, Math.atan2(r[9] - l[9], r[8] - l[8]) / RAD);
  at(el.bFace, f.x.v, f.y.v, f.r.v);
  drawEyes(el.bEyes, 8.6, 2.6, f.r.v, black.look, black.blink);
  pose3d.black = { left: l, right: r, hop: b.hop.v, x: f.x.v, y: f.y.v, r: f.r.v, hat: [(l[8] + r[8]) / 2, (l[9] + r[9]) / 2, Math.atan2(r[9] - l[9], r[8] - l[8]) / RAD] };
}

function drawOrange(o = {}) {
  const b = orange.body, f = orange.face, k = b.lean.v, a = Math.abs(k), s = o.size ?? 1;
  if (o.bean) {
    const [x, y, rot, len, thick, bow] = o.bean;
    el.oBean.setAttribute('d', `M${n(-len / 2)},0Q0,${n(bow)} ${n(len / 2)},0`);
    el.oBean.setAttribute('stroke-width', n(thick));
    at(el.oBean, x, y, rot);
  } else el.oBean.setAttribute('d', '');
  el.oBody.style.display = el.oFace.style.display = wear.antlers.style.display = o.bean ? 'none' : '';
  const L = 70 + (k < 0 ? 6.5 * k : 0), R = 247.5 + (k > 0 ? 5.3 * k : 0);
  const tx = 158.7 + (k > 0 ? 20 : 17) * k, h = b.h.v + 6.5 * a, ty = FLOOR - h, c = 0.5523;
  const kl = c * h * (1 - (k > 0 ? 0.12 : 0.25) * k), kr = c * h * (1 + (k > 0 ? 0.45 : 0.1) * k);
  const hl = c * (tx - L), hr = c * (R - tx) * (1 + 0.12 * Math.max(k, 0));
  el.oBody.setAttribute('d', `M${n(L)},${FLOOR}C${n(L)},${n(FLOOR - kl)} ${n(tx - hl)},${n(ty)} ${n(tx)},${n(ty)}C${n(tx + hr)},${n(ty)} ${n(R)},${n(FLOOR - kr)} ${n(R)},${FLOOR}Z`);
  el.orange.setAttribute('transform', `translate(158.7 ${n(FLOOR - b.hop.v)}) scale(${n(s)}) translate(-158.7 ${-FLOOR})`);
  at(wear.antlers, tx, ty, 5 * k);
  at(el.oFace, f.x.v + (o.faceX || 0), f.y.v, f.r.v);
  const eye = lens(Math.max(0.1, f.ew.v), f.et.v, f.eb.v, softness(f.es.v)), squint = f.es.v > 1;
  el.oEyes.forEach((e, i) => {
    e.setAttribute('d', eye);
    e.setAttribute('stroke-width', n(Math.max(0, f.es.v)));
    at(e, i ? 20.7 : -20.7, 0, 0, 1, squint ? 1 : Math.max(orange.blink, 0.12));
  });
  el.oMouth.setAttribute('d', lens(Math.max(0.1, f.mw.v), f.mtop.v, f.mbot.v, softness(f.ms.v)));
  el.oMouth.setAttribute('stroke-width', n(Math.max(0, f.ms.v)));
  at(el.oMouth, 0, f.my.v);
  pose3d.orange = { bean: o.bean, size: s, hop: b.hop.v, L, R, tx, ty, kl, kr, hl, hr, lean: k, x: f.x.v + (o.faceX || 0), y: f.y.v, r: f.r.v, my: f.my.v, mw: f.mw.v, mtop: f.mtop.v, mbot: f.mbot.v, ms: f.ms.v, ew: f.ew.v, et: f.et.v, eb: f.eb.v, es: f.es.v };
}

function drawYellow(o = {}) {
  const b = yellow.body, f = yellow.face, R = 37.7, CX = 303.7, L = b.lean.v, h = b.h.v;
  const cy = FLOOR - h + R, base = Math.max(FLOOR, cy), m = (base - cy);
  const x0 = CX - R, x1 = CX + R;
  el.yellow.firstElementChild.setAttribute('d',
    `M${n(x0)},${n(base)}C${n(x0 + 0.45 * L)},${n(base - 0.4 * m)} ${n(x0 + L)},${n(cy + 0.3 * m)} ${n(x0 + L)},${n(cy)}` +
    `A${R},${R} 0 0 1 ${n(x1 + L)},${n(cy)}C${n(x1 + L)},${n(cy + 0.3 * m)} ${n(x1 + 0.45 * L)},${n(base - 0.4 * m)} ${n(x1)},${n(base)}Z`);
  at(el.yellow, 0, -b.hop.v);
  drawScarf(x0, x1, L, cy, m, base, clamp((h - 96) / 10, 0, 1));
  /* лицо «ездит» по цилиндру: дальний глаз уходит за край */
  el.yEyes.forEach((e, i) => {
    const ang = f.yaw.v + (i ? 39.4 : -39.4);
    const edge = clamp((60 - Math.abs(ang)) / 12, 0, 1);
    e.setAttribute('cx', n(CX + L + R * Math.sin(ang * RAD)));
    e.setAttribute('cy', n(f.ey.v));
    e.setAttribute('rx', n(2.7 * edge));
    e.setAttribute('ry', n(2.7 * edge * Math.max(yellow.blink, 0.15)));
  });
  const a = f.x1.v, len = Math.max(1, f.x2.v - a), w = 5.5 * f.wave.v;
  el.yMouth.setAttribute('d', `M0,0C${n(len * 0.38)},${n(w)} ${n(len * 0.55)},${n(-w * 1.2)} ${n(len)},${n(-w * 0.1)}`);
  at(el.yMouth, CX + L + a, f.my.v, f.r.v);
  el.yClip.setAttribute('x', n(o.freeMouth ? 0 : x0 + L));
  el.yClip.setAttribute('width', n(o.freeMouth || f.wave.v < 0.3 ? 400 : 2 * R));
  pose3d.yellow = { L, cy, base, m, h, hop: b.hop.v, yaw: f.yaw.v, ey: f.ey.v, my: f.my.v, r: f.r.v, wave: f.wave.v };
}

/* ---------- вступление: куб катится, фасолина прыгает, полоска падает сверху ---------- */
/* Ключи: [время, ...значения]; между ними — сплайн Катмулла — Рома. */
function track(keys, t) {
  if (t <= keys[0][0]) return keys[0].slice(1);
  const last = keys.length - 1;
  if (t >= keys[last][0]) return keys[last].slice(1);
  let i = 0;
  while (t > keys[i + 1][0]) i++;
  const p0 = keys[Math.max(0, i - 1)], p1 = keys[i], p2 = keys[i + 1], p3 = keys[Math.min(last, i + 2)];
  const d = p2[0] - p1[0], u = (t - p1[0]) / d;
  return p1.slice(1).map((v1, j) => {
    const v0 = p0[j + 1], v2 = p2[j + 1], v3 = p3[j + 1];
    const m1 = p0 === p1 ? 0 : ((v2 - v0) / (p2[0] - p0[0])) * d;
    const m2 = p3 === p2 ? 0 : ((v3 - v1) / (p3[0] - p1[0])) * d;
    const u2 = u * u, u3 = u2 * u;
    return (2 * u3 - 3 * u2 + 1) * v1 + (u3 - 2 * u2 + u) * m1 + (-2 * u3 + 3 * u2) * v2 + (u3 - u2) * m2;
  });
}

const INTRO = {
  from: -0.42, to: 0.95,
  cube: [[-0.42, -110], [0, 138.5], [0.07, 184.5], [0.14, 198.5], [0.21, 196.4], [0.28, 193.7], [0.35, 193.5]],
  purpleH: [[0.35, 107], [0.42, 98], [0.49, 95], [0.56, 170], [0.63, 234], [0.7, 241], [0.77, 235], [0.9, 234]],
  purpleFace: [[0.49, 60, 0], [0.56, 57, 0.7], [0.63, 14, 1], [0.7, 0, 1]],
  purpleW: [[0.35, 0], [0.45, 7], [0.56, 7], [0.63, 0], [0.7, -4], [0.8, 0]],
  // x, y, поворот, длина, толщина, изгиб
  bean: [[-0.3, 0, 560, -110, 22, 26, 0], [0, 43.7, 500, -85, 22, 27, 0], [0.07, 78, 409, -55, 32, 26, -8], [0.14, 97.5, 392, -18, 28, 26, -14], [0.21, 109, 388, 6, 28, 27, -12], [0.28, 118.7, 392, 28, 28, 28, -9], [0.35, 141, 416, 68, 24, 36, -5], [0.41, 157, 490, 90, 20, 60, 0]],
  orange: [[0.41, 0.5, -20], [0.42, 0.57, -20], [0.49, 1, -30], [0.56, 1.1, -14], [0.63, 1.06, 2], [0.7, 1.01, 0], [0.8, 1, 0]],
  // хвост x,y — изгиб x,y — голова x,y
  strip: [[-0.42, 244, -140, 242, -60, 246, 60], [0, 248, 60, 248, 160, 267.5, 238.8], [0.07, 252, 60, 252, 160, 272, 238], [0.14, 252, 62, 252, 160, 264, 239], [0.21, 262, 66, 254, 160, 236, 244], [0.28, 284, 100, 256, 188, 188, 239], [0.35, 334, 240, 257, 262, 173.6, 221], [0.42, 296.7, 453.5, 250, 384.5, 206.7, 315.6], [0.49, 250, 508, 252, 430, 262, 343], [0.56, 246, 508, 250, 425, 290.6, 352], [0.63, 248, 508, 252, 425, 272, 344.5], [0.7, 251, 508, 249, 425, 241, 342], [0.77, 251, 508, 250, 425, 243, 342], [0.92, 250.5, 508, 250.5, 425, 250.5, 343]],
  yellowH: [[-0.3, 0], [-0.1, 54], [0, 50], [0.42, 50], [0.49, 64], [0.56, 106], [0.63, 127], [0.7, 125], [0.77, 122], [0.9, 120]],
  // глаз y, рот x1,x2,y, поворот рта, yaw
  yellowFace: [[-0.3, 534, -49, 10, 531, 23, 29], [-0.1, 480, -49, 10, 478, 23, 29], [0, 484, -49, 10, 482, 23, 29], [0.42, 484, -49, 10, 482, 23, 29], [0.49, 463, -40, 10, 470, 14, 25], [0.56, 427, -36, 19, 441, 3, 0], [0.63, 414, -11, 38, 427, 0, 4], [0.7, 414, 5, 50, 428, 0, 25], [0.9, 414, 4.7, 51, 428, 0, 25]],
};

function drawIntro(t) {
  const cx = track(INTRO.cube, t)[0], [h] = track(INTRO.purpleH, t);
  const rot = ((cx - 193.5) / 107) * 90;
  purple.body.h.snap(h);
  const [drop, eyes] = track(INTRO.purpleFace, t);
  // катящийся куб касается пола углом: центр поднимается на |sin|+|cos|
  const cy = FLOOR - 53.5 * (Math.abs(Math.sin(rot * RAD)) + Math.abs(Math.cos(rot * RAD)));
  drawPurple({
    faceDrop: drop, eyes, widen: track(INTRO.purpleW, t)[0], roll: t < 0.35 ? [cx, cy, rot] : null,
    group: t < 0.35 ? `translate(${n(cx)} ${n(cy)}) rotate(${n(rot)}) translate(-193.5 ${-(FLOOR - 53.5)})` : '',
  });

  drawBlack(t < 0.92 ? { strip: track(INTRO.strip, t) } : {});

  if (t < 0.41) drawOrange({ bean: track(INTRO.bean, t) });
  else { const [size, faceX] = track(INTRO.orange, t); drawOrange({ size, faceX }); }

  yellow.body.h.snap(track(INTRO.yellowH, t)[0]);
  const y = track(INTRO.yellowFace, t);
  ['ey', 'x1', 'x2', 'my', 'r', 'yaw'].forEach((k, i) => yellow.face[k].snap(y[i]));
  drawYellow({ freeMouth: t < 0.5 });
}

/* ---------- радостные прыжки ---------- */
function celebrate() {
  [orange, yellow, black, purple].forEach((c, i) => {
    c.body.hop.freq = 15; c.body.hop.damp = 0.28;
    setTimeout(() => { c.body.hop.vel = 420 - i * 30; }, i * 80);
  });
}

/* ---------- попадание снежка ---------- */
const bodies = [['yellow', 'yBody'], ['orange', 'oBody'], ['black', 'bBody'], ['purple', 'pBody']];   // от ближнего к дальнему
function whoIsAt(clientX, clientY) {
  const p = toScene(clientX, clientY);
  const hit = bodies.find(([name, body]) => {
    const pt = sceneSvg.createSVGPoint();
    pt.x = p.x; pt.y = p.y + cast[name].body.hop.v;
    return p.y < FLOOR - 4 && el[body].isPointInFill(pt);
  });
  return hit ? hit[0] : null;
}
function flinch(name, dir, now) {
  const b = cast[name].body;
  cast[name].dazedUntil = now + 420;
  b.hop.vel += 130;
  if (b.shear) b.shear.vel += dir * 5;
  if (name === 'yellow') b.lean.vel += dir * 260;
  if (name === 'orange') b.lean.vel += dir * 12;
  capTip.x.vel += dir * 220;
}

/* ---------- главный цикл ---------- */
let introStart = null;
let lastNow = 0;
const onFrame = [];   // сюда login.js добавляет свою отрисовку (глаз в поле пароля)
const calm = matchMedia('(prefers-reduced-motion: reduce)').matches;

function simulate(now, dt) {
  aim(now);
  const steps = Math.max(1, Math.ceil(dt / 0.004));
  for (let i = 0; i < steps; i++) { castSprings.forEach((s) => s.step(dt / steps)); capTip.x.step(dt / steps); capTip.y.step(dt / steps); }
  // прыжок не проваливает персонажей под пол
  Object.values(cast).forEach(({ body: { hop } }) => { if (hop.v < 0) { hop.v = 0; hop.vel = Math.abs(hop.vel) * 0.45; } });
  updateBlinks(now);
  drawPurple(); drawBlack(); drawOrange(); drawYellow();
}

function frame(now) {
  const dt = Math.min(0.05, (now - lastNow) / 1000 || 0.016);
  lastNow = now;
  introStart ??= now;
  const t = INTRO.from + (now - introStart) / 1000;
  if (!calm && t < INTRO.to) drawIntro(t);
  else simulate(now, dt);
  onFrame.forEach((fn) => fn(now, dt));
  requestAnimationFrame(frame);
}
requestAnimationFrame(frame);

/* ---------- мышь → координаты сцены ---------- */
const sceneSvg = $('scene');
function toScene(clientX, clientY) {
  const m = sceneSvg.getScreenCTM().inverse();
  return { x: clientX * m.a + m.e, y: clientY * m.d + m.f };
}
addEventListener('pointermove', (e) => { Object.assign(pointer, toScene(e.clientX, e.clientY), { seen: true }); });
