import simd

/// Осень окна входа. front — поляна с опавшими листьями и грибами (кадр как у сугробов), hills — золотые холмы с деревьями.
func autumnLight(_ s: Scene, _ l: Look, back: Float, haze: Bool = false) {
    if l.night {
        s.soft(V3(0.80, 0.56, back), 0.24, 0.24, V3(0.74, 0.82, 1.0) * 19, disc: true)
        s.soft(V3(-0.70, 0.45, 0.60), 0.80, 0.60, V3(0.80, 0.50, 0.70) * 0.60, edge: 0.8)
        s.cam.e0 = V4(0.16, 0.19, 0.50, 0); s.cam.e1 = V4(0.40, 0.30, 0.60, 0.8); s.cam.e2 = V4(0.20, 0.16, 0.20, 0.5); s.exposure = 1.42; s.saturation = 0.98
        s.cam.fog = V4(0.17, 0.11, 0.30, haze ? 0.026 : 0)
    } else {
        s.soft(V3(-0.84, 0.50, back), 0.24, 0.24, V3(1.0, 0.86, 0.60) * 32, disc: true)
        s.soft(V3(0.60, 0.55, 0.80), 0.80, 0.60, V3(1.0, 0.95, 0.88) * 1.1, edge: 0.8)
        s.cam.e0 = V4(0.46, 0.62, 0.95, 0); s.cam.e1 = V4(0.98, 0.88, 0.76, 0.7); s.cam.e2 = V4(0.40, 0.34, 0.22, 0.5); s.exposure = 1.34; s.saturation = 1.04
        s.cam.fog = V4(1.25, 0.96, 0.62, haze ? 0.013 : 0)
    }
    s.bloom = 0; s.contrast = 1.02; s.depth = 12; s.cam.bg2 = V4(1, 3, 0, 0)
}

/// Контур кленового листа: угол от верхушки (градусы) → радиус; вторая половина зеркальна.
private let mapleEdge: [(Float, Float)] = [(0, 1.0), (6, 0.80), (11, 0.72), (14, 0.80), (20, 0.52), (26, 0.40), (31, 0.60), (36, 0.82), (40, 0.80), (49, 1.0), (55, 0.78), (60, 0.80), (66, 0.60), (74, 0.40), (82, 0.54), (90, 0.62), (99, 0.80), (107, 0.60), (114, 0.60), (124, 0.42), (140, 0.36), (158, 0.34), (172, 0.22), (180, 0.10)]
func mapleRadius(_ deg: Float) -> Float { let a = min(abs(deg), 180); for k in 1..<mapleEdge.count where a <= mapleEdge[k].0 { let p = mapleEdge[k - 1], q = mapleEdge[k]; return mixf(p.1, q.1, (a - p.0) / (q.0 - p.0)) }; return 0.1 }
/// Лист в плоскости XY лицом к +z, радиус 1; curl — насколько края завернулись.
func mapleLeaf(_ curl: Float, _ seed: Float, fine: Int = 1) -> Mesh {
    var m = surface(120 * fine, 7 * fine, wrapU: true) { u, v in let a = (u - 0.5) * 360, r = mapleRadius(a) * v, x = sin(rad(a)) * r, y = cos(rad(a)) * r
        return V3(x, y, curl * (0.55 * r * r * sin(rad(a) * 1.0 + seed) + 0.35 * r * r + 0.10 * sin(rad(a) * 5) * v) + 0.02 * n2(x * 3, y * 3, seed)) }
    m.add(tube([V3(0, 0.02, 0.012), V3(0.02, -0.35, 0.03), V3(0.08, -0.72, 0.10)], 6, { t in 0.022 + 0.010 * t })); return m }

