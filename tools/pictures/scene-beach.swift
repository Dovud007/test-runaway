import simd

/// Летний берег окна входа. front — песок с ракушками перед персонажами (кадр как у сугробов), hills — море до горизонта.
func summerLight(_ s: Scene, _ l: Look, back: Float) {
    if l.night {
        s.soft(V3(0.80, 0.56, back), 0.24, 0.24, V3(0.74, 0.84, 1.0) * 19, disc: true)
        s.soft(V3(-0.70, 0.50, 0.60), 0.80, 0.60, V3(0.52, 0.46, 0.90) * 0.70, edge: 0.8)
        s.cam.e0 = V4(0.14, 0.22, 0.56, 0); s.cam.e1 = V4(0.30, 0.34, 0.72, 0.8); s.cam.e2 = V4(0.20, 0.22, 0.32, 0.5); s.exposure = 1.20; s.saturation = 0.96
    } else {
        s.soft(V3(-0.80, 0.60, back), 0.20, 0.20, V3(1.0, 0.92, 0.74) * 40, disc: true)
        s.soft(V3(0.60, 0.55, 0.80), 0.80, 0.60, V3(1.0, 0.97, 0.92) * 0.8, edge: 0.8)
        s.cam.e0 = V4(0.42, 0.62, 1.0, 0); s.cam.e1 = V4(0.74, 0.88, 1.0, 0.7); s.cam.e2 = V4(0.60, 0.50, 0.36, 0.5); s.exposure = 1.08; s.saturation = 1.24
    }
    s.bloom = 0; s.contrast = 1.02; s.depth = 10; s.cam.bg2 = V4(1, 3, 0, 0)
}

/// Находки на песке. Начало координат — на песке, вещь лежит в плоскости XZ.
struct Shells {
    let s: Scene; let coral: Int, sunny: Int, blush: Int, cream: Int, sandy: Int, stone: Int; let star: Int, fan: Int, spire: Int, pebble: Int
    init(_ s: Scene) { self.s = s
        coral = s.mat(.matte(V3(0.88, 0.25, 0.12), 0.70, spec: 0.03, tex: 26)); sunny = s.mat(.matte(V3(0.95, 0.50, 0.10), 0.70, spec: 0.03, tex: 26))
        blush = s.mat(.matte(V3(0.95, 0.66, 0.58), 0.42, spec: 0.04, tex: 25, transl: 0.10)); cream = s.mat(.matte(V3(0.95, 0.86, 0.74), 0.42, spec: 0.04, tex: 25, transl: 0.10)); sandy = s.mat(.matte(V3(0.86, 0.62, 0.40), 0.40, spec: 0.04, tex: 25)); stone = s.mat(.matte(V3(0.62, 0.60, 0.58), 0.55, spec: 0.03, tex: 9, scale: 2))
        // звезда радиуса 1: пять пухлых лучей
        star = s.mesh(surface(150, 26, wrapU: true, flip: true) { u, v in let a = u * 2 * PI, k = pow(abs(cos(a * 2.5)), 2.6), r = 0.30 + 0.70 * k, q = v * r, h = 0.26 * sqrt(max(0, 1 - v * v)) * (0.55 + 0.45 * (1 - v)); return V3(q * sin(a), h - 0.02, q * cos(a)) })
        // гребешок: веер с рёбрами, выпуклый
        fan = s.mesh(surface(132, 30) { u, v in let a = (u - 0.5) * 2, t = a * rad(66), rib = 0.5 + 0.5 * cos(a * 11 * PI), r = v * (0.92 + 0.05 * rib + 0.03 * cos(a * PI / 2)), h = 0.36 * sin(PI * min(1, 0.06 + v * 0.94)) * (1 - 0.55 * a * a) + 0.050 * rib * smooth(0.05, 0.5, v); return V3(r * sin(t), h, 0.45 - r * cos(t) * 1.0) })
        // витая ракушка вдоль x
        var line: [V3] = []; for k in 0...150 { let t = Float(k) / 150, a = t * 2 * PI * 5.2, w = pow(1 - t, 1.15); line.append(V3(-0.55 + 1.35 * t, 0.26 * w + 0.17 * w * sin(a), 0.17 * w * cos(a))) }
        spire = s.mesh(tube(line, 16) { t in 0.235 * pow(1 - t, 1.1) + 0.006 }); pebble = s.mesh(ball(1, 4.2, rough: 1.4, seg: 60)) }
    func put(_ m: Int, _ mat: Int, _ x: simd_float4x4, _ k: Float) { s.put(m, mat, x * S(k)) }
}

