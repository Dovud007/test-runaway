#include <metal_stdlib>
#include <metal_raytracing>
using namespace metal;
using namespace raytracing;

struct Vtx { packed_float3 p; packed_float3 n; packed_float2 uv; };
struct Mat { float4 a; float4 b; float4 c; float4 d; };   // a: цвет, шероховатость; b: тип, металл, ior, текстура; c: поглощение, свечение; d: просвет, блик, рельеф, масштаб
struct Inst { uint vo; uint io; uint mat; uint pad; float4 r0; float4 r1; float4 r2; float4 tint; };
struct Light { float4 dir; float4 u; float4 v; float4 col; }; // прямоугольный софтбокс на бесконечности; col.w = 1 — диск (солнце)
struct Cam { float4 o, x, y, z, p, q; uint4 r; uint4 r2; float4 e0, e1, e2, e3, fog, bg0, bg1, bg2; };

// Прозрачный фон: bg2.y = 1 — только предметы (снег их закрывает, но сам не виден), 2 — только снег с тенями, 3 — всё сразу.
// Снег к краям плавно исчезает: bg1 = центр x, z и радиусы. inst.pad = 1 — это снег, 2, 4… — отдельные подвижные части; bg2.z — какие части видны (0 — неподвижная основа).
static uint pcg(thread uint& s) { s = s * 747796405u + 2891336453u; uint w = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u; return (w >> 22u) ^ w; }
static float rnd(thread uint& s) { return float(pcg(s) >> 8) * (1.0f / 16777216.0f); }
static float hash31(float3 p) { p = fract(p * 0.1031f); p += dot(p, p.zyx + 31.32f); return fract((p.x + p.y) * p.z); }
static float noise(float3 x) {
    float3 i = floor(x), f = fract(x); f = f * f * f * (f * (f * 6 - 15) + 10);
    float4 a = float4(hash31(i), hash31(i + float3(1,0,0)), hash31(i + float3(0,1,0)), hash31(i + float3(1,1,0)));
    float4 b = float4(hash31(i + float3(0,0,1)), hash31(i + float3(1,0,1)), hash31(i + float3(0,1,1)), hash31(i + float3(1,1,1)));
    float4 c = mix(a, b, f.z); float2 d = mix(c.xy, c.zw, f.y); return mix(d.x, d.y, f.x);
}
static float fbm(float3 p) { float s = 0, a = 0.5f; for (int i = 0; i < 5; i++) { s += a * noise(p); p = p * 2.03f + 7.1f; a *= 0.5f; } return s; }
static void basis(float3 n, thread float3& t, thread float3& b) { float s = n.z >= 0 ? 1.0f : -1.0f; float a = -1.0f / (s + n.z); float c = n.x * n.y * a; t = float3(1 + s * n.x * n.x * a, s * c, -s * n.x); b = float3(c, s + n.y * n.y * a, -n.y); }
static float lum(float3 c) { return dot(c, float3(0.2126f, 0.7152f, 0.0722f)); }

static bool lightHit(constant Light& l, float3 d, thread float& pdf, thread float& soft) {
    float c = dot(d, l.dir.xyz); if (c <= 1e-4f) return false;
    float3 p = d / c - l.dir.xyz; float a = dot(p, l.u.xyz) / l.u.w, b = dot(p, l.v.xyz) / l.v.w;
    if (l.col.w > 0.5f) { if (a * a + b * b > 1) return false; soft = 1; pdf = 1.0f / (c * c * c * M_PI_F * l.u.w * l.v.w); return true; }
    if (abs(a) > 1 || abs(b) > 1) return false;
    soft = smoothstep(0.0f, l.dir.w, 1 - abs(a)) * smoothstep(0.0f, l.dir.w, 1 - abs(b));
    pdf = 1.0f / (c * c * c * 4 * l.u.w * l.v.w); return true;
}
static float3 sky(float3 d, constant Cam& c) {
    float h = d.y;
    if (c.r.w == 0) return h > 0 ? mix(c.e1.rgb, c.e0.rgb, smoothstep(0.0f, c.e1.w, h)) : mix(c.e1.rgb, c.e2.rgb, smoothstep(0.0f, c.e2.w, -h));
    float3 s = normalize(c.e3.xyz); float m = max(0.0f, dot(d, s));        // небо: зенит, горизонт, ореол солнца
    float3 k = mix(c.e1.rgb, c.e0.rgb, pow(clamp(h * c.e1.w, 0.0f, 1.0f), 0.55f));
    if (h < 0) k = mix(c.e1.rgb, c.e2.rgb, smoothstep(0.0f, 0.25f, -h));
    float w = exp(-max(h, 0.0f) * 7.0f);
    k += c.e2.w * float3(1.0f, 0.55f, 0.22f) * (0.5f * pow(m, 6.0f) * w + 1.3f * pow(m, 90.0f) + 5 * pow(m, 1500.0f));
    if (c.e3.w > 0 && h > 0) {                                                  // тонкие облака
        float2 q = d.xz / (h + 0.09f); float f = fbm(float3(q.x * 0.55f, q.y * 1.5f, 3.0f)); f = smoothstep(0.5f, 0.78f, f) * smoothstep(0.02f, 0.14f, h) * c.e3.w;
        k = mix(k, k * 0.72f + float3(1.0f, 0.5f, 0.3f) * (0.16f + 1.1f * pow(m, 5.0f)) * c.e2.w, f);
    }
    return k;
}

