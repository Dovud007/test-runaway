import Foundation
import Metal
import simd
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

typealias V3 = SIMD3<Float>
typealias V2 = SIMD2<Float>
typealias V4 = SIMD4<Float>
let PI = Float.pi
func rad(_ d: Float) -> Float { d * PI / 180 }
func mixf(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }
func smooth(_ a: Float, _ b: Float, _ x: Float) -> Float { let t = min(max((x - a) / (b - a), 0), 1); return t * t * (3 - 2 * t) }
struct Rng { var s: UInt64; init(_ x: Int) { s = UInt64(x) &* 0x9E3779B97F4A7C15 | 1 }
    mutating func f() -> Float { s ^= s << 13; s ^= s >> 7; s ^= s << 17; return Float((s &* 0x2545F4914F6CDD1D) >> 40) / Float(1 << 24) }
    mutating func r(_ a: Float, _ b: Float) -> Float { a + (b - a) * f() } }

struct Mesh { var p: [V3] = []; var n: [V3] = []; var uv: [V2] = []; var i: [UInt32] = []
    mutating func add(_ m: Mesh, _ x: simd_float4x4 = matrix_identity_float4x4) {
        let o = UInt32(p.count); let l = simd_float3x3(V3(x.columns.0.x, x.columns.0.y, x.columns.0.z), V3(x.columns.1.x, x.columns.1.y, x.columns.1.z), V3(x.columns.2.x, x.columns.2.y, x.columns.2.z)); let c = l.inverse.transpose
        for q in m.p { let w = x * V4(q, 1); p.append(V3(w.x, w.y, w.z)) }
        for q in m.n { n.append(simd_normalize(c * q)) }
        uv += m.uv; i += m.i.map { $0 + o } }
}
/// Сетка из функции f(u,v); нормали усредняются, wrap — замкнуть по u.
func surface(_ nu: Int, _ nv: Int, wrapU: Bool = false, flip: Bool = false, _ f: (Float, Float) -> V3) -> Mesh {
    var m = Mesh()
    for a in 0...nv { for b in 0...nu { let u = Float(b) / Float(nu), v = Float(a) / Float(nv); m.p.append(f(u, v)); m.uv.append(V2(u, v)) } }
    m.n = Array(repeating: V3(repeating: 0), count: m.p.count); let w = nu + 1
    func tri(_ a: Int, _ b: Int, _ c: Int) { let g = simd_cross(m.p[b] - m.p[a], m.p[c] - m.p[a]); if simd_length(g) < 1e-12 { return }; m.n[a] += g; m.n[b] += g; m.n[c] += g; m.i += [UInt32(a), UInt32(b), UInt32(c)] }
    for a in 0..<nv { for b in 0..<nu { let q = a * w + b; if flip { tri(q, q + 1, q + w); tri(q + 1, q + w + 1, q + w) } else { tri(q, q + w, q + 1); tri(q + 1, q + w, q + w + 1) } } }
    if wrapU { for a in 0...nv { let s = m.n[a * w] + m.n[a * w + nu]; m.n[a * w] = s; m.n[a * w + nu] = s } }
    for k in 0..<m.n.count { let l = simd_length(m.n[k]); m.n[k] = l > 0 ? m.n[k] / l : V3(0, 1, 0) }
    return m
}
/// Тело вращения вокруг Y: профиль (радиус, высота) снизу вверх; sq — прямоугольность сечения (0 — круг), ez — сплющивание по Z.
func lathe(_ prof: [V2], _ seg: Int = 96, sq: Float = 0, ez: Float = 1, crease: Float = 0.75) -> Mesh {
    var out = Mesh(); var start = 0
    func part(_ a: Int, _ b: Int) { if b <= a { return }; let q = Array(prof[a...b])
        var m = surface(seg, q.count - 1, wrapU: true) { u, v in let k = min(Int(v * Float(q.count - 1) + 0.5), q.count - 1); let t = u * 2 * PI; var c = cos(t), s = sin(t)
            if sq > 0 { let e = 2 / (2 + sq); c = (c < 0 ? -1 : 1) * pow(abs(c), e); s = (s < 0 ? -1 : 1) * pow(abs(s), e) }
            return V3(q[k].x * c, q[k].y, q[k].x * s * ez) }
        let w = seg + 1; for (row, pt) in q.enumerated() where pt.x < 1e-5 { var s = V3(repeating: 0); for k in 0..<w { s += m.n[row * w + k] }; let nn = simd_length(s) > 0 ? simd_normalize(s) : V3(0, 1, 0); for k in 0..<w { m.n[row * w + k] = nn } }
        out.add(m) }
    if prof.count > 2 { for k in 1..<(prof.count - 1) { let a = simd_normalize(prof[k] - prof[k - 1]), b = simd_normalize(prof[k + 1] - prof[k]); if simd_dot(a, b) < crease { part(start, k); start = k } } }
    part(start, prof.count - 1); return out
}
func tube(_ path: [V3], _ seg: Int = 12, _ r: (Float) -> Float, cap: Bool = true) -> Mesh {
    let n = path.count; var fr: [(V3, V3)] = []; var t0 = simd_normalize(path[1] - path[0]); var a = abs(t0.y) < 0.9 ? simd_normalize(simd_cross(t0, V3(0, 1, 0))) : simd_normalize(simd_cross(t0, V3(1, 0, 0)))
    for k in 0..<n { let t = simd_normalize(path[min(k + 1, n - 1)] - path[max(k - 1, 0)]); let ax = simd_cross(t0, t); let l = simd_length(ax); if l > 1e-6 { a = simd_quatf(angle: asin(min(l, 1)), axis: ax / l).act(a) }; a = simd_normalize(a - t * simd_dot(a, t)); fr.append((a, simd_cross(t, a))); t0 = t }
    var m = surface(seg, n - 1, wrapU: true, flip: true) { u, v in let k = min(Int(v * Float(n - 1) + 0.5), n - 1); let q = u * 2 * PI, w = r(Float(k) / Float(n - 1)); return path[k] + fr[k].0 * cos(q) * w + fr[k].1 * sin(q) * w }
    if cap { for (k, s) in [(0, Float(-1)), (n - 1, Float(1))] { let w = r(Float(k) / Float(n - 1)); if w < 1e-4 { continue }; let t = simd_cross(fr[k].0, fr[k].1) * s; let o = UInt32(m.p.count); m.p.append(path[k]); m.n.append(t); m.uv.append(V2(0, 0)); for j in 0...seg { let q = Float(j) / Float(seg) * 2 * PI; m.p.append(path[k] + fr[k].0 * cos(q) * w + fr[k].1 * sin(q) * w); m.n.append(t); m.uv.append(V2(0, 0)) }; for j in 0..<UInt32(seg) { m.i += [o, o + 1 + j, o + 2 + j] } } }
    return m
}
func rod(_ a: V3, _ b: V3, _ r: Float, _ seg: Int = 10) -> Mesh { tube([a, a + (b - a) * 0.5, b], seg, { _ in r }) }
/// Коробка со скруглёнными рёбрами, центр в нуле.
func rbox(_ s: V3, _ b: Float, _ k: Int = 4) -> Mesh {
    let h = s / 2; var m = Mesh()
    func ticks(_ e: Float) -> [Float] { var t: [Float] = []; for q in 0...k { t.append(-e + b * (1 - cos(Float(q) / Float(k) * PI / 2)) * 1) }; let r = t.map { -$0 }.reversed(); return t + r }
    for ax in 0..<3 { for sg in [Float(-1), 1] { let u = (ax + 1) % 3, v = (ax + 2) % 3; let tu = ticks(h[u]), tv = ticks(h[v]); let o = UInt32(m.p.count)
        for y in tv { for x in tu { var p = V3(repeating: 0); p[ax] = sg * h[ax]; p[u] = x; p[v] = y; let inr = simd_clamp(p, -(h - V3(repeating: b)), h - V3(repeating: b)); let d = simd_normalize(p - inr); m.p.append(inr + d * b); m.n.append(d); m.uv.append(V2(x / s[u] + 0.5, y / s[v] + 0.5)) } }
        let w = UInt32(tu.count); for y in 0..<UInt32(tv.count - 1) { for x in 0..<(w - 1) { let q = o + y * w + x; m.i += [q, q + 1, q + w, q + 1, q + w + 1, q + w] } } } }
    return m
}
func quad(_ w: Float, _ d: Float) -> Mesh { surface(1, 1) { u, v in V3((u - 0.5) * w, 0, (v - 0.5) * d) } }
func sphere(_ r: Float, _ s: Int = 48) -> Mesh { surface(s, s / 2, wrapU: true) { u, v in let a = u * 2 * PI, b = v * PI; return V3(sin(b) * cos(a), -cos(b), sin(b) * sin(a)) * r } }

