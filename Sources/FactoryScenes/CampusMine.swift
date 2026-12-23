import SpriteKit
import FactoryCore

/// The mine on the campus (the weekly dig for lessons): the assay office's clerk at the counter, always; while a dig runs
/// the headframe's wheel turns, one miner digs in the portal and the other runs the ore cart along the ledge. When
/// proposals wait, a yellow plate hangs over the office, as everything that waits for you is yellow (D24).
struct MineLife {
    var clerk: Figure?
    var miners: [Figure?] = []
    var tag: Overlay?
    var clerkNode: SKSpriteNode?
    var minerNodes: [SKSpriteNode?] = []
    var lamps: [SKSpriteNode] = []
    var tagNode: SKSpriteNode?
    /// the wheel's turns, one shown at a time
    var wheels: [SKNode] = []
    var cart: SKNode?
    var cartHome: CGPoint = .zero
}

extension CampusScene {
    /// The named cast's frames and the plate, once the controller has them: placed now, and again after every repaint.
    func showMine(clerk: Figure?, miners: [Figure?], tag: Overlay?) {
        mine.clerk = clerk; mine.miners = miners; mine.tag = tag
        placeMine()
    }

    /// Whether a dig runs, as the campus was painted (its portal lamp is painted lit while it does).
    var mineDigging: Bool { shownWorld.mineLook.digging }

    func placeMine() {
        mine.clerkNode?.removeFromParent(); mine.clerkNode = nil
        mine.minerNodes.forEach { $0?.removeFromParent() }; mine.minerNodes = []
        mine.lamps.forEach { $0.removeFromParent() }; mine.lamps = []
        mine.tagNode?.removeFromParent(); mine.tagNode = nil
        guard let art, let m = art.mine else { return }
        // the wheel: its first turn, the others hidden until it turns
        mine.wheels = (0..<4).compactMap { content.childNode(withName: $0 == 0 ? "mine:wheel" : "mine:wheel:\($0)") }
        for (k, w) in mine.wheels.enumerated() { w.isHidden = k != 0 }
        // the cart rolls in front of the portal, and the miners with it
        let portalZ = content.childNode(withName: "mine:portal")?.zPosition ?? 0
        if let c = content.childNode(withName: "mine:cart") {
            if mine.cart !== c { mine.cartHome = c.position }
            mine.cart = c; c.zPosition = max(c.zPosition, portalZ + 0.3)
        }
        // the clerk: inside the office, on its overlay (over the shelves, under the counter's front)
        if mine.clerk != nil, m.clerk != nil, let ov = overlays["office"] {
            let n = SKSpriteNode(); n.anchorPoint = CGPoint(x: 0, y: 1); n.name = "mine:clerk"; n.zPosition = 0.5
            ov.addChild(n); mine.clerkNode = n
        }
        if mineDigging {
            for k in m.spots.prefix(2).indices where k < mine.miners.count && mine.miners[k] != nil {
                let n = SKSpriteNode(); n.anchorPoint = CGPoint(x: 0, y: 1); n.name = "mine:miner:\(k)"
                n.zPosition = portalZ + (k == 0 ? 0.2 : 0.45)
                content.addChild(n); mine.minerNodes.append(n)
                // a head lamp: a small warm glow, at night
                if artNight {
                    let g = glow(.zero, size: CGSize(width: 22, height: 22), color: SKColor(red: 1, green: 0.94, blue: 0.7, alpha: 1))
                    g.zPosition = n.zPosition + 0.01; g.alpha = 0.75
                    content.addChild(g); mine.lamps.append(g)
                }
            }
        }
        if !mine.minerNodes.isEmpty { onEffect?("mine", "Miners at work", "The weekly dig reads your sessions for corrections you keep giving and places where agents got stuck. What it finds waits for you at the assay office.") }
        // the plate over the office while proposals wait
        if let o = mine.tag, let c = m.clerk {
            let t = SKSpriteNode(texture: SKTexture(cgImage: o.image))
            t.size = CGSize(width: o.rect.width * px * 0.85, height: o.rect.height * px * 0.85)
            t.anchorPoint = CGPoint(x: -o.rect.minX / o.rect.width, y: o.rect.maxY / o.rect.height)
            t.zPosition = 4005
            // its tail on the office's roof (6 Dec: higher and further back, it hung on the cherry tree behind)
            t.position = scenePoint(project(c.i, c.j - 0.5, c.z + 60))
            content.addChild(t); mine.tagNode = t
        }
        moveMine(clock)
    }