struct Surf { float3 base; float rough; float metal; float spec; float transl; float3 n; };
static void texture(int tex, float3 op, float3 wp, float2 uv, float sc, float4 ex, thread Surf& s) {
    float face = ex.x;
    if (tex == 18) {   // рыхлый слежавшийся снег: серые пятна, комочки, зерно
        float big = fbm(op * 3.1f * sc), mid = fbm(op * 9.0f * sc + 5.0f), g1 = noise(op * 62.0f * sc), g2 = noise(op * 150.0f * sc);
        s.base *= mix(float3(0.70f, 0.72f, 0.76f), float3(1.02f), smoothstep(0.30f, 0.62f, big * 0.6f + mid * 0.5f)); s.base *= 0.86f + 0.16f * g1 + 0.10f * g2;
        float3 b = float3(noise(op * 27 * sc), noise(op * 27 * sc + 17), noise(op * 27 * sc + 41)) - 0.5f, c = float3(noise(op * 74 * sc), noise(op * 74 * sc + 17), noise(op * 74 * sc + 41)) - 0.5f, d = float3(noise(op * 165 * sc), noise(op * 165 * sc + 17), noise(op * 165 * sc + 41)) - 0.5f;
        s.n = normalize(s.n + 0.22f * b + 0.34f * c + 0.40f * d); return;
    }
    if (tex == 28) {   // кленовый лист: пять жилок от черешка, пятна, подсохший край; uv.x — угол, uv.y — от середины к краю
        float a0 = (fract(uv.x) - 0.5f) * 6.2832f, vein = 0; for (int k = -2; k <= 2; k++) { float d = abs(a0 - float(k) * 0.86f) * uv.y; vein = max(vein, 1 - smoothstep(0.012f, 0.040f, d)); }
        float side = abs(fract(uv.y * 6.0f + abs(sin(a0 * 3.65f)) * 0.9f) - 0.5f); vein = max(vein * step(uv.y, 0.93f), 0.35f * (1 - smoothstep(0.0f, 0.08f, side)));
        s.base = mix(s.base * (0.72f + 0.50f * fbm(op * 5.0f * sc)), s.base * 1.45f + 0.04f, vein * 0.55f); s.base = mix(s.base, s.base * float3(0.66f, 0.42f, 0.34f), smoothstep(0.78f, 1.0f, uv.y + 0.25f * (noise(op * 9.0f * sc) - 0.5f)) * 0.7f); return;
    }
    if (tex == 29) {   // шляпка гриба и жёлудь: гладкие, с разводами
        s.base *= 0.80f + 0.34f * fbm(op * 6.0f * sc); return;
    }
    if (tex == 23) {   // песок: крупинки разного цвета, сверху суше и светлее
        float g = noise(op * 170.0f * sc), k = noise(op * 95.0f * sc + 9.0f); s.base *= mix(float3(0.90f, 0.87f, 0.82f), float3(1.05f, 1.03f, 1.0f), smoothstep(0.30f, 0.65f, fbm(op * 2.2f * sc))) * (0.86f + 0.22f * g);
        s.base = mix(s.base, s.base * float3(0.55f, 0.46f, 0.40f), 0.55f * smoothstep(0.80f, 0.90f, k)); s.base = mix(s.base, float3(0.95f, 0.93f, 0.88f), 0.45f * smoothstep(0.80f, 0.90f, noise(op * 120.0f * sc + 31.0f)));
        float3 d = float3(noise(op * 140 * sc), noise(op * 140 * sc + 17), noise(op * 140 * sc + 41)) - 0.5f; s.n = normalize(s.n + 0.30f * d); return;
    }
    if (tex == 24) {   // море: у берега бирюзовое, вдали глубокое; uv.y = 0 у берега
        float q = smoothstep(0.02f, 0.42f, uv.y + 0.05f * (fbm(float3(wp.x * 0.5f, 1.0f, wp.z * 0.12f)) - 0.5f)); s.base = mix(ex.rgb, s.base, q);
        s.base *= 0.85f + 0.30f * fbm(float3(wp.x * 0.35f, 5.0f, wp.z * 0.07f)); return;
    }
    if (tex == 25) {   // ракушка: полосы роста
        s.base *= 0.84f + 0.18f * smoothstep(0.2f, 0.8f, 0.5f + 0.5f * sin(uv.y * 44.0f + 1.5f * noise(op * 14.0f))); s.base = mix(s.base, s.base * float3(1.0f, 0.72f, 0.66f), smoothstep(0.35f, 1.0f, uv.y) * 0.6f); return;
    }
    if (tex == 26) {   // морская звезда: светлые бугорки рядами
        float b = smoothstep(0.62f, 0.80f, noise(op * 62.0f * sc)); s.base = mix(s.base * (0.80f + 0.25f * noise(op * 20.0f * sc)), float3(1.0f, 0.80f, 0.60f), 0.55f * b); return;
    }
    if (tex == 27) {   // пляжный мяч: шесть клиньев, белые шапочки на полюсах; ex.rgb — второй цвет, uv.y — от полюса к полюсу
        float w = fract(uv.x * 3.0f); float3 c = w < 0.3333f ? s.base : w < 0.6667f ? float3(0.93f, 0.93f, 0.92f) : ex.rgb; float cap = min(uv.y, 1.0f - uv.y); s.base = cap < 0.085f ? float3(0.93f, 0.93f, 0.92f) : c; float seam = min(fract(uv.x * 9.0f), 1.0f - fract(uv.x * 9.0f)) / max(sin(uv.y * 3.1416f), 0.05f); (void)seam; return;
    }
    if (tex == 21) {   // травинка: у корня тёмная, к кончику светлее и желтее
        s.base *= mix(float3(0.30f, 0.42f, 0.34f), float3(1.30f, 1.16f, 0.95f), smoothstep(0.0f, 1.0f, uv.y)); return;
    }
    if (tex == 22) {   // лепесток: продольные прожилки, у основания глубже цвет
        s.base *= mix(float3(0.86f, 0.80f, 0.80f), float3(1.04f), smoothstep(0.0f, 0.55f, uv.y)) * (0.95f + 0.05f * sin(uv.x * 40.0f + 2.0f * noise(op * 40.0f))); return;
    }
    if (tex == 20) {   // свежий снег: чистый, с зерном и едва заметными пятнами
        s.base *= mix(float3(0.97f, 0.98f, 0.99f), float3(1.0f), smoothstep(0.32f, 0.60f, fbm(op * 2.6f * sc))); s.base *= 0.97f + 0.03f * noise(op * 70.0f * sc) + 0.03f * noise(op * 160.0f * sc);
        float3 c = float3(noise(op * 58 * sc), noise(op * 58 * sc + 17), noise(op * 58 * sc + 41)) - 0.5f, d = float3(noise(op * 140 * sc), noise(op * 140 * sc + 17), noise(op * 140 * sc + 41)) - 0.5f;
        s.n = normalize(s.n + 0.07f * c + 0.17f * d); return;
    }
    if (tex == 19) {   // шерстяная вязка с парными полосами; uv — в единицах сцены: вдоль и поперёк; ex.rgb — цвет полос
        float2 q = float2(uv.y / 0.0135f, uv.x / 0.0115f); float a = fract(q.x) - 0.5f; float w = 0.5f + 0.5f * cos(6.2832f * (q.y + abs(a) * 1.3f)), h = w * (1 - 1.2f * abs(a));
        float jag = 0.0035f * (noise(float3(floor(q.x) * 1.7f, uv.x * 9, 2)) - 0.5f), t = fract((uv.x + jag) / 0.345f) * 0.345f; float gold = max(step(0.075f, t) * step(t, 0.120f), step(0.158f, t) * step(t, 0.203f));
        s.base = mix(s.base, ex.rgb, gold); s.base *= (0.46f + 0.62f * h) * (0.80f + 0.36f * fbm(float3(uv * 14, 3))); s.n = normalize(s.n + 0.55f * (float3(noise(float3(q * 2.1f, 1)), noise(float3(q * 2.1f, 9)), noise(float3(q * 2.1f, 17))) - 0.5f)); return;
    }
    if (tex == 16) {   // снежное лицо: крупинки и румянец; face — куда повёрнуто
        s.base *= 0.95f + 0.07f * noise(op * 40 * sc); float3 d = normalize(op); float k = 0;
        for (int i = -1; i <= 1; i += 2) { float y = face + 0.66f * i; float3 c = float3(sin(y) * 0.96f, -0.27f, cos(y) * 0.96f); k += exp(-pow(acos(clamp(dot(d, c), -1.0f, 1.0f)) / 0.23f, 2.0f)); }
        s.base *= mix(float3(1), float3(1.0f, 0.60f, 0.58f), clamp(k, 0.0f, 1.0f) * 0.28f); return;
    }
    if (tex == 17) { // радужка: волокна от зрачка, тёмный ободок
        float f = noise(float3(uv.x * 74, uv.y * 2.2f, 1)) * 0.6f + noise(float3(uv.x * 170, uv.y * 3, 5)) * 0.4f; s.base *= (0.72f + 0.55f * f) * mix(1.25f, 0.85f, uv.y); s.base = mix(s.base, float3(0.006f, 0.014f, 0.045f), 0.85f * smoothstep(0.80f, 1.0f, uv.y)); return;
    }
    if (tex == 1) { // гофрокартон
        float f = fbm(op * float3(9, 9, 9) * sc); float fib = noise(op * float3(260, 40, 260) * sc) * 0.5f + noise(op * float3(60, 300, 60) * sc) * 0.5f;
        s.base *= 0.86f + 0.18f * f + 0.10f * (fib - 0.5f); float flute = sin(op.x * 210 * sc + op.z * 210 * sc); s.base *= 1 + 0.012f * flute;
    } else if (tex == 2) { // нержавейка с прокатом
        float f = noise(float3(op.x * 3, op.y * 160, op.z * 3) * sc); s.rough = clamp(s.rough * (0.65f + 0.8f * f), 0.03f, 1.0f); s.base *= 0.94f + 0.08f * noise(op * 2.2f * sc);
    } else if (tex == 3) { // асфальт
        float f = fbm(wp * 0.7f * sc), g = noise(wp * 55 * sc), h = noise(wp * 23 * sc); s.base *= 0.55f + 0.55f * f + 0.65f * g * h; s.rough = clamp(s.rough - 0.35f * smoothstep(0.52f, 0.7f, f), 0.2f, 1.0f);
    } else if (tex == 4) { // земля
        s.base *= 0.5f + 0.9f * fbm(wp * 3 * sc) * (0.6f + 0.7f * noise(wp * 31 * sc));
    } else if (tex == 5) { // лепесток: к основанию темнее, жилки вдоль
        float v = 0.5f + 0.5f * sin(uv.x * 62 + 3 * noise(op * 9)); s.base = mix(s.base * float3(0.86f, 0.44f, 0.10f), s.base, smoothstep(0.0f, 0.5f, uv.y)); s.base *= 0.90f + 0.12f * v;
    } else if (tex == 6) { // лист: жилки
        float x = abs(uv.x - 0.5f); float side = abs(fract(uv.y * 8 - x * 5) - 0.5f); float vein = max(1 - smoothstep(0.0f, 0.02f, x), 0.55f * (1 - smoothstep(0.0f, 0.07f, side)));
        s.base = mix(s.base * (0.75f + 0.45f * fbm(op * 7)), s.base * 1.75f + 0.02f, vein * 0.55f);
    } else if (tex == 7) { // доска
        float g = noise(float3(op.x * 3, op.y * 60, op.z * 60) * sc); s.base *= 0.65f + 0.5f * g + 0.2f * noise(op * 7 * sc);
    } else if (tex == 8) { // крашеный металл в работе: пыль снизу, потёки
        float dirt = smoothstep(0.35f, 0.75f, fbm(float3(op.x * 2.5f, op.y * 0.7f, op.z * 2.5f) * sc)); s.base = mix(s.base, s.base * 0.72f + 0.02f, dirt * 0.5f); s.rough = clamp(s.rough + 0.22f * dirt, 0.03f, 1.0f);
    } else if (tex == 9) { // хлопок: волокна
        float f = fbm(op * 26 * sc); s.base *= 0.80f + 0.26f * f;
    } else if (tex == 10) { // щебень
        s.base *= 0.35f + 1.1f * noise(wp * 14 * sc) * (0.5f + 0.8f * noise(wp * 3));
    } else if (tex == 11) { // семянка подсолнуха: светлые полосы
        float a = abs(fract(uv.x * 6) - 0.5f) * 2; s.base = mix(float3(0.62f, 0.58f, 0.50f), s.base, smoothstep(0.18f, 0.42f, a + 0.12f * noise(op * 30)));
    } else if (tex == 13) { // шотландка: клетка, цветные нитки, переплетение
        float2 q = uv * float2(5.0f, 6.0f) * sc; float2 f = abs(fract(q) - 0.5f) * 2;
        float3 g = s.base; float wide = 0.5f * (step(0.45f, f.x) + step(0.45f, f.y)); g = mix(g, g * 0.30f, wide * 0.85f);
        float tw = step(0.5f, fract((uv.x * 170 + uv.y * 170) * sc));
        float cr = max((1 - step(0.055f, f.x)) * tw, (1 - step(0.055f, f.y)) * (1 - tw)); g = mix(g, float3(0.80f, 0.70f, 0.45f), cr);
        float2 h = abs(fract(q + 0.27f) - 0.5f) * 2; float rd = max((1 - step(0.05f, h.x)) * tw, (1 - step(0.05f, h.y)) * (1 - tw)); g = mix(g, float3(0.62f, 0.05f, 0.04f), rd);
        s.base = g * (0.80f + 0.25f * noise(float3(uv.x * 420, uv.y * 420, 1)));
    } else if (tex == 14) { // вязка: петли косичкой
        float2 q = uv * float2(26, 60) * sc; float a = fract(q.x) - 0.5f; float w = 0.5f + 0.5f * cos(6.2832f * (q.y + abs(a) * 1.4f)); s.base *= 0.62f + 0.45f * w * (1 - 1.1f * abs(a));
    } else if (tex == 15) { // снег: крупинки
        s.base *= 0.95f + 0.07f * noise(op * 40 * sc);
    } else if (tex == 12) { // бетон
        s.base *= 0.75f + 0.4f * fbm(wp * 1.3f * sc) + 0.06f * noise(wp * 40);
    }
}
static float ggxD(float nh, float a) { float a2 = a * a, d = nh * nh * (a2 - 1) + 1; return a2 / (M_PI_F * d * d); }
static float smithL(float x, float a) { float t2 = (1 - x * x) / max(x * x, 1e-6f); return 0.5f * (sqrt(1 + a * a * t2) - 1); }

