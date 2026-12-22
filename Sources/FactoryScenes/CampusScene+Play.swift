import SpriteKit

/// Playing with the island (5 Dec): click a van and it honks, a duck quacks and hops, the balloon fires its burner and
/// rises, a bird takes off, a pigeon coos, a squirrel scolds, a cloud rains, an islet bobs, someone says hi. What a
/// click picks first is still what it always picked (a building, a storey, a walker); these only answer where you click
/// nothing of the work, or where they are in front of it. Their moves are CampusPlay's, their sounds IslandSounds'.
extension CampusScene {
    struct Toy { var name: String, kind: String, node: SKNode, title: String, line: String }

    /// what each sky bird belongs to: its flock and its place in it (scene points from the flock's middle), and the
    /// middle of the island's sky the flocks fly their rounds about
    func collectFlocks() {
        flocks = [:]
        var groups: [[(name: String, at: CGPoint)]] = []
        for a in ambient where a.kind == "flyer" {
            let name = a.node.name ?? ""
            if let g = groups.firstIndex(where: { hypot($0[0].at.x - a.base.x, $0[0].at.y - a.base.y) < 90 * px }) { groups[g].append((name, a.base)) }
            else { groups.append([(name, a.base)]) }
        }
        for (n, g) in groups.enumerated() {
            let mid = CGPoint(x: g.map(\.at.x).reduce(0, +) / CGFloat(g.count), y: g.map(\.at.y).reduce(0, +) / CGFloat(g.count))
            for m in g { flocks[m.name] = (n, CGPoint(x: m.at.x - mid.x, y: m.at.y - mid.y)) }
        }
        // (over a village: the middle of the picture, a little up)
        if let art, art.theme != .town { skyMiddle = scenePoint(CGPoint(x: art.island.midX, y: art.island.midY - art.island.height * 0.1)) }
        else { skyMiddle = scenePoint(project(28, 22, CampusPlay.flockHeight)) }
        // the burner's flame, hidden until you fire it
        flame?.removeFromParent(); flame = nil
        burnerGlow?.removeFromParent(); burnerGlow = nil
        if artNight, let b = ambient.first(where: { $0.kind == "balloon" }), let at = art?.burner {
            // a soft round of warm light round the burner, brightest in the middle
            let g = SKNode()
            for k in 0..<8 {
                let r = 18 - CGFloat(k) * 2, a: CGFloat = 0.045
                let c = SKShapeNode(circleOfRadius: r * px); c.fillColor = SKColor(red: 1, green: 0.6, blue: 0.23, alpha: a); c.strokeColor = .clear
                c.blendMode = .add; g.addChild(c)
            }
            g.zPosition = b.z - 0.05; g.position = scenePoint(at)
            content.addChild(g); burnerGlow = g
            flameBase = g.position
        }
        if let b = ambient.first(where: { $0.kind == "balloon" }), let at = art?.burner {
            let f = SKNode(), outer = SKShapeNode(path: Self.flamePath(w: 6 * px, h: 16 * px)), inner = SKShapeNode(path: Self.flamePath(w: 3 * px, h: 9 * px))
            outer.fillColor = SKColor(red: 1, green: 0.55, blue: 0.16, alpha: 0.95); outer.strokeColor = .clear
            inner.fillColor = SKColor(red: 1, green: 0.93, blue: 0.5, alpha: 1); inner.strokeColor = .clear
            f.addChild(outer); f.addChild(inner)
            f.alpha = 0; f.zPosition = b.z + 0.05; f.position = scenePoint(at)
            content.addChild(f); flame = f; flameBase = f.position
        }
    }

