import CoreGraphics

/// Where the campus's own people walk (5 Dec), as the art exports it (`parts.walk`): per tile whether they walk there,
/// how high its ground is, what stands in the way, and the things there are to do.
public struct CampusWalk {
    /// per tile (i * nj + j): 1 they walk there, 2 a zebra (the only road they cross), 3 other ground they keep off (road,
    /// water, the fenced yard), 0 off the island
    public var ni = 0, nj = 0, tiles: [UInt8] = [], heights: [CGFloat] = []
    public var solids: [CGRect] = []
    public var spots: [CampusLocals.Spot] = []
    /// the team's lanes, which the campus's own people cross but do not stroll along
    public var roads = WalkerRoads.town
    /// the town's roads lie lower than its sidewalks; a village's ground says how high it is itself
    public var ownHeights = false

    public init() {}
    /// `lanes`: the middle lines of a village's streets, as the art gives them (the town's roads are CampusRoads)
    init(_ d: [String: Any], theme: IslandTheme = .town, lanes: Any? = nil) {
        if theme != .town {
            roads = WalkerRoads(streets: ((lanes as? [[Any]]) ?? []).filter { $0.count == 2 }.map { (point($0[0]), point($0[1])) })
            ownHeights = true
        }
        ni = Int(num(d["ni"])); nj = Int(num(d["nj"]))
        tiles = Array((d["tiles"] as? String ?? "").utf8).map { $0 &- 48 }
        heights = ((d["heights"] as? [Any]) ?? []).map(num)
        solids = ((d["solids"] as? [[Any]]) ?? []).compactMap { r in
            let v = r.map(num); return v.count == 4 ? CGRect(x: v[0], y: v[1], width: v[2] - v[0], height: v[3] - v[1]) : nil
        }
        spots = ((d["spots"] as? [[String: Any]]) ?? []).map { s in
            CampusLocals.Spot(act: s["act"] as? String ?? "idle", at: CGPoint(x: num(s["i"]), y: num(s["j"])), z: num(s["z"]),
                            dir: ["SW": "down", "SE": "right", "NE": "up", "NW": "left"][s["view"] as? String ?? "SW"] ?? "down",
                            from: CGPoint(x: num(s["ai"]), y: num(s["aj"])))
        }
    }

    public func tile(_ p: CGPoint) -> UInt8 {
        let i = Int(p.x.rounded(.down)), j = Int(p.y.rounded(.down))
        guard i >= 0, j >= 0, i < ni, j < nj, i * nj + j < tiles.count else { return 0 }
        return tiles[i * nj + j]
    }
    public func height(_ p: CGPoint) -> CGFloat {
        let i = min(max(Int(p.x.rounded(.down)), 0), ni - 1), j = min(max(Int(p.y.rounded(.down)), 0), nj - 1)
        return i * nj + j < heights.count && i >= 0 && j >= 0 ? heights[i * nj + j] : 0
    }
    /// How high the ground is where the team walks.
    public func roadHeight(_ p: CGPoint) -> CGFloat { ownHeights ? height(p) : CampusRoads.height(p.x, p.y) }
}

extension FloorWalkMap {
    /// The campus as a walk map: sidewalks, paths, the plaza and the grass are open, a zebra is open but costs more (they
    /// cross a road only there, and only when they have to), and so does the band along the walkers' lanes (they cross
    /// it, they do not stroll along it). They keep `edge` clear of the island's rim and `body` clear of what stands, from
    /// anywhere in a cell (a cell is solid when its middle is within body and half a cell of something).
    init(campus c: CampusWalk, body: CGFloat = 0.15, margin: CGFloat = 0.45, edge: CGFloat = 0.6) {
        let cell: CGFloat = 0.2
        w = Int((CGFloat(c.ni) / cell).rounded(.up)); h = Int((CGFloat(c.nj) / cell).rounded(.up))
        grid = [UInt8](repeating: 2, count: w * h)
        let near: [CGPoint] = [(-1, -1), (1, -1), (-1, 1), (1, 1)].map { CGPoint(x: CGFloat($0.0) * body * 0.6, y: CGFloat($0.1) * body * 0.6) }
        let far: [CGPoint] = [(-1, -1), (0, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (0, 1), (1, 1)].map { CGPoint(x: CGFloat($0.0) * edge, y: CGFloat($0.1) * edge) }
        for y in 0..<h { for x in 0..<w {
            let p = CGPoint(x: (CGFloat(x) + 0.5) * cell, y: (CGFloat(y) + 0.5) * cell)
            let t = near.map { c.tile(CGPoint(x: p.x + $0.x, y: p.y + $0.y)) }
            guard t.allSatisfy({ $0 == 1 || $0 == 2 }), far.allSatisfy({ c.tile(CGPoint(x: p.x + $0.x, y: p.y + $0.y)) != 0 }) else { continue }
            grid[y * w + x] = t.contains(2) || c.roads.distance(p) < 0.55 ? 1 : 0
        } }
        for r in c.solids {
            mark(r.insetBy(dx: -margin, dy: -margin), 1)
            mark(r.insetBy(dx: -(body + cell / 2), dy: -(body + cell / 2)), 2)
        }
    }

    /// Whether someone may stop here for a while: open, clear of what stands, off the zebras and the walkers' lanes.
    func open(_ p: CGPoint) -> Bool { let (x, y) = cellOf(p); return grid[y * w + x] == 0 }

    /// The way from a to b round some people as well (each a square `r` round where they stand), or nil.
    func find(_ a: CGPoint, _ b: CGPoint, avoiding people: [CGPoint], r: CGFloat) -> [CGPoint]? {
        var m = self
        for p in people { m.mark(CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r), 2) }
        return m.find(a, b)
    }
}

