import SpriteKit

/// What the art hands over to be moved (Art/src/art/campus-motion.js), in tiles, model units and art units.
struct MotionArt {
    /// a map over the tiles, `w` × `h` bytes, row by row along i: how far the coast is, or how far a stream still has to run
    struct Map { var i0, j0, ni, nj: CGFloat, w, h: Int, z: CGFloat, data: Data, lane: Data? }
    struct Train { var rail, half, mouth, z, top, away: CGFloat, stack: CGPoint }
    struct Pump { var at: CGPoint, r: CGFloat, light, dark, rim, hub: SKColor }
    /// a fall from the lip a–b, `drop` down (art units), swinging `out` towards you, over the sprite `on`
    struct Fall { var a, b: CGPoint, drop, out: CGFloat, on: String }
    /// the sea, or the desert's open sand (its map: how far the nearest rock or house is)
    var sea: Map?, sand: Map?, devils: [[CGPoint]] = [], flows: [Map] = [], falls: [Fall] = []
    var wires: [(id: String, pts: [CGPoint])] = [], pump: Pump?, train: Train?
    var rideLights: [(id: String, at: CGPoint, size: CGSize, color: SKColor, alpha: CGFloat)] = []
    var fires: [(at: CGPoint, on: String)] = [], sparks: [(at: CGPoint, on: String)] = []
    var rolls: [(from: CGPoint, to: CGPoint)] = [], jumps: [(kind: String, i: CGFloat, j: CGFloat, z: CGFloat)] = []
    var petals: [CGPoint] = [], bulbs: [(CGPoint, CGPoint)] = []

    init() {}
    init(_ d: [String: Any]) {
        func map(_ a: Any?) -> Map? {
            guard let m = a as? [String: Any], let data = (m["data"] as? String).flatMap({ Data(base64Encoded: $0) }) else { return nil }
            let w = Int(num(m["w"])), h = Int(num(m["h"])), lane = (m["lane"] as? String).flatMap { Data(base64Encoded: $0) }
            guard w > 0, h > 0, data.count == w * h, lane == nil || lane?.count == w * h else { return nil }
            return Map(i0: num(m["i0"]), j0: num(m["j0"]), ni: num(m["ni"]), nj: num(m["nj"]), w: w, h: h, z: num(m["z"]), data: data, lane: lane)
        }
        func color(_ a: Any?) -> SKColor { (a as? String).flatMap(CampusArt.color(hex:)) ?? .white }
        func list(_ k: String) -> [[String: Any]] { d[k] as? [[String: Any]] ?? [] }
        sea = map(d["sea"]); sand = map(d["sand"]); devils = (d["devils"] as? [[Any]] ?? []).map { $0.map(point) }.filter { $0.count > 2 }
        flows = (d["flows"] as? [Any] ?? []).compactMap(map)
        falls = list("falls").map { Fall(a: point($0["a"]), b: point($0["b"]), drop: num($0["drop"]), out: num($0["out"]), on: $0["on"] as? String ?? "") }
        wires = list("wires").map { ($0["id"] as? String ?? "", (($0["pts"] as? [Any]) ?? []).map(point)) }.filter { $0.1.count > 1 }
        if let p = d["pump"] as? [String: Any] { pump = Pump(at: point(p["at"]), r: num(p["r"]), light: color(p["light"]), dark: color(p["dark"]), rim: color(p["rim"]), hub: color(p["hub"])) }
        if let t = d["train"] as? [String: Any] {
            train = Train(rail: num(t["rail"]), half: num(t["half"]), mouth: num(t["mouth"]), z: num(t["z"]), top: num(t["top"]), away: num(t["away"]), stack: point(t["stack"]))
        }
        rideLights = list("rideLights").compactMap { l in
            guard let g = l["g"] as? [Any], g.count >= 6 else { return nil }
            return (l["id"] as? String ?? "", CGPoint(x: num(g[0]), y: num(g[1])), CGSize(width: num(g[2]) * 2, height: num(g[3]) * 2), color(g[4]), num(g[5]))
        }
        fires = list("fires").map { (point($0["at"]), $0["on"] as? String ?? "") }
        sparks = list("sparks").map { (point($0["at"]), $0["on"] as? String ?? "") }
        rolls = (d["rolls"] as? [[Any]] ?? []).compactMap { $0.count == 2 ? (point($0[0]), point($0[1])) : nil }
        for (kind, at) in (d["jumps"] as? [String: [[Any]]] ?? [:]).sorted(by: { $0.key < $1.key }) {
            for a in at where a.count == 3 { jumps.append((kind, num(a[0]), num(a[1]), num(a[2]))) }
        }
        petals = (d["petals"] as? [Any] ?? []).map(point)
        bulbs = (d["bulbs"] as? [[Any]] ?? []).compactMap { $0.count == 2 ? (point($0[0]), point($0[1])) : nil }
    }
}

/// The moving parts of the island on screen, found or made at each repaint.
struct MotionLife {
    typealias Sprite = (node: SKSpriteNode, base: CGPoint, phase: Double)
    var time = SKUniform(name: "u_t", float: 0)
    var sea: SKSpriteNode?, seaShader: SKShader?
    /// what lies over the art: hidden while the Status layer turns the island grey
    var overlay: [SKNode] = []
    var boats: [Sprite] = [], crowns: [Sprite] = [], canopy: [Sprite] = [], crabs: [Sprite] = [], beasts: [Sprite] = []
    var hammock: Sprite?, laundry: SKSpriteNode?
    var wheel: SKNode?
    var beam: SKNode?, beams: [(holder: SKNode, wedge: SKSpriteNode, back: Bool)] = [], beamHome: CGFloat = 0
    var wires: [(pts: [CGPoint], at: [CGFloat], z: [CGFloat], poles: [CGFloat])] = [], pulses: [(node: SKNode, wire: Int, lag: CGFloat, dim: CGFloat)] = []
    struct Wagon { var id: String, node: SKSpriteNode, base: CGPoint, z: CGFloat, j0, j1: CGFloat, shade: SKSpriteNode?, shadeBase: CGPoint, shadeAlpha: CGFloat, lights: [(SKSpriteNode, CGPoint, CGFloat)], crop: SKCropNode }
    var wagons: [Wagon] = [], steam: SKEmitterNode?, still: [SKNode] = []
    var fires: [(glow: SKSpriteNode, phase: Double)] = [], sparks: [SKEmitterNode] = []
    var rolls: [(node: SKSpriteNode, shadow: SKNode, from: CGPoint, to: CGPoint, phase: Double)] = []
    struct Jump { var frames: [SKSpriteNode], i, j, z: CGFloat, big: Bool, every, phase: Double, rings: [SKShapeNode] }
    var jumps: [Jump] = []
    struct Devil { var grains: [(node: SKSpriteNode, up: CGFloat, turn: Double, wide: CGFloat)], dust: [SKSpriteNode], shadow: SKNode, path: [CGPoint], phase: Double }
    var devils: [Devil] = []
    var flies: [Sprite] = [], bulbs: [Sprite] = []
}

