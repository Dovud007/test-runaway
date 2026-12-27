import simd

/// Сугробы окна входа. Кадр привязан к странице: ширина 580 единиц сцены (x от −85 до 495), высота 152.
/// front — снег перед персонажами (строки 478…630), hills — дальние холмы за ними (строки 410…562).
private let el = rad(16), D: Float = 8, SE = sin(el), CE = cos(el)
/// Высота точки на глубине z, которую на странице видно на строке p.
func lift(_ p: Float, _ z: Float) -> Float { let q = (554 - p) / 100 / D; return (q * (D - z * CE) + z * SE) / (CE + q * SE) }
/// Во сколько раз сдвиг от середины кадра на глубине z меньше, чем на глубине персонажей: ближнее кажется крупнее и дальше от центра.
func onPage(_ z: Float) -> Float { (D - 0.4 * SE - z * CE) / D }
func n2(_ x: Float, _ z: Float, _ seed: Float) -> Float { noise3(V3(x + 40, seed, z + 40)) - 0.5 }
/// Камера кадра: сугробы и луг снимаются одинаково, чтобы картинки вставали на одно место страницы.
func pageCamera(_ s: Scene, hills: Bool) { s.camera(V3(0, SE, CE) * D, V3(), fov: 2 * atan(0.76 / D) * 180 / PI, shift: V2(0, hills ? -68 / 76 : 0)) }
/// Наст: длинные застругы вдоль ветра.
private func crust(_ x: Float, _ z: Float) -> Float { let r = 1 - abs(2 * noise3(V3(x * 1.5 + z * 0.8 + 40, 5.3, z * 4.6 - x * 0.5 + 40)) - 1); return r * r * r }