func T(_ x: Float, _ y: Float, _ z: Float) -> simd_float4x4 { var m = matrix_identity_float4x4; m.columns.3 = V4(x, y, z, 1); return m }
func T(_ v: V3) -> simd_float4x4 { T(v.x, v.y, v.z) }
func S(_ x: Float, _ y: Float, _ z: Float) -> simd_float4x4 { simd_float4x4(diagonal: V4(x, y, z, 1)) }
func S(_ k: Float) -> simd_float4x4 { S(k, k, k) }
func R(_ deg: Float, _ ax: V3) -> simd_float4x4 { simd_float4x4(simd_quatf(angle: rad(deg), axis: simd_normalize(ax))) }
let X = V3(1, 0, 0), Y = V3(0, 1, 0), Z = V3(0, 0, 1)

struct Mat { var a = V4(0.8, 0.8, 0.8, 0.5); var b = V4(0, 0, 1.5, 0); var c = V4(0, 0, 0, 0); var d = V4(0, 0.04, 0, 1)
    static func matte(_ c: V3, _ rough: Float = 0.6, spec: Float = 0.04, tex: Int = 0, scale: Float = 1, bump: Float = 0, transl: Float = 0) -> Mat { Mat(a: V4(c, rough), b: V4(0, 0, 1.5, Float(tex)), d: V4(transl, spec, bump, scale)) }
    static func metal(_ c: V3, _ rough: Float, tex: Int = 0, scale: Float = 1, bump: Float = 0) -> Mat { Mat(a: V4(c, rough), b: V4(0, 1, 1.5, Float(tex)), d: V4(0, 0.04, bump, scale)) }
    static func liquid(_ absorb: V3, ior: Float = 1.47) -> Mat { Mat(b: V4(1, 0, ior, 0), c: V4(absorb, 0)) }
    static func thin(_ tint: V3 = V3(1, 1, 1)) -> Mat { Mat(a: V4(tint, 0), b: V4(3, 0, 1.5, 0)) }
    static func glow(_ c: V3, _ k: Float) -> Mat { Mat(a: V4(c, 1), b: V4(2, 0, 1.5, 0), c: V4(0, 0, 0, k)) } }
