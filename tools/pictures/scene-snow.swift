import Foundation
import simd

/// Горка снежков: десять комьев пирамидкой, пара откатилась, вокруг крошки.
func sceneSnowballs(_ l: Look) -> Scene {
    let s = Scene(); winterLight(s, l, relief: true); let snow = s.mat(snowWhite); var rg = Rng(23)
    let kinds = (0..<6).map { s.mesh(ball(1, Float($0) * 1.37 + 0.6)) }; var n = 0
    func add(_ p: V3, _ r: Float) { let x = T(p) * R(rg.r(0, 360), Y) * R(rg.r(-60, 60), X) * S(r); s.put(kinds[n % 6], snow, x, tint: V3(repeating: rg.r(0.97, 1.0))); n += 1 }
    let r: Float = 0.30, q3 = Float(3).squareRoot(), up = r * 2 * 0.8165
    for j in 0..<3 { for i in 0..<(3 - j) { add(V3((Float(i) * 2 + Float(j)) * r - 2 * r, r * 0.93, 0.36 - Float(j) * r * q3), r * rg.r(0.97, 1.03)) } }
    for j in 0..<2 { for i in 0..<(2 - j) { add(V3((Float(i) * 2 + Float(j)) * r - r, r * 0.93 + up * 0.97, 0.36 - r / q3 - Float(j) * r * q3), r * rg.r(0.96, 1.02)) } }
    add(V3(0.02, r * 0.93 + up * 1.93, 0.36 - 2 * r / q3), r * 0.98)
    add(V3(1.08, 0.19, 0.44), 0.21); add(V3(-1.00, 0.13, 0.60), 0.145)
    for _ in 0..<24 { let a = rg.r(0.12, PI - 0.12), d = rg.r(0.80, 1.12), k = rg.r(0.012, 0.036); add(V3(cos(a) * d, 0.040 + k * 0.4, 0.20 + sin(a) * d * 0.62), k) }
    s.putSnow(surface(240, 200) { u, v in
        let x = mixf(-3, 3, u), z = mixf(-2.4, 2.6, v); let d = sqrt(x * x + pow((z - 0.10) * 1.35, 2))
        return V3(x, 0.02 + 0.085 * (1 - smooth(0.55, 1.15, d)) * (1 + 0.4 * lumpy(x * 5, z * 5)) + 0.030 * lumpy(x * 1.1, z * 1.4) + 0.008 * lumpy(x * 7, z * 6), z) }, snow)
    s.cam.bg1 = V4(0.02, 0.20, 1.42, 1.00)
    let el = rad(17), D: Float = 13, at = V3(0.02, 0.60, 0.1)
    s.camera(at + V3(-0.10, sin(el), cos(el)) * D, at, fov: 10.4); return s
}

/// Один снежок — тот, что летит по клику.
func sceneSnowball(_ l: Look) -> Scene {
    let s = Scene(); winterLight(s, l, relief: true); s.put(ball(1, 2.0, rough: 1.15, seg: 260), s.mat(snowWhite), R(40, Y))
    s.camera(V3(0, 1.6, 13), V3(0, 0, 0), fov: 9.4); return s
}