/// Лесные находки: стоят на земле, начало координат внизу.
struct Forest {
    let s: Scene; let leaves: [Int], tints: [Int]; let bark: Int, brown: Int, cream: Int, red: Int, white: Int, nut: Int, cup: Int; let dome: Int, foot: Int, gill: Int, dot: Int, nutM: Int, cupM: Int, tail: Int
    init(_ s: Scene) { self.s = s
        leaves = [mapleLeaf(0.30, 0.4), mapleLeaf(0.55, 2.0), mapleLeaf(-0.35, 4.1), blade(1.9, 0.62, tip: 2.6, bend: 0.7, fold: 0.30, nu: 8, nv: 16)].map { s.mesh($0) }
        tints = [V3(0.86, 0.20, 0.045), V3(0.93, 0.40, 0.040), V3(0.96, 0.62, 0.070), V3(0.62, 0.075, 0.050), V3(0.62, 0.34, 0.085)].map { s.mat(.matte($0, 0.62, spec: 0.03, tex: 28, transl: 0.32)) }
        bark = s.mat(.matte(V3(0.30, 0.19, 0.12), 0.9, tex: 9)); brown = s.mat(.matte(V3(0.46, 0.20, 0.070), 0.36, spec: 0.04, tex: 29)); cream = s.mat(.matte(V3(0.90, 0.80, 0.64), 0.75, tex: 9, transl: 0.08)); red = s.mat(.matte(V3(0.82, 0.070, 0.035), 0.30, spec: 0.045, tex: 29)); white = s.mat(.matte(V3(0.95, 0.92, 0.86), 0.8))
        nut = s.mat(.matte(V3(0.62, 0.33, 0.10), 0.26, spec: 0.05, tex: 29)); cup = s.mat(.matte(V3(0.40, 0.25, 0.13), 0.9, spec: 0.02))
        dome = s.mesh(lathe((0...22).map { k in let t = Float(k) / 22 * PI / 2; return V2(cos(t) * (1 - 0.05 * sin(t * 2)), sin(t) * 0.66) } , 60)); gill = s.mesh(lathe([V2(0.26, -0.02), V2(0.6, -0.09), V2(0.90, -0.05), V2(1.0, 0.0)], 60))
        foot = s.mesh(lathe([V2(0.0, 0), V2(0.40, 0.02), V2(0.46, 0.22), V2(0.38, 0.55), V2(0.30, 0.95), V2(0.28, 1.25)], 36)); dot = s.mesh(ball(1, 2.7, rough: 1.5, seg: 24))
        nutM = s.mesh(lathe((0...26).map { k in let t = Float(k) / 26; return V2(0.52 * pow(sin(PI * min(1, 0.04 + t * 0.96)), 0.62) * (1 - 0.12 * t), -0.92 * t + 0.30) } + [V2(0.0, -0.72)], 48))
        cupM = s.mesh(surface(120, 40, wrapU: true) { u, v in let a = u * 2 * PI, b = v * PI * 0.5, row = v * 9, k = 0.5 + 0.5 * cos((row - floor(row) - 0.5) * 2 * PI), q = 0.5 + 0.5 * cos(a * 16 + (Int(row) % 2 == 0 ? 0 : PI)), h = 1 + 0.055 * k * (0.35 + 0.65 * q); return V3(0.60 * cos(b) * cos(a) * h, 0.20 + 0.40 * sin(b) * h, 0.60 * cos(b) * sin(a) * h) }); tail = s.mesh(tube([V3(0, 0.56, 0), V3(0.02, 0.72, 0), V3(0.10, 0.86, 0)], 8, { _ in 0.045 })) }
    func leaf(_ x: simd_float4x4, _ kind: Int, _ tint: Int, _ k: V3 = V3(1, 1, 1)) { s.put(leaves[kind], tints[tint], x, tint: k) }
    func mushroom(_ x: simd_float4x4, _ k: Float, agaric: Bool, lean: Float = 0) { let b = x * R(lean, Z) * S(k), top = b * T(0, 1.18, 0); s.put(foot, cream, b * (agaric ? S(0.62, 1.05, 0.62) : S(1, 0.9, 1))); s.put(dome, agaric ? red : brown, top); s.put(gill, cream, top)
        if agaric { for (a, e, r) in [(80, 62, 0.13), (40, 35, 0.11), (110, 30, 0.12), (70, 12, 0.09), (150, 48, 0.10), (10, 58, 0.09), (140, 14, 0.08), (30, 10, 0.075), (260, 60, 0.10), (95, 84, 0.10)] as [(Float, Float, Float)] { let c = cos(rad(e)), n = V3(c * cos(rad(a)), 0.66 * sin(rad(e)), c * sin(rad(a))); s.put(dot, white, top * T(n) * S(r, r * 0.6, r)) } } }
    func acorn(_ x: simd_float4x4) { s.put(nutM, nut, x); s.put(cupM, cup, x); s.put(tail, cup, x) }
}