/// The campus's own people (D84) on the move (5 Dec): each goes from one thing to do to the next (a bench, a coffee at a
/// café table, the food truck, the fountain, the ducks, the assay office's counter), now and then walks over to someone
/// to talk, and never walks into anything: not into what stands (the walk map), not into each other or the team on the
/// roads (a step that would close in on someone nearer than `gap` waits, and after a while goes round them), not into a
/// van (they cross only at the zebras, and wait at the kerb while one comes). Pure, so the tests run it as the scene does.
public struct CampusLocals {
    public struct Spot: Equatable {
        /// what they do there: sit, mug, idle (at the food truck), wave, read, point, look (at the fountain), ducks, ask
        public var act: String, at: CGPoint, z: CGFloat, dir: String
        /// where they stand before they sit down (the seat's front); `at` itself for a spot you stand at
        public var from: CGPoint
        public var seated: Bool { act == "sit" }
    }
    public enum Mode: Equatable { case walk, sitDown, sit, standUp, stand, chat }
    public enum Goal: Equatable { case none, spot(Int), meet(Int, CGPoint) }

    public struct Local {
        public let key: String
        public let speed: CGFloat
        public var pos: CGPoint, dir: String
        public var path: [CGPoint] = []
        public var walked: CGFloat = 0
        public var mode: Mode
        public var goal: Goal = .none
        /// the spot they hold: on the way there, and while they are at it
        public var spot: Int?
        /// when what they do now ends (the life's clock)
        public var until: Double = 0
        /// who they talk with; who is on their way to talk with them
        public var talk: Int?, visitor: Int?
        /// how far between a seat's front (0) and the seat (1)
        public var slide: CGFloat = 1
        public var moving = false
        /// on a seat, or sitting down on it or getting up: tucked in at the bench, others pass its front
        public var atSeat: Bool { [.sit, .sitDown, .standUp].contains(mode) }
        var waited: Double = 0, started: Double = 0
        /// how long they have not got on (waiting for a van, for someone, round and round): too long, something else
        var stalled: Double = 0
        /// how long someone else has stood over them on screen (6 Dec: a walker waiting at the kerb right in front of one)
        var covered: Double = 0
        public let phase: Double
        var rng: SeededRandom
    }

    /// how close one comes to someone standing or walking (tiles), and to someone sitting on a bench
    public static let gap: CGFloat = 0.6, seatedGap: CGFloat = 0.35
    /// how far apart two who talk stand
    public static let talkGap: CGFloat = 0.9
    /// the room on screen (see screenRoom) under which two figures read as one
    static let oneFigure: CGFloat = 0.8

    public let walk: CampusWalk
    let map: FloorWalkMap
    public private(set) var people: [Local] = []
    public private(set) var clock: Double = 0
    public var spots: [Spot] { walk.spots }

    /// Everyone starts at the spot nearest where the art stood them, doing it.
    public init(walk: CampusWalk, starts: [CGPoint], seed: String = "") {
        self.walk = walk
        map = FloorWalkMap(campus: walk)
        for (k, s) in starts.enumerated() {
            var rng = SeededRandom("local:\(k):\(s.x):\(s.y)\(seed)")
            let free = walk.spots.indices.filter { i in !people.contains { $0.spot == i } }
            let n = free.min { hypot(walk.spots[$0].at.x - s.x, walk.spots[$0].at.y - s.y) < hypot(walk.spots[$1].at.x - s.x, walk.spots[$1].at.y - s.y) }
            let sp = n.map { walk.spots[$0] }
            var l = Local(key: String(format: "local:%02d", k), speed: rng.range(0.85, 1.15), pos: sp?.at ?? s, dir: sp?.dir ?? "down",
                          mode: sp?.seated == true ? .sit : .stand, spot: n, phase: Double(rng.range(0, 12)), rng: rng)
            // a while there first (some soon, so the campus is on the move from the start)
            l.until = Double(l.rng.range(2, 24))
            people.append(l)
        }
    }

