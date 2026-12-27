import simd

/// Весенний луг окна входа: тот же кадр, что у сугробов (scene-drift.swift). front — трава и цветы перед персонажами, hills — холмы за ними.
/// Лепесток или травинка: растёт вдоль +y, изгибается к −z.
func blade(_ len: Float, _ wid: Float, tip: Float, bend: Float, fold: Float, nu: Int = 8, nv: Int = 16, base: Float = 0.22) -> Mesh {
    surface(nu, nv) { u, v in let x = (u - 0.5) * 2; let w = wid * (base * (1 - v) + pow(sin(PI * min(pow(v, 0.72), 1)), 0.75) * (1 - base * 0.5)) * pow(max(1 - pow(v, tip), 0), 0.6)
        let a = bend * v; let yy = abs(bend) < 0.01 ? len * v : len * sin(a) / bend, zz = abs(bend) < 0.01 ? 0 : -len * (1 - cos(a)) / bend
        return V3(x * w, yy, zz + fold * w * x * x) } }

/// Лепесток с круглым кончиком: узкий у основания, шире к концу.
func petalShape(_ len: Float, _ wid: Float, bend: Float, cup: Float, waist: Float = 0.42, fine: Int = 1) -> Mesh {
    surface(6 * fine, 12 * fine) { u, v in let x = (u - 0.5) * 2, e = max(0, (v - 0.66) / 0.34), w = wid * (waist + (1 - waist) * smooth(0, 0.62, v)) * sqrt(max(0, 1 - e * e)), a = bend * v
        return V3(x * w, len * sin(a) / bend, -len * (1 - cos(a)) / bend + cup * w * x * x) } }

/// Пучок травы высотой 1.
func clump(_ seed: Int, blades: Int, spread: Float) -> Mesh {
    var g = Rng(seed), m = Mesh()
    for _ in 0..<blades { let a = g.r(0, 360), r = spread * sqrt(g.f()), h = g.r(0.55, 1.0), w = g.r(0.045, 0.075), lean = g.r(4, 30)
        m.add(surface(2, 5) { u, v in let x = (u - 0.5) * 2, q = 0.9 * v; return V3(x * w * (1 - pow(v, 2.4)) , h * sin(q) / 0.9, -h * (1 - cos(q)) / 0.9 + 0.35 * w * x * x) }, R(a, Y) * T(0, 0, -r) * R(-lean, X) * R(g.r(-40, 40), Y)) }
    return m }