    /// The clerk's day, on repeat: writing in the ledger, reading a proposal over the glasses, a sip of cold coffee, a
    /// doze. Never in a hurry.
    static let clerkLoop: [IdleMotion.Step] = [("typeB", "focus", 4.5), ("read", "calm", 3.2), ("typeB", "focus", 2.4), ("mug", "tired", 2.2),
                                              ("typeB", "focus", 3.6), ("snooze", "tired", 3.4), ("idle", "tired", 1.2)]
    /// The ore cart's trip (s): out along the ledge pushed, a stop at the end where the ore is tipped, back pulled, a
    /// rest at the portal while it is loaded.
    static let cartTrip = (out: 5.0, tip: 2.0, back: 5.0, rest: 3.0)

    func moveMine(_ t: Double) {
        guard let art, let m = art.mine else { return }
        let dir = ["SW": "down", "SE": "right", "NE": "up", "NW": "left"]
        if let n = mine.clerkNode, let f = mine.clerk, let c = m.clerk {
            let (pose, mood) = animationsEnabled ? IdleMotion.frame(Self.clerkLoop, t: t) : (c.pose, "focus")
            if let fr = f.frame(pose, mood: mood, dir: dir[c.view] ?? "down") { put(n, fr, at: project(c.i, c.j, c.z), shade: 0.4) }
        }
        let dig = mineDigging && animationsEnabled
        for (k, w) in mine.wheels.enumerated() { w.isHidden = k != (dig ? Int(t * 9) % max(mine.wheels.count, 1) : 0) }
        // where the cart is along its run (0 at home, 1 at the end) and which way it goes
        var along: CGFloat = 0, out = true, phase = "rest"
        if dig {
            let T = Self.cartTrip, c = t.truncatingRemainder(dividingBy: T.out + T.tip + T.back + T.rest)
            func ease(_ x: Double) -> CGFloat { CGFloat(x * x * (3 - 2 * x)) }
            switch c {
            case ..<T.out: along = ease(c / T.out); phase = "walk"
            case ..<(T.out + T.tip): along = 1; phase = "tip"
            case ..<(T.out + T.tip + T.back): along = 1 - ease((c - T.out - T.tip) / T.back); out = false; phase = "walk"
            default: along = 0; phase = "rest"
            }
        }
        let run = m.cartRun, a = run.first, b = run.count > 1 ? run[1] : run.first
        let dj = (a != nil && b != nil) ? (b!.j - a!.j) * along : 0
        if let cart = mine.cart { cart.position = CGPoint(x: mine.cartHome.x - 16 * dj * px, y: mine.cartHome.y - 8 * dj * px) }
        guard mineDigging else { return }
        // the miner in the portal: hands in the rock, pulling ore out, tossing it behind (the DevOps agent's rummage)
        if mine.minerNodes.count > 0, let n = mine.minerNodes[0], let f = mine.miners.first ?? nil, let s = m.spots.first {
            let pose = animationsEnabled ? Self.minerRummage(t) : s.pose
            if let fr = f.frame(pose, mood: "focus", dir: dir[s.view] ?? "right") { put(n, fr, at: project(s.i, s.j, s.z), shade: 0.3) }
        }
        // the cart's miner: pushing it out, tipping it at the end, pulling it back, waiting by it at the portal
        if mine.minerNodes.count > 1, let n = mine.minerNodes[1], let f = mine.miners.count > 1 ? mine.miners[1] : nil, let a, m.spots.count > 1 {
            let j = a.j + dj + 1.0, i = a.i + 0.95
            let step = Int(t / 0.22) % 2 == 0 ? "walkA" : "walkB"
            let (pose, d): (String, String) = switch phase {
            case "walk": (step, out ? "up" : "down")
            case "tip": (Int(t / 0.6) % 2 == 0 ? "crouchPull" : "crouchToss", "up")
            default: (animationsEnabled ? IdleMotion.frame([("idle", "calm", 1.6), ("crouch", "focus", 1.4)], t: t).0 : m.spots[1].pose, "down")
            }
            if let fr = f.frame(pose, mood: pose.hasPrefix("crouch") ? "focus" : "calm", dir: d) { put(n, fr, at: project(i, j, a.z), shade: 0.3) }
        }
        for (k, g) in mine.lamps.enumerated() where k < mine.minerNodes.count {
            guard let n = mine.minerNodes[k] else { continue }
            g.position = CGPoint(x: n.position.x + n.size.width / 2, y: n.position.y - n.size.height * 0.12)
        }
    }