// полная BRDF (рассеянная + блик + просвет) и её pdf
static float3 evalB(thread const Surf& s, float3 v, float3 l, float pS, thread float& pdf) {
    float nl = dot(s.n, l), nv = max(dot(s.n, v), 1e-4f); float3 f = 0; pdf = 0; float3 dc = s.base * (1 - s.metal);
    if (nl < 0) { if (s.transl <= 0) return 0; pdf = (1 - pS) * s.transl * (-nl) / M_PI_F; return dc * s.transl * (-nl) / M_PI_F; }
    if (nl < 1e-5f) return 0;
    float3 h = normalize(v + l); float nh = max(dot(s.n, h), 0.0f), vh = max(dot(v, h), 0.0f); float a = max(s.rough * s.rough, 0.0015f);
    float3 F0 = mix(float3(s.spec), s.base, s.metal); float3 F90 = mix(float3(min(1.0f, 26 * s.spec)), float3(1), s.metal); float3 F = F0 + (F90 - F0) * pow(1 - vh, 5.0f); float D = ggxD(nh, a); float lv = smithL(nv, a), ll = smithL(nl, a);
    f = F * D / (4 * nv * (1 + lv + ll)); pdf = pS * D / (4 * nv * (1 + lv));
    float kd = 1 - s.spec - (1 - s.spec) * pow(1 - max(nv, nl), 5.0f);
    f += dc * (1 - s.transl) * kd * nl / M_PI_F; pdf += (1 - pS) * (1 - s.transl) * nl / M_PI_F; return f;
}