struct Light { var dir: V4, u: V4, v: V4, col: V4 }
struct Cam { var o = V4(), x = V4(), y = V4(), z = V4(), p = V4(), q = V4(); var r = SIMD4<UInt32>(), r2 = SIMD4<UInt32>(); var e0 = V4(), e1 = V4(0, 0, 0, 1), e2 = V4(0, 0, 0, 1), e3 = V4(), fog = V4(), bg0 = V4(), bg1 = V4(), bg2 = V4(1, 0, 0, 0) }
struct Inst { var vo: UInt32, io: UInt32, mat: UInt32, pad: UInt32 = 0;   // pad = 1 — снег под предметом
    var r0: V4, r1: V4, r2: V4, tint: V4 }

final class Scene {
    var meshes: [Mesh] = [], mats: [Mat] = [], lights: [Light] = [], cam = Cam(); var items: [(mesh: Int, mat: Int, x: simd_float4x4, tint: V3, mask: UInt32)] = []; var group: [Int: UInt32] = [:]   // номер предмета → 1 снег, 2, 4… подвижная часть
    var shade = V3()   // самая тёмная тень на слое снега: под предметом не должно быть черноты, когда он качается
    var exposure: Float = 1, bloom: Float = 0.06, contrast: Float = 1.0, saturation: Float = 1.0, depth = 14
    func mesh(_ m: Mesh) -> Int { meshes.append(m); return meshes.count - 1 }
    func mat(_ m: Mat) -> Int { mats.append(m); return mats.count - 1 }
    func put(_ mesh: Int, _ mat: Int, _ x: simd_float4x4 = matrix_identity_float4x4, tint: V3 = V3(1, 1, 1), shadow: Bool = true) { items.append((mesh, mat, x, tint, shadow ? 0x3 : 0x2)) }
    func put(_ m: Mesh, _ mt: Int, _ x: simd_float4x4 = matrix_identity_float4x4, tint: V3 = V3(1, 1, 1), shadow: Bool = true) { put(mesh(m), mt, x, tint: tint, shadow: shadow) }
    func putSnow(_ m: Mesh, _ mt: Int, _ x: simd_float4x4 = matrix_identity_float4x4) { group[items.count] = 1; put(m, mt, x) }
    /// Всё, что поставит body, станет отдельным слоем.
    func part(_ g: UInt32, _ body: () -> Void) { let a = items.count; body(); for k in a..<items.count { group[k] = g } }
    func model(_ parts: [(Int, Int)], _ x: simd_float4x4, tint: V3 = V3(1, 1, 1)) { for (a, b) in parts { put(a, b, x, tint: tint) } }
    func camera(_ o: V3, _ at: V3, fov: Float, shift: V2 = V2(0, 0), aperture: Float = 0, focus: Float? = nil) {
        let z = simd_normalize(at - o), x = simd_normalize(simd_cross(z, V3(0, 1, 0))), y = simd_cross(x, z)
        cam.o = V4(o, 0); cam.x = V4(x, 0); cam.y = V4(y, 0); cam.z = V4(z, 0); cam.p = V4(tan(rad(fov) / 2), 0, aperture, focus ?? simd_length(at - o)); cam.q = V4(shift.x, shift.y, 0, 0) }
    /// софтбокс: направление, размер в тангенсах, цвет, наклон
    func soft(_ d: V3, _ w: Float, _ h: Float, _ c: V3, roll: Float = 0, edge: Float = 0.25, disc: Bool = false) {
        let n = simd_normalize(d); var u = abs(n.y) < 0.98 ? simd_normalize(simd_cross(V3(0, 1, 0), n)) : V3(1, 0, 0); var v = simd_cross(n, u); let q = simd_quatf(angle: rad(roll), axis: n); u = q.act(u); v = q.act(v)
        lights.append(Light(dir: V4(n, edge), u: V4(u, w), v: V4(v, h), col: V4(c, disc ? 1 : 0))) }
}