    // MARK: what they look like now

    /// Where someone stands or sits (tile and height), how, and which way they face. `t` is the scene's clock.
    public func pose(_ k: Int, t: Double, animated: Bool = true) -> (pos: CGPoint, z: CGFloat, pose: String, mood: String, dir: String, seated: Bool) {
        let l = people[k]
        let sp = l.spot.map { walk.spots[$0] }
        switch l.mode {
        case .walk:
            let pose = l.moving && animated ? StepCycle.pose(distance: l.walked) : "idle"
            return (l.pos, walk.height(l.pos), pose, "calm", l.dir, false)
        case .sitDown, .standUp:
            guard let sp else { return (l.pos, walk.height(l.pos), "idle", "calm", l.dir, false) }
            let z = walk.height(sp.from) + (sp.z - walk.height(sp.from)) * l.slide
            return (l.pos, z, l.slide > 0.45 ? "sit" : "idle", "calm", sp.dir, l.slide > 0.45)
        case .sit, .stand:
            guard let sp else { return (l.pos, walk.height(l.pos), "idle", "calm", l.dir, false) }
            if l.talk != nil {
                // someone came over to talk: a sitter listens, one who stands talks back
                if sp.seated { return (l.pos, sp.z, "sit", "calm", sp.dir, true) }
                let (p, m) = animated ? IdleMotion.frame(Self.host, t: t + l.phase) : ("idle", "calm")
                return (l.pos, sp.z, p, m, l.dir, false)
            }
            let (p, m) = animated ? IdleMotion.frame(Self.loop(sp.act), t: t + l.phase) : (sp.seated ? "sit" : sp.act == "look" || sp.act == "ducks" ? "idle" : sp.act, "calm")
            // someone standing looks round now and then: a few seconds turned to the side, then back
            let dir = animated && !sp.seated && Self.looksAside(t: t + l.phase) ? Self.aside[sp.dir] ?? sp.dir : sp.dir
            return (l.pos, sp.seated ? sp.z : walk.height(l.pos), p, m, dir, sp.seated)
        case .chat:
            let (p, m) = animated ? IdleMotion.frame(Self.visitor, t: t - l.started) : ("idle", "calm")
            return (l.pos, walk.height(l.pos), p, m, l.dir, false)
        }
    }

    /// Where someone's draw order is taken from: where they stand, or, on a seat (and sitting down or getting up), the
    /// seat's front. The seat itself lies inside the bench's box, so a sitter sorted by it was drawn behind their own
    /// bench, the backrest across their face (6 Dec); its front is outside the box, in front of it.
    public func depthPoint(_ k: Int) -> CGPoint {
        let l = people[k]
        // (a picnic blanket is sat down on from behind: there the seat is the front)
        if l.atSeat, let s = l.spot, walk.spots[s].from.x + walk.spots[s].from.y > l.pos.x + l.pos.y { return walk.spots[s].from }
        return l.pos
    }