/// Цветы: у каждого части с материалами; начало координат — у земли.
struct Bloom {
    let s: Scene; var g = Rng(9); typealias Parts = [(Int, Int, simd_float4x4)]
    let green: Int, leafy: Int, gold: Int
    init(_ s: Scene) { self.s = s
        green = s.mat(.matte(V3(0.20, 0.42, 0.075), 0.6, tex: 21, transl: 0.30)); leafy = s.mat(.matte(V3(0.16, 0.38, 0.10), 0.55, tex: 21, transl: 0.30)); gold = s.mat(.matte(V3(1.0, 0.60, 0.03), 0.7, spec: 0.02, tex: 9, scale: 3)) }
    func petal(_ c: V3) -> Int { s.mat(.matte(c, 0.60, spec: 0.02, tex: 22, transl: 0.34)) }
    func put(_ p: Parts, _ x: simd_float4x4, _ tint: V3 = V3(1, 1, 1)) { for (m, t, y) in p { s.put(m, t, x * y, tint: tint) } }
    mutating func stem(_ h: Float, _ r: Float, _ lean: Float) -> Mesh { tube([V3(0, 0, 0), V3(lean * 0.25, h * 0.5, 0), V3(lean, h, 0)], 8, { _ in r }, cap: false) }
    /// Ромашка: head — наклон головки к зрителю.
    mutating func daisy(_ h: Float, _ r: Float, _ col: Int, head: Float, petals n: Int = 15, round: Bool = false) -> Parts {
        var m = Mesh(); let lean = g.r(-0.12, 0.12) * h
        for k in 0..<n { m.add(petalShape(r * g.r(0.92, 1.04), r * (round ? 0.46 : 0.145), bend: g.r(0.15, 0.55), cup: round ? 0.30 : 0.35, waist: round ? 0.30 : 0.50), R(Float(k) * 360 / Float(n) + g.r(-4, 4), Y) * T(0, 0, r * 0.10) * R(90 - g.r(8, 20), X)) }
        let top = T(lean, h, 0) * R(head, X), eye = s.mesh(surface(20, 10, wrapU: true) { u, v in let a = u * 2 * PI, q = v * PI * 0.5; return V3(cos(q) * cos(a), sin(q) * 0.62, cos(q) * sin(a)) * r * (round ? 0.20 : 0.30) })
        return [(s.mesh(m), col, top), (eye, gold, top * T(0, r * 0.03, 0)), (s.mesh(stem(h, r * 0.055, lean)), green, matrix_identity_float4x4)] }
    /// Тюльпан: чаша из шести лепестков и два листа.
    mutating func tulip(_ h: Float, _ r: Float, _ col: Int, open: Float) -> Parts {
        var m = Mesh(); let lean = g.r(-0.10, 0.10) * h, tall = r * 2.35
        for k in 0..<6 { let a0 = Float(k) * 60 + g.r(-4, 4), inn: Float = k % 2 == 0 ? 1 : 0.90
            m.add(surface(8, 12) { u, v in let x = (u - 0.5) * 2, w = pow(max(1 - pow(v, 3.4), 0), 0.55) * (0.45 + 0.55 * smooth(0, 0.35, v)), a = rad(a0 + x * 46 * w), q = r * inn * (0.22 + 0.82 * sin(PI * (0.06 + (0.60 - open * 0.26) * v))) * (1 + 0.05 * x * x); return V3(q * cos(a), tall * v, q * sin(a)) }) }
        let top = T(lean, h, 0) * R(g.r(4, 16), X); var l = Mesh()
        for q in [Float(-1), 1] { l.add(blade(h * g.r(0.80, 1.0), r * 0.42, tip: 2.2, bend: 0.8, fold: 0.7, nu: 5, nv: 12), R(q * 90 + g.r(-35, 35), Y) * T(0, 0, -r * 0.1) * R(-g.r(8, 20), X)) }
        return [(s.mesh(m), col, top), (s.mesh(stem(h, r * 0.10, lean)), green, matrix_identity_float4x4), (s.mesh(l), leafy, matrix_identity_float4x4)] }
}

/// Весенний свет: днём тёплое солнце слева, ночью луна справа и сиреневое небо. haze — дымка для дальних холмов.
func springLight(_ s: Scene, _ l: Look, back: Float, haze: Bool = false) {
    if l.night {
        s.soft(V3(0.80, 0.60, back), 0.24, 0.24, V3(0.72, 0.82, 1.0) * 19, disc: true)
        s.soft(V3(-0.70, 0.55, 0.60), 0.80, 0.60, V3(0.46, 0.42, 0.95) * 0.75, edge: 0.8)
        s.cam.e0 = V4(0.20, 0.24, 0.62, 0); s.cam.e1 = V4(0.34, 0.32, 0.74, 0.8); s.cam.e2 = V4(0.12, 0.18, 0.28, 0.5); s.exposure = 1.45; s.saturation = 0.94
        s.cam.fog = V4(0.13, 0.17, 0.46, haze ? 0.050 : 0)
    } else {
        s.soft(V3(-0.80, 0.62, back), 0.24, 0.24, V3(1.0, 0.93, 0.76) * 30, disc: true)
        s.soft(V3(0.60, 0.55, 0.80), 0.80, 0.60, V3(1.0, 0.97, 0.94) * 1.2, edge: 0.8)
        s.cam.e0 = V4(0.50, 0.68, 1.0, 0); s.cam.e1 = V4(0.84, 0.92, 1.0, 0.7); s.cam.e2 = V4(0.34, 0.42, 0.26, 0.5); s.exposure = 1.50; s.saturation = 0.98
        s.cam.fog = V4(0.66, 1.10, 0.92, haze ? 0.017 : 0)
    }
    s.bloom = 0; s.contrast = 1.02; s.depth = 12; s.cam.bg2 = V4(1, 3, 0, 0)
}
let turf = Mat.matte(V3(0.285, 0.455, 0.125), 0.62, spec: 0.03, tex: 21, transl: 0.38)

