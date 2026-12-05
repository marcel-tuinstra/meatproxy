import CoreGraphics

/// The campus's vans (5 Dec): each drives its road the way it faces, from one turning circle to the other, fades out
/// there and comes back in at the start. A van waits at the junction while one on the other road is in it, keeps its
/// distance to the van ahead in its lane, and stops for anyone in the road just ahead of it. All in tiles.
public struct Traffic {
    public struct Car: Equatable {
        public var id: String
        /// along i (it faces SE) or along j (it faces SW)
        public var alongI: Bool
        /// where the art drew it (its middle, along its axis), its lane (across), its length
        public var at: CGFloat, lane: CGFloat, len: CGFloat
        /// the stretch it drives: it comes in at `from` and leaves at `to`
        public var from: CGFloat, to: CGFloat
        /// where its middle is now, and how much of it shows (it fades at the ends of its road)
        public var s: CGFloat
        public var alpha: CGFloat = 1
        public var waiting = false

        public init(id: String, alongI: Bool, at: CGFloat, lane: CGFloat, len: CGFloat, from: CGFloat, to: CGFloat) {
            self.id = id; self.alongI = alongI; self.at = at; self.lane = lane; self.len = len; self.from = from; self.to = to
            s = at
        }
        public var front: CGFloat { s + len / 2 }
        public var rear: CGFloat { s - len / 2 }
        /// its front corner nearest you, (i, j): what decides what it is drawn in front of
        /// its footprint in tiles: i0, j0, i1, j1
        public var box: (i0: CGFloat, j0: CGFloat, i1: CGFloat, j1: CGFloat) {
            alongI ? (rear, lane - 0.78, front, lane + 0.78) : (lane - 0.78, rear, lane + 0.78, front)
        }
        /// how far it has come from where it was drawn, on screen (art units): along i is down-right, along j down-left
        public var shift: CGPoint {
            let d = s - at
            return alongI ? CGPoint(x: d * 16, y: d * 8) : CGPoint(x: -d * 16, y: d * 8)
        }
    }

    /// Its draw order among the art's objects (their keys): just over everything it stands wholly in front of (past a
    /// box's far side along i or j, and level with it across), and under the rest, so a lamp or a tree on the near kerb
    /// stays in front of it as it drives by. A long van beside a thin lamp is the case a point's depth gets wrong.
    /// When what it is past and what is in front of it disagree (keys from the art's own order), what is in front wins:
    /// better a van a little behind something than drawn through it.
    public static func key(_ c: Car, boxes: [Box]) -> CGFloat {
        let b = c.box
        var lo = b.i0 + b.j0 + 0.3, hi = CGFloat.greatestFiniteMagnitude
        for o in boxes {
            let levelJ = o.j0 < b.j1 + 1 && o.j1 > b.j0 - 1, levelI = o.i0 < b.i1 + 1 && o.i1 > b.i0 - 1
            if (b.i0 >= o.i1 && levelJ) || (b.j0 >= o.j1 && levelI) { lo = max(lo, o.key + 0.005) }
            else if (o.i0 >= b.i1 && levelJ) || (o.j0 >= b.j1 && levelI) { hi = min(hi, o.key - 0.005) }
        }
        return min(lo, hi)
    }

    /// Someone on foot at `p` stepping towards `next` waits when that step would take them into a van (its footprint
    /// with room round it). Someone already that close may step on: away from it, since a van never drives at anyone.
    public func blocks(_ p: CGPoint, to next: CGPoint) -> Bool {
        let d = CGPoint(x: next.x - p.x, y: next.y - p.y), len = hypot(d.x, d.y)
        guard len > 0.001 else { return false }
        let ahead = CGPoint(x: p.x + d.x / len * min(len, 0.35), y: p.y + d.y / len * min(len, 0.35))
        func near(_ q: CGPoint, _ c: Car) -> Bool {
            let b = c.box, m: CGFloat = 0.3
            return q.x > b.i0 - m && q.x < b.i1 + m && q.y > b.j0 - m && q.y < b.j1 + m
        }
        return cars.contains { $0.alpha > 0 && near(ahead, $0) && !near(p, $0) }
    }

    /// tiles a second
    public static let speed: CGFloat = 2.2
    /// the junction: the road along i runs at j 21–25, the one along j at i 30–34 (with a little margin)
    static let junctionI: ClosedRange<CGFloat> = 29.6...34.4, junctionJ: ClosedRange<CGFloat> = 20.6...25.4

    public var cars: [Car]
    public init(_ cars: [Car]) { self.cars = cars }

    static func inJunction(_ c: Car, at s: CGFloat) -> Bool {
        let r = c.alongI ? junctionI : junctionJ
        return s + c.len / 2 > r.lowerBound && s - c.len / 2 < r.upperBound
    }

    /// One step: `people` are where everyone on foot stands (i, j). In a fixed order, so the same everywhere.
    public mutating func step(_ dt: Double, people: [CGPoint]) {
        let d = Self.speed * CGFloat(dt)
        for k in cars.indices {
            var c = cars[k]
            // gone at the end of its road: back at the start once its lane is clear there, fading in
            if c.alpha <= 0 {
                let start = c.from + c.len / 2
                let clear = !cars.enumerated().contains { $0.offset != k && $0.element.alongI == c.alongI && $0.element.lane == c.lane && $0.element.alpha > 0
                    && $0.element.rear < start + c.len / 2 + 1.2 && $0.element.front > start - c.len / 2 - 0.2 }
                if clear { c.s = start; c.alpha = 0.01 }
                cars[k] = c; continue
            }
            let next = c.s + d
            var wait = false
            // the junction: not into it while a van on the other road is in it
            if !Self.inJunction(c, at: c.s), Self.inJunction(c, at: next),
               cars.enumerated().contains(where: { $0.offset != k && $0.element.alongI != c.alongI && $0.element.alpha > 0 && Self.inJunction($0.element, at: $0.element.s) }) { wait = true }
            // the van ahead in its lane
            if cars.enumerated().contains(where: { $0.offset != k && $0.element.alongI == c.alongI && $0.element.lane == c.lane && $0.element.alpha > 0
                && $0.element.s > c.s && $0.element.rear - (next + c.len / 2) < 1.0 }) { wait = true }
            // someone in the road just ahead
            for p in people {
                let along = c.alongI ? p.x : p.y, across = c.alongI ? p.y : p.x
                if abs(across - c.lane) < 1.15, along > c.front - 0.2, along < c.front + 1.5 { wait = true; break }
            }
            c.waiting = wait
            if !wait { c.s = next }
            // fading in at the start, out at the end (it keeps driving while it fades)
            if c.front > c.to { c.alpha = max(0, c.alpha - CGFloat(dt) * 1.6); }
            else if c.alpha < 1 { c.alpha = min(1, c.alpha + CGFloat(dt) * 1.6) }
            cars[k] = c
        }
    }
}