func sceneDrift(_ l: Look) -> Scene {
    let s = Scene(), hills = l.layer == "hills"
    let back: Float = -0.52   // свет чуть сзади: гребни светятся, сторона к нам в мягкой голубой тени
    if l.night {
        s.soft(V3(0.80, 0.52, back), 0.24, 0.24, V3(0.76, 0.86, 1.0) * 17, disc: true)
        s.soft(V3(-0.70, 0.55, 0.60), 0.80, 0.60, V3(0.30, 0.42, 0.86) * 0.30, edge: 0.8)
        s.cam.e0 = V4(0.10, 0.17, 0.42, 0); s.cam.e1 = V4(0.15, 0.24, 0.55, 0.8); s.cam.e2 = V4(0.17, 0.22, 0.42, 0.5); s.exposure = 1.42; s.saturation = 1.08
        s.cam.fog = V4(0.11, 0.20, 0.52, hills ? 0.080 : 0)
    } else {
        s.soft(V3(-0.80, 0.52, back), 0.24, 0.24, V3(1.0, 0.92, 0.78) * 25, disc: true)
        s.soft(V3(0.80, 0.55, 0.50), 0.70, 0.60, V3(0.85, 0.93, 1.0) * 0.30, edge: 0.8)
        s.cam.e0 = V4(0.34, 0.54, 0.98, 0); s.cam.e1 = V4(0.56, 0.74, 1.02, 0.7); s.cam.e2 = V4(0.62, 0.70, 0.82, 0.5); s.exposure = 1.62; s.saturation = 1.26
        s.cam.fog = V4(0.62, 0.98, 1.55, hills ? 0.080 : 0)
    }
    s.bloom = 0; s.contrast = 1.03; s.depth = 18; s.cam.bg2 = V4(1, 3, 0, 0)
    let snow = s.mat(.matte(V3(0.925, 0.930, 0.940), 0.90, spec: 0.02, tex: 20))
    if hills {
        func ridge(_ zc: Float, _ w: Float, _ row: @escaping (Float) -> Float, _ half: Float, _ seed: Float) {
            s.put(surface(700, 260) { u, v in
                let x = mixf(-half, half, u), t = mixf(-0.5, 1, v), z = zc + w * t, top = lift(row(x), zc)
                let y = top - (t < 0 ? 2.2 * t * t * w * 0.5 : (0.30 * t + 0.16 * t * t) * w * 0.42)
                return V3(x, y + 0.10 * w * n2(x * 0.7, z * 0.5, seed) * smooth(0, 0.25, abs(t)) + 0.05 * n2(x * 2.1, z * 1.6, seed + 3) + 0.018 * n2(x * 6, z * 5, seed + 6), z) }, snow) }
        ridge(-9, 5.6, { x in 432 - 11 * sin(x * 0.42 + 2.5) - 7 * sin(x * 0.95 + 0.4) }, 9, 1)
        ridge(-3.4, 3.8, { x in 471 - 7 * sin(x * 0.75 - 0.6) - 4 * sin(x * 1.7 + 1.9) }, 6, 11)
        pageCamera(s, hills: true); return s
    }
    // три намёта один за другим: у каждого пухлый гребень и крутая тенистая сторона к нам
    let crumbs = (0..<6).map { k in s.mesh(ball(1, Float(k) * 1.9 + 3, rough: 3, seg: 14)) }
    func bank(_ zc: Float, _ row: @escaping (Float) -> Float, _ drop: Float, _ seed: Float, _ swing: Float) {
        let m = surface(1300, 520) { u, v in
            let x = mixf(-3.4, 3.4, u), bend = swing * sin(x * 1.25 + seed), t = mixf(-0.55, 1.9, v), z = zc + bend + t
            let top = lift(row(x), zc + bend)
            // гребень: сзади пологий, спереди скругляется и уходит вниз, у подножия снова выполаживается
            let fall = t < 0 ? 0.55 * t * t : drop * (1 - exp(-pow(t / 0.42, 1.7))) + 0.05 * t
            let near = smooth(0.02, 0.5, abs(t))
            var y = top - fall + near * (0.115 * n2(x * 1.25, z * 1.5, seed) + 0.045 * n2(x * 3.0, z * 3.4, seed + 3)) + 0.020 * near * crust(x, z + seed)
            y += 0.0060 * n2(x * 9, z * 9, seed + 5) + 0.0024 * n2(x * 24, z * 24, seed + 7)
            return V3(x, y, z) }
        s.put(m, snow); s.scatter(m, matrix_identity_float4x4, 260, crumbs, snow, seed: Int(seed * 10), size: (0.002, 0.0075), lay: 0.9, sink: 0.55) { p in noise3(V3(p.x * 1.6 + 40, seed, p.z * 1.6 + 40)) > 0.58 }
        // пушистая кромка: рыхлые хлопья на самом гребне
        s.scatter(m, matrix_identity_float4x4, 1500, crumbs, snow, seed: Int(seed * 10) + 1, size: (0.002, 0.0052), lay: 0.9, sink: 0.78) { p in abs(p.z - zc - swing * sin(p.x * 1.25 + seed)) < 0.10 }
    }
    // первый гребень подсыпан к бокам персонажей, а перед лицом оранжевого ниже: рот должен быть виден
    func heap(_ x: Float, _ page: Float, _ w: Float) -> Float { let q = (x * 100 + 205 - page) / w; return exp(-q * q) }
    bank(0.00, { x in 502.5 - 6.5 * heap(x, 28, 34) - 5.0 * heap(x, 279, 22) - 6.5 * heap(x, 392, 42) - 5 * heap(x, -60, 60) - 2.4 * n2(x * 2.6, 0, 7) }, 0.30, 2.0, 0.03)
    bank(1.15, { x in 541 - 15 * sin(x * 1.02 - 2.2) - 5 * sin(x * 2.1 + 0.7) }, 0.34, 5.0, 0.16)
    bank(2.20, { x in 590 + 17 * sin(x * 1.15 - 1.5) - 5 * sin(x * 2.4 + 2.0) }, 0.30, 7.4, 0.14)
    pageCamera(s, hills: false); return s
}