/// Травка с цветами на верхнем крае кнопки. Кадр 220 × 40 единиц страницы, край кнопки — на 24-й строке, кнопка шириной 196.
func sceneCap(_ l: Look) -> Scene {
    let s = Scene(); springLight(s, l, back: -0.10); var g = Rng(15); let grass = s.mat(turf), kinds = (0..<8).map { s.mesh(clump($0 * 5 + 1, blades: 16, spread: 0.40)) }
    func edge(_ x: Float) -> Float { let q = max(0, abs(x) - 0.82); return -(0.16 - sqrt(max(0, 0.0256 - q * q))) }
    for k in 0..<620 { let x = g.r(-0.925, 0.925), fall = k % 3 == 0, tilt = x / 0.925, q = g.r(0.045, 0.075) * (1 - 0.35 * pow(abs(tilt), 6)) * (fall ? 0.95 : 1), z = fall ? g.r(0.045, 0.06) : g.r(-0.05, 0.05)
        s.put(kinds[k % 8], grass, T(x, edge(x) - 0.012, z) * R(-16 * tilt * abs(tilt), Z) * R(fall ? g.r(70, 128) : g.r(-6, 26), X) * R(g.r(0, 360), Y) * S(q), tint: mix(V3(0.80, 0.95, 0.90), V3(1.22, 1.10, 0.78), g.f()) * g.r(0.9, 1.1)) }
    var B = Bloom(s); let white = B.petal(V3(0.93, 0.92, 0.90)), pink = B.petal(V3(0.93, 0.34, 0.46)), blue = B.petal(V3(0.26, 0.40, 0.95))
    for (x, h, r, c, round) in [(-0.76, 0.085, 0.056, white, false), (-0.65, 0.060, 0.044, white, false), (-0.57, 0.055, 0.026, blue, true), (-0.83, 0.040, 0.024, pink, true), (-0.18, 0.050, 0.025, pink, true), (-0.11, 0.058, 0.024, blue, true), (0.36, 0.056, 0.025, blue, true), (0.52, 0.055, 0.026, pink, true), (0.64, 0.066, 0.046, white, false), (0.76, 0.088, 0.055, white, false), (0.85, 0.040, 0.025, blue, true)] as [(Float, Float, Float, Int, Bool)] {
        B.put(B.daisy(h, r, c, head: g.r(66, 82), petals: round ? 5 : 15, round: round), T(x, edge(x), 0.05)) }
    let o = V3(0, 0.04, 0); s.camera(o + V3(0, sin(rad(8)), cos(rad(8))) * 9, o, fov: 2 * atan(0.20 / 9) * 180 / PI); return s
}

/// Цветок вишни, который летит по клику вместо снежка.
func sceneBlossom(_ l: Look) -> Scene {
    let s = Scene(); springLight(s, l, back: 0.42); var g = Rng(4); let P = s.mat(.matte(V3(0.95, 0.36, 0.50), 0.60, spec: 0.02, tex: 22, transl: 0.26)), core = s.mat(.matte(V3(0.80, 0.16, 0.30), 0.7)), thread = s.mat(.matte(V3(0.95, 0.70, 0.76), 0.7)), gold = s.mat(.matte(V3(1.0, 0.66, 0.10), 0.6))
    for k in 0..<5 { s.put(petalShape(0.94, 0.50, bend: 0.62, cup: 0.34, waist: 0.26, fine: 5), P, R(Float(k) * 72 + g.r(-3, 3), Z) * T(0, 0.05, Float(k % 2) * 0.02) * R(16, X)) }
    s.put(sphere(0.12), core, S(1, 1, 0.6))
    for k in 0..<16 { let a = g.r(-8, 8) + Float(k) * 22.5, len = g.r(0.24, 0.40), tip = V3(0, len, 0.16 + g.r(0, 0.08)); s.put(tube([V3(0, 0.04, 0.04), V3(0, len * 0.55, 0.12), tip], 6, { _ in 0.010 }), thread, R(a, Z)); s.put(sphere(0.034, 12), gold, R(a, Z) * T(tip)) }
    s.camera(V3(0.6, 1.6, 13), V3(0, 0, 0), fov: 9.4); return s
}