kernel void trace(uint2 id [[thread_position_in_grid]], constant Cam& cam [[buffer(0)]], device float4* acc [[buffer(1)]], instance_acceleration_structure scene [[buffer(2)]],
    device const Vtx* vb [[buffer(3)]], device const uint* ib [[buffer(4)]], device const Inst* inst [[buffer(5)]], device const Mat* mats [[buffer(6)]], constant Light* lights [[buffer(7)]]) {
    uint W = cam.r.x, H = cam.r.y, nL = cam.r.z; if (id.x >= W || id.y >= H) return;
    uint seed = (id.x * 1973u + id.y * 9277u) ^ (cam.r2.x * 26699u + 911u); pcg(seed); seed ^= id.y * 7919u; pcg(seed);
    intersector<triangle_data, instancing> isect; isect.assume_geometry_type(geometry_type::triangle);
    float3 sum = 0; float asum = 0; const int mode = int(cam.bg2.y);
    for (uint s = 0; s < cam.r2.y; s++) {
        float2 j = float2(rnd(seed) + rnd(seed), rnd(seed) + rnd(seed)) * 0.75f - 0.25f;
        float2 px = (float2(id) + j) / float2(W, H); float2 ndc = float2(px.x * 2 - 1, 1 - px.y * 2);
        float3 dl = normalize(float3((ndc.x - cam.q.x) * cam.p.x * cam.p.y, (ndc.y - cam.q.y) * cam.p.x, 1));
        float ar = sqrt(rnd(seed)) * cam.p.z, at = rnd(seed) * 2 * M_PI_F; float3 lens = float3(ar * cos(at), ar * sin(at), 0); float3 fp = dl * (cam.p.w / dl.z); float3 dd = normalize(fp - lens);
        ray r; r.origin = cam.o.xyz + cam.x.xyz * lens.x + cam.y.xyz * lens.y; r.direction = normalize(cam.x.xyz * dd.x + cam.y.xyz * dd.y + cam.z.xyz * dd.z); r.min_distance = 0; r.max_distance = 1e7f;
        float3 L = 0, T = 1, sigma = 0; float pdfB = -1; bool primary = true; float A = mode > 0 ? 0.0f : 1.0f;
        for (uint depth = 0; depth < cam.r2.z; depth++) {
            auto hit = isect.intersect(r, scene, 0xFF);
            if (hit.type == intersection_type::none) {
                float3 e; if (primary && mode > 0) break;
                if (primary && cam.bg0.w > 0.5f) { float2 q = float2((px.x - cam.bg1.w) * float(W) / float(H), px.y - cam.bg2.w); e = mix(cam.bg1.rgb, cam.bg0.rgb, smoothstep(0.0f, 1.0f, length(q) / cam.bg2.x)); L += T * e; break; }
                e = sky(r.direction, cam);
                if (any(sigma > 0)) e *= 0.0f;
                for (uint i = 0; i < nL; i++) { float p, sf; if (lightHit(lights[i], r.direction, p, sf)) { float w = pdfB < 0 ? 1.0f : pdfB * pdfB / (pdfB * pdfB + (p / nL) * (p / nL)); if (!(primary && cam.r2.w == 1)) e += lights[i].col.rgb * sf * w; } }
                L += T * e; break;
            }
            device const Inst& in = inst[hit.instance_id]; device const Mat& m = mats[in.mat];
            uint3 t = uint3(ib[in.io + hit.primitive_id * 3], ib[in.io + hit.primitive_id * 3 + 1], ib[in.io + hit.primitive_id * 3 + 2]) + in.vo;
            float2 bc = hit.triangle_barycentric_coord; float bw = 1 - bc.x - bc.y;
            float3 p0 = vb[t.x].p, p1 = vb[t.y].p, p2 = vb[t.z].p; float3 op = p0 * bw + p1 * bc.x + p2 * bc.y;
            float3 on = float3(vb[t.x].n) * bw + float3(vb[t.y].n) * bc.x + float3(vb[t.z].n) * bc.y; float2 uv = float2(vb[t.x].uv) * bw + float2(vb[t.y].uv) * bc.x + float2(vb[t.z].uv) * bc.y;
            float3 c0 = cross(in.r1.xyz, in.r2.xyz), c1 = cross(in.r2.xyz, in.r0.xyz), c2 = cross(in.r0.xyz, in.r1.xyz);
            float3 og = cross(p1 - p0, p2 - p0); float3 ng = normalize(float3(dot(c0, og), dot(c1, og), dot(c2, og))); float3 ns = normalize(float3(dot(c0, on), dot(c1, on), dot(c2, on)));
            if (dot(ng, ns) < 0) ng = -ng;
            float3 d = r.direction, P = r.origin + d * hit.distance; float eps = 2e-4f * max(1.0f, 0.02f * hit.distance + length(P) * 0.02f);
            T *= exp(-sigma * hit.distance);
            if (primary && mode > 0) {
                bool snow = in.pad == 1u;
                if (snow && mode == 1) break;
                if (!snow && (mode == 2 || (mode == 1 && in.pad != uint(cam.bg2.z)))) { if (mode == 1 && (cam.bg2.z == 2.0f || cam.bg2.z == 16.0f)) break;   // рука и веки: голова и тело их закрывают
                     r.origin = P + d * eps; continue; }
                A = 1;
                if (snow) { float2 q = (P.xz - cam.bg1.xy) / cam.bg1.zw; float k = length(q) + 0.16f * (fbm(float3(P.x * 1.7f, 3.0f, P.z * 1.7f)) - 0.47f); A = 1 - smoothstep(0.45f, 1.0f, k); }
            }
            if (primary && cam.fog.w > 0) { float k = exp(-hit.distance * cam.fog.w); float3 fd = normalize(float3(d.x, max(d.y, 0.02f), d.z)); L += T * (1 - k) * mix(cam.fog.rgb, sky(fd, cam), 0.6f); T *= k; }
            int type = int(m.b.x); bool front = dot(d, ng) < 0;
            // свечение; c.x — сколько света даёт вокруг, если не столько, сколько видно
            if (m.c.w > 0) { L += T * m.a.rgb * in.tint.rgb * (primary ? m.c.w : (m.c.x > 0 ? m.c.x : min(m.c.w, 5.0f))); if (type == 2) break; }
            if (type == 1) { // жидкость / стекло
                float3 n = front ? ns : -ns; float ior = m.b.z; float eta = front ? 1 / ior : ior;
                if (m.d.z > 0) n = normalize(n + m.d.z * (float3(noise(op * m.d.w), noise(op * m.d.w + 17), noise(op * m.d.w + 41)) - 0.5f));
                float ci = -dot(d, n); if (ci < 1e-3f) { n = front ? ng : -ng; ci = max(-dot(d, n), 1e-3f); }
                float k = 1 - eta * eta * (1 - ci * ci); float F = 1;
                if (k > 0) { float ct = sqrt(k); float n1 = front ? 1.0f : ior, n2 = front ? ior : 1.0f; float rs = (n1 * ci - n2 * ct) / (n1 * ci + n2 * ct), rp = (n1 * ct - n2 * ci) / (n1 * ct + n2 * ci); F = 0.5f * (rs * rs + rp * rp); }
                if (rnd(seed) < F) { r.direction = normalize(reflect(d, n)); r.origin = P + (front ? ng : -ng) * eps; }
                else { r.direction = normalize(refract(d, n, eta)); r.origin = P - (front ? ng : -ng) * eps; sigma = front ? m.c.rgb : float3(0); }
                pdfB = -1; primary = false; continue;
            }
            if (type == 3) { // тонкое стекло
                float3 n = front ? ns : -ns; float ci = clamp(-dot(d, n), 0.0f, 1.0f); float F = 0.045f + 0.955f * pow(1 - ci, 5.0f); F = 2 * F / (1 + F);
                if (rnd(seed) < F) { r.direction = normalize(reflect(d, n)); r.origin = P + (front ? ng : -ng) * eps; pdfB = -1; primary = false; } else { T *= m.a.rgb; r.origin = P - (front ? ng : -ng) * eps; if (primary && mode > 0) A = 0; }
                continue;
            }
            // свет внутри снега: часть лучей входит в одном месте, а выходит рядом — тени мягкие, край светится
            if ((int(m.b.w) == 18 || int(m.b.w) == 20) && rnd(seed) < 0.62f) {
                float3 nn = front ? ns : -ns, t1, b1; basis(nn, t1, b1); float rr = min(-log(1 - rnd(seed) * 0.999f) * 0.020f, 0.085f), aa = rnd(seed) * 2 * M_PI_F;
                ray pr; pr.origin = P + nn * 0.05f + (t1 * cos(aa) + b1 * sin(aa)) * rr; pr.direction = -nn; pr.min_distance = 0; pr.max_distance = 0.14f; auto ph = isect.intersect(pr, scene, 0xFF);
                if (ph.type != intersection_type::none && ph.instance_id == hit.instance_id) {
                    uint3 u = uint3(ib[in.io + ph.primitive_id * 3], ib[in.io + ph.primitive_id * 3 + 1], ib[in.io + ph.primitive_id * 3 + 2]) + in.vo; float2 pb = ph.triangle_barycentric_coord; float pw = 1 - pb.x - pb.y;
                    float3 q0 = vb[u.x].p, q1 = vb[u.y].p, q2 = vb[u.z].p, og2 = cross(q1 - q0, q2 - q0), on2 = float3(vb[u.x].n) * pw + float3(vb[u.y].n) * pb.x + float3(vb[u.z].n) * pb.y;
                    P = pr.origin + pr.direction * ph.distance; ng = normalize(float3(dot(c0, og2), dot(c1, og2), dot(c2, og2))); ns = normalize(float3(dot(c0, on2), dot(c1, on2), dot(c2, on2))); if (dot(ng, ns) < 0) ng = -ng; if (dot(ng, nn) < 0) { ng = -ng; ns = -ns; } front = true;
                }
            }
            Surf sf; sf.base = m.a.rgb * in.tint.rgb; sf.rough = m.a.w; sf.metal = m.b.y; sf.spec = m.d.y; sf.transl = m.d.x; sf.n = front ? ns : -ns;
            texture(int(m.b.w), op, P, uv, m.d.w, m.c, sf);
            if (m.d.z > 0) sf.n = normalize(sf.n + m.d.z * (float3(fbm(op * m.d.w * 6), fbm(op * m.d.w * 6 + 17), fbm(op * m.d.w * 6 + 41)) - 0.47f));
            float3 gn = front ? ng : -ng, v = -d; if (dot(sf.n, v) < 0.02f) sf.n = normalize(sf.n + (0.03f - dot(sf.n, v)) * v);
            float3 F0 = mix(float3(sf.spec), sf.base, sf.metal); float fv = pow(1 - max(dot(sf.n, v), 0.0f), 5.0f); float sw = lum(F0 + (1 - F0) * fv), dw = lum(sf.base) * (1 - sf.metal); float pS = clamp(sw / max(sw + dw, 1e-4f), 0.08f, sf.metal > 0.99f ? 1.0f : 0.92f);
            if (nL > 0) { // свет напрямую
                uint i = min(uint(rnd(seed) * nL), nL - 1); constant Light& l = lights[i]; float a, b;
                if (l.col.w > 0.5f) { float q = sqrt(rnd(seed)), g = rnd(seed) * 2 * M_PI_F; a = q * cos(g); b = q * sin(g); } else { a = rnd(seed) * 2 - 1; b = rnd(seed) * 2 - 1; }
                float3 ld = normalize(l.dir.xyz + l.u.xyz * a * l.u.w + l.v.xyz * b * l.v.w); float lp, so; float bp;
                if (lightHit(l, ld, lp, so)) { float3 f = evalB(sf, v, ld, pS, bp); lp /= nL;
                    if (any(f > 0)) { ray q; q.origin = P + (dot(ld, gn) > 0 ? gn : -gn) * eps; q.direction = ld; q.min_distance = 0; q.max_distance = 1e7f; intersector<triangle_data, instancing> any; any.accept_any_intersection(true); any.assume_geometry_type(geometry_type::triangle);
                        if (any.intersect(q, scene, 0x01).type == intersection_type::none) { float w = lp * lp / (lp * lp + bp * bp); L += min(T * f * l.col.rgb * so * w / lp, float3(cam.fog.w > 0 ? 40.0f : 25.0f)); } } }
            }
            float3 ld; float3 tt, bb; basis(sf.n, tt, bb);
            if (rnd(seed) < pS) { float a = max(sf.rough * sf.rough, 0.0015f); float3 vl = float3(dot(v, tt), dot(v, bb), max(dot(v, sf.n), 1e-4f)); float3 vh = normalize(float3(a * vl.x, a * vl.y, vl.z)); float ph = 2 * M_PI_F * rnd(seed); float z = (1 - rnd(seed)) * (1 + vh.z) - vh.z; float st = sqrt(clamp(1 - z * z, 0.0f, 1.0f)); float3 hh = float3(st * cos(ph), st * sin(ph), z) + vh; hh = normalize(float3(a * hh.x, a * hh.y, max(hh.z, 1e-6f))); float3 h = tt * hh.x + bb * hh.y + sf.n * hh.z; ld = reflect(-v, h); }
            else { float q = sqrt(rnd(seed)), g = 2 * M_PI_F * rnd(seed); float z = sqrt(max(0.0f, 1 - q * q)); if (rnd(seed) < sf.transl) z = -z; ld = normalize(tt * q * cos(g) + bb * q * sin(g) + sf.n * z); }
            float bp; float3 f = evalB(sf, v, ld, pS, bp); if (!(bp > 0)) break; T *= f / bp; pdfB = bp; primary = false;
            r.origin = P + (dot(ld, gn) > 0 ? gn : -gn) * eps; r.direction = ld;
            if (depth > 3) { float q = clamp(max(T.x, max(T.y, T.z)), 0.05f, 0.97f); if (rnd(seed) > q) break; T /= q; }
        }
        if (all(isfinite(L))) { sum += min(L, float3(30.0f)) * A; asum += A; }
    }
    acc[id.y * W + id.x] += float4(sum, asum);
}