    /// What someone does at a spot, on repeat: a sitter rests and dozes off, a coffee is sipped, the ducks are pointed at.
    public static func loop(_ act: String) -> [IdleMotion.Step] {
        switch act {
        case "sit": return [("sit", "calm", 5), ("sit", "tired", 2.5), ("snooze", "tired", 4.5), ("sit", "calm", 3)]
        case "mug": return [("mug", "tired", 2.6), ("idle", "calm", 1.8), ("mug", "tired", 1.6), ("idle", "happy", 2.2)]
        case "wave": return [("wave", "happy", 0.6), ("idle", "happy", 0.5), ("wave", "happy", 0.6), ("idle", "calm", 3.2)]
        case "read": return [("read", "calm", 3.4), ("idle", "calm", 1.0), ("read", "calm", 2.6), ("mug", "tired", 1.4)]
        case "point": return [("point", "calm", 1.4), ("idle", "calm", 1.4), ("wave", "happy", 0.6), ("idle", "calm", 2.0)]
        // waiting at the food truck: looking at the board, ordering, pointing at what they want, a happy wait
        case "idle": return [("idle", "calm", 2.6), ("ask", "wait", 1.6), ("point", "calm", 1.0), ("idle", "happy", 2.4), ("mug", "tired", 1.8)]
        // at the fountain: the quest pillar's count, pointed at, and a cheer when it goes down
        case "look": return [("idle", "calm", 2.2), ("point", "calm", 1.2), ("idle", "calm", 1.6), ("cheer", "happy", 0.6), ("idle", "happy", 1.6)]
        // at the pond: pointing at the ducks, a wave at them
        case "ducks": return [("point", "calm", 1.4), ("idle", "calm", 1.8), ("wave", "happy", 0.6), ("idle", "calm", 2.4)]
        // at the assay office's counter: how did the dig go?
        case "ask": return [("ask", "wait", 1.6), ("idle", "wait", 2.0), ("point", "calm", 1.0), ("idle", "calm", 1.8)]
        default: return [(act, "calm", 3), ("idle", "calm", 2)]
        }
    }
    /// Who came over: a wave, then the talk (a question, a point, a laugh); who they came to: a wave back, then the same.
    static let visitor: [IdleMotion.Step] = [("wave", "happy", 0.7), ("idle", "happy", 0.9), ("ask", "wait", 1.4), ("idle", "calm", 1.2),
                                             ("point", "calm", 1.1), ("idle", "happy", 1.5), ("cheer", "happy", 0.6), ("idle", "calm", 1.4)]
    static let host: [IdleMotion.Step] = [("idle", "calm", 0.6), ("wave", "happy", 0.7), ("idle", "calm", 1.6), ("point", "calm", 1.1),
                                          ("idle", "happy", 1.3), ("ask", "wait", 1.2), ("idle", "calm", 1.4)]
    /// Whether someone at offset d (tiles) from another stands beside them on screen, not over them: a figure is about
    /// 12 art units wide, a tile along i or j moves 16 across.
    static func besideOnScreen(_ d: CGPoint) -> Bool { abs(d.x - d.y) * 16 >= 14 }
    /// where someone standing looks when they look aside, and when: 3.5 s of every 12
    static let aside = ["down": "right", "right": "down", "left": "down", "up": "left"]
    static func looksAside(t: Double) -> Bool { t.truncatingRemainder(dividingBy: 12) >= 8.5 }

    /// How far p is from a straight piece along i or j.
    static func segment(_ p: CGPoint, _ a: CGPoint, _ b: CGPoint) -> CGFloat {
        let dx = max(min(a.x, b.x) - p.x, 0, p.x - max(a.x, b.x)), dy = max(min(a.y, b.y) - p.y, 0, p.y - max(a.y, b.y))
        return hypot(dx, dy)
    }

    // MARK: who is where

    /// Where everyone on foot is (not who sits): for the vans, which stop for people in the road.
    public var onFoot: [CGPoint] { people.filter { $0.mode != .sit }.map(\.pos) }

    /// Whether a walker (the team on the roads) stepping from p towards next would close in on one of them: then the
    /// walker waits. They never stop on a lane, so the wait is short.
    /// After a few seconds' wait (`groundOnly`) only the room on the ground counts: they pass behind each other on
    /// screen for a moment, never through each other.
    public func inWay(_ p: CGPoint, to next: CGPoint, groundOnly: Bool = false) -> Bool {
        let d = CGPoint(x: next.x - p.x, y: next.y - p.y), len = hypot(d.x, d.y)
        guard len > 0.001 else { return false }
        let q = CGPoint(x: p.x + d.x / len * 0.05, y: p.y + d.y / len * 0.05)
        return people.contains { Self.closesIn(from: p, to: q, on: $0.pos, seated: $0.atSeat, groundOnly: groundOnly) }
    }

    /// How much room two people have, 1 just enough: on the ground (`gap`, a sitter `seatedGap`) and on screen, where one
    /// who stands right behind another along the line of sight (i and j both larger) is hidden by them even a tile off:
    /// there each keeps a body's width across (13 art units) or most of a body's height up and down (18).
    public static func room(_ a: CGPoint, _ b: CGPoint, seated: Bool = false) -> CGFloat {
        let di = b.x - a.x, dj = b.y - a.y, ground = hypot(di, dj) / (seated ? seatedGap : gap)
        if seated { return ground }
        return min(ground, screenRoom(a, b))
    }
    /// The room two figures have on screen alone, 1 just enough (a body's width across, most of its height up and down).
    static func screenRoom(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        let di = b.x - a.x, dj = b.y - a.y
        return hypot((di - dj) * 16 / 13, (di + dj) * 8 / 18)
    }
    /// Whether a step from p to q takes someone closer than they may come to o. A step away from o on the ground is
    /// free, so whoever is too close can always get away and two never wait for each other for good, unless it slides
    /// them further over o on screen (6 Dec: a step away along the line of sight walked one straight through the other).
    /// `away`: whether that holds for a step away too (not for a walker of the team: who is in its way always steps aside).
    static func closesIn(from p: CGPoint, to q: CGPoint, on o: CGPoint, seated: Bool, groundOnly: Bool = false, away: Bool = true) -> Bool {
        let d0 = hypot(p.x - o.x, p.y - o.y), d1 = hypot(q.x - o.x, q.y - o.y)
        guard d1 < d0 - 0.0001 else {
            // (one too close on the ground gets away first, whatever it looks like, and so does one long held up)
            let s0 = screenRoom(p, o)
            return away && !seated && !groundOnly && d0 >= gap && s0 < 1 && screenRoom(q, o) < s0 - 0.0001
        }
        if groundOnly && !seated { return d1 < gap }
        return room(q, o, seated: seated) < 1
    }