func sceneGrove(_ l: Look) -> Scene {
    let s = Scene(), hills = l.layer == "hills"; var g = Rng(52); autumnLight(s, l, back: -0.44, haze: hills)
    let soil = s.mat(.matte(V3(0.250, 0.200, 0.070), 0.95, spec: 0.0)), grass = s.mat(.matte(V3(0.470, 0.420, 0.105), 0.62, spec: 0.03, tex: 21, transl: 0.38)), kinds = (0..<8).map { s.mesh(clump($0 * 7 + 3, blades: 30, spread: 0.62)) }
    func hue(_ x: Float, _ z: Float) -> V3 { let k = smooth(0.30, 0.70, noise3(V3(x * 0.8 + 40, 3, z * 0.9 + 40))), q = noise3(V3(x * 2.6 + 40, 9, z * 2.6 + 40)); return mix(V3(0.62, 0.98, 0.80), V3(1.22, 1.02, 0.80), k) * (0.88 + 0.24 * q) }
    func sow(_ n: Int, _ xs: ClosedRange<Float>, _ zs: ClosedRange<Float>, _ h: (Float, Float) -> Float, size: (Float, Float) -> Float) {
        for k in 0..<n { let x = g.r(xs.lowerBound, xs.upperBound), z = g.r(zs.lowerBound, zs.upperBound), q = size(x, z) * g.r(0.75, 1.2); s.put(kinds[k % 8], grass, T(x, h(x, z) - 0.006, z) * R(g.r(0, 360), Y) * S(q * 1.05, q, q * 1.05), tint: hue(x, z) * g.r(0.90, 1.10)) } }
    if hills {
        // дерево высотой 1: ствол и пышная крона из листочков
        func crown(_ seed: Int) -> (Mesh, Mesh) { var r = Rng(seed), m = Mesh(), blobs: [(V3, Float)] = [(V3(0, 0.62, 0), 0.30)]; for _ in 0..<7 { let a = r.r(0, 2 * PI), q = r.r(0.10, 0.20); blobs.append((V3(cos(a) * q, r.r(0.46, 0.80), sin(a) * q), r.r(0.15, 0.22))) }
            for (c, w) in blobs { for _ in 0..<430 { let d = simd_normalize(V3(r.r(-1, 1), r.r(-1, 1), r.r(-1, 1)) + V3(0.001, 0, 0)), p = c + d * w * r.r(0.84, 1.12), k = r.r(0.013, 0.023); m.add(surface(2, 2) { u, v in V3((u - 0.5) * 2 * k * (1 - 0.5 * v), (v - 0.3) * 2 * k, 0.4 * k * (u - 0.5) * (u - 0.5)) }, T(p) * simd_float4x4(simd_quatf(from: V3(0, 0, 1), to: d)) * R(r.r(0, 360), Z) * R(r.r(-35, 35), X)) } }
            var core = Mesh(); for (c, w) in blobs { core.add(sphere(w * 0.84, 14), T(c)) }; return (m, core) }
        let crowns = (0..<5).map { crown($0 * 13 + 4) }.map { (s.mesh($0.0), s.mesh($0.1)) }, trunk = s.mesh(tube([V3(0, -0.05, 0), V3(0.01, 0.2, 0), V3(0, 0.5, 0)], 8, { t in 0.040 - 0.018 * t })), wood = s.mat(.matte(V3(0.28, 0.19, 0.14), 0.9))
        let gold = V3(0.95, 0.60, 0.06), amber = V3(0.92, 0.36, 0.035), crimson = V3(0.66, 0.085, 0.040), olive = V3(0.42, 0.46, 0.10), rust = V3(0.62, 0.24, 0.05)
        var foliage: [(Int, Int)] = []; for c in [gold, amber, crimson, olive, rust] { foliage.append((s.mat(.matte(c, 0.7, spec: 0.02, transl: 0.34)), s.mat(.matte(c * 0.55, 0.95, spec: 0)))) }
        func tree(_ x: Float, _ y: Float, _ z: Float, _ h: Float, _ c: Int) { let k = Int(g.f() * 5), b = T(x, y - 0.01, z) * R(g.r(0, 360), Y) * S(h * g.r(0.92, 1.12), h, h * g.r(0.92, 1.12)); s.put(trunk, wood, b); s.put(crowns[k].0, foliage[c].0, b, tint: V3(repeating: g.r(0.86, 1.14))); s.put(crowns[k].1, foliage[c].1, b) }
        func ridge(_ zc: Float, _ w: Float, _ row: @escaping (Float) -> Float, _ half: Float, _ seed: Float, _ n: Int, _ size: Float) -> (Float, Float) -> Float {
            func h(_ x: Float, _ z: Float) -> Float { let t = (z - zc) / w, top = lift(row(x), zc); return top - (t < 0 ? 1.1 * t * t * w : (0.30 * t + 0.16 * t * t) * w * 0.42) + 0.08 * w * n2(x * 0.7, z * 0.5, seed) * smooth(0, 0.25, abs(t)) }
            s.put(surface(400, 160) { u, v in let x = mixf(-half, half, u), z = zc + w * mixf(-0.5, 1, v); return V3(x, h(x, z), z) }, soil); sow(n, -half...half, (zc - 0.25)...(zc + w * 0.8), h) { _, _ in size }; return h }
        let far = ridge(-9, 5.6, { x in 447 - 7 * sin(x * 0.42 + 2.5) - 5 * sin(x * 0.95 + 0.4) }, 8, 1, 26000, 0.15), near = ridge(-3.4, 3.8, { x in 480 - 7 * sin(x * 0.75 - 0.6) - 4 * sin(x * 1.7 + 1.9) }, 5, 11, 22000, 0.10)
        /// цвет дерева: за оранжевым — золото и зелень, за жёлтым — багрянец, чтобы персонажи не сливались с лесом
        func colour(_ page: Float) -> Int { let q = g.f(); if page > 40 && page < 255 { return q < 0.55 ? 0 : q < 0.85 ? 3 : 4 }; if page < 375 && page >= 255 { return q < 0.60 ? 2 : q < 0.85 ? 1 : 4 }; return q < 0.34 ? 1 : q < 0.60 ? 0 : q < 0.85 ? 2 : 3 }
        for _ in 0..<150 { let z = g.r(-9.2, -5.2), wide = (D8 - z) / D8, page = g.r(-90, 500), x = (page - 205) / 100 * wide; if noise3(V3(x * 0.55 + 40, 6, z * 0.6 + 40)) < 0.42 { continue }; tree(x, far(x, z), z, g.r(0.36, 0.56), colour(page)) }
        for (page, z, h, c) in [(8, -3.2, 0.74, 1), (30, -2.9, 0.60, 0), (-18, -2.8, 0.80, 2), (-52, -3.0, 0.70, 0), (62, -3.3, 0.48, 3), (352, -3.2, 0.56, 2), (374, -2.9, 0.72, 1), (398, -3.1, 0.82, 0), (420, -2.7, 0.70, 2), (452, -3.0, 0.78, 1), (484, -2.9, 0.66, 0), (128, -3.4, 0.34, 0), (330, -3.4, 0.40, 4)] as [(Float, Float, Float, Int)] { let x = (page - 205) / 100 * onPage(z); tree(x, near(x, z), z, h, c) }
        pageCamera(s, hills: true); return s
    }
    func heap(_ x: Float, _ page: Float, _ w: Float) -> Float { let q = (x * 100 + 205 - page) / w; return exp(-q * q) }
    func bank(_ z: Float, _ zc: Float, _ row: Float, _ drop: Float) -> Float { let t = z - zc, top = lift(row, zc); return top - (t < 0 ? 0.55 * t * t : drop * (1 - exp(-pow(t / 0.44, 1.7))) + 0.05 * t) }
    func ground(_ x: Float, _ z: Float) -> Float {
        let a = bank(z, 0.03 * sin(x * 1.25 + 2), 507 - 5 * heap(x, 20, 40) - 3 * heap(x, 279, 20) - 5 * heap(x, 400, 46) - 5 * heap(x, -60, 60), 0.26)
        let b = bank(z, 1.15 + 0.16 * sin(x * 1.2 + 4.6), 547 - 12 * sin(x * 1.05 - 1.9) - 4 * sin(x * 2.1 + 0.9), 0.28), c = bank(z, 2.20 + 0.14 * sin(x * 1.25 + 7.0), 597 + 15 * sin(x * 1.12 - 1.2) - 4 * sin(x * 2.4 + 2.2), 0.26)
        return max(a, max(b, c)) + 0.05 * n2(x * 1.6, z * 1.6, 4) * smooth(0.05, 0.4, z) }
    s.put(surface(700, 420) { u, v in let x = mixf(-3.4, 3.4, u), z = mixf(-0.5, 3.9, v); return V3(x, ground(x, z), z) }, soil)
    sow(15000, -3.3...3.3, (-0.22)...3.7, ground) { x, z in 0.058 + 0.022 * smooth(0.2, 1.2, z) + 0.026 * smooth(0.45, 0.75, noise3(V3(x * 1.7 + 40, 6, z * 1.7 + 40))) * smooth(0.15, 0.6, z) }
    let F = Forest(s)
    func at(_ page: Float, _ z: Float, _ up: Float) -> simd_float4x4 { let x = (page - 205) / 100 * onPage(z); return T(x, ground(x, z) + up, z) }
    // опавшие листья: ковром, но с просветами травы; у самых персонажей мельче, чтобы не закрывать лица
    for k in 0..<560 { let z = 0.10 + 3.3 * pow(g.f(), 0.85), page = g.r(-85, 495); if noise3(V3(page * 0.022 + 40, 4, z * 1.9 + 40)) < 0.40 && k % 5 != 0 { continue }
        let q = g.r(0.060, 0.098) * (0.72 + 0.28 * smooth(0.1, 0.9, z)), kind = [0, 1, 2, 0, 3, 1][Int(g.f() * 6)], tint = [0, 1, 2, 2, 1, 3, 4][Int(g.f() * 7)]
        F.leaf(at(page, z, 0.045 + g.r(0, 0.020)) * R(g.r(-24, 24), Z) * R(-64 + g.r(-22, 26), X) * R(g.r(0, 360), Z) * S(q), kind, tint, V3(repeating: g.r(0.86, 1.14))) }
    for (page, z, k, agaric, lean) in [(24, 1.36, 0.100, true, -6), (41, 1.50, 0.068, true, 8), (384, 1.30, 0.092, false, 5), (402, 1.42, 0.118, false, -4), (369, 1.46, 0.064, false, -8), (300, 2.42, 0.105, true, 4), (321, 2.56, 0.070, true, -9), (112, 2.40, 0.088, false, -5), (128, 2.50, 0.116, false, 6), (-48, 1.4, 0.11, false, 0), (462, 1.4, 0.11, true, 0)] as [(Float, Float, Float, Bool, Float)] { F.mushroom(at(page, z, -0.004) * R(g.r(-20, 20), Y), k, agaric: agaric, lean: lean) }
    for (page, z, turn, k) in [(196, 1.72, 60, 0.070), (214, 1.80, -70, 0.064), (74, 0.86, 70, 0.056), (344, 0.80, -64, 0.056), (236, 2.62, 74, 0.080), (18, 2.50, -60, 0.076), (398, 2.30, 66, 0.074)] as [(Float, Float, Float, Float)] { F.acorn(at(page, z, 0.050) * R(turn, Z) * R(g.r(-30, 30), X) * S(k)) }
    pageCamera(s, hills: false); return s
}
private let D8: Float = 8