func sceneBeach(_ l: Look) -> Scene {
    let s = Scene(); var g = Rng(31)
    if l.layer == "hills" {   // море: камера смотрит прямо, горизонт на строке 446; солнце и луна — там же, где на странице
        summerLight(s, l, back: -0.46); s.lights = []
        if l.night { s.soft(V3(0.17, 0.28, -1), 0.034, 0.034, V3(0.88, 0.93, 1.0) * 62, disc: true); s.soft(V3(0, 0.8, -0.5), 0.6, 0.5, V3(0.30, 0.36, 0.80) * 0.8, edge: 0.8); s.cam.e0 = V4(0.05, 0.10, 0.30, 0); s.cam.e1 = V4(0.30, 0.30, 0.58, 0.5); s.exposure = 1.25 }
        else { s.soft(V3(-0.16, 0.28, -1), 0.034, 0.034, V3(1.0, 0.93, 0.74) * 84, disc: true); s.soft(V3(0, 0.9, 0.3), 0.8, 0.7, V3(0.9, 0.97, 1.0) * 1.6, edge: 0.8); s.cam.e0 = V4(0.20, 0.50, 0.95, 0); s.cam.e1 = V4(0.66, 0.88, 1.05, 0.5); s.exposure = 1.15 }
        var m = Mat.matte(l.night ? V3(0.012, 0.050, 0.120) : V3(0.006, 0.150, 0.300), 0.16, spec: 0.03, tex: 24, bump: 0.10); m.d.w = 1.2; m.c = V4(l.night ? V3(0.030, 0.130, 0.190) : V3(0.060, 0.520, 0.560), 0); let sea = s.mat(m)
        let near: Float = 9, far: Float = 700
        s.put(surface(1100, 1100) { u, v in
            let d = near * pow(far / near, v), x = (u - 0.5) * 0.80 * d, z = -d, calm = 1 / (1 + d * 0.010)
            var y: Float = 0; for (k, len, amp, dir) in [(0, 2.9, 0.050, 0.10), (1, 1.7, 0.034, -0.35), (2, 0.95, 0.020, 0.45), (3, 0.52, 0.011, -0.15), (4, 0.30, 0.006, 0.6)] as [(Int, Float, Float, Float)] where d * 0.006 < len {
                let ph = (z * cos(dir) + x * sin(dir)) * 2 * PI / len + 3 * noise3(V3(x * 0.28 + 90 + Float(k) * 7, 3, z * 0.20 + 900)); let w = 0.5 + 0.5 * sin(ph); y += amp * (2 * pow(w, 1.6) - 1) * (0.5 + noise3(V3(x * 0.35 + 90, Float(k) * 3, z * 0.25 + 900))) }
            return V3(x, y * calm, z) }, sea)
        s.cam.fog = l.night ? V4(0.36, 0.36, 0.62, 0.0022) : V4(0.42, 0.95, 1.50, 0.0050)
        s.camera(V3(0, 0.92, 0), V3(0, 0.92, -8), fov: 2 * atan(0.76 / 8) * 180 / PI, shift: V2(0, 40.0 / 76)); return s
    }
    summerLight(s, l, back: -0.40)
    let sand = s.mat(.matte(V3(0.93, 0.62, 0.32), 0.92, spec: 0.015, tex: 23))
    func heap(_ x: Float, _ page: Float, _ w: Float) -> Float { let q = (x * 100 + 205 - page) / w; return exp(-q * q) }
    func bank(_ z: Float, _ zc: Float, _ row: Float, _ drop: Float) -> Float { let t = z - zc, top = lift(row, zc); return top - (t < 0 ? 0.55 * t * t : drop * (1 - exp(-pow(t / 0.50, 1.7))) + 0.05 * t) }
    func ground(_ x: Float, _ z: Float) -> Float {
        let a = bank(z, 0.02 * sin(x * 1.25 + 2), 503 - 5 * heap(x, 22, 36) - 4 * heap(x, 279, 20) - 5 * heap(x, 398, 42) - 4 * heap(x, -60, 60) - 2 * n2(x * 2.4, 0, 7), 0.24)
        let b = bank(z, 1.20 + 0.16 * sin(x * 1.15 + 5.3), 545 - 13 * sin(x * 1.0 - 2.0) - 4 * sin(x * 2.1 + 0.7), 0.27)
        let c = bank(z, 2.25 + 0.14 * sin(x * 1.25 + 7.4), 595 + 16 * sin(x * 1.1 - 1.4) - 4 * sin(x * 2.4 + 2.0), 0.25)
        // рябь от ветра: не везде, волнистая
        let far = smooth(0.10, 0.45, z), wob = z + 0.10 * sin(x * 1.9 + 0.8) + 0.05 * sin(x * 4.3) + 0.10 * n2(x * 1.4, z * 1.4, 3), rip = pow(0.5 + 0.5 * sin(wob * 2 * PI / 0.105), 1.4), where0 = smooth(0.38, 0.62, noise3(V3(x * 1.0 + 40, 7, z * 1.0 + 40)))
        return max(a, max(b, c)) + 0.06 * n2(x * 1.6, z * 1.6, 4) * far + 0.0105 * rip * where0 * far + 0.010 * n2(x * 9, z * 9, 5) + 0.0045 * n2(x * 26, z * 26, 8) }
    s.put(surface(1500, 900) { u, v in let x = mixf(-3.3, 3.3, u), z = mixf(-0.5, 3.8, v); return V3(x, ground(x, z), z) }, sand)
    /// Положить на песок: page — столбец страницы, turn — поворот, tip — наклон к зрителю.
    func lay(_ page: Float, _ z: Float, _ turn: Float, _ tip: Float, _ up: Float) -> simd_float4x4 { let x = (page - 205) / 100 * onPage(z), e: Float = 0.05, sx = (ground(x + e, z) - ground(x - e, z)) / (2 * e), sz = (ground(x, z + e) - ground(x, z - e)) / (2 * e); return T(x, ground(x, z) + up, z) * R(atan(sx) * 180 / PI, Z) * R(-atan(sz) * 180 / PI + tip, X) * R(turn, Y) }
    let H = Shells(s)
    for (p, z, turn, k, m) in [(36, 1.42, 18, 0.155, H.coral), (352, 2.52, 50, 0.175, H.coral), (214, 1.72, -20, 0.105, H.sunny), (404, 0.62, 5, 0.105, H.sunny), (-52, 1.9, 0, 0.15, H.coral), (468, 1.6, 30, 0.15, H.sunny)] as [(Float, Float, Float, Float, Int)] { H.put(H.star, m, lay(p, z, turn, 16, -0.004), k) }
    for (p, z, turn, k, m) in [(92, 1.86, 24, 0.115, H.blush), (112, 1.98, -36, 0.080, H.cream), (322, 1.36, -18, 0.105, H.cream), (268, 2.66, 32, 0.115, H.blush), (150, 0.66, 12, 0.066, H.blush), (386, 1.86, 28, 0.090, H.blush), (24, 2.46, -24, 0.100, H.cream), (-30, 1.2, 10, 0.1, H.blush), (440, 2.3, 10, 0.1, H.cream)] as [(Float, Float, Float, Float, Int)] { H.put(H.fan, m, lay(p, z, turn, 22, 0), k) }
    for (p, z, turn, k, m) in [(68, 0.72, 28, 0.105, H.sandy), (300, 2.02, -34, 0.130, H.cream), (168, 2.60, 18, 0.135, H.sandy), (374, 0.98, 200, 0.090, H.sandy)] as [(Float, Float, Float, Float, Int)] { H.put(H.spire, m, lay(p, z, turn, 0, -0.006), k) }
    for _ in 0..<46 { let k = g.r(0.010, 0.030), z = g.r(0.25, 3.1); s.put(H.pebble, g.f() < 0.55 ? H.stone : H.cream, lay(g.r(-80, 490), z, g.r(0, 360), 0, k * 0.15) * S(k * g.r(1, 1.5), k * 0.62, k), tint: V3(repeating: g.r(0.7, 1.15))) }
    // пучки прибрежной травы по краям
    let reed = s.mat(.matte(V3(0.36, 0.44, 0.17), 0.62, spec: 0.03, tex: 21, transl: 0.34)), kinds = (0..<4).map { s.mesh(clump($0 * 11 + 5, blades: 26, spread: 0.26)) }
    for (p, z, k) in [(6, 0.55, 0.30), (17, 0.66, 0.24), (-4, 0.75, 0.28), (412, 1.05, 0.32), (401, 1.16, 0.25), (422, 1.20, 0.30), (-60, 1.0, 0.34), (470, 0.8, 0.34), (478, 2.0, 0.34)] as [(Float, Float, Float)] { let x = (p - 205) / 100 * onPage(z); s.put(kinds[Int(g.f() * 4)], reed, T(x, ground(x, z) - 0.01, z) * R(g.r(0, 360), Y) * S(k * 0.9, k, k * 0.9), tint: V3(repeating: g.r(0.9, 1.15))) }
    pageCamera(s, hills: false); return s
}