func sceneMeadow(_ l: Look) -> Scene {
    let s = Scene(), hills = l.layer == "hills", back: Float = -0.46; var g = Rng(77)
    springLight(s, l, back: back, haze: hills)
    let soil = s.mat(.matte(V3(0.105, 0.235, 0.040), 0.95, spec: 0.0)), grass = s.mat(turf)
    let kinds = (0..<8).map { s.mesh(clump($0 * 7 + 3, blades: 30, spread: 0.62)) }
    /// Оттенок травы: пятна посветлее и потемнее, как на настоящем лугу.
    func hue(_ x: Float, _ z: Float) -> V3 { let k = smooth(0.30, 0.70, noise3(V3(x * 0.8 + 40, 3, z * 0.9 + 40))), q = noise3(V3(x * 2.6 + 40, 9, z * 2.6 + 40)); return mix(V3(0.76, 0.94, 0.98), V3(1.20, 1.08, 0.80), k) * (0.88 + 0.24 * q) }
    func sow(_ n: Int, _ xs: ClosedRange<Float>, _ zs: ClosedRange<Float>, _ h: (Float, Float) -> Float, size: (Float, Float) -> Float) {
        for k in 0..<n { let x = g.r(xs.lowerBound, xs.upperBound), z = g.r(zs.lowerBound, zs.upperBound), q = size(x, z) * g.r(0.75, 1.2); s.put(kinds[k % 8], grass, T(x, h(x, z) - 0.006, z) * R(g.r(0, 360), Y) * S(q * 1.05, q, q * 1.05), tint: hue(x, z) * g.r(0.90, 1.10)) } }
    if hills {
        func ridge(_ zc: Float, _ w: Float, _ row: @escaping (Float) -> Float, _ half: Float, _ seed: Float, _ n: Int, _ size: Float) {
            func h(_ x: Float, _ z: Float) -> Float { let t = (z - zc) / w, top = lift(row(x), zc); return top - (t < 0 ? 1.1 * t * t * w : (0.30 * t + 0.16 * t * t) * w * 0.42) + 0.08 * w * n2(x * 0.7, z * 0.5, seed) * smooth(0, 0.25, abs(t)) }
            s.put(surface(400, 160) { u, v in let x = mixf(-half, half, u), z = zc + w * mixf(-0.5, 1, v); return V3(x, h(x, z), z) }, soil)
            sow(n, -half...half, (zc - 0.25)...(zc + w * 0.8), h) { _, _ in size } }
        ridge(-9, 5.6, { x in 434 - 11 * sin(x * 0.42 + 2.5) - 7 * sin(x * 0.95 + 0.4) }, 8, 1, 26000, 0.15)
        ridge(-3.4, 3.8, { x in 473 - 7 * sin(x * 0.75 - 0.6) - 4 * sin(x * 1.7 + 1.9) }, 5, 11, 22000, 0.10)
        pageCamera(s, hills: true); return s
    }
    func heap(_ x: Float, _ page: Float, _ w: Float) -> Float { let q = (x * 100 + 205 - page) / w; return exp(-q * q) }
    func bank(_ x: Float, _ z: Float, _ zc: Float, _ row: Float, _ drop: Float, _ bend: Float) -> Float { let t = z - zc - bend, top = lift(row, zc + bend); return top - (t < 0 ? 0.55 * t * t : drop * (1 - exp(-pow(t / 0.42, 1.7))) + 0.05 * t) }
    func ground(_ x: Float, _ z: Float) -> Float {
        let a = bank(x, z, 0.00, 507 - 5 * heap(x, 20, 40) - 3 * heap(x, 279, 20) - 5 * heap(x, 400, 46) - 5 * heap(x, -60, 60), 0.26, 0.03 * sin(x * 1.25 + 2))
        let b = bank(x, z, 1.15, 549 - 13 * sin(x * 1.02 - 2.2) - 4 * sin(x * 2.1 + 0.7), 0.28, 0.16 * sin(x * 1.25 + 5))
        let c = bank(x, z, 2.20, 598 + 15 * sin(x * 1.15 - 1.5) - 4 * sin(x * 2.4 + 2.0), 0.26, 0.14 * sin(x * 1.25 + 7.4))
        return max(a, max(b, c)) + 0.05 * n2(x * 1.6, z * 1.6, 4) * smooth(0.05, 0.4, z) }
    s.put(surface(700, 420) { u, v in let x = mixf(-3.4, 3.4, u), z = mixf(-0.5, 3.9, v); return V3(x, ground(x, z), z) }, soil)
    // у персонажей трава низкая, чтобы не закрывать лица
    sow(15000, -3.3...3.3, (-0.22)...3.7, ground) { x, z in 0.062 + 0.030 * smooth(0.2, 1.2, z) + 0.030 * smooth(0.45, 0.75, noise3(V3(x * 1.7 + 40, 6, z * 1.7 + 40))) * smooth(0.15, 0.6, z) }

    var B = Bloom(s); let white = B.petal(V3(0.93, 0.92, 0.90)), pink = B.petal(V3(0.93, 0.34, 0.46)), rose = B.petal(V3(0.88, 0.12, 0.22)), sun = B.petal(V3(1.0, 0.62, 0.05)), blue = B.petal(V3(0.26, 0.40, 0.95)), lilac = B.petal(V3(0.62, 0.36, 0.90))
    let daisies = (0..<5).map { _ in B.daisy(B.g.r(0.11, 0.16), B.g.r(0.070, 0.088), white, head: B.g.r(38, 66)) }
    let small = [blue, lilac, pink, blue].map { B.daisy(0.085, 0.036, $0, head: 50, petals: 5, round: true) }
    let tulips = [rose, pink, sun, rose, lilac].map { B.tulip(B.g.r(0.26, 0.34), 0.060, $0, open: B.g.r(0.1, 0.5)) }
    func plant(_ p: Bloom.Parts, _ page: Float, _ z: Float, _ k: Float = 1) { let x = (page - 205) / 100 * onPage(z); B.put(p, T(x, ground(x, z) - 0.005, z) * R(g.r(-32, 32), Y) * S(k), V3(repeating: g.r(0.94, 1.04))) }
    // page — столбец страницы, где цветок должен быть виден; ромашки кучками, мелкие цветы россыпью, тюльпаны по краям и на переднем плане
    for (page, z, n) in [(18, 0.55, 5), (118, 0.75, 4), (232, 0.55, 4), (330, 0.80, 5), (402, 0.45, 4), (64, 1.75, 6), (178, 1.65, 5), (296, 1.70, 5), (382, 1.80, 5), (120, 2.55, 4), (262, 2.60, 4), (-40, 1.2, 5), (450, 1.2, 5)] as [(Float, Float, Int)] {
        for _ in 0..<n { plant(daisies[Int(g.f() * 5)], page + g.r(-26, 26), z + g.r(-0.22, 0.22), g.r(0.85, 1.15)) } }
    for k in 0..<165 { let z = g.r(0.12, 3.3); if noise3(V3(Float(k) * 0.01 + 40, 1, z + 40)) < 0.25 { continue }; plant(small[k % 4], g.r(-80, 490), z, g.r(0.8, 1.25)) }
    for (page, z, k, q) in [(14, 1.30, 0, 1.0), (30, 1.42, 1, 0.90), (45, 1.28, 2, 0.84), (394, 1.25, 1, 1.0), (377, 1.40, 3, 0.94), (408, 1.44, 2, 0.88), (112, 2.35, 4, 0.82), (130, 2.45, 1, 0.88), (318, 2.40, 0, 0.90), (337, 2.30, 2, 0.82), (301, 2.52, 1, 0.78), (-50, 1.3, 1, 1), (460, 1.3, 0, 1)] as [(Float, Float, Int, Float)] { plant(tulips[k], page, z, q) }
    pageCamera(s, hills: false); return s
}
