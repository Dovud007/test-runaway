import simd

/// Плавная кривая через точки (Катмулл — Ром), n отрезков на пролёт.
func spline(_ p: [V3], _ n: Int = 12) -> [V3] {
    var out: [V3] = []
    for k in 0..<(p.count - 1) {
        let a = p[max(k - 1, 0)], b = p[k], c = p[k + 1], d = p[min(k + 2, p.count - 1)]
        for q in 0..<n {
            let t = Float(q) / Float(n), t2 = t * t, t3 = t2 * t
            let w0 = -0.5 * t3 + t2 - 0.5 * t, w1 = 1.5 * t3 - 2.5 * t2 + 1
            let w2 = -1.5 * t3 + 2 * t2 + 0.5 * t, w3 = 0.5 * t3 - 0.5 * t2
            out.append(a * w0 + b * w1 + c * w2 + d * w3)
        }
    }
    out.append(p[p.count - 1]); return out
}
func pick(_ c: [V3], _ t: Float) -> V3 { // точка на готовой кривой, t = 0…1
    let x = min(max(t, 0), 1) * Float(c.count - 1), k = min(Int(x), c.count - 2); return c[k] + (c[k + 1] - c[k]) * (x - Float(k)) }
/// Завиток в плоскости XY: от радиуса r0 к r1, от угла a0 на turn градусов.
func scroll(_ c: V3, _ r0: Float, _ r1: Float, _ a0: Float, _ turn: Float, _ n: Int = 28) -> [V3] {
    (0...n).map { k in let t = Float(k) / Float(n), a = rad(a0 + turn * t), r = r0 + (r1 - r0) * pow(t, 0.8); return c + V3(cos(a) * r, sin(a) * r, 0) } }
/// Гладкий шум для сугробов и складок.
func lumpy(_ x: Float, _ y: Float) -> Float {
    let a = sin(x * 1.7 + y * 0.9 + 1.3), b = sin(x * 3.9 - y * 2.7 + 0.4) * 0.5, c = sin(x * 8.3 + y * 7.1 + 2.2) * 0.22; return (a + b + c) / 1.72 }
/// Снежная шапка вдоль линии: пухлая сверху, край мягкими округлыми языками.
/// up — куда растёт, side — в стороны; half — полуширина, thick — толщина, drip — насколько свисает.
func snowcap(_ line: [V3], up: V3, side: V3, half: Float, thick: Float, drip: Float, seed: Float) -> Mesh {
    surface(44, 140) { u, v in
        let end = min(1, min(v, 1 - v) * 7), e = sqrt(max(0, 1 - (1 - end) * (1 - end)))
        let c = pick(line, mixf(0.0, 1.0, v)), s = u * 2 - 1, sg: Float = s > 0 ? 1 : -1
        let w1 = sin(v * 13 + seed * 2.1 + sg), w2 = sin(v * 23 + seed * 4.7 - sg * 2) * 0.45
        let tongue = drip * (0.62 + 0.38 * (w1 + w2) / 1.45)
        let a = s * 1.95                                   // угол обхода: край подворачивается вниз и внутрь
        let puff = 1 + 0.10 * sin(v * 9 + seed) + 0.06 * sin(v * 17 + s * 2 + seed * 3)
        let out = sin(a) * half * (0.8 + 0.2 * e)
        let top = cos(a) > 0 ? cos(a) * thick * puff * e : cos(a) * 0.9 * tongue * e
        return c + side * out + up * (top - tongue * 0.25 * s * s * e) }
}
private func h3(_ x: Int, _ y: Int, _ z: Int) -> Float {
    var n = UInt32(truncatingIfNeeded: x &* 374761393 &+ y &* 668265263 &+ z &* 2147483647 &+ 12345); n = (n ^ (n >> 13)) &* 1274126177; return Float((n ^ (n >> 16)) & 0xFFFF) / 65535 }
/// Плавный объёмный шум 0…1.
func noise3(_ p: V3) -> Float {
    let i = V3(floor(p.x), floor(p.y), floor(p.z)), f = p - i, w = f * f * (V3(repeating: 3) - 2 * f); let x = Int(i.x), y = Int(i.y), z = Int(i.z)
    func l(_ dy: Int, _ dz: Int) -> Float { mixf(h3(x, y + dy, z + dz), h3(x + 1, y + dy, z + dz), w.x) }
    return mixf(mixf(l(0, 0), l(1, 0), w.y), mixf(l(0, 1), l(1, 1), w.y), w.z) }
