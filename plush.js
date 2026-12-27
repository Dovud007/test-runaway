/* Плюшевые персонажи: настоящая 3D-форма, ворс, тени, блестящие глаза.
   Поза приходит из scene.js (pose3d), поэтому все движения и эмоции те же, что у плоских.
   Нет WebGL2 — страница молча остаётся с плоскими. */
(() => {
  const canvas = $('plush'), stage = $('stage');
  const gl = canvas.getContext('webgl2', { alpha: true, antialias: true, premultipliedAlpha: true, powerPreference: 'high-performance' });
  if (!gl) { canvas.remove(); return; }

  /* ---------- стиль ----------
     0 — плюш; остальное — примеры, открываются как index.html?style=1…9 */
  const PICK = clamp(parseInt(new URLSearchParams(location.search).get('style'), 10) || 0, 0, 9), STYLE = [0, 1, 2, 7, 8, 9, 4, 3, 6, 5][PICK], TOON = STYLE > 0;   // номер на странице примеров → номер в шейдере
  const LOOK = [{}, { line: 1.9, eye: 1.42 }, { eye: 1.45, iris: true }, { eye: 1.22 }, { eye: 1.36 }, { line: 1.5, eye: 1.32, boil: true }, { line: 0.9, eye: 1.38, sticker: true }, { eye: 1.62, iris: true, goggles: true }, { eye: 1.4, jelly: true }, { eye: 1.36, jelly: true }][STYLE];
  const EYE = LOOK.eye || 1;

  /* ---------- шейдеры ---------- */
  const TILT = 0.15;   // смотрим чуть сверху: видно макушки и верх шапок
  const VS = `#version 300 es
  layout(location=0) in vec3 aPos; layout(location=1) in vec3 aNor; layout(location=2) in vec3 aRest; layout(location=3) in vec2 aUv;
  uniform mat4 uM, uLight; uniform float uShell, uFur, uZ0, uLine, uPuff, uBoil; uniform vec2 uShift; uniform vec3 uJig; uniform bool uShadowPass;
  out vec3 vP, vN, vRest; out vec2 vUv; out vec3 vS;
  void main() {
    vec3 n = normalize(transpose(inverse(mat3(uM))) * aNor);
    vec3 p = (uM * vec4(aPos, 1.0)).xyz;
    p += normalize(n + vec3(0.0, -0.45, 0.0) * uShell) * uFur * uShell;          // ворсинки чуть клонятся вниз
    if (uPuff > 0.0) p += n * uPuff * (sin(aRest.x * 0.62 + 1.0) * sin(aRest.y * 0.66 + 2.0) * sin(aRest.z * 0.64) + 0.35);      // мультяшный «облачный» мех
    if (uLine > 0.0) p += n * uLine * (1.0 + (uBoil >= 0.0 ? 0.55 * sin(p.x * 0.21 + uBoil * 2.1) * sin(p.y * 0.17 - uBoil * 1.3) + 0.2 * sin(p.x * 0.6 + p.y * 0.5 + uBoil) : 0.0));   // контур: та же форма, чуть толще
    if (uJig.y > 0.0) { float hgt = clamp(p.y / 230.0, 0.0, 1.0), ph = p.z * 0.02; p.x += (sin(p.y * 0.050 - uJig.x * 7.0 + ph) * 0.65 + sin(p.y * 0.021 + uJig.x * 4.3) * 0.6) * uJig.y * hgt; p.y += sin(p.x * 0.060 + uJig.x * 6.1) * uJig.y * 0.45 * hgt; }   // желе подрагивает
    p.xy += uShift;
    vP = p; vN = n; vRest = aRest; vUv = aUv;
    vec4 s = uLight * vec4(p + n * 1.2, 1.0); vS = s.xyz * 0.5 + 0.5;
    if (uShadowPass) { gl_Position = uLight * vec4(p, 1.0); return; }
    float ys = p.y - (p.z - uZ0) * ${TILT};
    gl_Position = vec4((p.x - 4.0) / 411.0 * 2.0 - 1.0, 1.0 - (508.0 - ys - 119.0) / 507.0 * 2.0, -p.z / 400.0, 1.0);
  }`;
  const FS = `#version 300 es
  precision highp float; precision highp sampler2DShadow;
  in vec3 vP, vN, vRest; in vec2 vUv; in vec3 vS; out vec4 o;
  uniform sampler2DShadow uSh; uniform bool uShadowPass;
  uniform vec3 uCol, uCol2, uSun, uSunCol, uSky, uGround, uRim; uniform vec4 uCheek[2]; uniform vec3 uTrim[5]; uniform float uShell, uFur, uCell, uGloss, uLine, uNight, uBoil; uniform int uMat; uniform vec4 uFlat; uniform float uLid;
  float h31(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
  float noise(vec3 x) { vec3 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(mix(h31(i), h31(i + vec3(1,0,0)), f.x), mix(h31(i + vec3(0,1,0)), h31(i + vec3(1,1,0)), f.x), f.y), mix(mix(h31(i + vec3(0,0,1)), h31(i + vec3(1,0,1)), f.x), mix(h31(i + vec3(0,1,1)), h31(i + vec3(1,1,1)), f.x), f.y), f.z); }
  vec3 bump(vec3 n, float h, float k) { vec3 dx = dFdx(vP), dy = dFdy(vP), r1 = cross(dy, n), r2 = cross(n, dx); float d = dot(dx, r1); vec3 g = sign(d) * (dFdx(h) * r1 + dFdy(h) * r2); return normalize(abs(d) * n - k * g); }
  float shadow() { float s = 0.0; float a = ${TOON ? '0.6' : 'h31(vec3(gl_FragCoord.xy, 1.0)) * 6.283'};
    for (int i = 0; i < 10; i++) { float r = sqrt((float(i) + 0.5) / 10.0) * 0.011, t = a + float(i) * 2.399; s += texture(uSh, vec3(vS.xy + r * vec2(cos(t), sin(t)), vS.z - 0.0045)); } return s / 10.0; }
  vec3 film(vec3 x) { vec3 v = max(x, 0.0) * 0.62; return clamp((v * (2.51 * v + 0.03)) / (v * (2.43 * v + 0.59) + 0.14), 0.0, 1.0); }
  const int STYLE = ${STYLE};
  vec3 srgb(vec3 c) { c = clamp(c, 0.0, 1.0); return mix(c * 12.92, 1.055 * pow(max(c, 1e-5), vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c)); }
  void toon() {
    vec3 n = normalize(vN), V = normalize(vec3(0.0, ${TILT}, 1.0)); if (dot(n, V) < 0.0) n = -n;
    vec3 c = uCol; float ribs = 0.0;
    if (uMat == 1) {                                                   // шапка и шарф: крупные простые рубчики вместо вязки
      if (uCol2.x >= 0.0) c = mix(c, uCol2, smoothstep(0.44, 0.47, abs(fract(vUv.x / uCell) - 0.5) + 0.12));
      if (uCol2.x < -1.5) { ribs = sin(vUv.x * 6.2832 / 5.2); c *= 1.0 + 0.10 * smoothstep(-0.25, 0.25, ribs); }
    }
    if (uMat == 4) { float e = smoothstep(0.0, 0.3, vUv.y); c = mix(c * 0.6, c, e); if (uCol2.x >= 0.0) c = mix(uCol2, c, smoothstep(0.50, 0.54, length(vec2((vUv.x - 0.5) * 1.25, (vUv.y - 1.10) * 0.95)))); }
    if (uMat == 4 && STYLE == 7 && uCol2.x >= 0.0) { float t = smoothstep(0.50, 0.45, vUv.y) * smoothstep(0.02, 0.06, vUv.y); float gap = smoothstep(0.03, 0.08, abs(fract(vUv.x * 5.0) - 0.5) * 2.0 < 0.9 ? 1.0 : (1.0 - abs(fract(vUv.x * 5.0) - 0.5) * 2.0)); c = mix(c, vec3(0.93, 0.92, 0.86) * mix(0.62, 1.0, gap), t); }
    if (uMat == 0) for (int i = 0; i < 2; i++) { vec2 q = (vP.xy - uCheek[i].xy) / uCheek[i].z; float d = length(q * vec2(0.92, 1.25)); float k = STYLE == 1 || STYLE == 6 ? 1.0 - smoothstep(0.94, 1.0, d) : exp(-d * d * 1.7); c = mix(c, STYLE == 5 ? vec3(0.95, 0.30, 0.30) : vec3(1.0, 0.27, 0.36), clamp(uCheek[i].w * 1.15, 0.0, 0.85) * k * step(0.0, n.z)); }
    if (STYLE == 3 && uMat != 2) {                                     // пластилин: вмятины и отпечатки пальцев
      float a = noise(vRest * 0.060) * 3.0 + noise(vRest * 0.13) * 0.9; vec3 cell = floor(vRest / 21.0), w = (cell + 0.5 + 0.35 * (vec3(h31(cell), h31(cell + 9.0), h31(cell + 23.0)) - 0.5)) * 21.0; float d = length((vRest - w) * vec3(1.0, 0.72, 1.0));
      float print = sin(d * 3.3 + noise(vRest * 0.3) * 3.0) * smoothstep(8.5, 3.0, d) * step(0.42, h31(cell + 3.0)); n = bump(n, a + print * 0.055, 0.85); c *= 0.95 + 0.10 * noise(vRest * 0.13);
    }
    float sh = shadow(), nl = dot(n, uSun), nv = max(dot(n, V), 0.0), low = smoothstep(-10.0, 190.0, vP.y); vec3 col, tint = mix(vec3(1.0), vec3(0.80, 0.84, 1.06), uNight);
    vec3 h = normalize(uSun + V), rr = reflect(-V, n);
    float alpha = 1.0;
    if (STYLE >= 8 && uMat == 0 && uCol2.y > 0.5) {                    // желе и мармелад: свет проходит насквозь
      if (dot(normalize(vN), V) < 0.02) discard;
      vec2 sd = normalize(uSun.xy); float thick = pow(nv, 0.75), through = pow(clamp(dot(-n.xy, sd) * 0.5 + 0.5, 0.0, 1.0), 2.2) * (1.0 - 0.35 * nv);   // светится сторона напротив солнца
      vec3 deep = pow(c, vec3(1.0 + 0.42 * thick)); float d = clamp((nl + 0.6) / 1.6, 0.0, 1.0);
      col = deep * (0.42 + 0.50 * d * mix(0.7, 1.0, sh)) + pow(c, vec3(0.62)) * through * 0.62 + pow(c, vec3(0.55)) * pow(1.0 - nv, 2.2) * 0.42;
      if (STYLE == 8) {
        for (int k = 0; k < 2; k++) { float sc = k == 0 ? 19.0 : 11.0; vec2 q = (vRest.xy + vec2(0.0, vRest.z * 0.15) + (n.xy) * (k == 0 ? 7.0 : 3.0)) / sc + float(k) * 7.3, id = floor(q); float h0 = h31(vec3(id, 3.0 + float(k))); vec2 ce = 0.5 + 0.34 * (vec2(h31(vec3(id, 5.0)), h31(vec3(id, 9.0))) - 0.5), v2 = fract(q) - ce; float rad = 0.07 + 0.13 * h31(vec3(id, 13.0)), dd = length(v2) / rad;   // пузырьки внутри
          if (h0 > 0.66) { col += pow(c, vec3(0.45)) * 0.34 * smoothstep(1.0, 0.86, dd) * smoothstep(0.35, 0.95, dd); col += vec3(0.8) * smoothstep(0.30, 0.16, length(v2 / rad - sd * vec2(0.45))); } }
        vec3 b = normalize(vec3(uSun.x * 1.5, 1.75, 0.62)), bx = normalize(cross(vec3(0, 1, 0), b)), by = cross(b, bx); vec2 q = vec2(dot(rr, bx), dot(rr, by)) / max(dot(rr, b), 0.05); float box = smoothstep(0.30, 0.19, length(q * vec2(0.75, 1.0))) * step(0.0, dot(rr, b));
        col += vec3(0.62) * box + vec3(0.9) * pow(max(dot(n, h), 0.0), 240.0) + 0.45 * pow(1.0 - nv, 5.0) * uSky; alpha = mix(0.52, 0.86, thick); alpha = max(alpha, min(1.0, box + 0.3));
      } else {
        vec3 g = mat3(0.80, 0.36, -0.48, -0.60, 0.48, -0.64, 0.0, 0.80, 0.60) * vRest / 1.55; g += (vec3(noise(vRest * 0.33), noise(vRest * 0.33 + 19.0), noise(vRest * 0.33 + 41.0)) - 0.5) * 4.0; vec3 id = floor(g); float k = h31(id); vec3 jit = (vec3(h31(id + 31.0), h31(id + 37.0), h31(id + 43.0)) - 0.5) * 0.5; float cr = smoothstep(0.50, 0.36, length(fract(g) - 0.5 + jit)) * step(0.30, k * (0.70 + 0.55 * noise(vRest * 0.12)));   // кристаллики сахара
        vec3 fn = normalize(n + 1.5 * (vec3(h31(id + 3.0), h31(id + 7.0), h31(id + 13.0)) - 0.5)); float glint = pow(max(dot(fn, h), 0.0), 22.0);
        col = mix(col, mix(col, vec3(1.0), 0.62) * (0.62 + 0.45 * max(dot(fn, uSun), 0.0)), cr * 0.80) + vec3(1.2) * glint * cr; alpha = mix(0.86, 0.98, thick);
      }
    } else if (STYLE >= 8) {                                           // шапки, рога, глаза у желе — гладкие леденцы
      float d = clamp((nl + 0.5) / 1.5, 0.0, 1.0) * mix(0.62, 1.0, sh); col = c * (vec3(0.34, 0.31, 0.44) + vec3(0.86, 0.84, 0.80) * d) + vec3(0.55) * pow(max(dot(n, h), 0.0), 90.0) + 0.30 * pow(1.0 - nv, 4.0) * uSky;
    } else if (STYLE == 1) {                                           // мультик: два тона и обводка
      float l = smoothstep(0.44, 0.475, (nl * 0.5 + 0.5) * mix(0.62, 1.0, sh)); col = c * mix(mix(vec3(0.60, 0.52, 0.80), vec3(0.46, 0.46, 0.80), uNight), vec3(1.04), l);
      if (uMat != 4 && uMat != 2) col += (0.10 + 0.25 * c) * smoothstep(0.965, 0.975, dot(n, normalize(uSun * 1.5 + vec3(0.0, 0.35, 0.2)))) * 0.8;
    } else if (STYLE == 2 || STYLE == 7) {                                           // 3D-мультфильм: гладкие, матовые, мягкий свет
      float d = clamp((nl + 0.55) / 1.55, 0.0, 1.0); d *= mix(0.62, 1.0, sh); col = c * (mix(vec3(0.30, 0.27, 0.42), vec3(0.24, 0.27, 0.56), uNight) * mix(0.75, 1.1, clamp(n.y * 0.5 + 0.5, 0.0, 1.0)) + mix(vec3(0.94, 0.89, 0.80), vec3(0.76, 0.80, 0.94), uNight) * d * d);
      col += pow(c, vec3(0.7)) * vec3(1.0, 0.55, 0.45) * 0.16 * smoothstep(0.55, 0.15, abs(nl)) + (c * 0.8 + 0.16) * pow(1.0 - nv, 2.6) * (0.45 + 0.55 * n.y) * 0.75 + (STYLE == 7 ? 0.10 : 0.05) * pow(max(dot(n, h), 0.0), STYLE == 7 ? 26.0 : 12.0);
      if (uMat == 6) { col = c * (0.35 + 0.65 * d) + vec3(0.9) * pow(max(dot(n, h), 0.0), 40.0) + 0.55 * mix(uGround * 0.5, uSky, smoothstep(-0.3, 0.6, rr.y)) * (0.35 + 0.65 * pow(1.0 - nv, 2.0)); }   // металлический ободок
    } else if (STYLE == 3) {
      float d = clamp((nl + 0.30) / 1.30, 0.0, 1.0) * mix(0.50, 1.0, sh); col = c * (vec3(0.42, 0.42, 0.52) + mix(vec3(0.78, 0.74, 0.66), vec3(0.66, 0.72, 0.86), uNight) * d) + 0.10 * pow(max(dot(n, h), 0.0), 16.0) + c * 0.12 * pow(1.0 - nv, 3.0);
    } else if (STYLE == 4) {                                           // глянцевые фигурки
      float d = clamp((nl + 0.45) / 1.45, 0.0, 1.0) * mix(0.60, 1.0, sh); col = c * (vec3(0.26, 0.23, 0.38) + vec3(0.92, 0.90, 0.84) * d * d) * mix(0.80, 1.08, low) + c * c * 0.18;
      vec3 b = normalize(vec3(uSun.x * 0.9, 0.62, 0.72)), bx = normalize(cross(vec3(0, 1, 0), b)), by = cross(b, bx); vec2 q = vec2(dot(rr, bx), dot(rr, by)) / max(dot(rr, b), 0.05); float box = smoothstep(0.30, 0.24, abs(q.x)) * smoothstep(0.44, 0.37, abs(q.y)) * step(0.0, dot(rr, b));
      col += vec3(0.50) * box + vec3(0.7) * pow(max(dot(n, h), 0.0), 220.0) + (0.025 + 0.42 * pow(1.0 - nv, 4.5)) * mix(uGround * 0.6, uSky, smoothstep(-0.2, 0.7, rr.y)) * 0.8;
    } else if (STYLE == 5) {                                           // карандаш: штриховка в тени, зерно бумаги
      float l = (nl * 0.5 + 0.5) * mix(0.66, 1.0, sh), g = noise(vec3((vP.x * 0.77 + vP.y * 0.64) * 0.16, (vP.x * 0.64 - vP.y * 0.77) * 2.1, floor(uBoil) * 3.0)) * 0.62 + noise(vec3((vP.x * 0.70 + vP.y * 0.71) * 0.30, (vP.x * 0.71 - vP.y * 0.70) * 4.4, 3.0)) * 0.38, wob = noise(vec3(vP.xy * 0.09, floor(uBoil))) * 5.0;
      float s1 = smoothstep(0.30, 0.62, sin((vP.x + vP.y * 1.15) * 1.55 + wob) * 0.5 + 0.5), s2 = smoothstep(0.35, 0.65, sin((vP.x * 1.2 - vP.y) * 1.7 + wob * 1.3) * 0.5 + 0.5);
      col = c * mix(1.12, 0.92, g); col = mix(col, col * vec3(0.62, 0.52, 0.68), s1 * smoothstep(0.66, 0.42, l) * 0.8 * (0.5 + g)); col = mix(col, col * vec3(0.60, 0.52, 0.70), s2 * smoothstep(0.42, 0.24, l) * 0.7); if (uMat != 2 && uMat != 4) col = mix(col, vec3(1.0, 0.97, 0.90), 0.34 * smoothstep(0.60, 0.80, g) * smoothstep(0.35, 0.80, l));
    } else {                                                           // наклейки: плоский цвет, мягкий переход, белая кромка
      float l = smoothstep(0.30, 0.62, (nl * 0.5 + 0.5)); col = c * mix(vec3(0.80, 0.74, 0.90), vec3(1.05), l) * mix(0.90, 1.08, low) * mix(0.84, 1.0, sh);
    }
    if (uMat == 2 && STYLE != 5) col += vec3(0.10) * smoothstep(0.2, 0.9, n.y) * (STYLE == 1 || STYLE == 6 ? 0.0 : 1.0);
    if (uMat == 5) col = vec3(1.0); o = vec4(srgb(col * tint) * alpha, alpha);
  }
  void main() {
    if (uShadowPass) { o = vec4(1.0); return; }
    if (uLid > -5.0 && vRest.y / 9.0 < uLid) discard;                      // веко: верхняя часть шара
    if (uFlat.a > 0.0) { o = vec4(uFlat.rgb * uFlat.a, uFlat.a); return; }
    if (uLine > 0.0) { if (dot(normalize(vN), normalize(vec3(0.0, ${TILT}, 1.0))) > -0.03) discard; o = vec4(uCol, 1.0); return; }
    if (STYLE > 0) { toon(); return; }
    vec3 n = normalize(vN), V = normalize(vec3(0.0, ${TILT}, 1.0)); if (dot(n, V) < 0.0 && uMat != 0) n = -n;
    vec3 c = uCol; float occ = 1.0, wrap = 0.35, sheen = 0.0;
    if ((uMat == 2 || uMat == 3) && uCol2.x >= 0.0) c = mix(c, uCol2, smoothstep(0.235, 0.265, abs(fract(vUv.x / uCell) - 0.5)));      // полосы: арбуз, зонтик, надувной круг
    if (uMat == 0) {                                                   // плюш: ворс из слоёв
      vec3 q = mat3(0.80, 0.36, -0.48, -0.60, 0.48, -0.64, 0.0, 0.80, 0.60) * vRest / uCell; q += (vec3(noise(vRest * 0.31), noise(vRest * 0.31 + 19.0), noise(vRest * 0.31 + 41.0)) - 0.5) * 3.4;   // решётка повёрнута и смята: рядов не видно
      vec3 id = floor(q), f = fract(q) - 0.5; float rnd = h31(id); f += (vec3(h31(id + 7.0), h31(id + 13.0), h31(id + 29.0)) - 0.5) * 0.55;
      float tuft = noise(vRest * 0.11), len = (0.55 + 0.45 * rnd) * (0.72 + 0.5 * tuft);
      for (int i = 0; i < 5; i++) if (uTrim[i].z > 0.0 && n.z > -0.2) len *= mix(0.08, 1.0, smoothstep(0.80, 1.45, length((vP.xy - uTrim[i].xy) / uTrim[i].z)));   // вокруг глаз и рта шерсть подстрижена
      if (uShell > 0.0 && (uShell > len || length(f) > 0.62 * (1.0 - 0.62 * uShell / len))) discard;
      c *= mix(0.62, 1.12, uShell) * (0.86 + 0.28 * rnd) * (0.90 + 0.22 * tuft); occ = mix(0.72, 1.0, uShell); wrap = 0.55; sheen = 0.55;
      n = normalize(n + (vec3(h31(id + 3.0), h31(id + 5.0), h31(id + 11.0)) - 0.5) * 0.55);
      for (int i = 0; i < 2; i++) { float d = length((vP.xy - uCheek[i].xy) / uCheek[i].z); c = mix(c, vec3(0.95, 0.16, 0.20) * (0.75 + 0.35 * uShell), uCheek[i].w * exp(-d * d * 1.6) * step(0.0, n.z)); }
    } else if (uMat == 1) {                                            // вязка косичкой
      vec2 q = vUv / vec2(3.4, 2.7); float a = fract(q.x) - 0.5, w = 0.5 + 0.5 * cos(6.2832 * (q.y + abs(a) * 1.5)), h = w * (1.0 - 1.35 * abs(a));
      if (uCol2.x >= 0.0) c = mix(c, uCol2, smoothstep(0.46, 0.5, abs(fract(vUv.x / uCell) - 0.5) + 0.12));
      if (uCol2.x < -1.5) c = mix(c, c * 0.42, smoothstep(6.0, 6.8, vUv.y) * (1.0 - smoothstep(14.0, 14.8, vUv.y)));
      n = bump(n, h, 1.5); c *= 0.50 + 0.72 * h; wrap = 0.5; sheen = 0.35; occ = 0.72 + 0.28 * h;
    } else if (uMat == 3) { float g = noise(vRest * 1.7) * 0.6 + noise(vRest * 4.1) * 0.4; c *= 0.80 + 0.36 * g; n = bump(n, g, 0.7); wrap = 0.45; sheen = 0.3; }   // фетр
    else if (uMat == 4) { float e = smoothstep(0.0, 0.35, vUv.y); c = mix(c * 0.35, c, e); if (uCol2.x >= 0.0) { float t = length(vec2((vUv.x - 0.5) * 1.25, (vUv.y - 1.10) * 0.95)); c = mix(uCol2, c, smoothstep(0.50, 0.58, t)); } }   // рот с язычком
    float nl = dot(n, uSun), dif = clamp((nl + wrap) / (1.0 + wrap), 0.0, 1.0); dif *= mix(0.42, 1.0, shadow());
    float low = smoothstep(-6.0, 70.0, vP.y); vec3 amb = mix(uGround, uSky, clamp(n.y * 0.5 + 0.5, 0.0, 1.0)) * mix(0.62, 1.0, low);
    float nv = max(dot(n, V), 0.0); vec3 col = c * (amb + uSunCol * dif) * occ;
    col += uRim * pow(1.0 - nv, 3.0) * sheen * (c * 1.6 + 0.13) * (0.35 + 0.65 * clamp(n.y + 0.4, 0.0, 1.0));      // светлая кромка пушистой ткани
    if (uGloss > 0.0) { vec3 h = normalize(uSun + V); float s = pow(max(dot(n, h), 0.0), 90.0) * 2.2 + pow(max(dot(n, h), 0.0), 14.0) * 0.10; vec3 r = reflect(-V, n); float fr = 0.04 + 0.5 * pow(1.0 - nv, 4.0); col += uGloss * (s * uSunCol + 0.65 * fr * mix(uGround, uSky, smoothstep(-0.3, 0.6, r.y)) * 1.4); }
    if (uMat == 5) col = uCol;
    col = film(col); col = mix(col * 12.92, 1.055 * pow(max(col, 1e-5), vec3(1.0 / 2.4)) - 0.055, step(0.0031308, col)); o = vec4(col, 1.0);
  }`;
  const compile = (type, src) => { const s = gl.createShader(type); gl.shaderSource(s, src); gl.compileShader(s); if (!gl.getShaderParameter(s, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(s)); return s; };
  const prog = gl.createProgram();
  try { gl.attachShader(prog, compile(gl.VERTEX_SHADER, VS)); gl.attachShader(prog, compile(gl.FRAGMENT_SHADER, FS)); gl.linkProgram(prog); if (!gl.getProgramParameter(prog, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(prog)); }
  catch (e) { console.warn('plush:', e.message); canvas.remove(); return; }
  gl.useProgram(prog);
  const U = new Proxy({}, { get: (c, k) => (c[k] !== undefined ? c[k] : (c[k] = gl.getUniformLocation(prog, k))) });

  /* ---------- сетки ---------- */
  /* f(i, j) → [x, y, z, restX, restY, restZ, u, v]; нормали считаются по соседям и смотрят от ref(j). */
  const S = 11;
  function grid(nu, nv, wrap, f, ref) {
    const w = nu + 1, cnt = w * (nv + 1), v = new Float32Array(cnt * S), P = (i, j) => (j * w + i) * S;
    for (let j = 0; j <= nv; j++) for (let i = 0; i <= nu; i++) { const a = f(i, j), o = P(i, j); v[o] = a[0]; v[o + 1] = a[1]; v[o + 2] = a[2]; for (let k = 3; k < 8; k++) v[o + 3 + k] = a[k]; }
    for (let j = 0; j <= nv; j++) {
      const c = ref && ref(j);
      for (let i = 0; i <= nu; i++) {
        const l = P(wrap && i === 0 ? nu - 1 : Math.max(i - 1, 0), j), r = P(wrap && i === nu ? 1 : Math.min(i + 1, nu), j), d = P(i, Math.max(j - 1, 0)), u = P(i, Math.min(j + 1, nv)), o = P(i, j);
        const ax = v[r] - v[l], ay = v[r + 1] - v[l + 1], az = v[r + 2] - v[l + 2], bx = v[u] - v[d], by = v[u + 1] - v[d + 1], bz = v[u + 2] - v[d + 2];
        let x = ay * bz - az * by, y = az * bx - ax * bz, z = ax * by - ay * bx, q = Math.hypot(x, y, z);
        if (q < 1e-6 && c) { x = v[o] - c[0]; y = v[o + 1] - c[1]; z = v[o + 2] - c[2]; q = Math.hypot(x, y, z) || 1; }
        else if (c && x * (v[o] - c[0]) + y * (v[o + 1] - c[1]) + z * (v[o + 2] - c[2]) < 0) q = -q;
        v[o + 3] = x / (q || 1); v[o + 4] = y / (q || 1); v[o + 5] = z / (q || 1);
      }
    }
    return v;
  }
  const indexCache = {};
  function indices(nu, nv) {
    const key = nu + ':' + nv; if (indexCache[key]) return indexCache[key];
    const a = new Uint16Array(nu * nv * 6), w = nu + 1; let k = 0;
    for (let j = 0; j < nv; j++) for (let i = 0; i < nu; i++) { const q = j * w + i; a[k++] = q; a[k++] = q + 1; a[k++] = q + w; a[k++] = q + 1; a[k++] = q + w + 1; a[k++] = q + w; }
    const b = gl.createBuffer(); gl.bindVertexArray(null); gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, b); gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, a, gl.STATIC_DRAW);
    return (indexCache[key] = { b, n: a.length });
  }
  class Mesh {
    constructor(nu, nv) { this.ix = indices(nu, nv); this.vao = gl.createVertexArray(); this.vb = gl.createBuffer(); this.size = 0; gl.bindVertexArray(this.vao); gl.bindBuffer(gl.ARRAY_BUFFER, this.vb);
      [[0, 3, 0], [1, 3, 3], [2, 3, 6], [3, 2, 9]].forEach(([l, n, o]) => { gl.enableVertexAttribArray(l); gl.vertexAttribPointer(l, n, gl.FLOAT, false, S * 4, o * 4); }); gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, this.ix.b); gl.bindVertexArray(null); }
    fill(v) { gl.bindBuffer(gl.ARRAY_BUFFER, this.vb); if (v.length !== this.size) { gl.bufferData(gl.ARRAY_BUFFER, v, gl.DYNAMIC_DRAW); this.size = v.length; } else gl.bufferSubData(gl.ARRAY_BUFFER, 0, v); return this; }
    draw() { gl.bindVertexArray(this.vao); gl.drawElements(gl.TRIANGLES, this.ix.n, gl.UNSIGNED_SHORT, 0); }
  }
  const fixed = (nu, nv, wrap, f, ref) => new Mesh(nu, nv).fill(grid(nu, nv, wrap, f, ref));
  const TAU = Math.PI * 2;
  const ball = fixed(28, 18, true, (i, j) => { const a = (i / 28) * TAU, b = (j / 18) * Math.PI, x = Math.sin(b) * Math.cos(a), y = -Math.cos(b), z = Math.sin(b) * Math.sin(a); return [x, y, z, x * 9, y * 9, z * 9, i / 28, j / 18]; }, () => [0, 0, 0]);
  /* валик-опушка шапки: кольцо rx × rz, толщина r */
  const roll = (rx, rz, r) => { const nu = 56, nv = 14; return fixed(nv, nu, true, (i, j) => { const t = (j / nu) * TAU, a = (i / nv) * TAU, k = 1 + (r * Math.cos(a)) / rx; return [rx * k * Math.cos(t), r * Math.sin(a) * 1.05, (rz + r * Math.cos(a)) * Math.sin(t), rx * k * Math.cos(t), r * Math.sin(a), (rz + r * Math.cos(a)) * Math.sin(t), t * rx, a * r]; }, (j) => { const t = (j / nu) * TAU; return [rx * Math.cos(t), 0, rz * Math.sin(t)]; }); };
  const santaBrim = roll(35, 29, 7.4), beanieBrim = roll(34.5, 31, 6.2);
  const beanieDome = fixed(48, 20, true, (i, j) => { const a = (i / 48) * TAU, b = (j / 20) * Math.PI * 0.5, q = Math.cos(b), y = Math.sin(b); return [34.5 * q * Math.cos(a), 27 * y, 31.5 * q * Math.sin(a), 35 * q * Math.cos(a), 27 * y, 31 * q * Math.sin(a), (i / 48) * 68, y * 34]; }, () => [0, -6, 0]);
  /* трубка вдоль точек с закруглёнными концами */
  function tube(pts, r, nu = 12) {
    const n = pts.length - 1; const P = [], extra = 4;
    const dir = (a, b) => { const d = [b[0] - a[0], b[1] - a[1], (b[2] || 0) - (a[2] || 0)], l = Math.hypot(...d) || 1; return d.map((q) => q / l); };
    const t0 = dir(pts[0], pts[1]), t1 = dir(pts[n - 1], pts[n]), rad = (u) => (typeof r === 'function' ? r(u) : r);
    for (let k = extra; k > 0; k--) { const a = (k / extra) * Math.PI / 2; P.push([pts[0].map((q, i) => q - t0[i] * Math.sin(a) * rad(0)), rad(0) * Math.cos(a), t0]); }
    for (let k = 0; k <= n; k++) P.push([pts[k], rad(k / n), dir(pts[Math.max(k - 1, 0)], pts[Math.min(k + 1, n)])]);
    for (let k = 1; k <= extra; k++) { const a = (k / extra) * Math.PI / 2; P.push([pts[n].map((q, i) => q + t1[i] * Math.sin(a) * rad(1)), rad(1) * Math.cos(a), t1]); }
    return [nu, P.length - 1, (i, j) => { const [c, q, t] = P[j], a = (i / nu) * TAU, sx = -t[1], sy = t[0], l = Math.hypot(sx, sy) || 1; const s = [sx / l, sy / l, 0], b = [t[1] * s[2] - t[2] * s[1], t[2] * s[0] - t[0] * s[2], t[0] * s[1] - t[1] * s[0]];
      const p = c.map((v, k) => (v || 0) + (s[k] * Math.cos(a) + b[k] * Math.sin(a)) * q); return [p[0], p[1], p[2], p[0], p[1], p[2], a * q, j * 2]; }, (j) => { const [c, q, t] = P[j]; const back = j < extra ? 1 : j > P.length - 1 - extra ? -1 : 0; return c.map((v, k) => (v || 0) + t[k] * back * 2); }];
  }
  const tubeMesh = (pts, r, nu) => { const [a, b, f, c] = tube(pts, r, nu); return fixed(a, b, true, f, c); };
  const quad = (a, b, c, n = 9) => Array.from({ length: n + 1 }, (_, k) => { const t = k / n, u = 1 - t; return [u * u * a[0] + 2 * u * t * b[0] + t * t * c[0], u * u * a[1] + 2 * u * t * b[1] + t * t * c[1], 0]; });
  const antlers = [-1, 1].flatMap((s) => [
    tubeMesh(quad([20 * s, -12], [22 * s, 10], [37 * s, 27]), (u) => 3.7 - 0.7 * u), tubeMesh(quad([25.5 * s, 6], [36 * s, 7], [44 * s, 15], 6), (u) => 3 - 0.4 * u), tubeMesh(quad([32 * s, 19], [30.5 * s, 29], [24 * s, 36], 6), (u) => 3 - 0.4 * u)]);
  const tuft = [[-3.5, 9, -7], [0, 13, 1.5], [3.5, 9, 8]].map(([x, h, b]) => tubeMesh(quad([x * 0.5, -3], [x * 0.7, h * 0.6], [x + b * 0.7, h]), (u) => 2.3 - 1.3 * u, 9));
  /* половинка клюва: растёт вдоль +x */
  const bill = (len, wide, thick, curl) => fixed(24, 14, true, (i, j) => { const t = j / 14, a = (i / 24) * TAU, e = Math.sqrt(Math.max(0, 1 - Math.pow(t, 3.2))), w = wide * (1 - 0.22 * t) * e, h = thick * (1 - 0.35 * t) * e; const p = [len * (t - 0.18), Math.sin(a) * h + curl * t * t, Math.cos(a) * w]; return [...p, ...p, i / 24, t]; }, (j) => [len * (j / 14 - 0.25), curl * (j / 14) ** 2, 0]);
  const billTop = bill(26, 12, 5, 2.6), billLow = bill(21, 10, 3.2, 0.4);
  const rim = fixed(12, 40, true, (i, j) => { const t = (j / 40) * TAU, a = (i / 12) * TAU, q = 1 + 0.13 * Math.cos(a); const p = [q * Math.cos(t), q * Math.sin(t), 0.20 * Math.sin(a)]; return [...p, ...p, 0, 0]; }, (j) => { const t = (j / 40) * TAU; return [Math.cos(t), Math.sin(t), 0]; });
  /* ---------- весенние наряды ---------- */
  /* цветок лицом к +z, радиус 1: lobes — сколько лепестков, deep — насколько глубоки вырезы */
  const bloom = (lobes, deep) => fixed(lobes * 12, 8, true, (i, j) => { const t = j / 8, a = (i / (lobes * 12)) * TAU, k = Math.pow(Math.abs(Math.cos((a * lobes) / 2)), 0.62), q = t * (1 - deep + deep * k), z = 0.30 * t * t + 0.20 * k * Math.sin(Math.PI * t) - 0.10 * t * t * t; return [q * Math.cos(a), q * Math.sin(a), z, q * Math.cos(a) * 9, q * Math.sin(a) * 9, z * 9, i / 60, t]; }, () => [0, 0, -2]);
  const rose5 = bloom(5, 0.42), daisy = bloom(11, 0.40);
  /* лист в плоскости экрана: дугой вправо и вниз, поперёк слегка желобком; s = −1 — влево */
  const leaf = (s, len, wide, lift) => fixed(10, 18, false, (i, j) => { const t = j / 18, u = (i / 10) * 2 - 1, w = wide * Math.pow(Math.sin(Math.PI * Math.min(0.999, 0.03 + 0.97 * Math.pow(t, 0.8))), 0.8), v = 1 - t, x = 2 * v * t * len * 0.42 + t * t * len, y = 2 * v * t * lift * 1.9 + t * t * lift * 0.55, dx = 2 * v * len * 0.42 + 2 * t * len * 0.58, dy = 2 * v * lift * 1.9 - 2 * t * lift * 1.35, l = Math.hypot(dx, dy) || 1; const p = [s * (x - (dy / l) * w * u * 0.80), y + (dx / l) * w * u * 0.80, w * u * 0.55 - 0.22 * w * u * u + 5 * Math.sin(Math.PI * t)]; return [...p, ...p, i / 10, t]; }, () => [0, -40, -60]);
  const leafR = leaf(1, 33, 9.5, 17), leafL = leaf(-1, 28, 8.5, 20), leaflet = leaf(1, 13, 4.6, 4), sprig = tubeMesh(quad([0, -5], [1.5, 6], [0.5, 15]), (u) => 2.5 - 0.5 * u, 10);
  /* соломенная шляпа: тулья, поля и лента */
  const crown = fixed(56, 22, true, (i, j) => { const a = (i / 56) * TAU, b = (j / 22) * Math.PI * 0.5, q = Math.pow(Math.cos(b), 0.52), y = Math.pow(Math.sin(b), 0.82); return [31 * q * Math.cos(a), 27 * y - 3, 27 * q * Math.sin(a), 0, 0, 0, (i / 56) * 190, y * 34 + (1 - q) * 30]; }, () => [0, -8, 0]);
  const brim = (() => { const nu = 72, nv = 18, mid = 40, half = 15, f = (i, j) => { const t = (j / nu) * TAU, a = (i / nv) * TAU, q = mid + half * Math.cos(a), out = (q - 25) / 30, y = 1.5 * Math.sin(a) - 4.5 * out * out + 2.0 * out * Math.sin(t * 3 + 0.6); return [q * Math.cos(t), y, q * 0.80 * Math.sin(t), 0, 0, 0, t * 46, q]; }; return fixed(nv, nu, true, f, (j) => { const t = (j / nu) * TAU; return [mid * Math.cos(t), -1.2, mid * 0.80 * Math.sin(t)]; }); })();
  const sash = (() => { const nu = 56, nv = 12; return fixed(nv, nu, true, (i, j) => { const t = (j / nu) * TAU, a = (i / nv) * TAU, c = Math.cos(a), y = Math.sign(Math.sin(a)) * Math.pow(Math.abs(Math.sin(a)), 0.5) * 3.8, p = [(30.6 + 1.5 * c) * Math.cos(t), 3.2 + y, (26.6 + 1.5 * c) * Math.sin(t)]; return [...p, ...p, 0, 0]; }, (j) => { const t = (j / nu) * TAU; return [30.6 * Math.cos(t), 3.2, 26.6 * Math.sin(t)]; }); })();
  const vine = roll(35, 31.5, 2.7);
  /* половинка банта вдоль +x, длина 1 */
  const bowHalf = fixed(20, 14, true, (i, j) => { const t = j / 14, a = (i / 20) * TAU, e = Math.sqrt(Math.max(0, 1 - Math.max(0, (t - 0.72) / 0.28) ** 2)), y = (0.16 + 0.52 * Math.pow(t, 0.75)) * e, z = (0.15 + 0.16 * Math.sin(Math.PI * t)) * e, p = [t, Math.sin(a) * y * (1 + 0.08 * Math.cos(a * 2)), Math.cos(a) * z]; return [...p, ...p.map((v) => v * 13), 0, 0]; }, (j) => [j / 14 - 0.02, 0, 0]);
  function flower(m, R, col, mesh = rose5) { add(mesh, 3, col, M(m, Sc(R))); add(ball, 3, C.gold, M(m, T(0, 0, R * 0.16), Sc(R * 0.30, R * 0.30, R * 0.20))); }
  /* вокруг кольца rx × rz: deg — где (90 — прямо к нам), y, tilt — запрокинут ли цветок */
  const around = (m, rx, rz, deg, y, tilt = 0, turn = 0) => { const t = deg * RAD; return M(m, T(rx * Math.cos(t), y, (Math.sin(t) < 0 ? 0.4 : 1) * rz * Math.sin(t)), Ry(clamp(90 - deg, -90, 90) * 0.62), Rx(-tilt), Rz(turn)); };   // боковые цветы тоже немного развёрнуты к нам

  /* ---------- летние наряды ---------- */
  /* панама: тулья и поля, опущенные вниз */
  const panama = fixed(56, 22, true, (i, j) => { const a = (i / 56) * TAU, b = (j / 22) * Math.PI * 0.5, q = Math.pow(Math.cos(b), 0.40), y = Math.pow(Math.sin(b), 0.85), k = 1 + 0.10 * (1 - y); const p = [30 * q * k * Math.cos(a), 25 * y - 2, 26.5 * q * k * Math.sin(a)]; return [...p, ...p, 0, 0]; }, () => [0, -8, 0]);
  const flare = (() => { const nu = 72, nv = 16, at = (t, a) => { const u = 0.5 + 0.5 * Math.cos(a), q = lerp(31, 53, u), y = -9.5 * Math.pow(u, 1.5) + 1.2 * Math.sin(a) + 1.1 * u * Math.sin(t * 4 + 1); return [q * Math.cos(t), y, q * 0.90 * Math.sin(t)]; }; return fixed(nv, nu, true, (i, j) => { const p = at((j / nu) * TAU, (i / nv) * TAU); return [...p, ...p, 0, 0]; }, (j) => { const t = (j / nu) * TAU; return [42 * Math.cos(t), -4, 37.5 * Math.sin(t)]; }); })();
  /* половинка арбуза: корка полосами, белый ободок, красная мякоть */
  const melon = fixed(72, 22, true, (i, j) => { const a = (i / 72) * TAU, b = (j / 22) * Math.PI * 0.5, q = Math.cos(b), y = Math.sin(b), p = [35.5 * q * Math.cos(a), 29 * y, 32.5 * q * Math.sin(a)]; return [...p, ...p, i / 72 + 0.010 * Math.sin(b * 9 + a * 2) + 0.006 * Math.sin(b * 21), y]; }, () => [0, -6, 0]);
  const melonRim = roll(34, 31, 2.5), melonRed = roll(32.4, 29.4, 2.6), melonTail = tubeMesh(quad([0, 27], [0.5, 35], [7, 37]), (u) => 2.1 - 0.6 * u, 9);
  /* коктейльный зонтик: восемь клиньев с фестонами */
  const canopy = fixed(96, 12, true, (i, j) => { const t = j / 12, a = (i / 96) * TAU, k = Math.abs(Math.sin(a * 4)), q = 31 * t * (1 - 0.055 * k * t), y = 15 * (1 - Math.pow(t, 1.4)) + 1.6 * k * t * t, p = [q * Math.cos(a), y, q * Math.sin(a)]; return [...p, ...p, (i / 96) * 8, t]; }, () => [0, -30, 0]);
  const pole = tubeMesh(quad([0, -10], [0, 20], [0, 54], 4), 1.5, 9), swimRing = roll(46, 44, 10.5);

  /* ---------- осенние наряды ---------- */
  /* берет: пышный блин, сползающий набок */
  const beret = fixed(64, 26, true, (i, j) => { const v = j / 26, a = (i / 64) * TAU, up1 = v < 0.42, w = up1 ? v / 0.42 : 1 - Math.pow(1 - (v - 0.42) / 0.58, 1.7), q = up1 ? 29 + 19 * Math.sin(w * Math.PI / 2) : 48 * Math.pow(Math.cos(w * Math.PI / 2), 0.85), y = up1 ? 9 * w * w : 9 + 14 * Math.sin(w * Math.PI / 2), k = up1 ? w : 1, side = Math.cos(a); const p = [q * side + 5 * k, y - 5.5 * k * Math.max(0, side) * (q / 48) + 0.7 * k * Math.sin(a * 5) * (1 - w), q * 0.86 * Math.sin(a)]; return [...p, ...p, 0, 0]; }, () => [4, 8, 0]);
  const beretTail = tubeMesh(quad([5, 19], [5.5, 27], [8, 30]), (u) => 2.3 - 0.4 * u, 9);
  const cupRim = roll(35.5, 32.5, 4.4), cupTail = tubeMesh(quad([0, 26], [0.5, 36], [7, 43]), (u) => 3.1 - 0.7 * u, 10);
  /* кленовый лист лицом к +z, радиус 1, черешок вниз; жилки — отдельные трубочки */
  const EDGE = [[0, 1], [6, 0.80], [11, 0.72], [14, 0.80], [20, 0.52], [26, 0.40], [31, 0.60], [36, 0.82], [40, 0.80], [49, 1], [55, 0.78], [60, 0.80], [66, 0.60], [74, 0.40], [82, 0.54], [90, 0.62], [99, 0.80], [107, 0.60], [114, 0.60], [124, 0.42], [140, 0.36], [158, 0.34], [172, 0.22], [180, 0.10]];
  const lobed = (d) => { d = Math.min(Math.abs(d), 180); for (let k = 1; k < EDGE.length; k++) if (d <= EDGE[k][0]) return lerp(EDGE[k - 1][1], EDGE[k][1], (d - EDGE[k - 1][0]) / (EDGE[k][0] - EDGE[k - 1][0])); return 0.1; };
  const bent = (x, y) => 0.26 * (x * x + y * y) - 0.10 * x;
  const maple = fixed(144, 6, true, (i, j) => { const d = (i / 144) * 360 - 180, q = (lobed(d) * j) / 6, x = q * Math.sin(d * RAD), y = q * Math.cos(d * RAD); return [x, y, bent(x, y), x * 9, y * 9, 0, i / 144, j / 6]; }, () => [0, 0, -3]);
  const ribs = [0, 49, -49, 99, -99].map((d) => fixed(...(() => { const pts = Array.from({ length: 7 }, (_, k) => { const q = (k / 6) * lobed(d) * 0.90, x = q * Math.sin(d * RAD), y = q * Math.cos(d * RAD); return [x, y, bent(x, y) + 0.015]; }), [a, b, f, c] = tube(pts, (u) => 0.034 - 0.022 * u, 7); return [a, b, true, f, c]; })()));
  const petiole = tubeMesh(quad([0, 0.02], [0.02, -0.4], [0.12, -0.8]), 0.042, 8), band2 = new Mesh(16, 64);
  function mapleAt(m, R, col, rib) { const t = M(m, Sc(R)); add(maple, 3, col, t); ribs.forEach((q) => add(q, 3, rib, t)); add(petiole, 3, rib, t); }

  const straps = {};
  /* ремешок очков: пояс по форме тела на высоте глаз */
  function strap(key, rings, x, y, hop, half = 4.2) {
    let q = rings[0], bd = 1e9; for (const g of rings) { const l = Math.hypot(g.ax, g.ay); if (l < 1) continue; const off = Math.abs((x - g.cx) * g.ay / l - (y - g.cy) * g.ax / l); if (off < bd) { bd = off; q = g; } }
    const l = Math.hypot(q.ax, q.ay), tx = -q.ay / l, ty = q.ax / l, mesh = (straps[key] ||= new Mesh(10, 60)), e = 1.6;
    mesh.fill(grid(10, 60, true, (i, j) => { const t = (j / 60) * TAU, a = (i / 10) * TAU, c = Math.cos(t), s = Math.sin(t), k = 2 / q.p, X = Math.sign(c) * Math.abs(c) ** k, Z = Math.sign(s) * Math.abs(s) ** k, h = Math.sign(Math.sin(a)) * Math.abs(Math.sin(a)) ** 0.5 * half, o = e * Math.cos(a) + 0.6; const px = q.cx + (q.ax / l) * X * (l + o) + tx * h, py = q.cy + (q.ay / l) * X * (l + o) + ty * h; return [px, up(py), q.z + Z * (q.d + o), px, py, Z, t * 20, h]; }, (j) => { const t = (j / 60) * TAU, c = Math.cos(t), s = Math.sin(t), k = 2 / q.p; return [q.cx + q.ax * Math.sign(c) * Math.abs(c) ** k, up(q.cy + q.ay * Math.sign(c) * Math.abs(c) ** k), q.z + Math.sign(s) * Math.abs(s) ** k * q.d]; }));
    add(mesh, 3, C.strap, T(0, hop, 0));
  }
  function goggle(base, R, blink, skin) {   // ободок и веко цвета персонажа
    add(rim, 6, C.metal, M(base, T(0, 0, R * 0.10), Sc(R * 1.10, R * 1.10, R * 1.25)));
    const rest = mood.error ? 0.30 : mood.success ? 0.80 : mood.watch ? 0.74 : 0.56; add(ball, 0, skin, M(base, Sc(R * 1.035, R * 1.035, R * 0.70)), { lid: lerp(-1.1, rest, clamp(blink, 0, 1)) });
  }
  const lash = tubeMesh(quad([-1, 0.15], [0, -0.75], [1, 0.15], 10), 0.17, 8);

  /* ---------- тела из контура ---------- */
  /* кольцо: левый и правый край контура, глубина d, середина по глубине z, p — квадратность сечения */
  const up = (y) => FLOOR - y;
  function loft(mesh, rings, nu) {
    const nv = rings.length - 1;
    mesh.fill(grid(nu, nv, true, (i, j) => { const q = rings[j], a = (i / nu) * TAU + Math.PI / 2, c = Math.cos(a), s = Math.sin(a), e = 2 / q.p, X = Math.sign(c) * Math.pow(Math.abs(c), e), Z = Math.sign(s) * Math.pow(Math.abs(s), e);
      return [q.cx + q.ax * X, up(q.cy + q.ay * X), q.z + q.d * Z, X * q.w0, q.s, Z * q.d0, (i / nu) * (q.w0 + q.d0) * 3, q.s]; }, (j) => [rings[j].rx, up(rings[j].ry), rings[j].z]));
    return rings;
  }
  const evalSide = (a, t) => { const k = t < 0.5 ? 0 : 4, u = t < 0.5 ? t * 2 : t * 2 - 1, v = 1 - u; return [v * v * a[k] + 2 * v * u * a[k + 2] + u * u * a[k + 4], v * v * a[k + 1] + 2 * v * u * a[k + 3] + u * u * a[k + 5]]; };
  /* столбик с подушечно скруглёнными краями: левый и правый бока — функции высоты */
  const LEVELS = (() => { const a = []; for (let k = 0; k <= 7; k++) a.push(['b', k / 7]); for (let k = 1; k < 26; k++) a.push(['m', k / 26]); for (let k = 0; k <= 9; k++) a.push(['t', k / 9]); for (let k = 1; k <= 5; k++) a.push(['c', k / 5]); return a; })();
  function pillar(side, d, rc, z, p, w0, H0, puff = 0.03) {
    const N = 40; let L = [], R = [];
    for (let k = 0; k <= N; k++) { const [a, b] = side(k / N); L.push(a); R.push(b); }
    for (let q = 0; q < 5; q++) for (const A of [L, R]) { const B = A.map((v) => v.slice()); for (let k = 1; k < N; k++) for (let c = 0; c < 2; c++) A[k][c] = (B[k - 1][c] + 2 * B[k][c] + B[k + 1][c]) / 4; }   // мягкие сгибы
    let H = 0; const C = L.map((a, k) => [(a[0] + R[k][0]) / 2, (a[1] + R[k][1]) / 2]); for (let k = 1; k <= N; k++) H += Math.hypot(C[k][0] - C[k - 1][0], C[k][1] - C[k - 1][1]);
    const get = (A, v) => { const x = clamp(v, 0, 1) * N, k = Math.min(Math.floor(x), N - 1), f = x - k; return [lerp(A[k][0], A[k + 1][0], f), lerp(A[k][1], A[k + 1][1], f)]; };
    const r = Math.min(rc, H * 0.45), top = [C[N][0] - C[N - 2][0], C[N][1] - C[N - 2][1]], tl = Math.hypot(...top) || 1;
    return LEVELS.map(([kind, k]) => {
      let v, f = 0, lift = 0, cap = 1;
      if (kind === 'm') v = lerp(r / H, 1 - r / H, k);
      else { const a = (kind === 'c' ? 1 : k) * Math.PI / 2, dist = r * (1 - Math.sin(a)); f = r * (1 - Math.cos(a)); if (kind === 'b') { const b = (1 - k) * Math.PI / 2; v = (r * (1 - Math.sin(b))) / H; f = r * (1 - Math.cos(b)); } else v = 1 - dist / H; if (kind === 'c') { cap = 1 - k; lift = 3.5 * (1 - cap * cap); } }
      const a = get(L, v), b = get(R, v), hw = Math.hypot(b[0] - a[0], b[1] - a[1]) / 2 || 1, g = (1 + puff * Math.sin(Math.PI * v)) * Math.max(0, 1 - f / hw) * cap, gd = (1 + puff * 1.5 * Math.sin(Math.PI * v)) * Math.max(0, 1 - f / d) * cap;
      const cc = get(C, clamp(v, r / H, 1 - r / H));
      return { cx: (a[0] + b[0]) / 2 + (top[0] / tl) * lift, cy: (a[1] + b[1]) / 2 + (top[1] / tl) * lift, ax: ((b[0] - a[0]) / 2) * g, ay: ((b[1] - a[1]) / 2) * g, d: d * gd, z, p, w0, d0: d, s: v * H0 + lift, rx: cc[0], ry: cc[1] }; });
  }
  const bez = (a, b, c, d, t) => { const u = 1 - t; return u * u * u * a + 3 * u * u * t * b + 3 * u * t * t * c + t * t * t * d; };
  /* где поверхность тела под точкой экрана: глубина и нормаль — туда садятся глаза, щёки и рот */
  function depthAt(rings, x, y) {
    let best = null, bd = 1e9;
    for (const q of rings) { const l = Math.hypot(q.ax, q.ay); if (l < 1) continue; const dx = x - q.cx, dy = y - q.cy, ux = q.ax / l, uy = q.ay / l, off = Math.abs(dx * uy - dy * ux); if (off < bd) { bd = off; best = [q, (dx * ux + dy * uy) / l]; } }
    if (!best) return 0; const [q, s] = best; return q.z + q.d * Math.pow(Math.max(0, 1 - Math.pow(Math.min(Math.abs(s), 1), q.p)), 1 / q.p);
  }
  function seat(rings, x, y) { const z = depthAt(rings, x, y), e = 3, gx = (depthAt(rings, x + e, y) - depthAt(rings, x - e, y)) / (2 * e), gy = (depthAt(rings, x, y + e) - depthAt(rings, x, y - e)) / (2 * e); const l = Math.hypot(gx, gy, 1); return { x, y, z, n: [-gx / l, gy / l, 1 / l] }; }

  /* ---------- матрицы ---------- */
  const mul = (a, b) => { const o = new Float32Array(16); for (let c = 0; c < 4; c++) for (let r = 0; r < 4; r++) o[c * 4 + r] = a[r] * b[c * 4] + a[4 + r] * b[c * 4 + 1] + a[8 + r] * b[c * 4 + 2] + a[12 + r] * b[c * 4 + 3]; return o; };
  const ID = new Float32Array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]);
  const T = (x, y, z) => new Float32Array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, x, y, z, 1]);
  const Sc = (x, y = x, z = x) => new Float32Array([x, 0, 0, 0, 0, y, 0, 0, 0, 0, z, 0, 0, 0, 0, 1]);
  const Rz = (d) => { const c = Math.cos(d * RAD), s = Math.sin(d * RAD); return new Float32Array([c, s, 0, 0, -s, c, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]); };
  const Ry = (d) => { const c = Math.cos(d * RAD), s = Math.sin(d * RAD); return new Float32Array([c, 0, -s, 0, 0, 1, 0, 0, s, 0, c, 0, 0, 0, 0, 1]); };
  const Rx = (d) => { const c = Math.cos(d * RAD), s = Math.sin(d * RAD); return new Float32Array([1, 0, 0, 0, 0, c, s, 0, 0, -s, c, 0, 0, 0, 0, 1]); };
  const M = (...a) => a.reduce(mul);
  /* система координат на поверхности: z наружу, y вверх с поворотом лица */
  function onSkin(s, rot, lift = 0) { const n = s.n, a = -rot * RAD; let u = [-Math.sin(a), Math.cos(a), 0]; const d = u[0] * n[0] + u[1] * n[1]; u = [u[0] - n[0] * d, u[1] - n[1] * d, -n[2] * d]; const l = Math.hypot(...u); u = u.map((v) => v / l); const x = [u[1] * n[2] - u[2] * n[1], u[2] * n[0] - u[0] * n[2], u[0] * n[1] - u[1] * n[0]];
    return new Float32Array([...x, 0, ...u, 0, ...n, 0, s.x + n[0] * lift, up(s.y) + n[1] * lift, s.z + n[2] * lift, 1]); }

  /* ---------- список на кадр ---------- */
  const lin = (h) => [1, 3, 5].map((i) => { const c = parseInt(h.slice(i, i + 2), 16) / 255; return c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4; });
  const C = { purple: lin('#5b25ff'), black: lin('#2b2d36'), orange: lin('#ff6414'), yellow: lin('#ffc414'), red: lin('#dd2a24'), white: lin('#fbf7f0'), green: lin('#1c9f58'), mint: lin('#e8fbf0'), brown: lin('#8d5a30'), scarf: lin('#d9302a'), eye: lin('#ffffff'), ink: lin('#0d0d12'), mouth: lin('#4a1018'), tongue: lin('#ff7f8c'), beak: lin('#ff8416'), glint: [3, 3, 3], lash: lin('#0b0b10'), lashLight: lin('#cfd2dc') };
  if (TOON) Object.assign(C, { purple: lin('#7447ff'), black: lin('#34324d'), orange: lin('#ff8b2e'), yellow: lin('#ffd43a'), red: lin('#f0403a'), white: lin('#ffffff'), green: lin('#2fbf71'), mint: lin('#eefff6'), brown: lin('#a86b3c'), scarf: lin('#f0403a'), metal: lin('#b9c0cc'), strap: lin('#2a2734'), iris: lin('#8a4b1f'), ink: lin('#1b1730'), mouth: lin('#7a1f33'), tongue: lin('#ff8fa0'), beak: lin('#ff9a2e'), glint: [1, 1, 1], lash: lin('#1b1730'), lashLight: lin('#e9e8f6') });
  if (LOOK.jelly) Object.assign(C, { purple: lin('#7a35ff'), black: lin('#5b2a4a'), orange: lin('#ff8f1f'), yellow: lin('#ffd21f') });
  const LINE = STYLE === 5 ? [0.36, 0.24, 0.23] : null;
  Object.assign(C, {   // весна
     straw: lin('#efcd7a'), sash: lin('#ff4f86'), leaf: lin('#5fae3c'), vine: lin('#3f8434'), snowy: lin('#fff8f4'), blush: lin('#ff86ae'), butter: lin('#ffd040'), sky: lin('#5f9dff'), lilac: lin('#b48cff'), gold: lin('#ffae12'), bow: lin('#2f9ff0') });
  Object.assign(C, {   // лето
     cloth: lin('#ffd23d'), stripe: lin('#ff6f59'), rind: lin('#1f8a45'), rindDark: lin('#0c5329'), pith: lin('#eaf6cf'), flesh: lin('#ff3d4f'), stalk: lin('#7a8a3a'), shade: lin('#ff5f86'), cream: lin('#fff6ec'), wood: lin('#e2b475'), vinyl: lin('#f2322f'), gloss: lin('#ffffff') });
  Object.assign(C, {   // осень
     wine: lin('#c42f4b'), wineDark: lin('#8f1f38'), cup: lin('#b07a45'), cupDark: lin('#8c5c30'), leafRed: lin('#e2432a'), leafGold: lin('#ffb728'), ribRed: lin('#ff9a5c'), ribGold: lin('#ffe08a'), rowan: lin('#e02a1f'), teal: lin('#1f9c93') });
  let list = [], z0 = 0; const NO = [0, 0, 1, 0];
  const add = (mesh, mat, col, m = ID, o = {}) => list.push({ mesh, mat, col, m, z0, ...o });
  const bodies = { purple: new Mesh(52, LEVELS.length - 1), black: new Mesh(48, LEVELS.length - 1), orange: new Mesh(56, 30), bean: new Mesh(24, 24), yellow: new Mesh(48, 34) };
  const cone = new Mesh(36, 28), band = new Mesh(16, 64), tail = new Mesh(20, 14), pMouth = new Mesh(24, 6), oMouth = new Mesh(24, 6), oEyes = [new Mesh(20, 4), new Mesh(20, 4)];

  /* плоская деталь лица, лежащая на теле: верхний и нижний край — функции u */
  function patch(mesh, nu, nv, rings, s, edge, lift = 1.3) {
    const a = s.r * RAD, c = Math.cos(a), q = Math.sin(a);
    mesh.fill(grid(nu, nv, false, (i, j) => { const u = i / nu, [x, t, b] = edge(u), y = lerp(t, b, j / nv), X = s.x + x * c - y * q, Y = s.y + x * q + y * c, h = Math.sin(Math.PI * clamp(u, 0.02, 0.98)) * Math.sin(Math.PI * clamp(j / nv, 0.06, 0.94)); return [X, up(Y) + s.hop, depthAt(rings, X, Y) + lift + 0.7 * h, X, Y, 0, u, j / nv]; }));
    return mesh; }

  function eyeBall(rings, x, y, rot, R, look, blink, hop, size, lashCol, irisCol) {
    if (size < 0.05) return; const s = seat(rings, x, y), base = M(T(0, hop, 0), onSkin(s, rot, -R * 0.12), Sc(size)), open = LOOK.goggles ? 1 : Math.max(blink, 0.02), lit = night > 0.5 ? 1 : -1;
    if (LOOK.goggles) goggle(base, R, blink, lashCol === C.lash ? C.purple : C.black);
    if (blink > 0.22 || LOOK.goggles) {
      add(ball, 2, C.eye, M(base, Sc(R, R * open, R * 0.62)), { gloss: 0.5 });
      const l = Math.max(1, Math.hypot(look.x.v, look.y.v)), a = rot * RAD, lx = look.x.v / l, ly = -look.y.v / l, px = (lx * Math.cos(a) - ly * Math.sin(a)) * R * 0.34, py = (lx * Math.sin(a) + ly * Math.cos(a)) * R * 0.34;
      if (LOOK.iris) add(ball, 2, irisCol, M(base, T(px, py * open, R * 0.27), Sc(R * 0.72, R * 0.72 * open, R * 0.45)), { gloss: 1 });
      add(ball, 2, C.ink, M(base, T(px, py * open, R * (LOOK.iris ? 0.33 : 0.30)), Sc(R * (LOOK.iris ? 0.50 : 0.72), R * (LOOK.iris ? 0.50 : 0.72) * open, R * (LOOK.iris ? 0.45 : 0.46))), { gloss: 1 });
      add(ball, 5, C.glint, M(base, T(px + lit * R * 0.23, (py + R * 0.27) * open, R * 0.70), Sc(R * 0.20, R * 0.20 * open, R * 0.06)));
      add(ball, 5, C.glint, M(base, T(px - lit * R * 0.23, (py - R * 0.25) * open, R * 0.70), Sc(R * 0.10, R * 0.10 * open, R * 0.05)));
    } else add(lash, 2, lashCol, M(base, T(0, 0, R * 0.25), Sc(R * 0.95)), { gloss: 0.3 });
  }
  function bead(m, R, blink, squash = 1, skin) { // глазок-бусинка
    if (LOOK.goggles) { // глаз в очках: белок, радужка, зрачок
      const g = 1.55 * R, L = Math.max(1, Math.hypot(purple.look.x.v, purple.look.y.v)), px = (purple.look.x.v / L) * g * 0.30, py = (-purple.look.y.v / L) * g * 0.30, lt = night > 0.5 ? 1 : -1, b = M(m, T(0, 0, -g * 0.10));
      goggle(b, g, blink, skin); add(ball, 2, C.eye, M(b, Sc(g, g, g * 0.62)), { gloss: 0.5 }); add(ball, 2, C.iris, M(b, T(px, py, g * 0.27), Sc(g * 0.62, g * 0.62, g * 0.44)), { gloss: 1 }); add(ball, 2, C.ink, M(b, T(px, py, g * 0.34), Sc(g * 0.36, g * 0.36, g * 0.42)), { gloss: 1 }); add(ball, 5, C.glint, M(b, T(px + lt * g * 0.18, py + g * 0.22, g * 0.72), Sc(g * 0.13, g * 0.13, g * 0.05))); return;
    }
    const lit = night > 0.5 ? 1 : -1, o = Math.max(blink, 0.02);
    if (blink > 0.22) { add(ball, 2, C.ink, M(m, Sc(R * squash, R * o, R * 0.66)), { gloss: 1 }); add(ball, 5, C.glint, M(m, T(lit * R * 0.30 * squash, R * 0.34 * o, R * 0.56), Sc(R * 0.26 * squash, R * 0.26 * o, R * 0.09))); add(ball, 5, C.glint, M(m, T(-lit * R * 0.30 * squash, -R * 0.30 * o, R * 0.58), Sc(R * 0.12 * squash, R * 0.12 * o, R * 0.07))); }
    else add(lash, 2, C.lash, M(m, T(0, 0, R * 0.2), Sc(R * 1.15 * squash, R * 1.15, R)), { gloss: 0.3 });
  }
  const faceXY = (s, x, y) => { const a = s.r * RAD; return [s.x + x * Math.cos(a) - y * Math.sin(a), s.y + x * Math.sin(a) + y * Math.cos(a)]; };
  const trims = (s, a) => a.map(([x, y, r]) => { const [p, q] = faceXY(s, x, y); return [p, up(q) + s.hop, r]; });
  const cheeks = (s, x, y, r, k) => [-1, 1].map((q) => { const [a, b] = faceXY(s, q * x, y); return [a, up(b) + s.hop, r, k]; });

  function build() {
    list = [];
    /* ---------- фиолетовый ---------- */
    let p = pose3d.purple; z0 = -70;
    if (p) {
      /* лицо чуть отодвинуто от соседа: в объёме шапки занимают больше места */
      const away = 7 * purple.body.shear.v + 17 * purple.body.bend.v; p = { ...p, x: p.x - away * Math.cos(p.r * RAD), y: p.y - away * Math.sin(p.r * RAD) };
      const q = p.roll, side = (t) => { let a = evalSide(p.left, t), b = evalSide(p.right, t); if (q) { const c = Math.cos(q[2] * RAD), s = Math.sin(q[2] * RAD), f = ([x, y]) => { x -= 193.5; y -= FLOOR - 53.5; return [q[0] + x * c - y * s, q[1] + x * s + y * c]; }; a = f(a); b = f(b); } return [a, b]; };
      const rings = loft(bodies.purple, pillar(side, 41, 21, z0, 3.1, 53, 234), 52), hop = T(0, p.hop, 0);
      add(bodies.purple, 0, C.purple, hop, { body: true, fur: 2.7, cell: 1.3, cheek: p.size > 0.3 ? cheeks(p, TOON ? 29 : 26, TOON ? 15 : 9.5, 8.5, 0.52 * p.size) : null, trim: p.size > 0.3 ? trims(p, [[-15.7, 0, 7.4], [15.7, 0, 7.4], [-4, p.my, 6.4], [4, p.my, 6.4], [0, p.my, 6.4 + Math.max(0, p.mt - 8) * 0.25]]) : null });
      for (const s of [-1, 1]) { const R = 6.8 * EYE, [x, y] = faceXY(p, s * (LOOK.goggles ? R * 1.18 : Math.max(15.7 - (EYE - 1) * 6, R + 1.4)), (EYE - 1) * 9); eyeBall(rings, x, y, p.r, R, purple.look, purple.blink, p.hop, p.size, C.lash, LOOK.goggles ? C.iris : lin('#25b6d8')); }
      if (LOOK.goggles && p.size > 0.3) strap('purple', rings, ...faceXY(p, 0, (EYE - 1) * 9), p.hop);
      if (p.size > 0.3) {
        const tall = Math.max(0, p.mt - 4.7), W = (p.mw * 1.02 + tall * 0.15) * (LOOK.goggles && tall < 1 ? 1.55 : 1), H = (4.6 + tall * 0.42) * p.size, [mx, my] = faceXY(p, 0, p.my + tall * 0.06 + (EYE - 1) * 16), open = clamp(tall / 6, 0, 1), joy = Math.max(clamp((p.mc - 4) / 5, 0, 1), LOOK.goggles && p.mc > 0 && p.mt < 5.5 ? 0.75 : 0), bow = p.mc > 0 ? (2.3 * p.mc) / (1 + 0.14 * p.mc) : 1.1 * p.mc;
        patch(pMouth, 24, 6, rings, { x: mx, y: my, r: p.r, hop: p.hop }, (u) => { const x = u * 2 - 1, e = Math.pow(Math.max(0, 1 - Math.pow(Math.abs(x), lerp(5, 2.1, open))), 1 / lerp(5, 2.1, open)), c = bow * (0.5 * (1 - x * x) - 0.25); return [x * W, c * (1 - 0.85 * joy) - (H / 2) * e, c + (H / 2 + 2.6 * joy) * e]; });
        const wide = open > 0.5 || joy > 0.5; add(pMouth, 4, wide ? C.mouth : C.ink, ID, wide ? { col2: C.tongue } : {});
      }
      /* колпак: опушка, мягкий конус, помпон */
      const s = pose3d.santa;
      if (SPRING && s && s.size > 0.05) {   // соломенная шляпа с лентой и ромашкой
        const m = M(T(0, p.hop, 0), T(s.x + 5, up(s.y) + 0.5, z0), Rz(-s.rot / RAD + 5), Rx(-4), Sc(s.size));
        add(brim, 1, C.straw, m); add(crown, 1, C.straw, m); add(sash, 3, C.sash, m);
        flower(around(m, 32, 28, 122, 5.5, 8), 9.5, C.snowy, daisy); flower(around(m, 32, 28, 142, 3.5, 4, 20), 6, C.butter); add(leaflet, 3, C.leaf, around(m, 33, 28, 104, 2.5, 0, -12));
      } else if (AUTUMN && s && s.size > 0.05) {   // берет
        const m = M(T(0, p.hop, 0), T(s.x + 1, up(s.y) + 0.5, z0), Rz(-s.rot / RAD - 3), Rx(5), Sc(s.size));
        add(beret, 3, C.wine, m); add(beretTail, 3, C.wine, m); add(sash, 3, C.wineDark, M(m, T(0, -2.6, 0), Sc(1.02, 0.95, 1.02)));
      } else if (SUMMER && s && s.size > 0.05) {   // панама с полосой
        const m = M(T(0, p.hop, 0), T(s.x + 3, up(s.y) + 9, z0), Rz(-s.rot / RAD + 2), Rx(-3), Sc(s.size));
        add(flare, 3, C.cloth, m); add(panama, 3, C.cloth, m); add(sash, 3, C.stripe, M(m, T(0, 0.5, 0), Sc(1.035, 1.15, 1.035)));
      } else if (s && s.size > 0.05) {
        const m = M(T(0, p.hop, 0), T(s.x, up(s.y) + 1.5, z0), Rz(-s.rot / RAD), Sc(s.size)), tx = s.tipX, ty = -s.tipY, P = [[0, -3, 0], [lerp(0, tx, -0.14), 30, 0], [lerp(0, tx, 0.06), 60, 3], [tx * 0.98, 60 + ty * 0.1, 10], [tx * 1.12, ty - 2, 20]];
        const at4 = (t) => { const a = P.map((v) => v.slice()); for (let k = 4; k > 0; k--) for (let i = 0; i < k; i++) for (let c = 0; c < 3; c++) a[i][c] = lerp(a[i][c], a[i + 1][c], t); return a[0]; };
        const J = 28, Cn = Array.from({ length: J + 1 }, (_, j) => at4(j / J));
        cone.fill(grid(36, J, true, (i, j) => { const t = j / J, a = (i / 36) * TAU, c = Cn[j], n1 = Cn[Math.min(j + 1, J)], n0 = Cn[Math.max(j - 1, 0)], d = [n1[0] - n0[0], n1[1] - n0[1], n1[2] - n0[2]], l = Math.hypot(...d) || 1, sx = d[1] / l, sy = -d[0] / l; const r = (31.5 * Math.pow(1 - t, 1.22) + 3.6) * (1 + 0.035 * Math.sin(t * 19 + 1.2 * Math.sin(a)) * Math.sin(Math.PI * t)), x = Math.cos(a) * r, z = Math.sin(a) * r * lerp(0.86, 1, t); return [c[0] + sx * x, c[1] + sy * x, c[2] + z, Math.cos(a) * 33, t * 92, Math.sin(a) * 30, a * 20, t * 80]; }, (j) => Cn[j]));
        add(cone, 0, C.red, m, { fur: 1.3, cell: 1.0 }); add(santaBrim, 0, C.white, m, { fur: 4.0, cell: 1.55, puff: 1 });
        add(ball, 0, C.white, M(m, T(tx * 1.12, ty - 5, 20), Sc(8.4)), { fur: 4.4, cell: 1.5, puff: 1 });
      }
    }
    /* ---------- чёрный ---------- */
    p = pose3d.black; z0 = -8;
    if (p) {
      const low = p.strip ? 0 : 2.5 + 5 * black.body.bend.v; p = { ...p, y: p.y + low };   // опушка шапки не должна закрывать глаза
      let side = (t) => [evalSide(p.left, t), evalSide(p.right, t)];
      if (p.strip) { const [ax, ay, bx, by, cx, cy] = p.strip; side = (t) => { const u = 1 - t, x = u * u * ax + 2 * u * t * bx + t * t * cx, y = u * u * ay + 2 * u * t * by + t * t * cy, dx = u * (bx - ax) + t * (cx - bx), dy = u * (by - ay) + t * (cy - by), l = Math.hypot(dx, dy) || 1; return [[x + (dy / l) * 33.5, y - (dx / l) * 33.5], [x - (dy / l) * 33.5, y + (dx / l) * 33.5]]; }; }
      const rings = loft(bodies.black, pillar(side, 29, 17, z0, 2.9, 33, 165), 48);
      add(bodies.black, 0, C.black, T(0, p.hop, 0), { body: true, fur: 2.7, cell: 1.3, cheek: cheeks(p, TOON ? 23 : 20, TOON ? 18 : 12.5, 6.4, TOON ? 0.55 : 0.30), trim: trims(p, [[-8.9, 1, 8.6], [8.9, 1, 8.6]]) });
      for (const s of [-1, 1]) { const R = LOOK.goggles ? 10.6 : 7.8 * EYE, [x, y] = faceXY(p, s * (LOOK.goggles ? R * 1.18 : Math.max(8.9, R + 0.7)), 1 + (EYE - 1) * 9); eyeBall(rings, x, y, p.r, R, black.look, black.blink, p.hop, 1, C.lashLight, LOOK.goggles ? C.iris : lin('#ffb02e')); }
      if (LOOK.goggles) strap('black', rings, ...faceXY(p, 0, 1 + (EYE - 1) * 9), p.hop);
      const m = M(T(0, p.hop, 0), T(p.hat[0], up(p.hat[1]) - 1, z0), Rz(-p.hat[2]));
      if (SPRING) {   // венок чуть выше шапки, чтобы цветы не закрывали глаза
        m[13] += 2.5; add(vine, 3, C.vine, m);
        for (const [deg, up1, turn] of [[168, 3, 140], [142, 4, 120], [117, 5, 70], [92, 5, 105], [68, 5, 60], [44, 4, 50], [18, 3, 35], [4, 0, -20], [180, 0, 200]]) add(leaflet, 3, C.leaf, around(m, 36, 32.5, deg, up1, 0, turn));
        for (const [deg, size, col, mesh, y] of [[178, 7, C.butter, rose5, 0], [154, 8.2, C.blush, rose5, 0.5], [129, 7.2, C.snowy, daisy, -0.5], [105, 8.8, C.sky, rose5, 0.8], [80, 7.6, C.snowy, daisy, 0], [56, 8.6, C.blush, rose5, 0.6], [32, 7.2, C.butter, rose5, -0.4], [7, 7.6, C.lilac, rose5, 0.3], [232, 7, C.snowy, daisy, 3], [270, 7.5, C.blush, rose5, 3.5], [308, 7, C.butter, rose5, 3]]) flower(around(m, 37, 33.5, deg, y, 12, deg * 3), size, col, mesh);
      } else if (AUTUMN) {   // шляпка жёлудя: вязка похожа на чешуйки
        m[13] += 1; add(beanieDome, 1, C.cup, M(m, Sc(1.05, 1.0, 1.05))); add(cupRim, 1, C.cupDark, m); add(cupTail, 3, C.cupDark, m);
      } else if (SUMMER) {   // половинка арбуза вместо шапки
        m[13] += 1.5; add(melon, 3, C.rind, m, { col2: C.rindDark, cell: 1 / 11 }); add(melonRim, 3, C.pith, M(m, T(0, -1.2, 0))); add(melonRed, 3, C.flesh, M(m, T(0, -4.4, 0))); add(melonTail, 3, C.stalk, m);
      } else { add(beanieDome, 1, C.green, m, { col2: [-2, 0, 0] }); add(beanieBrim, 1, C.mint, m); add(ball, 0, C.white, M(m, T(0, 30, 0), Sc(6.8)), { fur: 4.8, cell: 1.55, puff: 1 }); }
    }
    /* ---------- оранжевый ---------- */
    p = pose3d.orange; z0 = 58;
    if (p && p.bean) {
      const [bx, by, rot, len, th, bow] = p.bean, c = Math.cos(rot * RAD), s = Math.sin(rot * RAD), R = th / 2, rings = [];
      for (let k = 0; k <= 24; k++) { const a = -Math.cos((k / 24) * Math.PI), L = len / 2 + R, x = a * L, over = Math.max(0, Math.abs(x) - len / 2), w = Math.sqrt(Math.max(0.0001, R * R - over * over)), t = clamp(x / len + 0.5, 0, 1), dy = (2 * (1 - 2 * t) * bow) / len, l = Math.hypot(1, dy), nx = -dy / l, ny = 1 / l, e = Math.sign(x) * over, x2 = clamp(x, -len / 2, len / 2) + e / l, y = 2 * t * (1 - t) * bow + (e * dy) / l, X = bx + x2 * c - y * s, Y = by + x2 * s + y * c, ax = (nx * c - ny * s) * w, ay = (nx * s + ny * c) * w; rings.push({ cx: X, cy: Y, ax, ay, d: w, z: z0, p: 2, w0: R, d0: R, s: x, rx: bx + clamp(x, -len / 2, len / 2) * c - y * s, ry: by + clamp(x, -len / 2, len / 2) * s + y * c }); }
      loft(bodies.bean, rings, 24); add(bodies.bean, 0, C.orange, ID, { body: true, fur: 2.4, cell: 1.3 });
    } else if (p) {
      const k = p.size, X = (x) => 158.7 + (x - 158.7) * k, Y = (y) => FLOOR + (y - FLOOR) * k, rings = [];
      for (let j = 0; j <= 30; j++) { const t = Math.sin((j / 30) * Math.PI / 2) * 0.35 + (j / 30) * 0.65, lx = bez(p.L, p.L, p.tx - p.hl, p.tx, t), ly = bez(FLOOR, FLOOR - p.kl, p.ty, p.ty, t), rx = bez(p.R, p.R, p.tx + p.hr, p.tx, t), ry = bez(FLOOR, FLOOR - p.kr, p.ty, p.ty, t), ax = ((rx - lx) / 2) * k, ay = ((ry - ly) / 2) * k; rings.push({ cx: X((lx + rx) / 2), cy: Y((ly + ry) / 2), ax, ay, d: Math.hypot(ax, ay) * 0.74, z: z0, p: 2.25, w0: (rx - lx) / 2, d0: ((rx - lx) / 2) * 0.74, s: FLOOR - (ly + ry) / 2, rx: X(158.7), ry: Y(FLOOR - 12) }); }
      loft(bodies.orange, rings, 56); const f = { x: X(p.x), y: Y(p.y) - (SPRING || AUTUMN ? 6 : SUMMER ? 3 : 0) * k * clamp((p.y - 440) / 28, 0, 1), r: p.r, hop: p.hop };   // не зимой лицо чуть выше: перед ним трава или песок
      add(bodies.orange, 0, C.orange, T(0, p.hop, 0), { body: true, fur: 2.9, cell: 1.35, cheek: cheeks(f, 34 * k, 9 * k, 10.5 * k, 0.62), trim: trims(f, [[-20.7 * k, 0, 6.6 * k], [20.7 * k, 0, 6.6 * k], [-5 * k, (p.my + 2) * k, 7.5 * k], [5 * k, (p.my + 2) * k, 7.5 * k], [0, (p.my + 4) * k, 7.5 * k]]) });
      const arc = (w, t, b, st) => (u) => { const g = 3 * u * (1 - u), h = softness(st > 1.7 ? st : 0), x = bez(-w, -w * h, w * h, w, u), e = Math.pow(Math.max(0, 1 - Math.pow(Math.abs(u * 2 - 1), 3)), 0.5) * (st / 2); return [x * k * 1.04, (g * t - e) * k, (g * b + e) * k]; };
      [-1, 1].forEach((s, i) => { const [x, y] = faceXY(f, s * 20.7 * k, 0);
        if (p.es > 1) { patch(oEyes[i], 20, 4, rings, { x, y, r: p.r, hop: p.hop }, arc(p.ew * 1.08, p.et * 1.15, p.eb * 1.15, Math.max(p.es, 2.8)), 2.6); add(oEyes[i], 2, C.lash, ID, { gloss: 0.4 }); }
        else bead(M(T(0, p.hop, 0), onSkin(seat(rings, x, y), p.r, -0.2)), 6.3 * k * lerp(1, EYE, 0.6), orange.blink, 1, C.orange); });
      if (LOOK.goggles && p.es <= 1) strap('orange', rings, X(158.7), f.y, p.hop, 4.6 * k);
      const [mx, my] = faceXY(f, 0, (p.my + (LOOK.goggles ? 6 : 1)) * k), open = p.ms < 0.6 && p.mw > 5.5; patch(oMouth, 24, 6, rings, { x: mx, y: my, r: p.r, hop: p.hop }, arc(p.mw, p.mtop, p.mbot, Math.max(p.ms, open ? 1.6 : 0.4)), 1.2); add(oMouth, 4, open || p.ms < 0.6 ? C.mouth : C.ink, ID, open ? { col2: C.tongue } : {});
      const m = M(T(0, p.hop, 0), T(X(p.tx), up(Y(p.ty)), z0 - 10), Rz(-5 * p.lean), Rx(-6), Sc(k)); 
      if (SPRING) { const sway = clamp(orange.body.lean.vel * -3, -14, 14); add(sprig, 3, C.vine, m); add(leafR, 3, C.leaf, M(m, T(0, 11, 0), Rz(sway))); add(leafL, 3, C.leaf, M(m, T(0, 9, 1), Rz(sway * 0.8))); flower(M(m, T(0.5, 15, 5), Rx(-14), Rz(sway + 18)), 9.5, C.snowy); }   // листики и белый цветок, как у апельсина
      else if (AUTUMN) {   // кленовые листья и гроздь рябины
        const sway = clamp(orange.body.lean.vel * -3, -14, 14);
        mapleAt(M(m, T(8, 13, -3), Rz(-27 + sway), Rx(-6)), 21, C.leafGold, C.ribGold); mapleAt(M(m, T(-8, 13, 2), Rz(24 + sway * 0.8), Rx(-8)), 22, C.leafRed, C.ribRed);
        for (const [x, y, z] of [[-3.5, 3, 9], [3.6, 3.4, 9], [0.2, 7.2, 8], [0, 0.4, 11.5], [6.6, 0.2, 8]]) add(ball, 2, C.rowan, M(m, T(x, y, z), Sc(3.7)), { gloss: 0.8 });
      } else if (SUMMER) { const sway = clamp(orange.body.lean.vel * -2.5, -12, 12), t = M(m, T(3, 0, 2), Rz(-13 + sway), Rx(13)); add(pole, 3, C.wood, t); add(canopy, 3, C.shade, M(t, T(0, 34, 0)), { col2: C.cream, cell: 2 }); add(ball, 3, C.shade, M(t, T(0, 50, 0), Sc(3))); }   // коктейльный зонтик, как в стакане с апельсином
      else antlers.forEach((a) => add(a, 3, C.brown, m));
    }
    /* ---------- жёлтый ---------- */
    p = pose3d.yellow; z0 = 40;
    if (p && p.h > 3) {
      const R = 37.7, CX = 303.7, rings = [], c0 = CX, ringAt = (cx, cy, w, s, ry) => rings.push({ cx, cy, ax: w, ay: 0, d: w * 0.95, z: z0, p: 2.15, w0: R, d0: R, s, rx: cx, ry });
      for (let j = 0; j <= 18; j++) { const t = j / 18, sh = bez(0, 0.45 * p.L, p.L, p.L, t), y = bez(p.base, p.base - 0.4 * p.m, p.cy + 0.3 * p.m, p.cy, t); ringAt(c0 + sh, y, R * (1 + 0.035 * Math.sin(Math.PI * t)), (1 - t) * -82, y); }
      for (let j = 1; j <= 16; j++) { const a = (j / 16) * Math.PI / 2; ringAt(c0 + p.L, p.cy - R * Math.sin(a), R * Math.cos(a), R * a, p.cy); }
      loft(bodies.yellow, rings, 48);
      const cx = CX + p.L, yaw = clamp(p.yaw * 1.2, -66, 66), skin = (ang, y, lift = 0) => { const q = Math.max(0.35, y < p.cy ? Math.sqrt(Math.max(0.1, 1 - ((p.cy - y) / R) ** 2)) : 1), a = ang * RAD, tilt = y < p.cy ? (p.cy - y) / R : 0, n = [Math.sin(a) * q, tilt, Math.cos(a) * q], l = Math.hypot(...n); return { x: cx + Math.sin(a) * R * q, y, z: z0 + Math.cos(a) * R * 0.95 * q + lift, n: n.map((v) => v / l) }; };
      const ck = [-50, 50].map((d) => { const s = skin(yaw + d, p.ey + 12); return [s.x, up(s.y) + p.hop, 7.4, Math.abs(yaw + d) < 80 ? 0.50 : 0]; });
      const eyesAt = [-29, 29].map((d) => [skin(yaw + d, p.ey), clamp((84 - Math.abs(yaw + d)) / 16, 0, 1)]).filter((e) => e[1] > 0.05), nose = skin(yaw, p.my);
      add(bodies.yellow, 0, C.yellow, T(0, p.hop, 0), { body: true, fur: 2.9, cell: 1.3, cheek: ck, trim: [...eyesAt.map(([e]) => [e.x, up(e.y) + p.hop, 5.8]), [nose.x, up(p.my) + p.hop, 10]] });
      for (const [e, k] of eyesAt) bead(M(T(0, p.hop, 0), onSkin(e, 0, -0.2)), 5.2 * k * lerp(1, EYE, 0.7), yellow.blink, 1, C.yellow);
      if (LOOK.goggles) strap('yellow', rings, cx, p.ey, p.hop, 3.6);
      const s = nose, happy = mood.success ? 1 : 0, gape = happy * 20 + (mood.peek ? 9 : 2), sad = p.wave * 16;
      const m = M(T(0, p.hop, 0), T(s.x, up(p.my), s.z), Ry(yaw - 90), Rz(-p.r * (yaw < 0 ? -1 : 1) - sad)); add(billTop, 3, C.beak, M(m, Rz(gape * 0.4)), { gloss: 0.25 }); add(billLow, 3, C.beak.map((v) => v * 0.72), M(m, T(0, -2.6, 0), Rz(-gape * 0.6)), { gloss: 0.15 });
      tuft.forEach((t) => add(t, 3, C.yellow, M(T(cx, up(p.cy) + R + p.hop, z0), Rz(-p.L * 0.5))));
      const k = pose3d.scarf;
      if (SUMMER) {   // надувной круг: держится на боках и наклоняется вместе с телом
        if (k && k.size > 0.05) { const t = 0.36, q = rings[Math.round(18 * t)], lean = Math.atan2(rings[10].cx - rings[4].cx, rings[4].cy - rings[10].cy) / RAD; add(swimRing, 2, C.vinyl, M(T(0, p.hop, 0), T(q.cx, up(q.cy), z0), Rz(-lean * 0.8), Rx(3), Sc(k.size)), { col2: C.gloss, cell: (TAU * 46) / 4, gloss: 0.7 }); }
      } else if (k && k.size > 0.05) {
        const mx = (k.a + k.b) / 2, rx = (k.b - k.a) / 2 + 3.4, rz = R * 0.95 + 3.4, h = (SPRING ? 3.3 : 7.2) * k.size, w = (SPRING ? 1.6 : 4.4) * k.size;
        band.fill(grid(16, 64, true, (i, j) => { const t = (j / 64) * TAU, a = (i / 16) * TAU, ca = Math.cos(a), sa = Math.sin(a), q = 1 + (w * ca) / rx, y = up(k.y) - 3.5 * Math.sin(t) + 0.9 * Math.sin(t * 5), x = mx + rx * q * Math.cos(t), z = z0 + (rz + w * ca) * Math.sin(t); return [x, y + Math.sign(sa) * Math.pow(Math.abs(sa), 0.7) * h, z, x, y, z, t * rx, a * 5.5]; }, (j) => { const t = (j / 64) * TAU; return [mx + rx * Math.cos(t), up(k.y) - 3.5 * Math.sin(t) + 0.9 * Math.sin(t * 5), z0 + rz * Math.sin(t)]; }));
        if (SPRING) {   // галстук-бабочка: смотрит туда же, куда клюв
          add(band, 3, C.bow, T(0, p.hop, 0)); const b = skin(yaw * 0.9, k.y + 3), t = M(T(0, p.hop, 0), T(b.x, up(b.y), b.z), Ry(yaw * 0.9), T(0, 0, 5), Sc(k.size)), wag = clamp(-p.L * 0.12, -8, 8);
          add(bowHalf, 3, C.bow, M(t, Rz(6 + wag), Ry(-14), Sc(14.5))); add(bowHalf, 3, C.bow, M(t, Rz(-6 + wag), Ry(14), Sc(-14.5, 14.5, 14.5))); add(ball, 3, C.bow.map((v) => v * 0.8), M(t, T(0, 0, 1.2), Sc(3.7, 4.4, 3.4))); return;
        }
        if (AUTUMN) {   // снуд: два толстых вязаных витка и кленовый лист-брошь
          for (const [mesh, dy, hh, ww, f] of [[band2, 7.5, 6.2, 5.0, 1.3], [band, -2.5, 7.0, 6.4, 0]]) {
            mesh.fill(grid(16, 64, true, (i, j) => { const t = (j / 64) * TAU, a = (i / 16) * TAU, ca = Math.cos(a), sa = Math.sin(a), q = 1 + (ww * k.size * ca) / rx, y = up(k.y) + dy * k.size - 3.5 * Math.sin(t) + 1.3 * Math.sin(t * 3 + f), x = mx + rx * q * Math.cos(t), z = z0 + (rz + ww * k.size * ca) * Math.sin(t); return [x, y + Math.sign(sa) * Math.pow(Math.abs(sa), 0.8) * hh * k.size, z, x, y, z, t * rx, a * 5.5]; }, (j) => { const t = (j / 64) * TAU; return [mx + rx * Math.cos(t), up(k.y) + dy * k.size - 3.5 * Math.sin(t) + 1.3 * Math.sin(t * 3 + f), z0 + rz * Math.sin(t)]; }));
            add(mesh, 1, C.teal, T(0, p.hop, 0));
          }
          const b = skin(yaw * 0.8 - 24, k.y + 1); mapleAt(M(T(0, p.hop, 0), T(b.x, up(b.y), b.z), Ry(yaw * 0.8 - 24), T(0, 0, 8), Rz(-16), Sc(k.size)), 8.5, C.leafGold, C.ribGold); return;
        }
        add(band, 1, C.scarf, T(0, p.hop, 0), { col2: C.white, cell: 24 });
        const tr = []; for (let j = 0; j <= 14; j++) { const t = j / 14, y = k.ty + 2 + t * 36, x = k.tx - 1 + k.sw * t * t, e = j === 0 || j === 14 ? 0.25 : 1; tr.push({ cx: x, cy: y, ax: -7.2 * e, ay: 0, d: 2.7 * e, z: depthAt(rings, x, Math.min(y, FLOOR - 2)) + 4.2 - t * 0.8, p: 3.2, w0: 7, d0: 2.6, s: t * 36, rx: x, ry: k.ty + 2 + clamp(t, 0.08, 0.92) * 36 }); }
        const nu = 20; tail.fill(grid(nu, 14, true, (i, j) => { const q = tr[j], a = (i / nu) * TAU, c = Math.cos(a), s2 = Math.sin(a), e = 2 / q.p, X = Math.sign(c) * Math.pow(Math.abs(c), e), Z = Math.sign(s2) * Math.pow(Math.abs(s2), e); return [q.cx + q.ax * X, up(q.cy), q.z + q.d * Z, X, q.s, Z, q.s + 6, X * 7]; }, (j) => [tr[j].rx, up(tr[j].ry), tr[j].z]));
        add(tail, 1, C.scarf, T(0, p.hop, 0), { col2: C.white, cell: 12 });
      }
    }
  }

  /* ---------- свет ---------- */
  const DAY = { sun: [-0.50, 0.72, 0.62], sunCol: [2.05, 1.92, 1.68], sky: [0.66, 0.82, 1.08], ground: [0.74, 0.80, 0.92], rim: [1.0, 1.05, 1.15] };
  const NIGHT = { sun: [0.52, 0.72, 0.60], sunCol: [1.02, 1.18, 1.62], sky: [0.36, 0.46, 0.86], ground: [0.34, 0.42, 0.74], rim: [0.75, 0.95, 1.6] };
  /* отсвет от земли и ночное небо: снег, трава, песок, листва */
  const BOUNCE = { winter: [DAY.ground, NIGHT.ground, NIGHT.sky], spring: [[0.56, 0.68, 0.42], [0.22, 0.32, 0.42], [0.42, 0.44, 0.88]], summer: [[0.88, 0.74, 0.52], [0.32, 0.32, 0.50], [0.38, 0.46, 0.90]], autumn: [[0.72, 0.62, 0.38], [0.32, 0.27, 0.36], [0.46, 0.42, 0.82]] };
  let night = document.documentElement.dataset.theme === 'night' ? 1 : 0;
  const lmix = (k) => DAY[k].map((v, i) => lerp(v, NIGHT[k][i], night));
  const SH = 1024, depthTex = gl.createTexture(), fbo = gl.createFramebuffer();
  gl.bindTexture(gl.TEXTURE_2D, depthTex); gl.texStorage2D(gl.TEXTURE_2D, 1, gl.DEPTH_COMPONENT24, SH, SH);
  [[gl.TEXTURE_MIN_FILTER, gl.LINEAR], [gl.TEXTURE_MAG_FILTER, gl.LINEAR], [gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE], [gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE], [gl.TEXTURE_COMPARE_MODE, gl.COMPARE_REF_TO_TEXTURE], [gl.TEXTURE_COMPARE_FUNC, gl.LEQUAL]].forEach(([k, v]) => gl.texParameteri(gl.TEXTURE_2D, k, v));
  gl.bindFramebuffer(gl.FRAMEBUFFER, fbo); gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.DEPTH_ATTACHMENT, gl.TEXTURE_2D, depthTex, 0); gl.drawBuffers([gl.NONE]); gl.bindFramebuffer(gl.FRAMEBUFFER, null);
  function lightMatrix(d) { const l = Math.hypot(...d), z = d.map((v) => v / l), x = [z[2], 0, -z[0]], xl = Math.hypot(...x); x.forEach((v, i) => (x[i] = v / xl)); const y = [z[1] * x[2] - z[2] * x[1], z[2] * x[0] - z[0] * x[2], z[0] * x[1] - z[1] * x[0]], c = [205, 130, 0], R = 270, dot = (a) => a[0] * c[0] + a[1] * c[1] + a[2] * c[2];
    return [z, new Float32Array([x[0] / R, y[0] / R, -z[0] / R, 0, x[1] / R, y[1] / R, -z[1] / R, 0, x[2] / R, y[2] / R, -z[2] / R, 0, -dot(x) / R, -dot(y) / R, dot(z) / R, 1])]; }

  /* ---------- размер, качество, кадр ---------- */
  let shells = 14, quality = 1, slow = 0, jig = 0;
  function fit() { const k = Math.min(devicePixelRatio || 1, 2) * quality, w = Math.round(canvas.clientWidth * k), h = Math.round(canvas.clientHeight * k); if (w && (canvas.width !== w || canvas.height !== h)) { canvas.width = w; canvas.height = h; } }
  new ResizeObserver(fit).observe(canvas); fit();
  let lost = false;
  canvas.addEventListener('webglcontextlost', (e) => { e.preventDefault(); flat(); });

  function paint(now, dt) {
    if (lost || !pose3d.purple) return;
    const want = document.documentElement.dataset.theme === 'night' ? 1 : 0; night = calm ? want : clamp(night + Math.sign(want - night) * dt / 0.9, 0, 1);
    [DAY.ground, NIGHT.ground, NIGHT.sky] = BOUNCE[SEASON];
    build();
    if (LOOK.jelly) {                                                 // толчки от движений и снежков раскачивают желе
      const push = ['purple', 'black', 'orange', 'yellow'].reduce((a, k) => a + Math.abs(cast[k].body.hop.vel) * 0.012 + Math.abs((cast[k].body.shear || cast[k].body.lean).vel) * (cast[k].body.shear ? 0.5 : k === 'orange' ? 0.4 : 0.012), 0);
      jig = Math.min(6, Math.max(jig * Math.exp(-1.7 * dt), push)); gl.uniform3f(U.uJig, now / 1000, 0.9 + jig, 0);
    }
    const [sun, LM] = lightMatrix(lmix('sun'));
    gl.uniformMatrix4fv(U.uLight, false, LM); gl.uniform1f(U.uShell, 0); gl.uniform1f(U.uFur, 0); gl.enable(gl.DEPTH_TEST); gl.activeTexture(gl.TEXTURE0);
    gl.bindTexture(gl.TEXTURE_2D, null); gl.bindFramebuffer(gl.FRAMEBUFFER, fbo); gl.viewport(0, 0, SH, SH); gl.clear(gl.DEPTH_BUFFER_BIT); gl.uniform1i(U.uShadowPass, 1);
    for (const q of list) if (q.mat !== 5) { gl.uniformMatrix4fv(U.uM, false, q.m); q.mesh.draw(); }
    gl.bindFramebuffer(gl.FRAMEBUFFER, null); gl.viewport(0, 0, canvas.width, canvas.height); gl.clearColor(0, 0, 0, 0); gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
    gl.bindTexture(gl.TEXTURE_2D, depthTex); gl.uniform1i(U.uSh, 0); gl.uniform1i(U.uShadowPass, 0); gl.uniform3fv(U.uSun, sun);
    gl.uniform3fv(U.uSunCol, lmix('sunCol')); gl.uniform3fv(U.uSky, lmix('sky')); gl.uniform3fv(U.uGround, lmix('ground')); gl.uniform3fv(U.uRim, lmix('rim'));
    if (LOOK.jelly) gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
    const boil = LOOK.boil ? Math.floor(now / 170) : -1; gl.uniform1f(U.uBoil, boil); gl.uniform1f(U.uNight, night);
    if (LOOK.sticker) {                                               // белая кромка вокруг всей компании и тень под ней
      gl.disable(gl.DEPTH_TEST);
      for (const [grow, dx, dy, col] of [[7.5, 2.5, -5, [0.05, 0.08, 0.22, 0.30]], [6.2, 0, 0, [1, 1, 1, 1]]]) { gl.uniform1f(U.uLine, grow); gl.uniform2f(U.uShift, dx, dy); gl.uniform4fv(U.uFlat, col); for (const q of list) if (q.mat !== 5 && q.mat !== 2 && q.mat !== 4) { gl.uniformMatrix4fv(U.uM, false, q.m); gl.uniform1f(U.uZ0, q.z0); gl.uniform1f(U.uPuff, q.puff ? 1.5 : 0); q.mesh.draw(); } }
      gl.uniform1f(U.uLine, 0); gl.uniform2f(U.uShift, 0, 0); gl.uniform4f(U.uFlat, 0, 0, 0, 0); gl.enable(gl.DEPTH_TEST);
    }
    if (LOOK.line) {                                                  // контур каждой детали своим тёмным цветом
      for (const q of list) if (q.mat !== 5 && q.mat !== 4 && !(q.mat === 2 && q.col === C.ink)) { gl.uniformMatrix4fv(U.uM, false, q.m); gl.uniform1f(U.uZ0, q.z0); gl.uniform1i(U.uMat, q.mat); gl.uniform1f(U.uPuff, q.puff ? 1.5 : 0); gl.uniform1f(U.uLine, LOOK.line * (q.mat === 2 ? 0.62 : 1)); gl.uniform3fv(U.uCol, LINE || (STYLE === 1 ? [0.105, 0.085, 0.19] : q.col.map((v) => Math.pow(v, 0.55) * 0.42))); q.mesh.draw(); }
      gl.uniform1f(U.uLine, 0);
    }
    for (const q of list) {
      gl.uniformMatrix4fv(U.uM, false, q.m); gl.uniform1f(U.uZ0, q.z0); gl.uniform1i(U.uMat, q.mat); gl.uniform3fv(U.uCol, q.col); gl.uniform3fv(U.uCol2, q.col2 || [-1, q.body ? 1 : 0, 0]); if (LOOK.jelly) { if (q.body) gl.enable(gl.BLEND); else gl.disable(gl.BLEND); } gl.uniform1f(U.uCell, q.cell || 1); gl.uniform1f(U.uGloss, q.gloss || 0);
      gl.uniform1f(U.uLid, q.lid ?? -9); const ck = (!LOOK.goggles && q.cheek) || [NO, NO]; gl.uniform4fv(U.uCheek, [...ck[0], ...ck[1]]); const tr = new Float32Array(15); (q.trim || []).forEach((v, i) => tr.set(v, i * 3)); gl.uniform3fv(U.uTrim, tr);
      gl.uniform1f(U.uPuff, TOON && q.puff ? 1.5 : 0);
      if (q.mat === 0 && !TOON) { gl.uniform1f(U.uFur, q.fur); for (let k = 0; k <= shells; k++) { gl.uniform1f(U.uShell, k / shells); q.mesh.draw(); } gl.uniform1f(U.uFur, 0); gl.uniform1f(U.uShell, 0); } else q.mesh.draw();
    }
    watchSpeed(now);
  }

  /* Слабая видеокарта: сначала реже ворс, потом меньше точек, а если и так тяжело — плоские персонажи.
     Редкие кадры сами по себе не повод (вкладка могла быть скрыта): ждём, пока кадр дорисуется, и меряем именно его. */
  let last = 0; const px = new Uint8Array(4);
  function watchSpeed(now) {
    const gap = now - last; last = now;
    if (document.hidden || gap < 24 || gap > 2000) { slow = Math.max(0, slow - gap * 0.5); return; }
    const t0 = performance.now(); gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, px); const cost = performance.now() - t0;
    if (cost < 15) return;
    slow += gap; if (slow < 700) return; slow = 0;
    if (cost > 90) { if (shells > 5) { shells = 5; quality = 0.55; fit(); } else flat(); }
    else if (shells > 7) shells -= 3; else if (quality > 0.55) { quality *= 0.8; fit(); } else flat();
  }
  function flat() { lost = true; stage.classList.remove('plush-on'); canvas.style.display = 'none'; }
  stage.classList.add('plush-on');
  if (PICK) stage.insertAdjacentHTML('beforeend', '<a href="примеры.html" onmousedown="event.stopPropagation()" onpointerdown="event.stopPropagation()" style="position:absolute;left:18px;bottom:16px;z-index:5;padding:9px 16px;border-radius:99px;background:#fff;color:#1a1c20;font:500 14px Montserrat,sans-serif;text-decoration:none;box-shadow:0 2px 10px #0003">← Все примеры</a>');
  onFrame.push(paint);
})();