    /// Who k would close in on with a step to q: one of the others, or a walker (as -1).
    func blocker(_ k: Int, to q: CGPoint, walkers: [CGPoint]) -> Int? {
        // held up a while: a step away is free again, even one that slides over someone on screen (two who stand over
        // each other, each in the other's way, would otherwise wait for good)
        let p = people[k].pos, groundOnly = people[k].stalled > 4, away = people[k].stalled <= 1
        for (n, o) in people.enumerated() where n != k && Self.closesIn(from: p, to: q, on: o.pos, seated: o.atSeat, groundOnly: groundOnly, away: away) { return n }
        return walkers.contains { Self.closesIn(from: p, to: q, on: $0, seated: false, groundOnly: groundOnly, away: false) } ? -1 : nil
    }

    // MARK: a step of time

    /// Moves everyone on by dt seconds. `walkers`: where the team on the roads is; `traffic`: the vans.
    public mutating func step(_ dt: Double, walkers: [CGPoint] = [], traffic: Traffic = Traffic([])) {
        clock += dt
        // in a fixed order: who moves first decides who waits, so it is the same on every machine and run
        for k in people.indices { advance(k, dt, walkers: walkers, traffic: traffic) }
    }

    private mutating func advance(_ k: Int, _ dt: Double, walkers: [CGPoint], traffic: Traffic) {
        people[k].moving = false
        switch people[k].mode {
        case .sit, .stand:
            // someone on their way to talk with them, or talking: they stay
            if let v = people[k].visitor {
                if people.indices.contains(v), isVisiting(v, k) { people[k].until = max(people[k].until, clock + 1); return }
                people[k].visitor = nil
            }
            // someone else stays right over them on screen (waiting at the kerb in front of them, stopped behind them):
            // the two read as one figure, so who stands about moves on (passing by is fine: that is over in a moment)
            if people[k].mode == .stand, people[k].talk == nil {
                let me = people[k].pos
                let over = people.indices.contains { $0 != k && !people[$0].atSeat && Self.screenRoom(me, people[$0].pos) < Self.oneFigure }
                    || walkers.contains { Self.screenRoom(me, $0) < Self.oneFigure }
                people[k].covered = over ? people[k].covered + dt : 0
                if people[k].covered > 2 { people[k].covered = 0; people[k].until = min(people[k].until, clock) }
            }
            guard people[k].talk == nil, clock >= people[k].until else { return }
            if people[k].mode == .sit {
                // up from the seat only when nobody stands at its front
                guard let s = people[k].spot, clear(walk.spots[s].from, except: k, walkers: walkers) else { people[k].until = clock + 1; return }
                people[k].mode = .standUp
            } else { decide(k, walkers: walkers) }
        case .sitDown, .standUp:
            guard let s = people[k].spot else { people[k].mode = .stand; return }
            let sp = walk.spots[s], up = people[k].mode == .standUp
            people[k].slide = min(1, max(0, people[k].slide + CGFloat(dt / 0.6) * (up ? -1 : 1)))
            let t = people[k].slide
            let q = CGPoint(x: sp.from.x + (sp.at.x - sp.from.x) * t, y: sp.from.y + (sp.at.y - sp.from.y) * t)
            // getting up while someone walks past the bench: wait for them
            if up, blocker(k, to: q, walkers: walkers) != nil { people[k].slide = min(1, people[k].slide + CGFloat(dt / 0.6)); return }
            people[k].pos = q
            if up, t <= 0 { people[k].pos = sp.from; decide(k, walkers: walkers) }
            if !up, t >= 1 { people[k].mode = .sit; people[k].until = clock + Double(people[k].rng.range(14, 40)) }
        case .chat:
            guard clock >= people[k].until else { return }
            if let h = people[k].talk, people.indices.contains(h) {
                people[h].talk = nil; people[h].visitor = nil
                if let s = people[h].spot { people[h].dir = walk.spots[s].dir }
                people[h].until = clock + Double(people[h].rng.range(3, 14))
            }
            people[k].talk = nil
            decide(k, walkers: walkers, after: people[k].goal)
        case .walk:
            walkOn(k, dt, walkers: walkers, traffic: traffic)
        }
    }