/// The sums behind the motion, apart from the scene so they can be tested.
enum CampusMotion {
    /// The train's timetable, 100 s round: it stands at the station, pulls out backwards into its tunnel, is away, and
    /// comes home. 0 at the platform, 1 gone.
    static func train(_ t: Double) -> CGFloat {
        let p = t.truncatingRemainder(dividingBy: 100)
        switch p {
        case ..<30: return 0
        case ..<46: return CGFloat(pow((p - 30) / 16, 2))
        case ..<60: return 1
        case ..<76: return CGFloat(pow((76 - p) / 16, 2))
        default: return 0
        }
    }
    /// The wind: a breath that travels over the island from left to right, -1…1, mostly soft with a gust now and then.
    static func wind(_ t: Double, x: CGFloat) -> CGFloat {
        let a = t * 0.8 - Double(x) * 0.0032, gust = pow(max(0, sin(t * 0.23 - Double(x) * 0.0012)), 3)
        return CGFloat((0.35 + 0.65 * gust) * (sin(a) * 0.7 + sin(a * 2.3 + 1) * 0.3))
    }
    /// A jump out of the water, s 0…1: how far along, how high (0…1) and which of the five poses (nose up … nose down).
    static func leap(_ s: Double) -> (along: CGFloat, up: CGFloat, pose: Int) {
        (CGFloat(s), CGFloat(4 * s * (1 - s)), min(4, max(0, Int(s * 5))))
    }
    /// A 2×2 matrix (rows a b, c d) as turn · stretch · turn: what a node in a node in a node can show.
    static func split(_ a: CGFloat, _ b: CGFloat, _ c: CGFloat, _ d: CGFloat) -> (outer: CGFloat, sx: CGFloat, sy: CGFloat, inner: CGFloat) {
        let e = (a + d) / 2, f = (a - d) / 2, g = (c + b) / 2, h = (c - b) / 2
        let q = hypot(e, h), r = hypot(f, g), p1 = atan2(g, f), p2 = atan2(h, e)
        return ((p2 + p1) / 2, q + r, q - r, (p2 - p1) / 2)
    }
    /// The outline round a few points, in order.
    static func hull(_ pts: [CGPoint]) -> [CGPoint] {
        let p = pts.sorted { $0.x == $1.x ? $0.y < $1.y : $0.x < $1.x }
        guard p.count > 2 else { return p }
        func half(_ list: [CGPoint]) -> [CGPoint] {
            var o: [CGPoint] = []
            for q in list {
                while o.count > 1, (o[o.count - 1].x - o[o.count - 2].x) * (q.y - o[o.count - 2].y) - (o[o.count - 1].y - o[o.count - 2].y) * (q.x - o[o.count - 2].x) <= 0 { o.removeLast() }
                o.append(q)
            }
            o.removeLast(); return o
        }
        return half(p) + half(p.reversed())
    }
    /// Where `d` along a line of points is, and in which piece.
    static func along(_ pts: [CGPoint], _ at: [CGFloat], _ d: CGFloat) -> (p: CGPoint, k: Int) {
        guard let k = at.lastIndex(where: { $0 <= d }), k + 1 < pts.count else { return (pts.last ?? .zero, max(0, pts.count - 2)) }
        let u = (d - at[k]) / max(0.001, at[k + 1] - at[k])
        return (CGPoint(x: pts[k].x + (pts[k + 1].x - pts[k].x) * u, y: pts[k].y + (pts[k + 1].y - pts[k].y) * u), k)
    }
}

/// Every island its own motion (22 Dec). The harbour: waves that wash up the beach, falling water, boats on the swell,
/// palms in the wind, crabs, dolphins, the lighthouse's turning beam. The Wild West: current that runs through the
/// telegraph's wires, a train that leaves through its tunnel and comes home, the wind pump, tumbleweeds, sparks at the
/// smithy. The floating town: water that runs, blossom on the wind, string lights at night. With "Reduce motion" on
/// everything stands as the art drew it.
extension CampusScene {
    // MARK: small textures, in the island's blocks