/// Опавшие листья, грибы и жёлуди на верхнем крае кнопки: кадр 220 × 40, край кнопки на 24-й строке.
func sceneLeafCap(_ l: Look) -> Scene {
    let s = Scene(); autumnLight(s, l, back: 0.10); if !l.night { s.exposure *= 0.80 }; var g = Rng(8); let F = Forest(s)
    func edge(_ x: Float) -> Float { let q = max(0, abs(x) - 0.82); return -(0.16 - sqrt(max(0, 0.0256 - q * q))) }
    for k in 0..<230 { let x = g.r(-0.93, 0.93), hang = k % 3 == 0, thick = 0.026 + 0.020 * exp(-pow((abs(x) - 0.66) / 0.16, 2)), q = g.r(0.034, 0.052) * (1 - 0.3 * pow(abs(x) / 0.93, 8)), y = hang ? g.r(-0.035, 0.004) : g.r(0, thick), z = hang ? g.r(0.045, 0.065) : g.r(-0.04, 0.05)
        F.leaf(T(x, edge(x) + y, z) * R(g.r(-20, 20), Y) * R(hang ? g.r(-26, 8) : g.r(-62, -14), X) * R(g.r(0, 360), Z) * S(q), [0, 1, 2, 3][Int(g.f() * 4)], [0, 1, 2, 2, 1, 3, 4][Int(g.f() * 7)], V3(repeating: g.r(0.88, 1.14))) }
    func on(_ x: Float, _ up: Float) -> simd_float4x4 { T(x, edge(x) + up, 0.035) }
    F.mushroom(on(-0.74, 0.012), 0.058, agaric: true, lean: -5); F.mushroom(on(-0.64, 0.014), 0.038, agaric: true, lean: 8); F.mushroom(on(0.69, 0.012), 0.052, agaric: false, lean: 6); F.mushroom(on(0.79, 0.006), 0.036, agaric: false, lean: -8)
    F.acorn(on(0.58, 0.056) * T(0, 0, 0.03) * R(64, Z) * S(0.036)); F.acorn(on(-0.54, 0.054) * T(0, 0, 0.03) * R(-68, Z) * S(0.034))
    let o = V3(0, 0.04, 0); s.camera(o + V3(0, sin(rad(8)), cos(rad(8))) * 9, o, fov: 2 * atan(0.20 / 9) * 180 / PI); return s
}