/// Слепленный ком: шар с буграми, вмятинами от ладоней и мелкой зернистостью.
func ball(_ r: Float, _ seed: Float, rough: Float = 1, seg: Int = 150) -> Mesh {
    var rg = Rng(Int(seed * 97) + 5); var dents: [(V3, Float, Float)] = []
    for _ in 0..<11 { let y = rg.r(-0.9, 0.9), a = rg.r(0, 2 * PI), q = sqrt(1 - y * y); dents.append((V3(q * cos(a), y, q * sin(a)), rg.r(0.25, 0.52), rg.r(0.018, 0.050))) }
    return surface(seg, seg / 2, wrapU: true) { u, v in
        let a = u * 2 * PI, b = v * PI, d = V3(sin(b) * cos(a), -cos(b), sin(b) * sin(a)); let o = V3(seed * 3.1, seed * 1.7, seed * 5.3)
        var k = 1 + rough * (0.080 * (noise3(d * 1.6 + o) - 0.5) + 0.050 * (noise3(d * 4.5 + o) - 0.5) + 0.034 * (noise3(d * 11 + o) - 0.5) + 0.016 * (noise3(d * 27 + o) - 0.5))
        for (c, w, h) in dents { let t = simd_length(d - c) / w; if t < 1 { k -= rough * h * (1 - t * t) * (1 - t * t) } }
        return d * r * k }
}
/// Лента со скруглённым сечением вдоль пути: ширина w, толщина t, наружу смотрит nrm.
func ribbon(_ path: [V3], w: Float, t: Float, seg: Int = 28, ends: Bool = false, _ nrm: (Float) -> V3) -> Mesh {
    let n = path.count
    return surface(seg, n - 1, wrapU: true, flip: true) { u, v in
        let k = min(Int(v * Float(n - 1) + 0.5), n - 1), tan = simd_normalize(path[min(k + 1, n - 1)] - path[max(k - 1, 0)])
        var o = nrm(v); o = simd_normalize(o - tan * simd_dot(o, tan)); let s = simd_cross(tan, o), a = u * 2 * PI; let c = cos(a), q = sin(a)
        let x = (c < 0 ? -1 : 1) * pow(abs(c), 0.55), y = (q < 0 ? -1 : 1) * pow(abs(q), 0.55), end: Float = ends ? sqrt(min(1, min(v, 1 - v) * Float(n) * 0.5 + 0.15)) : 1
        return path[k] + s * (x * w / 2) + o * (y * t / 2 * end) }
}
func cut(_ p: [V3], _ a: Float, _ b: Float, _ n: Int = 24) -> [V3] { (0...n).map { pick(p, mixf(a, b, Float($0) / Float(n))) } }

/// Мелочь, рассыпанная по поверхности: снежная крошка или шерстинки. Точки берутся с самой сетки.
extension Scene {
    func scatter(_ m: Mesh, _ x: simd_float4x4, _ count: Int, _ kinds: [Int], _ mat: Int, seed: Int, size: (Float, Float), lay: Float, sink: Float = 0, tint: V3 = V3(1, 1, 1), where ok: (V3) -> Bool = { _ in true }) {
        var g = Rng(seed), done = 0, tries = 0; let tri = m.i.count / 3; var area: [Float] = [0]; area.reserveCapacity(tri + 1)
        for t in 0..<tri { let a = m.p[Int(m.i[t * 3])], b = m.p[Int(m.i[t * 3 + 1])], c = m.p[Int(m.i[t * 3 + 2])]; area.append(area[t] + simd_length(simd_cross(b - a, c - a))) }
        while done < count, tries < count * 6 { tries += 1
            let r = g.f() * area[tri]; var lo = 0, hi = tri - 1; while lo < hi { let k = (lo + hi) / 2; if area[k + 1] < r { lo = k + 1 } else { hi = k } }
            let i0 = Int(m.i[lo * 3]), i1 = Int(m.i[lo * 3 + 1]), i2 = Int(m.i[lo * 3 + 2]); let p = (m.p[i0] + m.p[i1] + m.p[i2]) / 3, w = x * V4(p, 1), q = V3(w.x, w.y, w.z); if !ok(q) { continue }
            let nn = x * V4(m.n[i0], 0); var n = simd_normalize(V3(nn.x, nn.y, nn.z)); let d = simd_normalize(V3(g.r(-1, 1), g.r(-1, 1), g.r(-1, 1)) + V3(0.001, 0, 0)); n = simd_normalize(n * (1 - lay) + d * lay)   // lay: 0 — торчит, 1 — лежит как попало
            let t = simd_normalize(simd_cross(n, abs(n.y) < 0.9 ? V3(0, 1, 0) : V3(1, 0, 0))), b = simd_cross(n, t), a = g.r(0, 2 * PI), k = size.0 + (size.1 - size.0) * g.f() * g.f(); let u = t * cos(a) + b * sin(a), v = simd_cross(n, u)
            put(kinds[done % kinds.count], mat, simd_float4x4(columns: (V4(u * k, 0), V4(n * k, 0), V4(v * k, 0), V4(q - n * k * sink, 1))), tint: tint * g.r(0.88, 1.08)); done += 1 } }
}
/// Шерстинка единичной длины: тонкая, изогнутая.
func fibre(_ k: Int) -> Mesh { var g = Rng(k * 7 + 3); let a = V3(g.r(-0.5, 0.5), 0.4, g.r(-0.5, 0.5)), b = V3(g.r(-0.8, 0.8), g.r(0.5, 0.9), g.r(-0.8, 0.8)); return tube(spline([V3(0, -0.1, 0), a, b], 4), 4, { t in 0.030 * (1 - 0.6 * t) }, cap: false) }