    private func isVisiting(_ v: Int, _ host: Int) -> Bool {
        if case .meet(let h, _) = people[v].goal, h == host { return people[v].mode == .walk || people[v].mode == .chat }
        return false
    }

    /// Nobody (on foot) within the gap of p.
    private func clear(_ p: CGPoint, except k: Int, walkers: [CGPoint]) -> Bool {
        !people.enumerated().contains { n, o in n != k && !o.atSeat && Self.room(p, o.pos) < 1 }
            && !walkers.contains { Self.room(p, $0) < 1 }
    }

    private mutating func walkOn(_ k: Int, _ dt: Double, walkers: [CGPoint], traffic: Traffic) {
        guard let next = people[k].path.first else { arrive(k, walkers: walkers); return }
        let p = people[k].pos, d = CGPoint(x: next.x - p.x, y: next.y - p.y), len = hypot(d.x, d.y)
        if len < 0.0001 { people[k].path.removeFirst(); return }
        let step = min(len, CGFloat(dt) * people[k].speed)
        let q = CGPoint(x: p.x + d.x / len * max(step, 0.05), y: p.y + d.y / len * max(step, 0.05))
        // a visit that takes too long (the other went off, or the way is long and busy): give it up
        if case .meet = people[k].goal, clock - people[k].started > 45 { giveUp(k, walkers: walkers); return }
        // a van coming: wait at the kerb; someone in the way: wait, and after a while go round them
        people[k].stalled += dt
        // long held up: something else (and meanwhile only the room on the ground counts, see blocker)
        if people[k].stalled > 12, Int(people[k].stalled / 12) != Int((people[k].stalled - dt) / 12) { giveUp(k, walkers: walkers); return }
        if traffic.blocks(p, to: next) { people[k].waited += dt * 0.25; return }
        if let b = blocker(k, to: q, walkers: walkers) {
            people[k].waited += dt
            // who waits longest differs per person, so two who wait for each other do not both turn at once; one who
            // waits right behind someone on screen (over them) does not stay there: round them almost at once
            let over = people.enumerated().contains { $0.offset != k && !$0.element.atSeat && Self.room(p, $0.element.pos) < 1 }
                || walkers.contains { Self.room(p, $0) < 1 }
            let patience = over ? 0.3 : 1.0 + Double(k % 4) * 0.35
            guard people[k].waited > patience else { return }
            // two on their way who wait for each other: the later one gives way, the other waits a while longer for it
            if !over, b >= 0, people[b].mode == .walk, people[b].waited > 0, k < b, people[k].waited < patience * 3 { return }
            goRound(k, from: b, walkers: walkers)
            return
        }
        people[k].waited = 0; people[k].stalled = 0
        people[k].dir = Facing.dir(d.x, d.y, current: people[k].dir)
        people[k].walked += step
        people[k].moving = true
        if step >= len { people[k].pos = next; people[k].path.removeFirst() } else { people[k].pos = CGPoint(x: p.x + d.x / len * step, y: p.y + d.y / len * step) }
    }

    /// A new way to the same place round who stands in the way (everyone within a tile and a half). When that way too
    /// starts towards someone (a narrow sidewalk), a step aside first, away from them, then on; when there is no room for
    /// that either, something else.
    private mutating func goRound(_ k: Int, from b: Int, walkers: [CGPoint]) {
        people[k].waited = 0
        let p = people[k].pos
        let others = people.enumerated().filter { $0.offset != k && !$0.element.atSeat }.map(\.element.pos) + walkers
        let near = others.filter { hypot($0.x - p.x, $0.y - p.y) < 1.5 && hypot($0.x - p.x, $0.y - p.y) > 0.25 }
        guard let target = people[k].path.last else { giveUp(k, walkers: walkers); return }
        if let way = map.find(p, target, avoiding: near, r: 0.55), way.count >= 2 {
            let w = trim(way, at: p)
            if let n = w.first, !closesIn(k, toward: n, walkers: walkers) { people[k].path = w; return }
        }
        // aside: the axis step (0.8 to 1.2 tiles) that ends furthest from whoever is near, clear of everything on the way
        let them = b >= 0 ? people[b].pos : walkers.min { hypot($0.x - p.x, $0.y - p.y) < hypot($1.x - p.x, $1.y - p.y) } ?? p
        var best: (CGPoint, CGFloat)?
        for v in [CGPoint(x: 1, y: 0), CGPoint(x: -1, y: 0), CGPoint(x: 0, y: 1), CGPoint(x: 0, y: -1)] {
            for d in [CGFloat(0.8), 1.0, 1.2] {
                let c = CGPoint(x: p.x + v.x * d, y: p.y + v.y * d)
                // every tenth of a tile on the way, and the end itself (a stride of tenths can stop short of it)
                let path = (Array(stride(from: CGFloat(0.1), to: d, by: 0.1)) + [d]).map { CGPoint(x: p.x + v.x * $0, y: p.y + v.y * $0) }
                guard path.allSatisfy({ map.free($0) && [1, 2].contains(walk.tile($0)) }), !closesIn(k, toward: c, walkers: walkers),
                      others.allSatisfy({ Self.room(c, $0) >= 1.25 }) else { continue }
                let far = hypot(c.x - them.x, c.y - them.y)
                if far > hypot(p.x - them.x, p.y - them.y), far > (best?.1 ?? 0) { best = (c, far) }
            }
        }
        guard let (c, _) = best else { giveUp(k, walkers: walkers); return }
        people[k].path = [c] + (map.find(c, target).map { trim($0, at: c) } ?? [])
    }