    /// One frame of someone (anchored at the top left) with their feet at an art point, toned down by moonlight.
    private func put(_ n: SKSpriteNode, _ f: (texture: SKTexture, rect: CGRect), at foot: CGPoint, shade: CGFloat) {
        n.color = Self.moonShade; n.colorBlendFactor = artNight ? shade : 0
        n.texture = f.texture
        n.size = CGSize(width: f.rect.width * px, height: f.rect.height * px)
        n.position = scenePoint(CGPoint(x: foot.x + f.rect.minX, y: foot.y + f.rect.minY))
    }

    /// A miner's hands at work, a cycle of 1.4 s: reach in, dig, pull a lump out, toss it on the heap.
    static func minerRummage(_ t: Double) -> String {
        switch t.truncatingRemainder(dividingBy: 1.4) {
        case ..<0.35: return "crouch"
        case ..<0.6: return "crouchB"
        case ..<0.95: return "crouchPull"
        case ..<1.2: return "crouchToss"
        default: return "crouch"
        }
    }

    /// The hover line of the mine and its office.
    func mineTitle(_ key: String) -> (String, String) {
        let w = shownWorld, look = w.mineLook
        let open = w.mine?.factory?.openDecisions.count ?? 0
        if key == "office" {
            let p = open == 0 ? "no proposals wait" : "\(open) proposal\(open == 1 ? "" : "s") wait\(open == 1 ? "s" : "") for you"
            return ("Assay office", p + " · \(look.lessons) lesson\(look.lessons == 1 ? "" : "s") kept")
        }
        if look.digging { return ("The mine", "digging now") }
        guard let next = look.next else { return ("The mine", w.mine == nil ? "off · switch it on in Settings" : "no dig planned") }
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "EEE HH:mm"
        return ("The mine", "next dig \(f.string(from: next))")
    }
}

extension CampusScene {
    /// The plate over the Department of Reviews: what is being read, or how many reviews wait for you.
    func showReviews(tag o: Overlay?) {
        content.childNode(withName: "reviews:tag")?.removeFromParent()
        guard let o, let fp = art?.footprints["building:reviews"] else { return }
        let t = SKSpriteNode(texture: SKTexture(cgImage: o.image))
        t.name = "reviews:tag"
        t.size = CGSize(width: o.rect.width * px * 0.85, height: o.rect.height * px * 0.85)
        t.anchorPoint = CGPoint(x: -o.rect.minX / o.rect.width, y: o.rect.maxY / o.rect.height)
        t.zPosition = 4005
        t.position = scenePoint(project(fp.midX - 1, fp.minY + 0.5, ground("building:reviews") + 46))
        content.addChild(t)
    }
}