    /// a white cube seen as the island is: steam, spray, embers
    static let cubeTexture: SKTexture = {
        let w = 32, h = 34, ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        func face(_ pts: [(CGFloat, CGFloat)], _ g: CGFloat) { ctx.setFillColor(CGColor(gray: g, alpha: 1)); ctx.addLines(between: pts.map { CGPoint(x: $0.0, y: $0.1) }); ctx.closePath(); ctx.fillPath() }
        face([(0, 25), (16, 33), (32, 25), (16, 17)], 1); face([(0, 25), (16, 17), (16, 1), (0, 9)], 0.93); face([(16, 17), (32, 25), (32, 9), (16, 1)], 0.82)
        return SKTexture(cgImage: ctx.makeImage()!)
    }()
    static let whiteTexture: SKTexture = {
        let ctx = CGContext(data: nil, width: 4, height: 4, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(CGColor(gray: 1, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: 4, height: 4))
        return SKTexture(cgImage: ctx.makeImage()!)
    }()
    /// a beam of light from the left, thinning out to the right
    static let beamTexture: SKTexture = {
        let w = 256, h = 64; var px = [UInt8](repeating: 0, count: w * h * 4)
        for y in 0..<h { for x in 0..<w {
            let t = Double(x) / Double(w), v = abs(Double(y) + 0.5 - Double(h) / 2) / (Double(h) / 2), half = 0.12 + 0.86 * t
            let a = v < half ? pow(1 - t, 1.25) * pow(1 - v / half, 0.8) : 0, b = UInt8(max(0, min(255, a * 255)))
            for c in 0..<4 { px[(y * w + x) * 4 + c] = b }
        } }
        return SKTexture(data: Data(px), size: CGSize(width: w, height: h))
    }()
    /// A map as a texture: red its value, green its thread; row 0 at the bottom, where v is 0.
    private static func texture(_ m: MotionArt.Map) -> SKTexture {
        var px = [UInt8](repeating: 255, count: m.w * m.h * 4)
        for k in 0..<m.w * m.h { px[k * 4] = m.data[m.data.startIndex + k]; px[k * 4 + 1] = m.lane.map { $0[$0.startIndex + k] } ?? 0; px[k * 4 + 2] = 0 }
        let t = SKTexture(data: Data(px), size: CGSize(width: m.w, height: m.h)); t.filteringMode = .nearest
        return t
    }

    // MARK: the water's shaders: both find the tile under a point of the picture, so the light moves in the island's blocks

    private static let tileUnder = """
        float rnd(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
        float soft(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
            return mix(mix(rnd(i), rnd(i + vec2(1.0, 0.0)), f.x), mix(rnd(i + vec2(0.0, 1.0)), rnd(i + vec2(1.0, 1.0)), f.x), f.y); }
        vec2 tile(vec2 uv, vec4 box, float z) { vec2 a = vec2(box.x + uv.x * box.z, box.y + (1.0 - uv.y) * box.w);
            float s = (a.y + z * 1.08) / 8.0, d = a.x / 16.0; return vec2(s + d, s - d) * 0.5; }
        """
    /// The sea: a swell in rows that roll in and break up, a glint here and there, and along the coast a line of foam
    /// that washes in, runs up and draws back, each stretch of beach in its own time.
    private static let seaSource = tileUnder + """

        void main() {
            vec4 c = texture2D(u_texture, v_tex_coord);
            vec2 ij = tile(v_tex_coord, u_box, u_z), cell = floor(ij * 3.0) / 3.0, uv = (ij - u_map.xy) / u_map.zw;
            float far = 6.4;
            if (uv.x > 0.0 && uv.y > 0.0 && uv.x < 1.0 && uv.y < 1.0) far = texture2D(u_tiles, uv).r * 6.375;
            float a = 0.0, lum = 1.0;
            if (far > 0.01) {
                // the open water: crests, each with its shadow behind
                float bend = soft(cell * 0.09) * 2.6 + soft(cell * 0.33 + 5.0) * 0.5, way = dot(cell, vec2(0.30, 0.72));
                float ph = fract((way * 0.9 + bend - u_t * 0.42) / 3.1416), patchy = soft(cell * vec2(0.16, 0.34) + vec2(u_t * 0.04, 7.0));
                float open = clamp((far - 0.9) / 1.6, 0.0, 1.0);
                if (ph < 0.075 && patchy > 0.6) { a = 0.32 * open; }
                else if (ph < 0.17 && patchy > 0.64) { a = 0.12 * open; }
                else if (ph > 0.9 && patchy > 0.6) { a = 0.10 * open; lum = 0.0; }
                // a glint: one small block that lights up and goes
                vec2 g = floor(ij * 4.0); float r = rnd(g), tw = fract(rnd(g + 3.1) + u_t * 0.16);
                if (r > 0.975 && tw < 0.08) { a = max(a, 0.85 * open * sin(tw * 39.2)); lum = 1.0; }
                // the wash
                float own = soft(cell * 0.12 + 3.0) * 9.0, beat = u_t * 0.62 + own, in1 = 0.5 + 0.5 * cos(beat);
                float front = 0.16 + 1.5 * in1 + 0.34 * (soft(cell * 0.9 + 11.0) - 0.5);
                float wide = 0.16 + 0.26 * (1.0 - in1), back = step(0.0, sin(beat));
                if (far < front + wide && far > front - wide) { a = 0.9 - 0.45 * in1; lum = 1.0; }
                // thin foam left behind the line while the water draws back
                else if (far <= front && far > 0.0 && rnd(cell + floor(own)) > 0.45 + 0.5 * in1) { a = max(a, 0.42 * (1.0 - in1)); lum = 1.0; }
            }
            vec2 e = min(v_tex_coord, 1.0 - v_tex_coord); a *= clamp(min(e.x, e.y) * 14.0, 0.0, 1.0) * u_light;
            gl_FragColor = vec4(mix(vec3(0.03, 0.14, 0.26), u_foam, lum) * a, a) + c * (1.0 - a);
        }
        """
    /// Running water: strokes of light that run along the threads of the stream to where it leaves.
    private static let flowSource = tileUnder + """

        void main() {
            vec2 ij = tile(v_tex_coord, u_box, u_z), uv = (ij - u_map.xy) / u_map.zw;
            float a = 0.0;
            if (uv.x > 0.0 && uv.y > 0.0 && uv.x < 1.0 && uv.y < 1.0) {
                // (the middle of its cell: two threads never mix)
                vec2 n = u_map.zw * 3.0; vec4 m = texture2D(u_tiles, (floor(uv * n) + 0.5) / n);
                float left = m.r * 63.75, lane = m.g;
                if (left > 0.1) {
                    float ph = fract(left * 0.16 + u_t * (0.17 + 0.1 * lane) + lane * 9.0);
                    if (ph < 0.12) a = 0.62; else if (ph < 0.2) a = 0.26;
                    if (fract(lane * 5.0) < 0.35) a *= 0.35;
                }
            }
            gl_FragColor = vec4(u_foam * a, a);
        }
        """
    /// The wind over the desert: long wisps of sand that run low over the ground, thick in a gust, and a paler film where
    /// the gust passes. They thin out before rock and houses.
    private static let sandSource = tileUnder + """

        void main() {
            vec2 ij = tile(v_tex_coord, u_box, u_z), uv = (ij - u_map.xy) / u_map.zw;
            float a = 0.0;
            if (uv.x > 0.0 && uv.y > 0.0 && uv.x < 1.0 && uv.y < 1.0) {
                float open = clamp(texture2D(u_tiles, uv).r * 6.375 / 1.6, 0.0, 1.0);
                if (open > 0.0) {
                    vec2 c = floor(ij * 6.0) / 6.0;
                    // along the wind (to the right on screen) and across it
                    float s = c.x - c.y, t = c.x + c.y, sway = soft(vec2(s * 0.07 - u_t * 0.22, t * 0.09)) * 5.0;
                    float gust = smoothstep(0.42, 0.78, soft(vec2(s * 0.035 - u_t * 0.16, t * 0.05 + 4.0)));
                    float wisp = soft(vec2(s * 0.16 - u_t * 1.5, (t + sway) * 1.35));
                    float fine = soft(vec2(s * 0.5 - u_t * 3.4, (t + sway) * 3.0 + 9.0));
                    a = (smoothstep(0.62, 0.86, wisp) * 0.5 + smoothstep(0.74, 0.9, fine) * 0.4) * gust + gust * 0.07;
                    a *= open;
                }
            }
            vec2 e = min(v_tex_coord, 1.0 - v_tex_coord); a *= clamp(min(e.x, e.y) * 14.0, 0.0, 1.0) * u_light;
            gl_FragColor = vec4(u_foam * a, a);
        }
        """
    private func waterShader(_ source: String, _ m: MotionArt.Map, box: CGRect) -> SKShader {
        let dust = source == Self.sandSource
        let s = SKShader(source: source), foam: vector_float3 = dust ? (artNight ? [0.66, 0.52, 0.47] : [1, 0.93, 0.82]) : artNight ? [0.55, 0.8, 0.95] : [0.96, 1, 1]
        s.uniforms = [motion.time, SKUniform(name: "u_tiles", texture: Self.texture(m)), SKUniform(name: "u_z", float: Float(m.z)),
                      SKUniform(name: "u_box", vectorFloat4: [Float(box.minX), Float(box.minY), Float(box.width), Float(box.height)]),
                      SKUniform(name: "u_map", vectorFloat4: [Float(m.i0), Float(m.j0), Float(m.ni), Float(m.nj)]),
                      SKUniform(name: "u_foam", vectorFloat3: foam), SKUniform(name: "u_light", float: artNight ? (dust ? 0.32 : 0.6) : 1)]
        return s
    }

    // MARK: setting it up

    /// Finds what moves on this island and makes what the art does not draw. Called at each repaint.
    func placeMotion() {
        motion = MotionLife()
        guard let art else { return }
        let m = art.motion, night = art.night
        var named: [String: SKSpriteNode] = [:]
        for n in content.children { if let s = n as? SKSpriteNode, let name = s.name { named[name] = s } }
        func sprites(_ prefix: String) -> [MotionLife.Sprite] {
            named.filter { $0.key.hasPrefix(prefix) }.sorted { $0.key < $1.key }.map { var r = SeededRandom($0.key); return ($0.value, $0.value.position, Double(r.range(0, 60))) }
        }
        func add(_ n: SKNode, z: CGFloat) { n.zPosition = z; content.addChild(n); motion.overlay.append(n) }
        for (k, n) in named where k.hasPrefix("swim:") || k.hasPrefix("roll:") { n.isHidden = true }

        // the water
        if let sea = m.sea, let under = art.under, let node = content.children.first(where: { $0.zPosition == -510 }) as? SKSpriteNode {
            motion.sea = node; motion.seaShader = waterShader(Self.seaSource, sea, box: under.rect)
        }
        for f in m.flows {
            let c = [project(f.i0, f.j0, f.z), project(f.i0 + f.ni, f.j0, f.z), project(f.i0, f.j0 + f.nj, f.z), project(f.i0 + f.ni, f.j0 + f.nj, f.z)]
            let box = CGRect(x: c[2].x, y: c[0].y, width: c[1].x - c[2].x, height: c[3].y - c[0].y)
            let n = place(Self.whiteTexture, box, z: 0); n.shader = waterShader(Self.flowSource, f, box: box)
            add(n, z: -490)
        }
        if let sand = m.sand, let under = art.under {
            let n = place(Self.whiteTexture, under.rect, z: 0); n.shader = waterShader(Self.sandSource, sand, box: under.rect); n.name = "motion:sand"
            add(n, z: -489)
        }
        for (k, d) in m.devils.enumerated() { addDevil(d, k) }
        for f in m.falls { addFall(f, z: (named[f.on]?.zPosition ?? 0) + 0.05, night: night) }

        // what the wind and the swell move
        motion.boats = sprites("boat:"); motion.crowns = sprites("crown:"); motion.canopy = sprites("jungle:"); motion.crabs = sprites("crab:")
        motion.beasts = sprites("horse:") + sprites("cattle:") + sprites("dog") + sprites("vulture:")
        motion.hammock = sprites("hammock").first; motion.laundry = named["laundry"]

        if let p = m.pump { addWheel(p, z: (named["windpump"]?.zPosition ?? 0) + 0.1) }
        addWires(m.wires, named)
        if let t = m.train { addTrain(t, m, named, art) }
        for f in m.fires { addFire(f.at, z: (named[f.on]?.zPosition ?? 0) + 0.1, night: night) }
        for s in m.sparks { addSparks(s.at, z: (named[s.on]?.zPosition ?? 0) + 0.2) }
        for (k, r) in m.rolls.enumerated() {
            guard let n = named["roll:\(k)"] else { continue }
            let sh = Blocky.shadow(16, 8, alpha: 0.22); sh.isHidden = true; content.addChild(sh)
            motion.rolls.append((n, sh, r.from, r.to, Double(k) * 21))
        }
        for (k, j) in m.jumps.enumerated() {
            let frames = (0..<5).compactMap { named["swim:\(j.kind):\($0)"]?.copy() as? SKSpriteNode }
            guard frames.count == 5 else { continue }
            for f in frames { f.name = nil; f.isHidden = true; content.addChild(f) }
            let big = j.kind == "dolphin", rings = (0..<2).map { _ in
                let r = SKShapeNode(ellipseOf: CGSize(width: (big ? 26 : 13) * px, height: (big ? 13 : 6.5) * px))
                r.fillColor = .clear; r.strokeColor = SKColor(white: 1, alpha: night ? 0.5 : 0.9); r.lineWidth = 1.4 * px; r.isHidden = true
                r.zPosition = -470; content.addChild(r); motion.overlay.append(r); return r
            }
            motion.jumps.append(.init(frames: frames, i: j.i, j: j.j, z: j.z, big: big, every: big ? 23 : 11, phase: Double(k) * 5.3 + (big ? 14 : 4), rings: rings))
        }
        addBeam(named)
        for p in m.petals { addPetals(p) }
        if night {
            for (k, b) in m.bulbs.enumerated() {
                for q in 1..<6 {
                    let u = CGFloat(q) / 6, g = glow(CGPoint(x: b.0.x + (b.1.x - b.0.x) * u, y: b.0.y + (b.1.y - b.0.y) * u + 4), size: CGSize(width: 26, height: 26),
                                                     color: [SKColor(red: 1, green: 0.45, blue: 0.58, alpha: 1), SKColor(red: 0.45, green: 0.85, blue: 1, alpha: 1), SKColor(red: 0.55, green: 1, blue: 0.6, alpha: 1)][(k + q) % 3])
                    add(g, z: 2850); motion.bulbs.append((g, g.position, Double(k * 5 + q) * 1.7))
                }
            }
            addFlies(art)
        }
        paintMotion()
    }

    /// Water that falls: strokes that let go along the lip and gather speed, and small blocks of spray where they land.
    private func addFall(_ f: MotionArt.Fall, z: CGFloat, night: Bool) {
        let n = max(2, Int(hypot(f.b.x - f.a.x, f.b.y - f.a.y) / 9)), time = 0.95 * (f.drop / 75).squareRoot(), v0 = 0.35 * f.drop / time
        let white = night ? SKColor(red: 0.66, green: 0.82, blue: 1, alpha: 1) : .white
        for k in 0..<n {
            let u = (CGFloat(k) + 0.5) / CGFloat(n), e = SKEmitterNode()
            e.particleTexture = Self.whiteTexture; e.particleSize = CGSize(width: 1.7 * px, height: 9 * px); e.particleScaleRange = 0.5
            e.particleBirthRate = 13; e.particleLifetime = time * 0.94
            let vx = -f.out * 2 / time, vy = v0 + f.out / time
            e.emissionAngle = atan2(-vy, vx); e.particleSpeed = hypot(vx, vy) * px; e.particleSpeedRange = 5 * px
            e.yAcceleration = -2 * (f.drop - v0 * time) / (time * time) * px
            e.particlePositionRange = CGVector(dx: 8 * px, dy: 3 * px)
            e.particleColor = white; e.particleColorBlendFactor = 1; e.particleAlpha = 0.75; e.particleAlphaRange = 0.3
            e.position = scenePoint(CGPoint(x: f.a.x + (f.b.x - f.a.x) * u, y: f.a.y + (f.b.y - f.a.y) * u + 2))
            addEmitter(e, z: z)
        }
        let e = Self.puffs(px: px); e.particleColor = white
        e.particleBirthRate = 26; e.particleLifetime = 0.8; e.particleLifetimeRange = 0.3
        e.particleSize = CGSize(width: 5 * px, height: 5.4 * px); e.particleScale = 0.9; e.particleScaleRange = 0.5; e.particleScaleSpeed = -0.7
        e.emissionAngle = .pi / 2; e.emissionAngleRange = 1.6; e.particleSpeed = 26 * px; e.particleSpeedRange = 14 * px; e.yAcceleration = -52 * px
        e.particlePositionRange = CGVector(dx: abs(f.b.x - f.a.x) * 1.1 * px, dy: 8 * px); e.particleAlpha = 0.9; e.particleAlphaSpeed = -0.6
        e.position = scenePoint(CGPoint(x: (f.a.x + f.b.x) / 2 - f.out * 2, y: (f.a.y + f.b.y) / 2 + f.drop + f.out))
        addEmitter(e, z: z + 0.1)
    }

    /// A dust devil: grains of sand on a turning funnel that wanders over the open desert, comes up, and falls apart.
    private func addDevil(_ path: [CGPoint], _ k: Int) {
        var r = SeededRandom("devil\(k)"), grains: [(node: SKSpriteNode, up: CGFloat, turn: Double, wide: CGFloat)] = []
        for q in 0..<130 {
            let up = pow(CGFloat(q) / 130, 1.25), size = (2.4 + 3.4 * up + r.range(0, 1.8)) * px, n = SKSpriteNode(texture: Self.cubeTexture, size: CGSize(width: size, height: size * 1.06))
            n.color = [SKColor(red: 1, green: 0.95, blue: 0.86, alpha: 1), SKColor(red: 0.76, green: 0.52, blue: 0.38, alpha: 1), SKColor(red: 0.92, green: 0.77, blue: 0.6, alpha: 1)][q % 3]
            if artNight { n.color = n.color.blended(withFraction: 0.6, of: SKColor(red: 0.3, green: 0.27, blue: 0.42, alpha: 1)) ?? n.color }
            n.colorBlendFactor = 1; n.isHidden = true; content.addChild(n); motion.overlay.append(n)
            grains.append((n, up, Double(r.range(0, 6.28)), r.range(0.75, 1.15)))
        }
        // the dust between the grains, and a soft shadow
        func haze(_ c: SKColor, _ w: CGFloat, _ h: CGFloat) -> SKSpriteNode {
            let n = SKSpriteNode(texture: Self.glowTexture, size: CGSize(width: w * px, height: h * px)); n.color = c; n.colorBlendFactor = 1; n.isHidden = true
            content.addChild(n); motion.overlay.append(n); return n
        }
        let shadow = haze(SKColor(red: 0.2, green: 0.1, blue: 0.1, alpha: 1), 74, 34)
        let dust = (0..<4).map { q in haze(artNight ? SKColor(red: 0.5, green: 0.42, blue: 0.48, alpha: 1) : SKColor(red: 0.95, green: 0.82, blue: 0.67, alpha: 1), [46, 40, 58, 78][q], [34, 60, 66, 60][q]) }
        motion.devils.append(.init(grains: grains, dust: dust, shadow: shadow, path: path, phase: Double(k) * 31 + 4))
    }

    static func puffs(px: CGFloat) -> SKEmitterNode {
        let e = SKEmitterNode(); e.particleTexture = cubeTexture; e.particleColorBlendFactor = 1; e.particleColor = .white
        return e
    }
    private func addEmitter(_ e: SKEmitterNode, z: CGFloat, warm: Double = 3) {
        let h = emitterHolder(z: z); h.addChild(e); e.advanceSimulationTime(warm)
        chimneys.append(e); motion.overlay.append(h)
    }

    /// The wind pump's wheel: it stands in the plane of a front, so it is a round wheel in a node that slants it.
    private func addWheel(_ p: MotionArt.Pump, z: CGFloat) {
        let m = CampusMotion.split(1, 0, -0.5, 1.08), outer = SKNode(), mid = SKNode(), wheel = SKNode()
        outer.position = scenePoint(p.at); outer.zPosition = z; outer.zRotation = m.outer
        mid.xScale = m.sx * px; mid.yScale = m.sy * px; mid.zRotation = 0; wheel.zRotation = m.inner
        for (pick, col) in [(0, p.light), (1, p.dark)] {
            let path = CGMutablePath()
            for k in stride(from: pick, to: 14, by: 2) {
                let a = CGFloat(k) / 14 * 2 * .pi
                path.addLines(between: [(-0.05, 5), (0.1, 5), (0.17, p.r), (-0.15, p.r)].map { CGPoint(x: cos(a + $0.0) * $0.1, y: sin(a + $0.0) * $0.1) }); path.closeSubpath()
            }
            let n = SKShapeNode(path: path); n.fillColor = col; n.strokeColor = .clear; wheel.addChild(n)
        }
        let rim = SKShapeNode(circleOfRadius: 13); rim.fillColor = .clear; rim.strokeColor = p.rim; rim.lineWidth = 0.9; rim.zPosition = 0.01; wheel.addChild(rim)
        let hub = SKShapeNode(rectOf: CGSize(width: 4, height: 4)); hub.fillColor = p.hub; hub.strokeColor = .clear; hub.zPosition = 0.02; wheel.addChild(hub)
        mid.addChild(wheel); outer.addChild(mid); content.addChild(outer)
        motion.wheel = wheel; wheel.userData = ["home": m.inner]
    }

    /// The telegraph: each wire from the Server room to the far pole as one line, and sparks of current that run along it.
    private func addWires(_ list: [(id: String, pts: [CGPoint])], _ named: [String: SKSpriteNode]) {
        for chain in ["0t", "1t", "0b"] {
            let q = String(chain.first!)
            let pieces = list.filter { $0.id == "wire:in" + q && chain.hasSuffix("t") } + list.filter { $0.id.hasSuffix(":" + chain) }.sorted { $0.id < $1.id }
            var pts: [CGPoint] = [], z: [CGFloat] = [], poles: [Int] = []
            for p in pieces {
                let own = (named[p.id]?.zPosition ?? 0) + 0.3
                if !pts.isEmpty { poles.append(pts.count - 1) }
                for (k, a) in p.pts.enumerated() where pts.isEmpty || k > 0 { pts.append(scenePoint(a)); z.append(own) }
            }
            guard pts.count > 2 else { continue }
            var at: [CGFloat] = [0]
            for k in 1..<pts.count { at.append(at[k - 1] + hypot(pts[k].x - pts[k - 1].x, pts[k].y - pts[k - 1].y)) }
            motion.wires.append((pts, at, z, poles.map { at[$0] }))
        }
        let cyan = SKColor(red: 0.45, green: 0.95, blue: 1, alpha: 1), violet = SKColor(red: 0.74, green: 0.6, blue: 1, alpha: 1)
        for w in motion.wires.indices {
            for n in 0..<3 {
                for tail in 0..<5 {
                    let node = SKNode(), dim = 1 - CGFloat(tail) * 0.2
                    let core = SKSpriteNode(color: tail == 0 ? .white : cyan, size: CGSize(width: (3 - CGFloat(tail) * 0.35) * px, height: (3 - CGFloat(tail) * 0.35) * px)); core.blendMode = .alpha
                    node.addChild(core)
                    if tail < 2 { let g = glow(.zero, size: CGSize(width: 26, height: 26), color: w == 1 ? violet : cyan); g.alpha = 0.8; g.name = "glow"; node.addChild(g) }
                    content.addChild(node); motion.overlay.append(node)
                    motion.pulses.append((node, w, CGFloat(n) / 3 + CGFloat(w) * 0.13, dim)); node.userData = ["tail": tail]
                }
            }
        }
    }

    /// The train: its wagons with their shadows and lights, the hole it leaves through as a mask, its steam.
    private func addTrain(_ t: MotionArt.Train, _ m: MotionArt, _ named: [String: SKSpriteNode], _ art: CampusArt) {
        // all that stands before the tunnel's mouth, seen through its opening
        let open: [CGPoint] = [t.mouth, t.mouth + 70].flatMap { j in [t.rail - t.half, t.rail + t.half].flatMap { i in [t.z - 2, t.z + t.top].map { scenePoint(project(i, j, $0)) } } }
        for (id, n) in named.filter({ $0.key.hasPrefix("train:") }).sorted(by: { $0.key < $1.key }) {
            guard let b = art.boxes.first(where: { $0.id == id }) else { continue }
            let mask = SKShapeNode(); let path = CGMutablePath(); path.addLines(between: CampusMotion.hull(open)); path.closeSubpath()
            mask.path = path; mask.fillColor = .white; mask.strokeColor = .clear
            let crop = SKCropNode(); crop.maskNode = mask; crop.zPosition = n.zPosition; content.addChild(crop)
            let lights: [(SKSpriteNode, CGPoint, CGFloat)] = m.rideLights.filter { $0.id == id }.map { l in
                let g = glow(l.at, size: l.size, color: l.color); g.alpha = l.alpha; g.zPosition = 2990; g.blendMode = .screen; content.addChild(g); motion.overlay.append(g)
                return (g, g.position, l.alpha)
            }
            let shade = named["shade:" + id]
            motion.wagons.append(.init(id: id, node: n, base: n.position, z: n.zPosition, j0: b.j0, j1: b.j1, shade: shade, shadeBase: shade?.position ?? .zero, shadeAlpha: shade?.alpha ?? 0, lights: lights, crop: crop))
        }
        let top = (motion.wagons.map(\.z).max() ?? 0) + 1
        named["tunnel:front"]?.zPosition = top + 0.5
        motion.still = ["steam:stack", "steam:cylinder"].compactMap { named[$0] }
        let e = Self.puffs(px: px), trail = SKNode(); trail.zPosition = top; content.addChild(trail); motion.overlay.append(trail)
        e.targetNode = trail
        e.particleColor = artNight ? SKColor(red: 0.62, green: 0.62, blue: 0.78, alpha: 1) : SKColor(red: 1, green: 0.98, blue: 0.96, alpha: 1)
        e.particleSize = CGSize(width: 9 * px, height: 9.6 * px); e.particleScale = 0.7; e.particleScaleRange = 0.35; e.particleScaleSpeed = 0.75
        e.particleLifetime = 2.8; e.particleLifetimeRange = 0.8; e.particleAlpha = 0.85; e.particleAlphaSpeed = -0.3; e.particleBirthRate = 5
        e.emissionAngle = .pi / 2; e.emissionAngleRange = 0.25; e.particleSpeed = 24 * px; e.particleSpeedRange = 6 * px; e.xAcceleration = 5 * px
        e.position = scenePoint(t.stack); content.addChild(e); chimneys.append(e); motion.steam = e
    }

    private func addFire(_ at: CGPoint, z: CGFloat, night: Bool) {
        // flames as small blocks that rise and shrink, embers now and then, and the light they throw
        for (rate, col, w, up, life) in [(CGFloat(16), SKColor(red: 0.93, green: 0.36, blue: 0.16, alpha: 1), CGFloat(5.5), CGFloat(17), CGFloat(0.7)), (10, SKColor(red: 1, green: 0.62, blue: 0.36, alpha: 1), 3.6, 20, 0.6), (2.4, SKColor(red: 1, green: 0.5, blue: 0.25, alpha: 1), 1.6, 26, 1.9)] {
            let e = Self.puffs(px: px); e.particleColor = col; e.particleBirthRate = rate; e.particleLifetime = life; e.particleLifetimeRange = life * 0.4
            e.particleSize = CGSize(width: w * px, height: w * 1.06 * px); e.particleScaleSpeed = -0.8 / life; e.particleScaleRange = 0.3
            e.emissionAngle = .pi / 2; e.emissionAngleRange = 0.5; e.particleSpeed = up * px; e.particleSpeedRange = up * 0.4 * px; e.particlePositionRange = CGVector(dx: 6 * px, dy: 2 * px)
            e.particleAlpha = 0.95; e.position = scenePoint(CGPoint(x: at.x, y: at.y + 6)); addEmitter(e, z: z)
        }
        let s = Self.puffs(px: px); s.particleColor = SKColor(white: night ? 0.5 : 0.8, alpha: 1); s.particleBirthRate = 1.6; s.particleLifetime = 4.5; s.particleSize = CGSize(width: 5 * px, height: 5.3 * px)
        s.particleScaleSpeed = 0.35; s.emissionAngle = .pi / 2; s.particleSpeed = 15 * px; s.particleSpeedRange = 4 * px; s.xAcceleration = 2.4 * px; s.particleAlpha = 0.36; s.particleAlphaSpeed = -0.085
        s.position = scenePoint(CGPoint(x: at.x, y: at.y - 10)); addEmitter(s, z: z + 0.05, warm: 5)
        let g = glow(CGPoint(x: at.x, y: at.y + 6), size: CGSize(width: night ? 170 : 60, height: night ? 100 : 40), color: SKColor(red: 1, green: 0.42, blue: 0.2, alpha: 1)); g.zPosition = 2980
        content.addChild(g); motion.overlay.append(g); motion.fires.append((g, Double(motion.fires.count) * 2.1))
    }

    private func addSparks(_ at: CGPoint, z: CGFloat) {
        let e = SKEmitterNode(); e.particleTexture = Self.whiteTexture; e.particleSize = CGSize(width: 1.8 * px, height: 1.8 * px)
        e.particleColor = SKColor(red: 1, green: 0.62, blue: 0.3, alpha: 1); e.particleColorBlendFactor = 1
        e.particleBirthRate = 0; e.particleLifetime = 0.55; e.particleLifetimeRange = 0.25; e.emissionAngle = .pi / 2; e.emissionAngleRange = 2.4
        e.particleSpeed = 52 * px; e.particleSpeedRange = 30 * px; e.yAcceleration = -150 * px; e.particleAlpha = 1; e.particleAlphaSpeed = -1.2
        e.position = scenePoint(at); addEmitter(e, z: z, warm: 0); motion.sparks.append(e)
    }

    /// The lighthouse's light, only while something waits for you: a long beam and a short one opposite, turning. The art's
    /// own beam is for the still picture.
    private func addBeam(_ named: [String: SKSpriteNode]) {
        guard art?.theme == .harbour, let painted = named["beam"], let lamp = art?.lamp else { return }
        motion.beam = painted; motion.beamHome = named["fountain"]?.zPosition ?? 0
        for (len, back) in [(CGFloat(artNight ? 640 : 460), false), (CGFloat(artNight ? 360 : 260), true)] {
            let holder = SKNode(), wedge = SKSpriteNode(texture: Self.beamTexture)
            wedge.anchorPoint = CGPoint(x: 0, y: 0.5); wedge.size = CGSize(width: len * px, height: len * 0.34 * px)
            wedge.color = Self.wait; wedge.colorBlendFactor = 1; wedge.blendMode = artNight ? .add : .alpha
            holder.position = scenePoint(lamp); holder.yScale = 0.5; holder.addChild(wedge); content.addChild(holder)
            motion.overlay.append(holder); motion.beams.append((holder, wedge, back))
        }
    }

    private func addPetals(_ at: CGPoint) {
        let e = SKEmitterNode(); e.particleTexture = Self.whiteTexture; e.particleSize = CGSize(width: 2.2 * px, height: 1.6 * px)
        e.particleColor = artNight ? SKColor(red: 0.55, green: 0.42, blue: 0.62, alpha: 1) : SKColor(red: 1, green: 0.72, blue: 0.84, alpha: 1); e.particleColorBlendFactor = 1
        e.particleBirthRate = 1.5; e.particleLifetime = 6; e.particleLifetimeRange = 2; e.particlePositionRange = CGVector(dx: 30 * px, dy: 16 * px)
        e.emissionAngle = -0.5; e.emissionAngleRange = 0.6; e.particleSpeed = 11 * px; e.particleSpeedRange = 6 * px; e.xAcceleration = 1.6 * px; e.yAcceleration = -0.6 * px
        e.particleRotationSpeed = 1.6; e.particleRotationRange = 3; e.particleAlpha = 0.95; e.particleAlphaSpeed = -0.14
        e.position = scenePoint(at); addEmitter(e, z: 2700, warm: 8)
    }

    /// Fireflies, mint (yellow is for what waits for you): over the pond in town, at the edge of the jungle in the harbour.
    private func addFlies(_ art: CampusArt) {
        let c: (CGPoint, CGFloat, CGFloat)? = switch art.theme {
        case .town: (project(15, 36, 14), 150, 70)
        case .harbour: (CGPoint(x: -520, y: 980), 240, 110)
        case .western: nil
        }
        guard let (mid, rx, ry) = c else { return }
        var r = SeededRandom("flies" + art.theme.rawValue)
        for _ in 0..<14 {
            let g = glow(CGPoint(x: mid.x + r.range(-rx, rx), y: mid.y + r.range(-ry, ry)), size: CGSize(width: 13, height: 13), color: SKColor(red: 0.6, green: 1, blue: 0.72, alpha: 1))
            let dot = SKSpriteNode(color: SKColor(red: 0.86, green: 1, blue: 0.9, alpha: 1), size: CGSize(width: 1.6 * px, height: 1.6 * px)); g.addChild(dot)
            g.zPosition = 2800; content.addChild(g); motion.overlay.append(g); motion.flies.append((g, g.position, Double(r.range(0, 60))))
        }
    }

    // MARK: aids for window shots

    /// Sets the island's own clock, to see the train on its way.
    public func setMotionClock(_ t: Double) { clock = t }
    /// The camera on a tile, at a share of the home view.
    public func look(i: Double, j: Double, scale: Double) {
        cam.removeAllActions(); cam.setScale(homeScale * scale); cam.position = scenePoint(project(i, j))
    }

    // MARK: moving it

    /// The sea's shader, and what lies over the art, on or off with the Status layer (it turns the whole island grey and
    /// takes every sprite's shader).
    func paintMotion() {
        let on = !life.layerOn
        if on { motion.sea?.shader = motion.seaShader }
        for n in motion.overlay { n.isHidden = !on }
        if on, let art {
            // (the flows' own shader went with the grey: make them again)
            var flows = art.motion.flows.makeIterator()
            for n in motion.overlay where n.zPosition == -490 {
                guard let f = flows.next(), let s = n as? SKSpriteNode, s.shader == nil || s.shader === Self.mapShader else { continue }
                s.shader = waterShader(Self.flowSource, f, box: CGRect(x: s.frame.minX / px, y: -s.frame.maxY / px, width: s.frame.width / px, height: s.frame.height / px))
            }
            if let sand = art.motion.sand, let u = art.under, let n = motion.overlay.first(where: { $0.name == "motion:sand" }) as? SKSpriteNode, n.shader == nil || n.shader === Self.mapShader {
                n.shader = waterShader(Self.sandSource, sand, box: u.rect)
            }
        }
        if animationsEnabled { moveMotion(clock) } else { holdMotion() }
    }

    /// Everything as the art drew it (Reduce motion).
    func holdMotion() {
        motion.beam?.isHidden = false; for b in motion.beams { b.holder.isHidden = true }
        for n in motion.still { n.isHidden = false }
        motion.steam?.particleBirthRate = 0
        for p in motion.pulses { p.node.isHidden = true }
        for d in motion.devils { for n in [d.shadow] + d.dust { n.isHidden = true }; for g in d.grains { g.node.isHidden = true } }
    }

    func moveMotion(_ t: Double) {
        guard let art else { return }
        let u = px, grey = life.layerOn
        motion.time.floatValue = Float(t.truncatingRemainder(dividingBy: 7200))

        for b in motion.boats {
            // on the swell: up and down, a slow roll about its keel; the sailboats lean and drift a little on their anchors
            let x = t + b.phase, sail = b.node.size.height > 60 * u, w = b.node.size.width, h = b.node.size.height
            let lift = CGFloat(sin(x * 1.05)) * 1.1 * u, a = CGFloat(sin(x * 0.8 + 1)) * (sail ? 0.022 : 0.014), drift = sail ? CGFloat(sin(x * 0.09)) * 14 * u : 0
            turn(b.node, b.base, about: CGPoint(x: w / 2, y: -h * 0.94), by: a, moved: CGPoint(x: -drift, y: lift - drift * 0.5))
        }
        for c in motion.crowns {
            let g = CampusMotion.wind(t, x: c.base.x / u)
            turn(c.node, c.base, about: CGPoint(x: c.node.size.width / 2, y: -c.node.size.height * 0.62), by: -g * 0.075, moved: CGPoint(x: g * 1.6 * u, y: 0))
        }
        // a gust you can see go over the jungle's crowns
        for c in motion.canopy { c.node.position.x = c.base.x + CampusMotion.wind(t, x: (c.base.x + c.node.size.width / 2) / u) * 1.1 * u }
        for c in motion.crabs {
            // a scuttle to one side, a stop, and back
            let k = (t + c.phase).truncatingRemainder(dividingBy: 8.4), run = { (a: Double) in CGFloat(min(1, max(0, (k - a) / 0.8))) }
            let s = run(1) - run(5.2), going = (1...1.8).contains(k) || (5.2...6).contains(k)
            c.node.position = CGPoint(x: c.base.x + (s * 2 - 1) * 9 * u, y: c.base.y + (going ? CGFloat(abs(sin(k * 26))) * 1.1 * u : 0))
        }
        for b in motion.beasts {
            // it breathes; now and then it shifts its weight
            let x = t + b.phase, s = 1 + 0.014 * CGFloat(sin(x * 1.7)), k = x.truncatingRemainder(dividingBy: 9)
            b.node.yScale = s
            b.node.position = CGPoint(x: b.base.x + (k < 0.5 ? CGFloat(sin(k / 0.5 * .pi)) * 0.9 * u : 0), y: b.base.y + b.node.size.height * (1 - 1 / s))
        }
        if let h = motion.hammock { turn(h.node, h.base, about: CGPoint(x: h.node.size.width / 2, y: h.node.size.height * 0.5), by: CGFloat(sin(t * 1.15)) * 0.045) }
        if let l = motion.laundry {
            // the line holds, the cloth swings
            let g = Float(CampusMotion.wind(t, x: l.position.x / u)), cols = 6
            var from: [vector_float2] = [], to: [vector_float2] = []
            for r in 0...2 { for c in 0...cols {
                let p = vector_float2(Float(c) / Float(cols), Float(r) / 2), loose: Float = c == 0 || c == cols ? 0 : 1 - p.y
                from.append(p); to.append(p + [loose * (g * 0.09 + 0.02 * sin(Float(t) * 2.6 + Float(c))), loose * 0.03 * sin(Float(t) * 2.1 + Float(c) * 1.3)])
            } }
            l.warpGeometry = SKWarpGeometryGrid(columns: cols, rows: 2, sourcePositions: from, destinationPositions: to)
        }
        if let w = motion.wheel { w.zRotation = (w.userData?["home"] as? CGFloat ?? 0) + CGFloat(1.25 * t + 2.2 * sin(t * 0.23)) }

        moveCurrent(t, grey: grey)
        moveTrain(t, art, grey: grey)
        moveBeam(t, grey: grey)
        for f in motion.fires {
            let x = t * 1.0 + f.phase, v = 0.72 + 0.14 * sin(x * 9.1) + 0.1 * sin(x * 15.7 + 1) + 0.06 * sin(x * 23)
            f.glow.alpha = CGFloat(v) * (artNight ? 0.62 : 0.3)
        }
        for s in motion.sparks {
            // three blows on the anvil, a pause
            let k = t.truncatingRemainder(dividingBy: 5.4), hit = k < 3 && k.truncatingRemainder(dividingBy: 1) < 0.09
            s.particleBirthRate = hit ? 170 : 0
        }
        moveRolls(t, art, grey: grey); moveJumps(t, grey: grey); moveDevils(t, art, grey: grey)
        for f in motion.flies {
            let x = t * 0.5 + f.phase, blink = max(0, sin(t * 1.3 + f.phase * 3))
            f.node.position = CGPoint(x: f.base.x + CGFloat(sin(x) + 0.5 * sin(x * 2.3)) * 13 * u, y: f.base.y + CGFloat(cos(x * 1.3)) * 8 * u); f.node.alpha = CGFloat(blink * blink)
        }
        for b in motion.bulbs { b.node.alpha = CGFloat(0.42 + 0.3 * sin(t * 1.5 + b.phase)) }
    }

    /// A sprite (anchored top left) turned by `a` about a point of its own (from its top left corner).
    private func turn(_ n: SKSpriteNode, _ base: CGPoint, about p: CGPoint, by a: CGFloat, moved: CGPoint = .zero) {
        let c = cos(a), s = sin(a)
        n.zRotation = a
        n.position = CGPoint(x: base.x + p.x - (p.x * c - p.y * s) + moved.x, y: base.y + p.y - (p.x * s + p.y * c) + moved.y)
    }

    /// The current: a few sparks a wire, quicker and more of them while a deploy runs. At a pole each flares up.
    private func moveCurrent(_ t: Double, grey: Bool) {
        let busy = life.streaming
        for p in motion.pulses {
            let w = motion.wires[p.wire], len = w.at.last ?? 1, tail = CGFloat(p.node.userData?["tail"] as? Int ?? 0)
            // (over the ends: a gap before the next one sets out)
            let run = len + 260 * px, speed: CGFloat = (busy ? 330 : 190) * px
            let d = (CGFloat(t) * speed + p.lag * run).truncatingRemainder(dividingBy: run) - tail * 6 * px
            let extra = !busy && Int((p.lag - CGFloat(p.wire) * 0.13) * 3 + 0.5) == 2
            p.node.isHidden = grey || extra || d < 0 || d > len
            if p.node.isHidden { continue }
            let (q, k) = CampusMotion.along(w.pts, w.at, d), near = w.poles.map { abs($0 - d) }.min() ?? 1e6, flare = max(0, 1 - near / (14 * px))
            p.node.position = q; p.node.zPosition = w.z[min(k + 1, w.z.count - 1)] + (flare > 0 ? 3 : 0); p.node.alpha = p.dim
            p.node.childNode(withName: "glow")?.setScale(1 + flare * 1.3)
        }
    }

    private func moveTrain(_ t: Double, _ art: CampusArt, grey: Bool) {
        guard let tr = art.motion.train else { return }
        let s = CampusMotion.train(t), shift = -s * tr.away, going = s > 0 && s < 1
        let by = CGPoint(x: -shift * 16 * px, y: -shift * 8 * px)
        for w in motion.wagons {
            let a = w.j0 + shift, b = w.j1 + shift, gone = b <= tr.mouth, cut = !gone && a < tr.mouth
            // a hair of rattle while it rides
            let jolt = going ? CGFloat(sin(t * 21 + Double(w.j0))) * 0.35 * px : 0
            if cut != (w.node.parent === w.crop) { w.node.removeFromParent(); w.node.zPosition = cut ? 0 : w.z; (cut ? w.crop : content).addChild(w.node) }
            w.node.isHidden = gone; w.crop.isHidden = !cut
            w.node.position = CGPoint(x: w.base.x + by.x, y: w.base.y + by.y + jolt)
            if let sh = w.shade { sh.position = CGPoint(x: w.shadeBase.x + by.x, y: w.shadeBase.y + by.y); sh.alpha = gone ? 0 : w.shadeAlpha * min(1, max(0, (a - tr.mouth) / 3)) }
            for l in w.lights { l.0.position = CGPoint(x: l.1.x + by.x, y: l.1.y + by.y); l.0.alpha = cut || gone ? 0 : l.2 }
        }
        for n in motion.still { n.isHidden = true }
        if let e = motion.steam {
            let at = scenePoint(tr.stack); e.position = CGPoint(x: at.x + by.x, y: at.y + by.y)
            let j = 94.4 + shift
            e.particleBirthRate = grey || j < tr.mouth ? 0 : going ? 13 : 4.5
        }
    }

    private func moveBeam(_ t: Double, grey: Bool) {
        guard let painted = motion.beam else { return }
        painted.isHidden = true
        for b in motion.beams {
            let a = CGFloat(-t * 2 * .pi / 9) + (b.back ? .pi : 0), up = sin(a)
            b.wedge.zRotation = a; b.holder.isHidden = grey
            // turned away from you it shines behind its own tower
            b.holder.zPosition = up > 0 ? motion.beamHome - 0.3 : 2950
            b.wedge.alpha = (artNight ? 0.62 : 0.5) * (b.back ? 0.75 : 1) * (0.8 - 0.2 * up)
        }
    }

    /// Tumbleweeds: one crosses the street on the wind, hopping and turning, and is gone; a while later the next.
    private func moveRolls(_ t: Double, _ art: CampusArt, grey: Bool) {
        for r in motion.rolls {
            let every = 42.0, k = (t + r.phase).truncatingRemainder(dividingBy: every) / 17
            r.node.isHidden = k > 1; r.shadow.isHidden = k > 1
            guard k <= 1 else { continue }
            let s = CGFloat(k + 0.02 * sin(k * 19)), i = r.from.x + (r.to.x - r.from.x) * s, j = r.from.y + (r.to.y - r.from.y) * s, dist = Double(s) * Double(hypot(r.to.x - r.from.x, r.to.y - r.from.y))
            let hop = CGFloat(abs(sin(dist * 0.9))) * 7, foot = scenePoint(project(i, j, 1.8)), w = r.node.size.width, h = r.node.size.height
            // drawn round (0, 0): its middle is half its height above its foot
            r.node.anchorPoint = CGPoint(x: 0.5, y: 0.5); r.node.position = CGPoint(x: foot.x, y: foot.y + h * 0.42 + hop * px); r.node.zRotation = CGFloat(-dist * 1.5)
            r.node.setScale(1.15); r.node.zPosition = depthKey(i, j, boxes: art.boxes) * 10 + 0.5
            r.shadow.position = foot; r.shadow.zPosition = r.node.zPosition - 0.2; r.shadow.setScale(w / 16 * (1 - hop * 0.03) * 0.8)
            let edge = CGFloat(min(1, min(k, 1 - k) * 14)); r.node.alpha = edge; r.shadow.alpha = edge
        }
    }

    private func moveDevils(_ t: Double, _ art: CampusArt, grey: Bool) {
        for d in motion.devils {
            // half a minute of whirling, then the air is still for as long
            let every = 62.0, x = (t + d.phase).truncatingRemainder(dividingBy: every), life = 30.0, on = !grey && x < life
            for n in [d.shadow] + d.dust { n.isHidden = !on }; if !on { for g in d.grains { g.node.isHidden = true }; continue }
            let s = x / life * Double(d.path.count - 1), k = min(d.path.count - 2, Int(s)), u = CGFloat(s - Double(k)), e = u * u * (3 - 2 * u)
            let i = d.path[k].x + (d.path[k + 1].x - d.path[k].x) * e, j = d.path[k].y + (d.path[k + 1].y - d.path[k].y) * e
            let foot = scenePoint(project(i, j, 1.8)), z = depthKey(i, j, boxes: art.boxes) * 10, grow = CGFloat(min(1, min(x, life - x) / 4)), tall: CGFloat = 128 * grow
            for g in d.grains {
                // slim at the foot and wide at the top, the whole of it leaning and swaying
                let a = g.turn + t * (7.5 - 3.4 * Double(g.up)), wide = (4 + 25 * pow(g.up, 1.4) + 9 * pow(1 - g.up, 9)) * g.wide * grow, lean = (g.up * 9 * CGFloat(sin(t * 0.9 + Double(g.up) * 2.2)) + g.up * g.up * 12) * grow
                g.node.isHidden = false
                g.node.position = CGPoint(x: foot.x + (CGFloat(cos(a)) * wide + lean) * px, y: foot.y + (g.up * tall + CGFloat(sin(a)) * wide * 0.5) * px)
                g.node.zPosition = z + 0.4 + CGFloat(-sin(a)) * 0.3; g.node.alpha = (0.95 - 0.55 * g.up) * grow * (artNight ? 0.55 : 1)
            }
            for (q, n) in d.dust.enumerated() {
                let up = [0.03, 0.28, 0.58, 0.86][q] as CGFloat, lean = up * 9 * CGFloat(sin(t * 0.9 + Double(up) * 2.2)) + up * up * 12
                n.position = CGPoint(x: foot.x + lean * grow * px, y: foot.y + up * tall * px); n.zPosition = z + 0.35; n.alpha = ([0.5, 0.42, 0.36, 0.26][q] as CGFloat) * grow * (artNight ? 0.5 : 1)
            }
            d.shadow.position = foot; d.shadow.zPosition = z - 0.2; d.shadow.alpha = 0.4 * grow
        }
    }

    /// Fish in the lagoon and dolphins further out: a leap, a ring where it left and one where it lands.
    private func moveJumps(_ t: Double, grey: Bool) {
        for q in motion.jumps {
            let every = q.every, x = (t + q.phase).truncatingRemainder(dividingBy: every), time = q.big ? 1.25 : 0.8, far: CGFloat = q.big ? 5 : 1.8
            for f in q.frames { f.isHidden = true }
            if x < time {
                let l = CampusMotion.leap(x / time), i = q.i + far * l.along, z = q.z + (q.big ? 40 : 15) * l.up - (q.big ? 5 : 2), f = q.frames[l.pose]
                // the poses are drawn round (0, 0, 0): moved by where it is now
                let at = scenePoint(project(i, q.j, z)), home = f.userData?["home"] as? CGPoint ?? f.position
                if f.userData == nil { f.userData = ["home": home] }
                f.isHidden = false; f.position = CGPoint(x: home.x + at.x, y: home.y + at.y); f.zPosition = (i + q.j) * 10
                f.alpha = CGFloat(min(1, min(x, time - x) * 12))
            }
            for (k, r) in q.rings.enumerated() {
                let s = (x - (k == 0 ? 0 : time - 0.05)) / 1.1
                r.isHidden = grey || s < 0 || s > 1
                guard !r.isHidden else { continue }
                r.position = scenePoint(project(q.i + (k == 0 ? 0 : far), q.j, q.z)); r.setScale(0.3 + 1.1 * CGFloat(s)); r.alpha = 1 - CGFloat(s)
            }
        }
    }
}