/// Жёлудь, который летит по клику.
func sceneAcorn(_ l: Look) -> Scene {
    let s = Scene(); autumnLight(s, l, back: 0.55); s.exposure *= l.night ? 0.85 : 0.62; s.soft(V3(l.night ? 0.5 : -0.5, 0.75, 0.7), 0.10, 0.14, V3(1, 1, 1) * 7, edge: 0.5); Forest(s).acorn(R(24, Z) * R(14, X) * S(1.22) * T(0, -0.04, 0)); s.camera(V3(0, 1.6, 13), V3(0, 0, 0), fov: 9.4); return s
}
/// Листья для листопада: слой 0…3 — красный и рыжий клён, золотой клён, берёзовый.
func sceneLeaf(_ l: Look) -> Scene {
    let s = Scene(); autumnLight(s, l, back: 0.75); s.exposure *= 0.60; s.saturation = 1.12; let F = Forest(s), k = Int(l.layer) ?? 0, fine = s.mesh(mapleLeaf([0.30, 0.42, -0.30, 0][k], Float(k) * 1.7, fine: 3))
    if k < 3 { s.put(fine, F.tints[[0, 1, 2][k]], T(0, -0.06, 0) * R(Float(k) * 14 - 12, Z) * R(-14, X) * S(0.94)) } else { s.put(blade(1.75, 0.56, tip: 2.6, bend: 0.5, fold: 0.26, nu: 20, nv: 40), F.tints[2], R(-18, Z) * T(0, -0.85, 0.15)); s.put(tube([V3(0, 0, 0), V3(0.02, -0.12, 0), V3(0.05, -0.24, 0.02)], 8, { _ in 0.020 }), F.bark, R(-18, Z) * T(0, -0.80, 0.15)) }
    s.camera(V3(0, 0, 13), V3(0, 0, 0), fov: 9.4); return s
}