func render(_ s: Scene, _ W: Int, _ H: Int, spp: Int, to path: String) {
    let dev = MTLCreateSystemDefaultDevice()!, q = dev.makeCommandQueue()!
    let src = try! String(contentsOfFile: URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().appendingPathComponent("trace.metal").path, encoding: .utf8)
    let lib: MTLLibrary; do { lib = try dev.makeLibrary(source: src, options: nil) } catch { print("shader:", error); exit(1) }
    let pso = try! dev.makeComputePipelineState(function: lib.makeFunction(name: "trace")!)
    var vb: [Float] = [], ib: [UInt32] = [], off: [(UInt32, UInt32)] = []
    for m in s.meshes { off.append((UInt32(vb.count / 8), UInt32(ib.count))); for k in 0..<m.p.count { vb += [m.p[k].x, m.p[k].y, m.p[k].z, m.n[k].x, m.n[k].y, m.n[k].z, m.uv[k].x, m.uv[k].y] }; ib += m.i }
    let bv = dev.makeBuffer(bytes: vb, length: vb.count * 4)!, bi = dev.makeBuffer(bytes: ib, length: ib.count * 4)!
    func build(_ ds: [MTLAccelerationStructureDescriptor]) -> [MTLAccelerationStructure] { var out: [MTLAccelerationStructure] = []; let cb = q.makeCommandBuffer()!, e = cb.makeAccelerationStructureCommandEncoder()!
        for d in ds { let z = dev.accelerationStructureSizes(descriptor: d); let a = dev.makeAccelerationStructure(size: z.accelerationStructureSize)!; e.build(accelerationStructure: a, descriptor: d, scratchBuffer: dev.makeBuffer(length: max(z.buildScratchBufferSize, 16), options: .storageModePrivate)!, scratchBufferOffset: 0); out.append(a) }
        e.endEncoding(); cb.commit(); cb.waitUntilCompleted(); if let er = cb.error { print("AS:", er); exit(1) }; return out }
    let prim = build(s.meshes.enumerated().map { k, m in let g = MTLAccelerationStructureTriangleGeometryDescriptor(); g.vertexBuffer = bv; g.vertexBufferOffset = Int(off[k].0) * 32; g.vertexStride = 32; g.vertexFormat = .float3; g.indexBuffer = bi; g.indexBufferOffset = Int(off[k].1) * 4; g.indexType = .uint32; g.triangleCount = m.i.count / 3; g.opaque = true; let d = MTLPrimitiveAccelerationStructureDescriptor(); d.geometryDescriptors = [g]; return d })
    var insts: [Inst] = [], desc: [MTLAccelerationStructureInstanceDescriptor] = []
    for (num, it) in s.items.enumerated() { let c = it.x.columns; insts.append(Inst(vo: off[it.mesh].0, io: off[it.mesh].1, mat: UInt32(it.mat), pad: s.group[num] ?? 0, r0: V4(c.0.x, c.1.x, c.2.x, c.3.x), r1: V4(c.0.y, c.1.y, c.2.y, c.3.y), r2: V4(c.0.z, c.1.z, c.2.z, c.3.z), tint: V4(it.tint, 1)))
        var d = MTLAccelerationStructureInstanceDescriptor(); d.accelerationStructureIndex = UInt32(it.mesh); d.mask = it.mask; d.options = .opaque
        d.transformationMatrix = MTLPackedFloat4x3(columns: (MTLPackedFloat3Make(c.0.x, c.0.y, c.0.z), MTLPackedFloat3Make(c.1.x, c.1.y, c.1.z), MTLPackedFloat3Make(c.2.x, c.2.y, c.2.z), MTLPackedFloat3Make(c.3.x, c.3.y, c.3.z))); desc.append(d) }
    let di = MTLInstanceAccelerationStructureDescriptor(); di.instancedAccelerationStructures = prim; di.instanceCount = desc.count; di.instanceDescriptorBuffer = dev.makeBuffer(bytes: desc, length: desc.count * MemoryLayout<MTLAccelerationStructureInstanceDescriptor>.stride)!
    let top = build([di])[0]
    let bInst = dev.makeBuffer(bytes: insts, length: insts.count * MemoryLayout<Inst>.stride)!, bMat = dev.makeBuffer(bytes: s.mats, length: s.mats.count * MemoryLayout<Mat>.stride)!
    var ls = s.lights; if ls.isEmpty { ls = [Light(dir: V4(0, 1, 0, 1), u: V4(1, 0, 0, 0.01), v: V4(0, 0, 1, 0.01), col: V4(0, 0, 0, 0))] }
    let bL = dev.makeBuffer(bytes: ls, length: ls.count * MemoryLayout<Light>.stride)!, acc = dev.makeBuffer(length: W * H * 16)!; memset(acc.contents(), 0, W * H * 16)
    var c = s.cam; c.p.y = Float(W) / Float(H); let per = 8, passes = max(1, spp / per); let t0 = Date()
    for f in 0..<passes { c.r = SIMD4(UInt32(W), UInt32(H), UInt32(ls.count), s.cam.r.w); c.r2 = SIMD4(UInt32(f), UInt32(per), UInt32(s.depth), s.cam.r2.w)
        let cb = q.makeCommandBuffer()!, e = cb.makeComputeCommandEncoder()!; e.setComputePipelineState(pso); e.setBytes(&c, length: MemoryLayout<Cam>.stride, index: 0); e.setBuffer(acc, offset: 0, index: 1); e.setAccelerationStructure(top, bufferIndex: 2); e.setBuffer(bv, offset: 0, index: 3); e.setBuffer(bi, offset: 0, index: 4); e.setBuffer(bInst, offset: 0, index: 5); e.setBuffer(bMat, offset: 0, index: 6); e.setBuffer(bL, offset: 0, index: 7)
        for a in prim { e.useResource(a, usage: .read) }; e.dispatchThreads(MTLSize(width: W, height: H, depth: 1), threadsPerThreadgroup: MTLSize(width: 8, height: 8, depth: 1)); e.endEncoding(); cb.commit(); if f % 4 == 3 || f == passes - 1 { cb.waitUntilCompleted(); if let er = cb.error { print("GPU:", er); exit(1) } } }
    let px = acc.contents().bindMemory(to: V4.self, capacity: W * H); var img = [V3](repeating: V3(), count: W * H); for k in 0..<W * H { let v = px[k]; img[k] = V3(v.x, v.y, v.z) / max(v.w, 1e-6) * s.exposure }
    if c.bg2.y == 2 { for k in 0..<img.count { img[k] = simd_max(img[k], s.shade) } }
    let clear = c.bg2.y > 0, full = Float(passes * per)   // прозрачный фон: в четвёртом канале накоплена непрозрачность
    if s.bloom > 0 && !clear { // мягкое свечение ярких мест, как у объектива
        var g = img.map { simd_max($0 - V3(repeating: 0.9), V3()) }; for v in 0..<g.count { g[v] = simd_min(g[v], V3(repeating: 6)) }
        for rr in [W / 160, W / 50] { let n = max(rr, 1); for _ in 0..<2 { var t = g; for y in 0..<H { var a = V3(); for x in -n...n { a += g[y * W + min(max(x, 0), W - 1)] }; for x in 0..<W { t[y * W + x] = a / Float(2 * n + 1); a += g[y * W + min(x + n + 1, W - 1)] - g[y * W + max(x - n, 0)] } }; g = t; for x in 0..<W { var a = V3(); for y in -n...n { a += t[min(max(y, 0), H - 1) * W + x] }; for y in 0..<H { g[y * W + x] = a / Float(2 * n + 1); a += t[min(y + n + 1, H - 1) * W + x] - t[max(y - n, 0) * W + x] } } }; for k in 0..<img.count { img[k] += g[k] * s.bloom } } }
    var out = [UInt8](repeating: 255, count: W * H * 4); var rg = Rng(7)
    func film(_ x: Float) -> Float { let v = max(x, 0) * 0.62; return min(max((v * (2.51 * v + 0.03)) / (v * (2.43 * v + 0.59) + 0.14), 0), 1) }
    for k in 0..<W * H { let grain = 0.5 + (rg.f() + rg.f() - 1) * 1.5; var v = img[k]; let l = simd_dot(v, V3(0.2126, 0.7152, 0.0722)); v = simd_max(V3(repeating: l) + (v - V3(repeating: l)) * s.saturation, V3()); for ch in 0..<3 { var y = film(v[ch]); y = y <= 0.0031308 ? y * 12.92 : 1.055 * pow(y, 1 / 2.4) - 0.055; y = min(max((y - 0.5) * s.contrast + 0.5, 0), 1); out[k * 4 + ch] = UInt8(min(max(y * 255 + grain, 0), 255)) } }
    if clear { for k in 0..<W * H { let a = min(px[k].w / full, 1); for ch in 0..<3 { out[k * 4 + ch] = UInt8(Float(out[k * 4 + ch]) * a + 0.5) }; out[k * 4 + 3] = UInt8(a * 255 + 0.5) } }
    let cg = CGContext(data: &out, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: (clear ? CGImageAlphaInfo.premultipliedLast : .noneSkipLast).rawValue)!.makeImage()!
    let dst = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil)!; CGImageDestinationAddImage(dst, cg, nil); CGImageDestinationFinalize(dst)
    print(String(format: "%@ %dx%d %d spp, %d об., %.1f с", (path as NSString).lastPathComponent, W, H, passes * per, s.items.count, Date().timeIntervalSince(t0)))
}