/// Песок с ракушками на верхнем крае кнопки: кадр 220 × 40, край кнопки на 24-й строке (как травка весной).
func sceneSandCap(_ l: Look) -> Scene {
    let s = Scene(); summerLight(s, l, back: 0.10); let sand = s.mat(.matte(V3(0.95, 0.65, 0.35), 0.92, spec: 0.015, tex: 23, scale: 2.4))
    func edge(_ x: Float) -> Float { let q = max(0, abs(x) - 0.82); return -(0.16 - sqrt(max(0, 0.0256 - q * q))) }
    func high(_ x: Float) -> Float { 0.038 + 0.009 * sin(x * 7 + 1) + 0.005 * sin(x * 15 + 2) + 0.024 * exp(-pow((abs(x) - 0.66) / 0.14, 2)) }
    func low(_ x: Float) -> Float { 0.044 + 0.014 * sin(x * 13 + 0.5) + 0.012 * sin(x * 27 + 1.5) + 0.006 * sin(x * 47) }
    s.put(surface(1100, 70, flip: true) { u, v in let x = mixf(-0.94, 0.94, u), end = pow(max(0, 1 - pow(abs(x) / 0.94, 22)), 0.5), a = mixf(-0.55 * PI, 0.62 * PI, v), up = cos(a) > 0 ? high(x) * cos(a) : low(x) * cos(a) * 1.4, n = 0.005 * n2(x * 14, v * 4, 3) + 0.0022 * n2(x * 60, v * 18, 5); return V3(x, edge(x) + (up + n) * end, 0.075 * sin(a) * end + n) }, sand)
    let H = Shells(s); func at(_ x: Float, _ up: Float, _ turn: Float, _ tip: Float) -> simd_float4x4 { T(x, edge(x) + up, 0.045) * R(tip, X) * R(turn, Y) }
    H.put(H.star, H.coral, at(-0.74, 0.086, 12, 72), 0.066); H.put(H.fan, H.cream, at(-0.60, 0.070, 12, 62), 0.046); H.put(H.fan, H.blush, at(0.70, 0.082, -14, 64), 0.060); H.put(H.spire, H.sandy, at(0.57, 0.050, 24, 24), 0.062); H.put(H.star, H.sunny, at(0.81, 0.058, 30, 72), 0.036); H.put(H.pebble, H.stone, at(-0.50, 0.044, 0, 0), 0.016); H.put(H.pebble, H.cream, at(0.16, 0.036, 0, 0), 0.014); H.put(H.pebble, H.stone, at(-0.86, 0.030, 0, 0), 0.014)
    let o = V3(0, 0.04, 0); s.camera(o + V3(0, sin(rad(8)), cos(rad(8))) * 9, o, fov: 2 * atan(0.20 / 9) * 180 / PI); return s
}

/// Надувной мяч, который летит по клику.
func sceneBeachBall(_ l: Look) -> Scene {
    let s = Scene(); summerLight(s, l, back: 0.55); s.soft(V3(l.night ? 0.5 : -0.5, 0.75, 0.7), 0.10, 0.14, V3(1, 1, 1) * 9, edge: 0.5)
    var m = Mat.matte(V3(0.90, 0.12, 0.12), 0.18, spec: 0.045, tex: 27); m.c = V4(V3(0.05, 0.36, 0.85), 0)
    s.put(surface(180, 90, wrapU: true) { u, v in let a = u * 2 * PI, b = v * PI; return V3(sin(b) * cos(a), -cos(b), sin(b) * sin(a)) }, s.mat(m), R(26, Z) * R(38, X) * R(20, Y))
    s.camera(V3(0, 1.6, 13), V3(0, 0, 0), fov: 9.4); return s
}