    /// Whether k's first bit of a step towards n closes in on someone.
    private func closesIn(_ k: Int, toward n: CGPoint, walkers: [CGPoint]) -> Bool {
        let p = people[k].pos, d = CGPoint(x: n.x - p.x, y: n.y - p.y), len = hypot(d.x, d.y)
        guard len > 0.001 else { return false }
        return blocker(k, to: CGPoint(x: p.x + d.x / len * 0.05, y: p.y + d.y / len * 0.05), walkers: walkers) != nil
    }

    /// A way without its start and the snap onto the grid right by it: a hair's step that would close in on who stands
    /// right there would hold them up for good. Not a snap that is a corner, though: going straight on past it would
    /// cut across what they keep off (6 Dec: one stopped just short of the corner of a zebra cut across the road).
    func trim(_ way: [CGPoint], at p: CGPoint) -> [CGPoint] {
        var w = Array(way.dropFirst())
        while w.count > 1, hypot(w[0].x - p.x, w[0].y - p.y) < 0.15, onGround(p, w[1]) { w.removeFirst() }
        return w
    }

    /// Whether the straight line from a to b stays on ground they walk (a zebra counts).
    func onGround(_ a: CGPoint, _ b: CGPoint) -> Bool {
        let n = max(1, Int(hypot(b.x - a.x, b.y - a.y) / 0.05))
        return (0...n).allSatisfy { k in
            let t = CGFloat(k) / CGFloat(n)
            return [1, 2].contains(walk.tile(CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)))
        }
    }

    /// Off to something else (the spot they were going to is free again; who they went to see is not waited for).
    private mutating func giveUp(_ k: Int, walkers: [CGPoint]) {
        if case .meet(let h, _) = people[k].goal, people.indices.contains(h), people[h].visitor == k { people[h].visitor = nil }
        let was = people[k].goal
        people[k].spot = nil; people[k].goal = .none
        decide(k, walkers: walkers, after: was)
    }

    private mutating func arrive(_ k: Int, walkers: [CGPoint]) {
        switch people[k].goal {
        case .spot(let s):
            let sp = walk.spots[s]
            people[k].dir = sp.dir
            if sp.seated { people[k].mode = .sitDown; people[k].slide = 0 } else {
                people[k].mode = .stand; people[k].pos = sp.at
                people[k].until = clock + Double(people[k].rng.range(10, 28))
            }
        case .meet(let h, _):
            guard people.indices.contains(h), people[h].visitor == k, people[h].talk == nil, [.sit, .stand].contains(people[h].mode) else { giveUp(k, walkers: walkers); return }
            let v = CGPoint(x: people[h].pos.x - people[k].pos.x, y: people[h].pos.y - people[k].pos.y)
            people[k].dir = Facing.dir(v.x, v.y)
            people[k].mode = .chat; people[k].talk = h; people[k].started = clock
            people[k].until = clock + Double(people[k].rng.range(8, 14))
            people[h].talk = k
            if people[h].mode == .stand { people[h].dir = Facing.dir(-v.x, -v.y) }
        case .none:
            decide(k, walkers: walkers)
        }
    }

    /// What next: now and then over to someone to talk, else the next thing to do (one nearby more likely than one far).
    private mutating func decide(_ k: Int, walkers: [CGPoint], after last: Goal = .none) {
        let me = people[k].pos
        var old: Int?
        if let s = people[k].spot, people[k].goal != .none || [.stand, .sit, .standUp].contains(people[k].mode) { old = s }
        people[k].spot = nil; people[k].goal = .none; people[k].talk = nil; people[k].slide = 0
        people[k].mode = .walk; people[k].started = clock; people[k].path = []; people[k].waited = 0
        // the one they just talked with, they do not go and see again right away
        var lastHost: Int?
        if case .meet(let h, _) = last { lastHost = h }
        if people[k].rng.next() < (walk.ownHeights ? 0.5 : 0.35), let (h, at) = someoneToSee(k, not: lastHost), let way = map.find(me, at) {
            people[k].goal = .meet(h, at); people[k].path = trim(way, at: me) + [at]
            people[h].visitor = k
            return
        }
        let free = spots.indices.filter { s in s != old && !people.contains { $0.spot == s } && !crowded(spots[s].from, except: k) }
        var tries = free
        for _ in 0..<5 where !tries.isEmpty {
            let weights = tries.map { s -> CGFloat in let d = hypot(spots[s].from.x - me.x, spots[s].from.y - me.y); return 1 / (1 + (d / 9) * (d / 9)) }
            var r = people[k].rng.next() * weights.reduce(0, +), pick = tries.count - 1
            for (n, w) in weights.enumerated() { if r < w { pick = n; break }; r -= w }
            let s = tries.remove(at: pick)
            if let way = map.find(me, spots[s].from) {
                people[k].spot = s; people[k].goal = .spot(s)
                people[k].path = trim(way, at: me) + (spots[s].seated ? [] : [spots[s].at])
                return
            }
        }
        // nowhere to go just now: stand a moment and think again
        people[k].mode = .stand; people[k].until = clock + 2
        if let o = old { people[k].spot = o }
    }

    /// Whether p is too near where someone else is or will be (on the ground or on screen): where they stand, the front
    /// of the spot they hold, where they go to talk. Nobody heads for a place they could not reach without coming too
    /// close to someone, nor stands about where they would.
    func crowded(_ p: CGPoint, except k: Int, host: Int? = nil) -> Bool {
        people.enumerated().contains { n, o in
            guard n != k else { return false }
            var places: [CGPoint] = []
            if n != host {
                if !o.atSeat { places.append(o.pos) }
                if let s = o.spot { places.append(walk.spots[s].from) }
            }
            if case .meet(_, let q) = o.goal { places.append(q) }
            return places.contains { Self.room(p, $0) < 1.15 }
        }
    }

    /// Someone at a spot (not talking, nobody on the way to them) with a free place to stand and talk to them, a talk's
    /// width off, square to them: in front of a bench for who sits.
    private func someoneToSee(_ k: Int, not skip: Int?) -> (Int, CGPoint)? {
        // (a village lies wider apart than the town's plaza: they walk further to see someone)
        let me = people[k].pos, far: CGFloat = walk.ownHeights ? 30 : 16
        let hosts = people.indices.filter { h in
            h != k && h != skip && people[h].talk == nil && people[h].visitor == nil && [.sit, .stand].contains(people[h].mode)
                && people[h].spot != nil && hypot(people[h].pos.x - me.x, people[h].pos.y - me.y) < far
                && people[h].until - clock > 4
        }
        guard !hosts.isEmpty else { return nil }
        var rng = people[k].rng
        let h = hosts[Int(rng.next() * CGFloat(hosts.count)) % hosts.count]
        let sp = walk.spots[people[h].spot!]
        var options: [CGPoint]
        if sp.seated {
            // beside who sits, in front of the seat and off to one side: never right in front of them, where the two would
            // stand over each other on screen
            let f = Facing.vector(sp.dir)
            options = [0.85, 1.0, 1.15].flatMap { r in (0..<16).map { a -> CGPoint in
                let th = Double(a) / 16 * 2 * .pi
                return CGPoint(x: sp.at.x + r * CGFloat(cos(th)), y: sp.at.y + r * CGFloat(sin(th)))
            } }.filter { p in
                let d = CGPoint(x: p.x - sp.at.x, y: p.y - sp.at.y), l = hypot(d.x, d.y)
                return (d.x * f.x + d.y * f.y) / l > 0.2 && Self.besideOnScreen(d)
            }
            options.sort { abs(hypot($0.x - sp.at.x, $0.y - sp.at.y) - 1) < abs(hypot($1.x - sp.at.x, $1.y - sp.at.y) - 1) }
        } else {
            options = [(1, 0), (-1, 0), (0, 1), (0, -1)].map { CGPoint(x: sp.at.x + CGFloat($0.0) * Self.talkGap, y: sp.at.y + CGFloat($0.1) * Self.talkGap) }
            // facing you if it can: the visitor stands in front (larger i or j) less often than behind, so both are seen
            options.sort { ($0.x + $0.y) < ($1.x + $1.y) }
        }
        let at = options.first { p in
            (sp.seated ? map.free(p) : map.open(p)) && walk.tile(p) == 1 && walk.roads.distance(p) >= 0.9
                && !spots.enumerated().contains { n, s in n != people[h].spot && (hypot(s.from.x - p.x, s.from.y - p.y) < 0.8 || hypot(s.at.x - p.x, s.at.y - p.y) < 0.8) }
                && !crowded(p, except: k, host: h)
        }
        return at.map { (h, $0) }
    }
}
