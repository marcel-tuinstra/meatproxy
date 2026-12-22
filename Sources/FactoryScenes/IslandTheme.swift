import CoreGraphics

/// Which island the work stands on (Settings): the floating town, a harbour village round a lagoon, or a frontier town in
/// the desert, at the foot of the mesas. The same buildings, people and signals; its own drawing (Art/src/art/blocky-campus.js,
/// blocky-harbour.js, blocky-western.js), roads, sky and words.
public enum IslandTheme: String, CaseIterable, Identifiable, Sendable {
    case town, harbour, western
    public var id: String { rawValue }
    public var title: String {
        switch self { case .town: "Floating town"; case .harbour: "Harbour village"; case .western: "Wild West" }
    }
    public var line: String {
        switch self {
        case .town: "The plaza with its fountain, high in the sky"
        case .harbour: "Beach huts, a lagoon and a lighthouse that shines when something waits for you"
        case .western: "A main street in the desert, under the mesas; what waits for you hangs on the wanted board"
        }
    }
    /// what counts what waits for you, in a sentence
    var pillar: String {
        switch self { case .town: "the fountain"; case .harbour: "the lighthouse"; case .western: "the water tower" }
    }
    /// what the hover says of the food truck and of the waterfall
    var foodTruck: String {
        switch self {
        case .town: "The food truck is open: lunch on the plaza"
        case .harbour: "The food truck is open: lunch on the beach"
        case .western: "The chuck wagon is open: lunch on Main Street"
        }
    }
    var waterfall: String {
        switch self {
        case .town: "The brook from the duck pond runs off the edge here"
        case .harbour: "It comes out of the mountain and runs on to the lagoon"
        case .western: "The wash is dry: it has not run for years"
        }
    }
}

/// Where the team walks: a graph of one-way lanes and the ends they rest at. The town has its roundabout (CampusRoads);
/// a village has streets, each walked on the right in both directions, with a side way to every door.
public struct WalkerRoads {
    /// a road's outer end: where one steps onto the lane in, and where the lane out ends
    public struct End: Equatable { public var inStart: CGPoint, outEnd: CGPoint }
    public private(set) var ends: [End] = []
    public private(set) var lanes: [(CGPoint, CGPoint)] = []
    /// whether someone may come back to the end they left from (round the crossing); on a street they go somewhere else
    public let loops: Bool
    private var graph = LaneGraph()

    /// half the way between a street's two lanes (tiles)
    static let half: CGFloat = 0.4

    public static let town: WalkerRoads = {
        var r = WalkerRoads(loops: true)
        r.graph = CampusRoads.graph
        r.ends = CampusRoads.arms.map { End(inStart: $0.inStart, outEnd: $0.outEnd) }
        r.lanes = CampusRoads.arms.flatMap { [($0.inStart, $0.inEnd), ($0.outStart, $0.outEnd)] }
        for k in CampusRoads.loop.indices { r.lanes.append((CampusRoads.loop[k], CampusRoads.loop[(k + 1) % CampusRoads.loop.count])) }
        return r
    }()

    private init(loops: Bool) { self.loops = loops }

    /// From the middle lines of a village's streets, straight pieces along i or j that meet at their ends or halfway.
    public init(streets: [(CGPoint, CGPoint)]) {
        loops = false
        func meets(_ p: CGPoint, except k: Int) -> Bool {
            streets.enumerated().contains { $0.offset != k && CampusLocals.segment(p, $0.element.0, $0.element.1) < 0.01 }
        }
        for (k, s) in streets.enumerated() {
            let len = hypot(s.1.x - s.0.x, s.1.y - s.0.y)
            guard len > 0.01 else { continue }
            // a piece that meets another runs on to that one's far lane, so one can turn either way
            let run = (meets(s.0, except: k) ? Self.half : 0, meets(s.1, except: k) ? Self.half : 0)
            func lane(_ a: CGPoint, _ b: CGPoint, _ ra: CGFloat, _ rb: CGFloat) -> (CGPoint, CGPoint) {
                let f = CGPoint(x: (b.x - a.x) / len, y: (b.y - a.y) / len), r = CGPoint(x: -f.y * Self.half, y: f.x * Self.half)
                return (CGPoint(x: a.x + r.x - f.x * ra, y: a.y + r.y - f.y * ra), CGPoint(x: b.x + r.x + f.x * rb, y: b.y + r.y + f.y * rb))
            }
            let there = lane(s.0, s.1, run.0, run.1), back = lane(s.1, s.0, run.1, run.0)
            lanes += [there, back]
            if run.0 == 0 { ends.append(End(inStart: there.0, outEnd: back.1)) }
            if run.1 == 0 { ends.append(End(inStart: back.0, outEnd: there.1)) }
        }
        for l in lanes { graph.lane(l.0, l.1, oneWay: true) }
        graph.build()
    }

    /// From one end to another: the sidestep to the lane in, the shortest way, and out.
    public func trip(from: Int, to: Int) -> [CGPoint] {
        let a = ends[from], b = ends[to]
        guard let s = graph.nearest(a.inStart), let e = graph.nearest(b.outEnd), let p = graph.path(s, e) else { return [a.outEnd, a.inStart] }
        return [a.outEnd] + p
    }

    /// How far p is from the nearest lane (tiles).
    public func distance(_ p: CGPoint) -> CGFloat { lanes.map { CampusLocals.segment(p, $0.0, $0.1) }.min() ?? .infinity }
}
