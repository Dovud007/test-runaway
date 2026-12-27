import simd

/// Сани: лакированный кузов с золотом, стёганое сиденье, плед, бубенцы, фонарь на кованом крюке.
/// X — вперёд, Y — вверх, Z — к зрителю. Длина около 2,5, высота 1,6.
func sceneSleigh(_ l: Look) -> Scene {
    let s = Scene(); winterLight(s, l)
    let red    = s.mat(.matte(V3(0.52, 0.016, 0.014), 0.15, spec: 0.06, bump: 0.012))
    let redIn  = s.mat(.matte(V3(0.34, 0.012, 0.022), 0.50, spec: 0.03))
    let velvet = s.mat(.matte(V3(0.42, 0.020, 0.060), 0.80, spec: 0.05, tex: 9, scale: 3))
    let gold   = s.mat(.metal(V3(1.0, 0.70, 0.27), 0.20, bump: 0.02))
    let goldD  = s.mat(.metal(V3(0.86, 0.55, 0.19), 0.30, bump: 0.05))
    let steel  = s.mat(.metal(V3(0.62, 0.64, 0.67), 0.22, tex: 2, scale: 1))
    let iron   = s.mat(.matte(V3(0.030, 0.031, 0.036), 0.34, spec: 0.09, bump: 0.10))
    let plaid  = s.mat(.matte(V3(0.030, 0.20, 0.085), 0.92, spec: 0.02, tex: 13))
    let cream  = s.mat(.matte(V3(0.78, 0.68, 0.46), 0.90, spec: 0.02))
    let strap  = s.mat(.matte(V3(0.15, 0.062, 0.026), 0.48, spec: 0.05, tex: 9, scale: 2, bump: 0.08))
    let snow   = s.mat(snowWhite)
    let hole   = s.mat(.matte(V3(0.02, 0.012, 0.006), 0.8))
    var pane = Mat.thin(V3(1.0, 0.97, 0.90)); if l.night { pane.a = V4(1.0, 0.66, 0.28, 0); pane.c = V4(17, 0, 0, 0.55) }   // ночью стекло светится: ровный тёплый свет без крупы
    let glass  = s.mat(pane)
    let wax    = s.mat(.matte(V3(0.90, 0.82, 0.62), 0.6, transl: 0.3))
    var fire = Mat.glow(V3(1.0, 0.56, 0.16), l.night ? 9 : 5); fire.c.x = l.night ? 40 : 14
    let flame = s.mat(fire)
    var rng = Rng(11)

    // ---------- кузов ----------
    func P(_ a: [(Float, Float)]) -> [V3] { a.map { V3($0.0, $0.1, 0) } }
    let H = spline(P([(-1.15, 1.47), (-1.25, 1.22), (-1.23, 0.97), (-1.13, 0.74), (-0.95, 0.56), (-0.68, 0.47), (-0.25, 0.44), (0.25, 0.44), (0.62, 0.46), (0.90, 0.56), (1.08, 0.75), (1.17, 0.97), (1.19, 1.13)]), 14)
    let TT = spline(P([(-1.09, 1.55), (-0.92, 1.55), (-0.69, 1.44), (-0.47, 1.24), (-0.25, 1.05), (0.02, 0.93), (0.30, 0.88), (0.58, 0.89), (0.80, 0.95), (0.96, 1.05), (1.07, 1.14), (1.15, 1.20)]), 14)
    func half(_ t: Float, _ v: Float) -> Float { let w = mixf(0.36, 0.47, v); return (w + 0.075 * sin(PI * min(v, 1))) * (1 - 0.13 * t) }
    func side(_ t: Float, _ v: Float) -> V3 { let a = pick(H, t), b = pick(TT, t); let q = a + (b - a) * v; return V3(q.x, q.y, half(t, v)) }
    let mir = S(1, 1, -1)
    let wall = surface(150, 26) { u, v in side(u, v) }
    s.put(wall, red); s.put(wall, red, mir)
    let lining = surface(120, 20) { u, v in let p = side(u, v); return V3(p.x, p.y, p.z - 0.035) }
    s.put(lining, redIn)
    let pad = surface(330, 90) { u, v in // дальняя стенка внутри — стёганый бархат ромбами
        let t = mixf(0.05, 0.93, u), p = side(t, mixf(0.05, 0.97, v)), a = u * 11 + v * 2.5, b = u * 11 - v * 2.5
        let e = min(1, min(min(u, 1 - u) * 30, min(v, 1 - v) * 14)); let q = pow(abs(sin(PI * a) * sin(PI * b)), 0.55); return V3(p.x, p.y, p.z - 0.036 - (0.010 + 0.046 * q) * sqrt(e)) }
    s.put(pad, velvet, mir); s.put(lining, redIn, mir)
    let tack = s.mesh(sphere(0.014, 18))
    for i in 0...26 { for j in -13...13 { let u = Float(i + j) / 22, v = Float(i - j) / 5; if u > 0.03, u < 0.97, v > 0.08, v < 0.95 { let p = side(mixf(0.05, 0.93, u), mixf(0.05, 0.97, v)); s.put(tack, gold, T(p.x, p.y, -(p.z - 0.052))) } } }
    s.put(surface(40, 150) { u, v in let p = pick(H, v), w = half(v, 0); return V3(p.x, p.y, (u * 2 - 1) * w) }, red)
    s.put(surface(20, 120) { u, v in let p = pick(H, v), q = pick(H, min(v + 0.01, 1)), o = pick(H, max(v - 0.01, 0)); let d = simd_normalize(q - o); return V3(p.x - d.y * 0.035, p.y + d.x * 0.035, (u * 2 - 1) * half(v, 0) * 0.98) }, redIn)

    // ---------- стёганая спинка, пуговицы, подушка ----------
    func back(_ u: Float, _ v: Float, _ lift: Float) -> V3 { // u поперёк, v сверху вниз
        let t = mixf(0.0, 0.40, v), p = pick(H, t), d = simd_normalize(pick(H, t + 0.01) - pick(H, max(t - 0.01, 0)))
        let z = (u * 2 - 1) * (half(t, 0) - 0.02) * 1.06; return V3(p.x - d.y * lift, p.y + d.x * lift, z) }
    s.put(surface(110, 130) { u, v in
        let a = u * 4 + v * 5, b = u * 4 - v * 5; let q = pow(abs(sin(PI * a) * sin(PI * b)), 0.55)
        let e = min(1, min(min(u, 1 - u), min(v, 1 - v)) * 14); return back(u, v, 0.045 + (0.035 + 0.060 * q) * sqrt(e)) }, velvet)
    let button = s.mesh(sphere(0.017, 20))
    for i in 0...9 { for j in 0...8 { let a = Float(i), b = Float(j) - 4; let u = (a + b) / 8, v = (a - b) / 10; if u > 0.06, u < 0.94, v > 0.05, v < 0.95 { s.put(button, gold, T(back(u, v, 0.075))) } } }
    s.put(rbox(V3(0.74, 0.17, 0.74), 0.07, 8), velvet, T(-0.52, 0.72, 0))
    s.put(tube(spline([V3(-0.17, 0.66, -0.34), V3(-0.145, 0.66, 0), V3(-0.17, 0.66, 0.34)], 8), 10, { _ in 0.012 }), gold)

    // ---------- золотые канты и валики ----------
    let rail = (0...140).map { k -> V3 in side(Float(k) / 140, 1) + V3(0, 0.004, 0) }
    let low  = (0...140).map { k -> V3 in side(Float(k) / 140, 0) + V3(0, 0, 0.004) }
    let mr = s.mesh(tube(rail, 16) { _ in 0.026 }), ml = s.mesh(tube(low, 14) { _ in 0.021 })
    for x in [matrix_identity_float4x4, mir] { s.put(mr, gold, x); s.put(ml, gold, x) }
    func roll(_ c: V3, _ r: Float, _ w: Float) { // завиток-валик поперёк саней с золотыми торцами
        s.put(tube([V3(c.x, c.y, -w), V3(c.x, c.y, 0), V3(c.x, c.y, w)], 40) { _ in r }, red)
        for sg in [Float(-1), 1] {
            s.put(tube((0...40).map { k in let a = Float(k) / 40 * 2 * PI; return V3(c.x + cos(a) * r, c.y + sin(a) * r, sg * w) }, 10, { _ in 0.016 }, cap: false), gold)
            let sp = scroll(V3(c.x, c.y, sg * (w + 0.004)), r * 0.86, 0.008, 200, -640, 60); s.put(tube(sp, 8) { t in mixf(0.010, 0.006, t) }, gold)
            s.put(sphere(0.020, 20), gold, T(c.x, c.y, sg * (w + 0.008))) } }
    roll(V3(-1.13, 1.52, 0), 0.090, 0.49); roll(V3(1.185, 1.185, 0), 0.074, 0.425)

    // ---------- узор на борту ----------
    let gu = 260, gv = 70; var grid: [V3] = []
    for a in 0...gu { for b in 0...gv { grid.append(side(Float(a) / Float(gu), Float(b) / Float(gv))) } }
    func onSide(_ x: Float, _ y: Float, _ out: Float = 0.010) -> V3 {
        var best = Float(1e9), at = 0
        for (k, g) in grid.enumerated() { let d = (g.x - x) * (g.x - x) + (g.y - y) * (g.y - y); if d < best { best = d; at = k } }
        return V3(x, y, grid[at].z + out) }
    func trace(_ pts: [V3], _ r0: Float, _ r1: Float) { s.put(tube(pts.map { onSide($0.x, $0.y) }, 8) { t in mixf(r0, r1, t) }, gold) }
    for v in [Float(0.12), 0.86] { let a: Float = v < 0.5 ? 0.05 : 0.09, b: Float = v < 0.5 ? 0.93 : 0.90
        s.put(tube((0...120).map { k in side(mixf(a, b, Float(k) / 120), v) + V3(0, 0, 0.006) }, 8, { _ in 0.0075 }), gold) }
    trace(scroll(V3(-0.90, 1.12, 0), 0.23, 0.030, -60, 560, 70), 0.007, 0.016)
    trace(scroll(V3(-0.74, 0.74, 0), 0.17, 0.024, 130, -540, 60), 0.007, 0.014)
    trace(spline(P([(-0.98, 0.86), (-0.90, 0.78), (-0.83, 0.68), (-0.70, 0.575)]), 10), 0.006, 0.010)
    trace(spline(P([(-0.70, 1.20), (-0.62, 1.08), (-0.55, 0.96), (-0.52, 0.82)]), 10), 0.006, 0.011)
    trace(scroll(V3(0.86, 0.79, 0), 0.155, 0.022, 230, -560, 60), 0.007, 0.014)
    trace(scroll(V3(0.98, 0.985, 0), 0.075, 0.016, -100, 480, 40), 0.005, 0.010)
    trace(spline(P([(0.36, 0.545), (0.50, 0.53), (0.64, 0.565), (0.76, 0.65)]), 10), 0.005, 0.010)
    trace(spline(P([(0.40, 0.79), (0.52, 0.80), (0.64, 0.79), (0.74, 0.86)]), 10), 0.005, 0.010)
    for (x, y, r) in [(-0.90, 1.12, 0.026), (-0.74, 0.74, 0.022), (0.86, 0.79, 0.021), (0.36, 0.545, 0.013), (0.40, 0.79, 0.013), (-0.70, 0.575, 0.013), (-0.52, 0.80, 0.013)] as [(Float, Float, Float)] {
        s.put(sphere(r, 24), gold, T(onSide(x, y, 0.004)) * S(1, 1, 0.6)) }
    for q in 0..<6 { let a = Float(q) * PI / 3 + PI / 6, c = V2(0.27, 0.665), d = V2(cos(a), sin(a)) // снежинка
        func pt(_ k: Float, _ da: Float = 0, _ m: Float = 0) -> V3 { V3(c.x + d.x * k + cos(a + da) * m, c.y + d.y * k + sin(a + da) * m, 0) }
        trace([pt(0), pt(0.055), pt(0.115)], 0.0085, 0.0065)
        for da in [Float(-0.9), 0.9] { trace([pt(0.06), pt(0.06, da, 0.02), pt(0.06, da, 0.042)], 0.0065, 0.005) } }

    // ---------- полозья и стойки ----------
    let front = spline(P([(0.90, 0.050), (1.14, 0.075), (1.36, 0.19), (1.50, 0.40), (1.52, 0.62), (1.42, 0.78), (1.26, 0.81), (1.17, 0.71), (1.20, 0.60), (1.30, 0.58), (1.335, 0.65), (1.285, 0.69)]), 26)
    let rear = spline(P([(-1.30, 0.235), (-1.285, 0.285), (-1.34, 0.31), (-1.42, 0.27), (-1.44, 0.17), (-1.36, 0.075), (-1.20, 0.050)]), 10)
    let line = rear + (1..<30).map { k in V3(mixf(-1.20, 0.90, Float(k) / 30), 0.050, 0) } + front
    let rn = s.mesh(tube(line, 18) { t in t > 0.86 ? mixf(0.040, 0.022, (t - 0.86) / 0.14) : t < 0.10 ? mixf(0.024, 0.040, t / 0.10) : 0.040 }), ball = s.mesh(sphere(0.034, 24))
    let blade = s.mesh(rbox(V3(2.36, 0.022, 0.050), 0.008, 3))
    for z in [Float(-0.40), 0.40] {
        s.put(rn, gold, T(0, 0, z)); s.put(blade, steel, T(-0.14, 0.012, z)); s.put(ball, gold, T(1.285, 0.69, z)); s.put(ball, gold, T(-1.30, 0.235, z))
        for x in [Float(-0.72), -0.04, 0.64] {
            s.put(tube(spline([V3(x, 0.05, z), V3(x - 0.035, 0.15, z), V3(x + 0.03, 0.29, z), V3(x, 0.45, z * 0.9)], 10), 14) { t in 0.022 + 0.010 * pow(abs(2 * t - 1), 3) }, goldD)
            for sg in [Float(-1), 1] {
                let lowC = scroll(V3(x + sg * 0.105, 0.155, z), 0.085, 0.018, sg > 0 ? 235 : -55, sg > 0 ? 500 : -500, 44)
                s.put(tube(lowC, 10) { t in mixf(0.017, 0.012, t) }, goldD); s.put(sphere(0.022, 18), goldD, T(x + sg * 0.105, 0.155, z))
                let topC = scroll(V3(x + sg * 0.085, 0.355, z * 0.95), 0.058, 0.014, sg > 0 ? 110 : 70, sg > 0 ? -430 : 430, 36)
                s.put(tube(topC, 10) { t in mixf(0.013, 0.009, t) }, goldD) } } }
    for x in [Float(-0.72), -0.04, 0.64] { s.put(rod(V3(x, 0.405, -0.38), V3(x, 0.405, 0.38), 0.020, 12), goldD) }
    s.put(rod(V3(1.50, 0.42, -0.40), V3(1.50, 0.42, 0.40), 0.020, 12), goldD)

    // ---------- бубенцы на ремешке ----------
    let bell = s.mesh(sphere(0.046, 32)), band = s.mesh(tube((0...32).map { k in let a = Float(k) / 32 * 2 * PI; return V3(cos(a) * 0.0465, 0, sin(a) * 0.0465) }, 8, { _ in 0.0055 }, cap: false))
    let slit = s.mesh(rbox(V3(0.062, 0.030, 0.007), 0.003, 2)), dot = s.mesh(sphere(0.0085, 12)), eye = s.mesh(tube((0...20).map { k in let a = Float(k) / 20 * 2 * PI; return V3(cos(a) * 0.014, 0.056 + sin(a) * 0.014, 0) }, 6, { _ in 0.004 }, cap: false))
    s.put(tube((0...60).map { k in side(mixf(0.30, 0.80, Float(k) / 60), 0.0) + V3(0, -0.030, 0.020) }, 8, { _ in 0.013 }), strap)
    for k in 0..<10 { let p = side(mixf(0.325, 0.775, Float(k) / 9), 0), x = T(p.x, p.y - 0.098, p.z + 0.028) * R(rng.r(-9, 9), Z) * R(rng.r(-40, 40), Y)
        s.put(bell, gold, x); s.put(band, goldD, x); s.put(eye, goldD, x); s.put(slit, hole, x * T(0, -0.036, 0)); for d in [Float(-0.030), 0.030] { s.put(dot, hole, x * T(d, -0.030, 0)) } }

    // ---------- плед через борт ----------
    func railY(_ x: Float) -> Float { var b = rail[0]; for q in rail where abs(q.x - x) < abs(b.x - x) { b = q }; return b.y }
    let ys = (0...40).map { railY(mixf(-0.50, 0.12, Float($0) / 40)) }
    func ry(_ u: Float) -> Float { let q = min(max(u, 0), 1) * 40, k = min(Int(q), 39); return mixf(ys[k], ys[k + 1], q - Float(k)) }
    func cloth(_ u: Float, _ v: Float) -> V3 {
        let prof: [V3] = [V3(0, -0.24, 0.02), V3(0, -0.16, 0.20), V3(0, -0.05, 0.34), V3(0, 0.038, 0.43), V3(0, 0.036, 0.485), V3(0, -0.05, 0.535), V3(0, -0.19, 0.560), V3(0, -0.33, 0.560), V3(0, -0.46, 0.545)]
        let q = pick(spline(prof, 8), v), w = smooth(0.5, 1.0, v), fold = sin(u * 15 + 1.2 * sin(v * 5)) * 0.013 + sin(u * 31 + 2) * 0.004
        let x = mixf(-0.50, 0.12, u) + 0.05 * w * (u - 0.5) + 0.012 * sin(v * 9 + u * 3)
        return V3(x, mixf(ry(u), ry(0.5), 0.25 * w) + q.y - 0.02 * sin(u * 7) * w, q.z + fold * (0.35 + w) + 0.010) }
    s.put(surface(120, 120) { u, v in cloth(u, v) }, plaid)
    for k in 0...46 { let a = cloth(Float(k) / 46, 1), j = rng.r(-0.012, 0.012)
        s.put(tube([a, a + V3(j * 0.5, -0.035, 0.003), a + V3(j, -0.072 - rng.r(0, 0.012), 0.002)], 6) { t in 0.0058 - 0.002 * t }, cream) }

    // ---------- фонарь на кованом крюке ----------
    let hook = spline(P([(1.19, 1.22), (1.205, 1.46), (1.30, 1.67), (1.47, 1.755), (1.62, 1.70), (1.655, 1.575)]), 12)
    s.put(tube(hook, 14) { t in mixf(0.021, 0.013, t) }, iron)
    s.put(tube(scroll(V3(1.305, 1.545, 0), 0.085, 0.014, 185, -430, 40), 10) { t in mixf(0.012, 0.007, t) }, iron)
    let lamp = T(1.655, 1.135, 0) * R(12, Y)
    func ring(_ r: Float, _ y: Float, _ w: Float) -> Mesh { tube((0...40).map { k in let a = Float(k) / 40 * 2 * PI; return V3(cos(a) * r, y, sin(a) * r) }, 8, { _ in w }, cap: false) }
    s.put(lathe([V2(0, 0), V2(0.105, 0), V2(0.112, 0.012), V2(0.108, 0.026), V2(0.088, 0.036), V2(0, 0.036)], 64), iron, lamp)
    s.put(lathe([V2(0.120, 0.285), V2(0.124, 0.294), V2(0.100, 0.318), V2(0.052, 0.368), V2(0.040, 0.385), V2(0.042, 0.400), V2(0, 0.412)], 64), iron, lamp)
    s.put(lathe([V2(0.082, 0.036), V2(0.082, 0.288)], 64), glass, lamp, shadow: false)
    for k in 0..<6 { let a = Float(k) * PI / 3 + 0.3; s.put(rod(V3(cos(a) * 0.088, 0.03, sin(a) * 0.088), V3(cos(a) * 0.088, 0.292, sin(a) * 0.088), 0.0065, 8), iron, lamp) }
    s.put(ring(0.088, 0.165, 0.0055), iron, lamp)
    s.put(tube((0...24).map { k in let a = Float(k) / 24 * 2 * PI; return V3(cos(a) * 0.024, 0.430 + sin(a) * 0.024, 0) }, 8, { _ in 0.006 }, cap: false), iron, lamp)
    s.put(lathe([V2(0, 0.036), V2(0.034, 0.036), V2(0.034, 0.108), V2(0.028, 0.116), V2(0, 0.110)], 40), wax, lamp)
    s.put(lathe([V2(0, 0.118), V2(0.017, 0.132), V2(0.022, 0.152), V2(0.015, 0.182), V2(0.005, 0.210), V2(0, 0.222)], 32, crease: -1), flame, lamp)

    // ---------- вожжи ----------
    let rein = spline([V3(1.17, 1.02, 0.30), V3(1.36, 0.98, 0.40), V3(1.60, 0.62, 0.50), V3(1.78, 0.24, 0.54), V3(1.94, 0.062, 0.55), V3(2.05, 0.048, 0.60), V3(2.13, 0.050, 0.72), V3(2.04, 0.060, 0.84), V3(1.91, 0.066, 0.77), V3(1.98, 0.085, 0.63), V3(2.14, 0.050, 0.58), V3(2.26, 0.045, 0.64)], 14)
    s.put(tube(rein, 10) { _ in 0.0155 }, strap); s.put(sphere(0.030, 24), gold, T(1.17, 1.02, 0.30))

    // ---------- снег на санях ----------
    func row(_ x: Float, _ y: Float, _ w: Float) -> [V3] { [V3(x, y, -w), V3(x, y, 0), V3(x, y, w)] }
    s.put(snowcap(row(-1.115, 1.560, 0.60), up: simd_normalize(V3(-0.12, 1, 0)), side: simd_normalize(V3(1, 0.05, 0)), half: 0.150, thick: 0.115, drip: 0.150, seed: 1.0), snow)
    s.put(snowcap(row(1.180, 1.226, 0.525), up: Y, side: X, half: 0.112, thick: 0.090, drip: 0.110, seed: 4.2), snow)
    let near = (0...30).map { k in side(mixf(0.10, 0.27, Float(k) / 30), 1) + V3(0, 0.016, 0) }
    s.put(snowcap(near, up: Y, side: Z, half: 0.055, thick: 0.048, drip: 0.050, seed: 2.6), snow)
    let far = (0...30).map { k in side(mixf(0.06, 0.60, Float(k) / 30), 1) + V3(0, 0.016, 0) }
    s.put(snowcap(far, up: Y, side: Z, half: 0.052, thick: 0.044, drip: 0.045, seed: 7.1), snow, mir)
    s.put(surface(40, 14, wrapU: true, flip: true) { u, v in let a = u * 2 * PI, r = v * 0.120 * (1 + 0.08 * lumpy(a * 1.6, 2)); let y = 0.318 + 0.105 * pow(max(0, 1 - v * v), 0.6) + (v > 0.8 ? -0.03 * (v - 0.8) * 5 * (0.6 + 0.6 * lumpy(a * 2, 5)) : 0); return V3(cos(a) * r, y + 0.012, sin(a) * r) }, snow, lamp)

    // ---------- снег под санями ----------
    s.putSnow(surface(260, 200) { u, v in
        let x = mixf(-3.4, 4.0, u), z = mixf(-2.4, 2.8, v); var y = 0.030 + 0.045 * lumpy(x * 0.9, z * 1.3) * smooth(0.2, 1.1, abs(z - 0.1) + abs(x) * 0.15) + 0.006 * lumpy(x * 6, z * 7)
        for q in [Float(-0.40), 0.40] { let d = abs(z - q), on = smooth(-1.55, -1.30, x) * (1 - smooth(0.95, 1.25, x)), tail = 1 - smooth(-1.45, -1.2, x)
            y += on * 0.040 * exp(-pow((d - 0.085) / 0.040, 2)) * (1 + 0.5 * lumpy(x * 5, q * 9)); y -= tail * 0.045 * exp(-pow(d / 0.040, 4)); y += tail * 0.018 * exp(-pow((d - 0.075) / 0.030, 2)) }
        return V3(x, y, z) }, snow)
    s.cam.bg1 = V4(0.12, 0.15, 1.92, 1.20)

    let az = rad(27), el = rad(19), D: Float = 13, at = V3(0.17, 0.74, 0)
    s.camera(at + V3(sin(az) * cos(el), sin(el), cos(az) * cos(el)) * D, at, fov: 12.0)
    return s
}