    private static func flamePath(w: CGFloat, h: CGFloat) -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0, y: h))
        p.addQuadCurve(to: CGPoint(x: w / 2, y: 0), control: CGPoint(x: w * 0.55, y: h * 0.45))
        p.addQuadCurve(to: CGPoint(x: -w / 2, y: 0), control: CGPoint(x: 0, y: -h * 0.25))
        p.addQuadCurve(to: CGPoint(x: 0, y: h), control: CGPoint(x: -w * 0.55, y: h * 0.45))
        return p
    }

    /// seconds since it was clicked (nil: not lately)
    func poked(_ name: String?) -> Double? {
        guard let name, let at = pokes[name] else { return nil }
        let age = clock - at
        if age > 30 { pokes[name] = nil; return nil }
        return age
    }

    // MARK: what is under the pointer

    /// The thing to play with under p, if it is in front of what a click would otherwise pick.
    func toy(at p: CGPoint) -> Toy? {
        var best: (toy: Toy, z: CGFloat)?
        func consider(_ n: SKNode, _ name: String, _ kind: String) {
            guard n.alpha > 0.3, !n.isHidden, n.parent != nil else { return }
            // a little inside the sprite's frame: its corners are mostly air
            let f = n.calculateAccumulatedFrame(), inset = kind == "cloud" ? 0.2 : (kind == "balloon" ? 0.06 : 0.12)
            guard f.insetBy(dx: f.width * inset, dy: f.height * inset).contains(p) else { return }
            if let b = best, b.z >= n.zPosition { return }
            let (title, line) = Self.words(kind, name: name, role: role(of: name))
            best = (Toy(name: name, kind: kind, node: n, title: title, line: line), n.zPosition)
        }
        for a in ambient { consider(a.node, a.node.name ?? "", a.kind) }
        for (id, c) in carNodes where traffic.cars.first(where: { $0.id == id })?.alpha ?? 0 > 0.5 { consider(c.node, id, "car") }
        for (k, l) in locals.enumerated() { if let l { consider(l.node, "local:\(k)", "local") } }
        guard let found = best else { return nil }
        // what hangs behind the island (clouds, islets, the balloon: the art's far layer, keys from -60) only where the
        // island does not cover it; what hangs in front of its underside (keys from -48.5) wherever it shows
        if found.z < -550, overIsland(p) { return nil }
        // in front of the building or walker a click would pick, or where a click picks nothing (the plaza's pigeons
        // win over the fountain they stand round)
        switch target(at: p) {
        case nil, .fountain?: return found.toy
        case .rack?: return nil
        default:
            let a = artPoint(p)
            let front = max(walkers.values.filter { $0.node.alpha > 0.5 && $0.node.contains(p) }.map(\.node.zPosition).max() ?? -.infinity,
                            buildings.filter { silhouette($0.key)?.contains(a) ?? $0.value.contains(p) }.map(\.value.zPosition).max() ?? -.infinity)
            return found.z > front ? found.toy : nil
        }
    }

    /// Whether p is on the island itself (its ground, or the cliff under it): a tile there at ground height or lower.
    private func overIsland(_ p: CGPoint) -> Bool {
        guard let walk = art?.walk, walk.ni > 0 else { return false }
        let a = artPoint(p)
        for z in stride(from: CGFloat(40), through: -120, by: -20) {
            // project's inverse at height z: x = (i - j) * 16, y = (i + j) * 8 - z * 1.08
            let d = a.x / 16, s = (a.y + z * 1.08) / 8
            let q = CGPoint(x: (s + d) / 2, y: (s - d) / 2)
            if q.x >= 0, q.y >= 0, q.x < CGFloat(walk.ni), q.y < CGFloat(walk.nj), walk.tile(q) != 0 { return true }
        }
        return false
    }

    private func role(of name: String) -> String? {
        guard name.hasPrefix("local:"), let k = Int(name.dropFirst(6)), let art, k < art.npcs.count else { return nil }
        return art.npcs[k].role
    }

    /// The hover title: what it is, and what a click does.
    static func words(_ kind: String, name: String, role: String? = nil) -> (String, String) {
        switch kind {
        case "car": return (name == "car:0" ? "Post van" : "Van", "Click to honk")
        case "duck": return ("Duck", "Click for a quack")
        case "balloon": return ("Hot-air balloon", "Click to fire the burner")
        case "bird": return ("Bird", "Click and it takes off")
        case "flyer": return ("Birds", "Click for a chirp")
        case "pigeon": return ("Pigeon", "Click for a coo")
        case "squirrel:SW", "squirrel:SE", "climber": return ("Squirrel", "Click to startle it")
        case "cloud": return ("Cloud", "Click to make it rain")
        case "islet": return ("Islet", "Click for a splash")
        case "local":
            let names = ["pm": "Product manager", "dev": "Developer", "designer": "Designer", "tester": "Tester", "devops": "DevOps", "marketing": "Marketing"]
            return (role.flatMap { names[$0] } ?? "Someone from the campus", "Click to say hi")
        default: return ("", "")
        }
    }

    // MARK: a click

    func play(_ toy: Toy) {
        var r = SeededRandom(toy.name)
        let seed = UInt64(r.next() * 1_000_000), pitch = Double(r.range(0.88, 1.14)), pan = self.pan(of: toy.node)
        let sounds = IslandSounds.shared
        let flying = toy.kind == "bird" && toy.node.zPosition >= 2900
        // a click again soon after picks another recording of the same: a duck has more than one quack
        let again = seed &+ UInt64(clock * 10)
        switch toy.kind {
        case "car": sounds.play(.honk, pan: pan, seed: again)
        case "duck": sounds.play(.quack, pan: pan, pitch: Double(r.range(0.94, 1.06)), seed: again)
        case "balloon": sounds.play(.burner, pan: pan)
        case "bird":
            // a perched bird flutters off and sings; one already up only sings
            if !flying { sounds.play(.takeoff, pan: pan, variant: 2, gain: 0.7) }
            sounds.play(.chirp, pan: pan, pitch: Double(r.range(0.95, 1.08)), seed: again)
        case "flyer":
            sounds.play(.takeoff, pan: pan, variant: 1, gain: 0.6)
            sounds.play(.chirp, pan: pan, pitch: 1.06, seed: again, gain: 0.6)
        case "pigeon": sounds.play(.coo, pan: pan, pitch: Double(r.range(0.95, 1.05)), seed: again)
        case "squirrel:SW", "squirrel:SE", "climber": sounds.play(.chatter, pan: pan, pitch: Double(r.range(0.95, 1.1)), seed: again)
        case "cloud": sounds.play(.rain, pan: pan); rain(on: toy.node)
        case "islet": sounds.play(.plop, pan: pan, pitch: pitch)
        case "local":
            // everyone whistles their own hello, in their own key
            sounds.play(.whistle, pan: pan, pitch: Double(r.range(0.88, 1.15)), seed: again)
            if let k = Int(toy.name.dropFirst(6)), k < locals.count, let l = locals[k] { say(Self.greeting(toy.name, clock), on: l.node) }
        default: break
        }
        // the balloon fired again while it is up climbs on from where it is; a bird already up keeps its flight
        if toy.kind == "balloon", let age = poked(toy.name), age < 15 {
            pokes[toy.name] = clock - CampusPlay.refire(lift: CampusPlay.balloonLift(age))
        } else if !flying {
            pokes[toy.name] = clock
        }
    }

    static func greeting(_ name: String, _ t: Double) -> String {
        let words = ["Hi!", "Hey!", "Hello!", "Nice day!", "Coffee?", "Ship it!", "Hiya!", "Morning!", "LGTM!", "Busy busy!"]
        var r = SeededRandom("\(name)#\(Int(t))")
        return words[Int(r.next() * CGFloat(words.count)) % words.count]
    }

    /// -1 at the window's left edge, 1 at its right
    private func pan(of n: SKNode) -> CGFloat {
        guard let v = view, v.bounds.width > 0, let parent = n.parent else { return 0 }
        let q = convertPoint(toView: convert(n.position, from: parent))
        return (q.x / v.bounds.width) * 2 - 1
    }

    /// A short line in a speech bubble over someone's head, for two seconds.
    private func say(_ text: String, on n: SKSpriteNode) {
        n.childNode(withName: "bubble")?.removeFromParent()
        let ink = SKColor(red: 0.16, green: 0.10, blue: 0.18, alpha: 1)
        let b = SKNode(); b.name = "bubble"; b.zPosition = 4000
        let label = SKLabelNode(text: text); label.fontName = "Menlo-Bold"; label.fontSize = 6 * px
        label.fontColor = ink; label.verticalAlignmentMode = .center
        let w = label.frame.width + 8 * px, h = 10 * px
        let shape = CGMutablePath()
        shape.addRect(CGRect(x: -w / 2, y: 0, width: w, height: h))
        let tail = CGMutablePath()
        tail.move(to: CGPoint(x: -2 * px, y: 0.5)); tail.addLine(to: CGPoint(x: 2 * px, y: 0.5)); tail.addLine(to: CGPoint(x: 0, y: -3 * px)); tail.closeSubpath()
        for path in [shape as CGPath, tail as CGPath] {
            let s = SKShapeNode(path: path); s.fillColor = SKColor(red: 0.96, green: 0.94, blue: 0.85, alpha: 1)
            s.strokeColor = ink; s.lineWidth = px * 0.8; s.isAntialiased = false
            b.addChild(s)
        }
        label.position = CGPoint(x: 0, y: h / 2); b.addChild(label)
        b.position = CGPoint(x: n.size.width / 2, y: 6 * px)
        b.alpha = 0; b.setScale(0.6)
        n.addChild(b)
        b.run(.sequence([.group([.fadeIn(withDuration: 0.12), .scale(to: 1, duration: 0.12)]), .wait(forDuration: 2.1), .fadeOut(withDuration: 0.3), .removeFromParent()]))
    }

    /// A shower from a cloud: drops that fall a little way and fade, for a few seconds.
    private func rain(on cloud: SKNode) {
        guard cloud.childNode(withName: "rain") == nil else { return }
        let e = SKEmitterNode(); e.name = "rain"
        e.particleTexture = Self.drop
        e.particleBirthRate = 90; e.particleLifetime = 0.9; e.particleLifetimeRange = 0.3
        e.particleSpeed = 40 * px; e.emissionAngle = -.pi / 2; e.yAcceleration = -160 * px
        e.particleSize = CGSize(width: 0.8 * px, height: 4 * px)
        e.particleColor = SKColor(red: 0.62, green: 0.78, blue: 0.95, alpha: 1); e.particleColorBlendFactor = 1
        e.particleAlpha = 0.75; e.particleAlphaSpeed = -0.6
        let size = (cloud as? SKSpriteNode)?.size ?? cloud.calculateAccumulatedFrame().size
        e.particlePositionRange = CGVector(dx: size.width * 0.55, dy: 2 * px)
        e.position = CGPoint(x: size.width / 2, y: -size.height * 0.7)
        e.zPosition = -0.01
        cloud.addChild(e)
        e.run(.sequence([.wait(forDuration: 3.0), .run { e.particleBirthRate = 0 }, .wait(forDuration: 1.3), .removeFromParent()]))
    }

    private static let drop: SKTexture = {
        let t = SKTexture(data: Data(repeating: 255, count: 4 * 4), size: CGSize(width: 1, height: 4))
        t.filteringMode = .nearest
        return t
    }()
}