/// Снеговик, как в кино: рыхлый снег, веки, складка улыбки, толстый шерстяной шарф, перчатки, палочка с огоньком, цилиндр.
/// Пропорции головы, лица и туловища сняты с образца.
func sceneSnowman(_ l: Look) -> Scene {
    let s = Scene(); winterLight(s, l, relief: true); var rg = Rng(41)
    if l.night { s.soft(V3(0.80, 0.05, 0.75), 0.30, 0.30, V3(1.0, 0.70, 0.36) * 1.5, edge: 0.8); s.soft(V3(-0.35, 0.35, 0.95), 0.45, 0.45, V3(1.0, 0.86, 0.70) * 0.55, edge: 0.8) }   // тёплый отсвет палочки и фонаря
    let snow = s.mat(snowReal), plain = s.mat(snowWhite)
    func wool(_ c: V3, _ stripe: V3) -> Int { var m = Mat.matte(c, 0.95, spec: 0.015, tex: 19); m.c = V4(stripe, 0); return s.mat(m) }
    let wineC = V3(0.215, 0.010, 0.018), goldC = V3(0.640, 0.270, 0.022), brownC = V3(0.115, 0.062, 0.036)
    let scarfM = wool(wineC, goldC), gloveM = wool(brownC, brownC)
    let wineF = s.mat(.matte(wineC * 1.5, 0.95, spec: 0.01, transl: 0.3)), goldF = s.mat(.matte(goldC * 1.15, 0.95, spec: 0.01, transl: 0.3)), brownF = s.mat(.matte(brownC * 1.6, 0.95, spec: 0.01, transl: 0.3)), feltF = s.mat(.matte(V3(0.050, 0.051, 0.058), 0.95, spec: 0.01, transl: 0.3))
    let hair  = s.mat(.matte(V3(0.050, 0.032, 0.024), 0.60, spec: 0.03))
    let crease = s.mat(.matte(V3(0.140, 0.112, 0.112), 0.95, spec: 0.0))
    let bark  = s.mat(.matte(V3(0.185, 0.128, 0.070), 0.88, spec: 0.03, tex: 7, scale: 1.5, bump: 0.55))
    let orange = s.mat(.matte(V3(0.720, 0.190, 0.026), 0.46, spec: 0.045, tex: 9, scale: 2.2, bump: 0.16))
    let boot  = s.mat(.matte(V3(0.017, 0.016, 0.017), 0.56, spec: 0.045, tex: 9, scale: 2.4, bump: 0.22))
    let sole  = s.mat(.matte(V3(0.030, 0.026, 0.024), 0.80, spec: 0.03, bump: 0.20))
    let felt  = s.mat(.matte(V3(0.021, 0.021, 0.025), 0.86, spec: 0.03, tex: 9, scale: 5, bump: 0.12))
    let satin = s.mat(.matte(V3(0.360, 0.014, 0.016), 0.42, spec: 0.05, tex: 9, scale: 3, bump: 0.05))
    let leaf  = s.mat(.matte(V3(0.014, 0.095, 0.032), 0.40, spec: 0.05, transl: 0.12))
    let berry = s.mat(.matte(V3(0.460, 0.010, 0.010), 0.20, spec: 0.05))
    let white = s.mat(.matte(V3(0.760, 0.750, 0.745), 0.09, spec: 0.05))
    let iris  = s.mat(.matte(V3(0.115, 0.175, 0.255), 0.08, spec: 0.05, tex: 17))
    let pupil = s.mat(.matte(V3(0.004, 0.004, 0.006), 0.05, spec: 0.06))
    let spark = s.mat(.glow(V3(1, 1, 1), 2.6))
    let wand  = s.mat(.matte(V3(0.070, 0.028, 0.014), 0.42, spec: 0.05, tex: 7, scale: 0.8, bump: 0.12))
    var fire = Mat.glow(V3(1.0, 0.93, 0.74), 12); fire.c.x = l.night ? 60 : 14; let tip = s.mat(fire)
    let crumbs = (0..<5).map { k in s.mesh(ball(1, Float(k) * 1.9 + 3, rough: 5, seg: 10)) }, hairs = (0..<7).map { k in s.mesh(fibre(k)) }

    // ---------- комья: снег с крошкой по поверхности ----------
    let c1 = V3(0, 0.60, 0), c2 = V3(0, 1.470, 0.01), c3 = V3(0.012, 2.225, 0.02); let r1: Float = 0.655, r2: Float = 0.505
    func lump(_ r: Float, _ seed: Float, _ x: simd_float4x4, _ n: Int) { let m = ball(r, seed, rough: 0.62, seg: 420); s.put(m, snow, x); s.scatter(m, x, n, crumbs, snow, seed: Int(seed * 100), size: (0.0022, 0.0072), lay: 0.9, sink: 0.45) }
    lump(r1, 1.3, T(c1) * S(1.0, 0.88, 1.0), 6500); lump(r2, 2.9, T(c2) * S(1.02, 0.92, 1.0), 4200)

    // ---------- голова одной поверхностью: щёки, ямочки, складка улыбки ----------
    let hx: Float = 0.368, hy: Float = 0.352, hz: Float = 0.345, fx: Float = -0.066, k0: Float = 0.905
    func smile(_ q: Float) -> V2 { V2(0.010 + q * 0.154, -0.170 + 0.056 * q * q + 0.010 * pow(abs(q), 6)) }
    func shape(_ x: Float, _ y: Float) -> Float {
        var h: Float = 0; let u = x - fx
        for sg in [Float(-1), 1] { let a = (u - 0.010 - sg * 0.190) / 0.058, b = (y + 0.066) / 0.048; h += 0.038 * exp(-(a * a + b * b)); let e = (u - 0.010 - sg * 0.163 - sg * 0.10 * (y + 0.104)) / 0.0105, g = (y + 0.098) / 0.026; h -= 0.022 * exp(-(e * e + g * g)) }
        let q = min(max((u - 0.010) / 0.154, -1), 1), m = smile(q), dx = u - m.x, dy = y - m.y, fade = 1 - 0.55 * pow(abs(q), 4)
        h -= 0.022 * fade * exp(-(dx * dx + dy * dy) / 0.000085); if dy > 0 { h += 0.006 * exp(-(dy - 0.016) * (dy - 0.016) / 0.00022 - dx * dx / 0.0002) } else { h += 0.009 * exp(-(dy + 0.020) * (dy + 0.020) / 0.00034 - dx * dx / 0.0002) * (1 - q * q * 0.7) }
        for sg in [Float(-1), 1] { let a = (u - sg * 0.119) / 0.080, b = (y - 0.071) / 0.074; h -= 0.012 * exp(-pow(a * a + b * b, 1.4)) }   // глазницы
        return h }
    let o4 = V3(13.6, 7.5, 23.3)
    func boxy(_ v: Float) -> Float { (v < 0 ? -1 : 1) * pow(abs(v), 0.90) }
    let head = surface(960, 620, wrapU: true) { u, v in
        let a = u * 2 * PI, b = v * PI; let d = V3(sin(b) * cos(a), -cos(b), sin(b) * sin(a)), ring = pow(sin(b), 0.86)
        let k = 1 + 0.020 * (noise3(d * 1.6 + o4) - 0.5) + 0.012 * (noise3(d * 5 + o4) - 0.5) + 0.009 * (noise3(d * 14 + o4) - 0.5) + 0.005 * (noise3(d * 34 + o4) - 0.5)
        var p = V3(ring * cos(a) * hx, boxy(-cos(b)) * hy, ring * sin(a) * hz) * k; if sin(a) > 0 { p.z += shape(p.x, p.y) }; return p }
    s.put(head, snow, T(c3))
    func onFace(_ x: Float, _ y: Float, _ h: Float) -> V3 { // точка на лице: ищем по широте и долготе
        let px = x + fx, sy = min(max(abs(y / hy), 0), 1), cb = (y < 0 ? 1 : -1) * pow(sy, 1 / 0.90), ring = pow(max(0.0001, 1 - cb * cb), 0.43), ca = min(max(px / (ring * hx), -0.999), 0.999); return c3 + V3(px, y, ring * sqrt(1 - ca * ca) * hz + shape(px, y) + h) }
    s.scatter(head, T(c3), 1100, crumbs, snow, seed: 77, size: (0.0018, 0.0046), lay: 0.9, sink: 0.5) { p in
        let q = p - c3, u = q.x - fx; if q.z < 0 { return true }; if abs(q.y - 0.071) < 0.10 && abs(abs(u) - 0.119) < 0.10 { return false }; return !(q.y < -0.09 && q.y > -0.21 && abs(u) < 0.22) }

    // ---------- глаза: шар под веками ----------
    let er: Float = 0.068; let look = simd_normalize(V3(-0.02, 0.15, 1))
    let bx = simd_normalize(simd_cross(V3(0, 1, 0), look)), by = simd_cross(look, bx); let lit: Float = l.night ? 1 : -1; var eyes: [V3] = []
    for sg in [Float(-1), 1] {
        let c = onFace(sg * 0.119, 0.071, -0.036); eyes.append(c)
        s.put(sphere(er, 120), white, T(c))
        func on(_ e: Float, _ f: Float, _ k: Float) -> V3 { let ce = cos(rad(e)); return c + (bx * ce * sin(rad(f)) + by * sin(rad(e)) + look * ce * cos(rad(f))) * (er * k) }   // высота, сторона
        func edge(_ f: Float, _ top: Bool) -> Float { let w = pow(max(0, cos(rad(f * 90 / 62))), 0.46); return top ? 50 * w : -51 * w }
        for top in [true, false] {
            s.put(surface(90, 34) { u, v in let f = mixf(-100, 100, u), e = mixf(abs(f) < 62 ? edge(f, top) : 0, top ? 112 : -112, pow(v, 1.3)); return on(e, f, 1.075 + 0.055 * smooth(0, 0.35, v)) }, snow)                       // веко
            s.put(tube((0...60).map { k in let f = mixf(-61.5, 61.5, Float(k) / 60); return on(edge(f, top) + (top ? 2.5 : -2.5), f, 1.085) }, 14) { t in 0.0060 * pow(sin(PI * min(max(t, 0.02), 0.98)), 0.25) }, snow)          // толщина края
            s.put(tube((0...60).map { k in let f = mixf(-60, 60, Float(k) / 60); return on(edge(f, top) + (top ? -2.6 : 2.4), f, 1.045) }, 8) { t in (top ? 0.0028 : 0.0017) * pow(sin(PI * min(max(t, 0.03), 0.97)), 0.5) }, top ? hair : crease) }   // тень под веком
        func at(_ a: Float, _ t: Float, _ k: Float) -> V3 { c + (look * cos(rad(a)) + (bx * cos(t) + by * sin(t)) * sin(rad(a))) * (er * k) }
        if l.layer == "iris" || l.layer == "all" || l.layer == "face" { s.part(8) {   // только в своём слое: иначе бросает тень на белок под собой
            s.put(surface(140, 16) { u, v in at(mixf(15.5, 35.5, v), u * 2 * PI, 1.008 - 0.003 * v) }, iris)
            s.put(surface(70, 10) { u, v in at(16 * v, u * 2 * PI, 1.010) }, pupil)
            s.put(sphere(0.0072, 24), spark, T(at(19, rad(lit > 0 ? 60 : 120), 1.02)) * S(1, 0.9, 0.3)) } }
        if l.layer == "lids" { s.part(16) {
            s.put(surface(90, 60) { u, v in on(mixf(-58, 80, v), mixf(-82, 82, u), 1.105) }, snow)
            s.put(tube((0...40).map { k in let q = Float(k) / 20 - 1; return on(-20 - 16 * (1 - q * q), q * 58, 1.112) }, 8) { t in 0.0040 * pow(sin(PI * min(max(t, 0.04), 0.96)), 0.5) }, hair) } }
        // бровь из волосков
        func brow(_ q: Float, _ w: Float) -> V3 { onFace(sg * 0.122 - sg * q * 0.047, 0.178 + (sg < 0 ? 0.006 : 0) + 0.011 * q - 0.012 * q * q + w, 0.0022) }   // q: −1 у виска, 1 у переносицы
        s.put(tube((0...24).map { k in brow(Float(k) / 12 - 1, 0) }, 10) { t in 0.0050 * pow(sin(PI * min(max(t * 0.9 + 0.08, 0.03), 0.97)), 0.7) }, hair)
        for _ in 0..<70 { let q = rg.r(-1.02, 0.95), w = 0.0052 * sqrt(max(0, 1 - q * q * 0.8)) * rg.r(-1, 1); let a = brow(q + 0.10, w), b = brow(q - 0.12, w * 1.15); s.put(tube([a, mix(a, b, 0.5) + V3(0, 0.0004, 0.0022), b + V3(0, 0, 0.001)], 5) { t in 0.0011 * (1 - 0.6 * t) }, hair) }
    }
    // темнота в глубине складки рта
    s.put(tube((0...80).map { k in let q = Float(k) / 40 - 1, m = smile(q); return onFace(m.x, m.y + 0.0012, 0.0030) }, 10) { t in 0.0036 * pow(sin(PI * min(max(t, 0.02), 0.98)), 0.6) }, crease)

    // ---------- нос ----------
    let nd = simd_normalize(V3(-0.20, 0.02, 1)), n0 = onFace(0.006, -0.022, -0.050)
    s.put(tube(spline([n0, n0 + nd * 0.070, n0 + nd * 0.135 + V3(0, 0.002, 0), n0 + nd * 0.205 + V3(0, 0.006, 0)], 24), 90) { t in 0.0660 * pow(max(0.0003, 1 - pow(t, 1.75)), 0.72) * (1 + 0.010 * sin(t * 31) + 0.008 * sin(t * 53 + 1)) }, orange)

    // ---------- шарф: толстый ворот в два сгиба и широкие концы из-под него ----------
    let yN: Float = 1.850
    let collar = surface(150, 420) { u, v in
        let a = v * 2 * PI + rad(200), H: Float = 0.300, fr = sin(a), out = u < 0.72, t = out ? u / 0.72 : (1 - u) / 0.28
        let fold = pow(abs(sin(PI * t * 2)), 0.42) * (t < 0.5 ? 1.0 : 1.10), slant = 0.030 * cos(a + 0.6)
        let wr = 0.020 * (noise3(V3(cos(a) * 2.4, t * 1.6 + 3, sin(a) * 2.4)) - 0.5) + 0.010 * (noise3(V3(cos(a) * 6, t * 4, sin(a) * 6)) - 0.5)
        let r = out ? 0.296 + 0.050 * fold + 0.122 * t + wr : 0.262 + 0.10 * t; let y = yN + 0.135 - t * H - 0.030 * fr + slant * (t - 0.4) + 0.016 * (noise3(V3(cos(a) * 2, 9, sin(a) * 2)) - 0.5)
        return V3(cos(a) * r * 1.04, y, 0.015 + sin(a) * r) }
    var cm = collar; for k in 0..<cm.uv.count { cm.uv[k] = V2(cm.uv[k].y * 2.46 + 0.02, cm.uv[k].x * 0.44) }
    s.put(cm, scarfM); s.scatter(cm, matrix_identity_float4x4, 6500, hairs, wineF, seed: 5, size: (0.006, 0.016), lay: 0.80)
    func dir(_ yaw: Float, _ pitch: Float) -> V3 { V3(sin(rad(yaw)) * cos(rad(pitch)), sin(rad(pitch)), cos(rad(yaw)) * cos(rad(pitch))) }
    func onBody(_ yaw: Float, _ pitch: Float, _ h: Float) -> V3 { let d = dir(yaw, pitch); return c2 + V3(d.x * 1.02, d.y * 0.92, d.z) * (r2 + h) }
    func tail(_ p: [V3], _ w0: Float, _ w1: Float, _ seed: Float, _ off: Float) {
        let path = spline(p, 26), n = path.count; var len: [Float] = [0]; for k in 1..<n { len.append(len[k - 1] + simd_length(path[k] - path[k - 1])) }
        func frame(_ v: Float) -> (V3, V3, V3) { let c = pick(path, v), t = simd_normalize(pick(path, min(v + 0.01, 1)) - pick(path, max(v - 0.01, 0))); let far = c.y > 1.05 ? c2 : c1; var o = simd_normalize(V3((c.x - far.x) * 0.55, (c.y - far.y) * 0.3, c.z - far.z)); o = simd_normalize(o - t * simd_dot(o, t)); return (c, simd_cross(t, o), o) }
        var m = surface(120, 260, wrapU: true, flip: true) { u, v in
            let (c, sd, o) = frame(v), a = u * 2 * PI, X = cos(a), Z = sin(a); let x = (X < 0 ? -1 : 1) * pow(abs(X), 0.5), z = (Z < 0 ? -1 : 1) * pow(abs(Z), 0.6); let w = mixf(w0, w1, smooth(0, 0.42, v)), g = 1 - smooth(0.02, 0.50, v)
            let fold = 0.024 * g * cos(x * 7.4 + seed) + 0.016 * (noise3(V3(x * 1.6 + seed, v * 5, 1)) - 0.5) * (0.4 + v), sway = 0.016 * (noise3(V3(seed, v * 3, 7)) - 0.5)
            return c + sd * (x * w / 2 + sway) + o * (z * 0.026 + fold + 0.010) }
        for k in 0..<m.uv.count { let v = m.uv[k].y, a = m.uv[k].x * 2 * PI; m.uv[k] = V2(len[min(Int(v * Float(n - 1)), n - 1)] + off, (cos(a) < 0 ? -1 : 1) * pow(abs(cos(a)), 0.5) * mixf(w0, w1, smooth(0, 0.42, v)) / 2 + 1) }
        s.put(m, scarfM); s.scatter(m, matrix_identity_float4x4, 3600, hairs, wineF, seed: Int(seed * 9) + 20, size: (0.006, 0.016), lay: 0.80)
        let (e, sd, o) = frame(1), t = simd_normalize(pick(path, 1) - pick(path, 0.97))
        for k in 0..<17 { let q = Float(k) / 16 - 0.5; for z in 0..<2 { let j = V3(rg.r(-0.013, 0.013), 0, rg.r(-0.006, 0.010)), L = rg.r(0.095, 0.125), b = e + sd * (q * w1 * 0.96) + o * (0.010 + Float(z) * 0.014 - 0.007)   // бахрома
            s.put(tube(spline([b - t * 0.015, b + t * L * 0.4 + j * 0.5, b + t * L + j], 7), 7) { f in 0.0066 * (1 - 0.35 * f) * (1 + 0.14 * sin(f * 44)) }, (k + z) % 4 == 1 ? goldF : wineF) } } }
    tail([V3(-0.130, 1.735, 0.330), onBody(-18, 21, 0.026), onBody(-20, 9, 0.034), onBody(-22, -8, 0.034), onBody(-24, -24, 0.050), V3(-0.225, 1.090, 0.520), V3(-0.236, 0.930, 0.588)], 0.150, 0.225, 1.3, 0.30)
    tail([V3(0.065, 1.735, 0.345), onBody(8, 21, 0.030), onBody(9, 9, 0.038), onBody(11, -8, 0.038), onBody(13, -24, 0.054), V3(0.135, 1.070, 0.545), V3(0.142, 0.885, 0.618)], 0.165, 0.245, 4.1, 0.28)

    // ---------- ботинки ----------
    for x in [Float(-0.265), 0.265] { let b = T(x, 0, 0.42) * R(x > 0 ? 10 : -10, Y)
        s.put(surface(110, 60, wrapU: true, flip: true) { u, v in let a = u * 2 * PI, c = cos(a), q = sin(a), y = v * 0.165, e = pow(max(0, 1 - pow(v, 2.6)), 0.5), toe: Float = q > 0 ? 1 : 0.9; let w = 0.150 * e + 0.004, L = 0.225 * e * toe + 0.004; return V3(c * w * (1 - 0.10 * max(q, 0)), y * (1 - 0.18 * max(q, 0) * v) + 0.035, q * L) * (1 + 0.020 * (noise3(V3(c * 2 + x, v * 3, q * 2)) - 0.5)) }, boot, b)
        s.put(lathe([V2(0, 0), V2(0.152, 0), V2(0.163, 0.010), V2(0.164, 0.036), V2(0.152, 0.046), V2(0, 0.046)], 90, ez: 1.44, crease: 0.3), sole, b)
        s.put(tube((0...60).map { k in let a = Float(k) / 60 * 2 * PI; return V3(cos(a) * 0.153, 0.050, sin(a) * 0.153 * (sin(a) > 0 ? 1.50 : 1.36)) }, 8, { _ in 0.0065 }, cap: false), sole, b) }

    // ---------- ветки-руки ----------
    func branch(_ p: [V3], _ a: Float, _ b: Float, _ seed: Float) { let path = spline(p, 22), n = path.count; s.put(surface(26, n - 1, wrapU: true, flip: true) { u, v in
        let c = pick(path, v), t = simd_normalize(pick(path, min(v + 0.02, 1)) - pick(path, max(v - 0.02, 0))), x = simd_normalize(simd_cross(t, V3(0.1, 0.2, 1))), y = simd_cross(t, x), q = u * 2 * PI; let k = mixf(a, b, v) * (1 + 0.34 * (noise3(V3(cos(q) * 1.3 + seed, v * 13, sin(q) * 1.3)) - 0.5) + 0.22 * exp(-pow((v - 0.42) / 0.035, 2)) + 0.18 * exp(-pow((v - 0.74) / 0.03, 2))); return c + (x * cos(q) + y * sin(q)) * k }, bark) }
    branch([V3(0.42, 1.560, 0.12), V3(0.60, 1.475, 0.22), V3(0.77, 1.355, 0.30), V3(0.895, 1.315, 0.345)], 0.036, 0.026, 2)
    branch([V3(0.62, 1.460, 0.235), V3(0.69, 1.525, 0.25), V3(0.715, 1.600, 0.24)], 0.014, 0.005, 5)

    // ---------- перчатки ----------
    func knit(_ m: Mesh, _ k: Float) -> Mesh { var q = m; for i in 0..<q.uv.count { q.uv[i] = V2(q.uv[i].y * k, q.uv[i].x * k * 1.6) }; return q }
    func gloveBit(_ m: Mesh, _ x: simd_float4x4, _ k: Float, _ n: Int) { let g = knit(m, k); s.put(g, gloveM, x); s.scatter(g, x, n, hairs, brownF, seed: n + Int(k * 100), size: (0.006, 0.015), lay: 0.78) }
    let hand = V3(0.940, 1.310, 0.360), w0 = V3(0.905, 1.140, 0.410), w1 = V3(1.090, 1.815, 0.405), wd = simd_normalize(w1 - w0)
    s.put(tube((0...70).map { k in w0 + (w1 - w0) * (Float(k) / 70) }, 20) { t in t < 0.34 ? 0.0225 + 0.0035 * sin(t * 74) : mixf(0.0180, 0.0085, (t - 0.34) / 0.66) }, wand)
    gloveBit(ball(1, 7.7, rough: 0.9, seg: 120), T(hand) * R(-16, Z) * S(0.088, 0.094, 0.078), 0.42, 700)
    for k in 0..<4 { let y = 0.056 - Float(k) * 0.036; gloveBit(ball(1, 8 + Float(k), rough: 0.8, seg: 60), T(hand + wd * y + V3(0.022, -0.006, 0.066)) * R(-16 + Float(k) * 3, Z) * S(0.050, 0.0215, 0.026), 0.20, 160) }
    gloveBit(ball(1, 12.4, rough: 0.8, seg: 60), T(hand + V3(-0.034, 0.066, 0.056)) * R(-52, Z) * S(0.055, 0.027, 0.028), 0.22, 180)
    gloveBit(tube((0...44).map { k in let a = Float(k) / 44 * 2 * PI; return hand + V3(-0.082, 0.020, -0.020) + (V3(0.24, 0.97, 0) * cos(a) + V3(0, 0, 1) * sin(a)) * 0.046 }, 18, { _ in 0.027 }, cap: false), matrix_identity_float4x4, 0.32, 420)
    s.put(sphere(0.0205, 40), tip, T(w1 + wd * 0.012), shadow: false)

    // ---------- левая рука: отдельный слой, машет ----------
    s.part(2) {
        branch([V3(-0.40, 1.570, 0.10), V3(-0.60, 1.600, 0.14), V3(-0.78, 1.725, 0.17), V3(-0.875, 1.930, 0.19), V3(-0.900, 2.050, 0.195)], 0.037, 0.026, 8)
        branch([V3(-0.66, 1.625, 0.150), V3(-0.76, 1.600, 0.18), V3(-0.86, 1.640, 0.19)], 0.014, 0.005, 11)
        let m = T(-0.893, 2.005, 0.195) * R(12, Z)
        gloveBit(ball(1, 7.7, rough: 0.9, seg: 130), m * T(0, 0.138, 0) * S(0.106, 0.146, 0.074), 0.55, 1000)
        gloveBit(ball(1, 8.1, rough: 0.9, seg: 90), m * T(0.110, 0.078, 0.010) * R(-42, Z) * S(0.042, 0.084, 0.046), 0.30, 300)
        gloveBit(tube((0...44).map { k in let a = Float(k) / 44 * 2 * PI; return V3(cos(a) * 0.052, 0.006, sin(a) * 0.040) }, 20, { _ in 0.031 }, cap: false), m, 0.36, 480)
    }

    // ---------- цилиндр: отдельный слой, подпрыгивает ----------
    s.part(4) {
        let h = T(0.000, 2.480 + (l.layer == "object" ? 0.20 : 0), -0.006)   // для самого тела цилиндр приподнят: иначе макушка под ним чёрная, и это видно, когда он подпрыгивает
            * R(7, Z) * R(-8, X) * S(1.04, 0.90, 1.04)
        func worn(_ m: Mesh, _ k: Float) -> Mesh { var q = m; for i in 0..<q.p.count { let p = q.p[i]; q.p[i] = p + q.n[i] * k * (noise3(p * 7 + 3) - 0.5) + V3(0, 0.016 * (noise3(V3(p.x * 3, 1, p.z * 3)) - 0.5), 0) }; return q }   // мятый, ношеный
        let brim = worn(lathe([V2(0, 0.016), V2(0.24, 0.012), V2(0.330, 0.020), V2(0.352, 0.034), V2(0.352, 0.044), V2(0.330, 0.050), V2(0.250, 0.044), V2(0.232, 0.052)], 160, crease: 0.2), 0.008), crown = worn(lathe([V2(0.230, 0.040), V2(0.226, 0.10), V2(0.227, 0.18), V2(0.229, 0.26), V2(0.234, 0.34), V2(0.241, 0.41), V2(0.250, 0.478), V2(0.248, 0.498), V2(0.235, 0.508), V2(0, 0.500)], 160, crease: 0.3), 0.016)
        s.put(brim, felt, h); s.put(crown, felt, h); s.scatter(brim, h, 2200, hairs, feltF, seed: 61, size: (0.004, 0.010), lay: 0.7); s.scatter(crown, h, 3000, hairs, feltF, seed: 62, size: (0.004, 0.010), lay: 0.7)
        s.put(worn(lathe([V2(0.231, 0.052), V2(0.2405, 0.056), V2(0.2400, 0.10), V2(0.2395, 0.150), V2(0.230, 0.155)], 160, crease: 0.2), 0.008), satin, h)
        let hb = h * R(28, Y) * T(0, 0.110, 0.242)
        for (a, k) in [(Float(38), Float(1)), (150, 0.94), (-95, 0.86)] { // листья остролиста с зубчиками
            s.put(surface(24, 30) { u, v in let w = 0.046 * pow(sin(PI * min(v * 0.97 + 0.015, 1)), 0.7) * (1 + 0.30 * abs(sin(v * PI * 3.5))), q = u * 2 - 1; return V3(q * w, v * 0.155, 0.012 + 0.016 * (1 - q * q) * 0.6 + 0.024 * sin(v * PI) + 0.010 * abs(q) * sin(v * 22)) }, leaf, hb * R(a - 90, Z) * S(k)) }
        for (x, y) in [(Float(0), Float(0.012)), (0.036, -0.010), (-0.006, -0.028)] { s.put(sphere(0.0225, 40), berry, hb * T(x, y, 0.040)); s.put(sphere(0.0040, 10), hair, hb * T(x + 0.004, y + 0.004, 0.0615)) }
        let cap = surface(260, 70, wrapU: true, flip: true) { u, v in // рыхлая шапка снега на тулье
            let a = u * 2 * PI, e = 1 + 0.05 * sin(a * 3 + 1) + 0.03 * sin(a * 7), k = min(v / 0.72, 1), r = v < 0.72 ? 0.274 * e * sin(k * PI / 2) : 0.274 * e - 0.020 * pow((v - 0.72) / 0.28, 2)
            let top = 0.500 + 0.092 * pow(max(0, 1 - pow(k, 2.6)), 0.6) * (1 + 0.16 * sin(a * 2 + v * 3)); let fall = v > 0.72 ? (v - 0.72) / 0.28 * (0.036 + 0.026 * sin(a * 4 + 0.6) + 0.016 * sin(a * 9)) : 0
            let p = V3(cos(a) * r, top - fall, sin(a) * r); return p + simd_normalize(V3(p.x, 0.12, p.z)) * 0.026 * (noise3(p * 13) - 0.5) }
        s.put(cap, snow, h); s.scatter(cap, h, 1500, crumbs, snow, seed: 71, size: (0.003, 0.011), lay: 0.9, sink: 0.3)
        let drift = surface(140, 40) { u, v in let a = rad(mixf(-32, 62, u)), e = sin(PI * u), q = v * 2 - 1, r = 0.296 + q * 0.054 * pow(e, 0.4); return V3(cos(a) * r, 0.046 + 0.040 * pow(max(0, 1 - q * q), 0.5) * pow(e, 0.5) * (1 + 0.5 * (noise3(V3(a * 9, v * 4, 2)) - 0.3)), sin(a) * r) }
        s.put(drift, snow, h); s.scatter(drift, h, 420, crumbs, snow, seed: 72, size: (0.003, 0.010), lay: 0.9, sink: 0.3)
    }

    // ---------- снег у основания; перед ботинками притоптан ----------
    s.putSnow(surface(420, 340) { u, v in
        let x = mixf(-3, 3, u), z = mixf(-2.4, 2.6, v), d = sqrt(x * x + z * z * 1.1), open = 1 - 0.9 * smooth(0.12, 0.40, z) * (1 - smooth(0.44, 0.66, abs(x)))
        return V3(x, 0.012 + 0.110 * open * exp(-pow((d - 0.56) / 0.20, 2)) * (1 + 0.45 * lumpy(x * 4, z * 4)) + 0.026 * lumpy(x * 1.2, z * 1.4) * (1 - 0.8 * smooth(0.12, 0.4, z) * (1 - smooth(0.5, 0.8, abs(x)))) + 0.010 * (noise3(V3(x * 9, 1, z * 9)) - 0.5) + 0.006 * (noise3(V3(x * 24, 3, z * 24)) - 0.5), z) }, plain)
    s.cam.bg1 = V4(0.05, 0.16, 1.50, 0.86)
    let el = rad(9), D: Float = 17, at = V3(0.06, 1.545, 0.05), fov: Float = 11.7
    s.camera(at + V3(0, sin(el), cos(el)) * D, at, fov: fov)
    if l.layer == "face" { s.camera(at + V3(0, sin(el), cos(el)) * D, c3 + V3(0, -0.13, 0.2), fov: 3.6); s.cam.bg2.y = 3 }   // крупный план для сравнения с образцом
    if l.layer == "object", !l.night { // точки для страницы в единицах картинки 152.8 × 150
        func page(_ p: V3) -> String { let q = p - V3(s.cam.o.x, s.cam.o.y, s.cam.o.z), z = simd_dot(q, V3(s.cam.z.x, s.cam.z.y, s.cam.z.z)), k = 75 / (z * tan(rad(fov / 2))); let u = simd_dot(q, V3(s.cam.x.x, s.cam.x.y, s.cam.x.z)) * k + 76.4, v = 75 - simd_dot(q, V3(s.cam.y.x, s.cam.y.y, s.cam.y.z)) * k; return String(format: "%.1f %.1f", u, v) }
        let kk = 75 / (D * tan(rad(fov / 2))); print("точки: глаза", eyes.map(page), "радиус", String(format: "%.2f", er * kk), "огонёк", page(w1), "плечо", page(V3(-0.46, 1.575, 0.1)), "цилиндр", page(V3(0, 2.51, 0)), "низ", page(V3(0, 0, 0.1)), "голова", page(c3), "грудь", page(c2), "живот", page(c1), "единица", String(format: "%.1f", kk)) }
    return s
}
func mix(_ a: V3, _ b: V3, _ t: Float) -> V3 { a + (b - a) * t }
