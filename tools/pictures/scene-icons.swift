import simd

/// Значки переключателя времён года: снежинка, цветок вишни, пляжный мяч, кленовый лист. Слой — номер 0…3.
func sceneIcon(_ l: Look) -> Scene {
    let k = Int(l.layer) ?? 0, day = Look(night: false, layer: "all"); if k == 1 { return sceneBlossom(day) }; if k == 2 { return sceneBeachBall(day) }
    let s = Scene()
    if k == 3 { autumnLight(s, day, back: 0.75); s.exposure *= 0.98; s.saturation = 1.30; let F = Forest(s); s.put(s.mesh(mapleLeaf(0.30, 0.6, fine: 3)), s.mat(.matte(V3(0.90, 0.17, 0.035), 0.62, spec: 0.03, tex: 28)), T(0.02, -0.08, 0) * R(10, Z) * R(-14, X) * S(1.10)); s.camera(V3(0, 0, 13), V3(0, 0, 0), fov: 9.4); return s }
    summerLight(s, day, back: 0.60); s.exposure = 0.92; s.saturation = 1.0; let ice = s.mat(.matte(V3(0.88, 0.94, 1.0), 0.20, spec: 0.05, transl: 0.12))
    for a in 0..<6 { let x = R(Float(a) * 60, Z); s.put(tube([V3(0, 0, 0), V3(0, 0.45, 0), V3(0, 0.90, 0)], 16, { _ in 0.088 }), ice, x); s.put(sphere(0.088, 20), ice, x * T(0, 0.90, 0))
        for (y, len) in [(0.40, 0.27), (0.66, 0.22)] as [(Float, Float)] { for q in [Float(-1), 1] { let tip = V3(q * len * 0.80, y + len * 0.62, 0); s.put(tube([V3(0, y, 0), V3(q * len * 0.4, y + len * 0.31, 0), tip], 14, { _ in 0.070 }), ice, x); s.put(sphere(0.070, 18), ice, x * T(tip)) } } }
    s.put(sphere(0.17, 24), ice, S(1, 1, 0.8)); s.camera(V3(0.5, 1.0, 13), V3(0, 0, 0), fov: 9.4); return s
}
