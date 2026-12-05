import CoreGraphics
import FactoryCore

/// What a floor sounds like at work (6 Dec), decided from what the people on it do, frame by frame: a burst of typing
/// when someone at a desk starts typing, a mouse click as someone turns to read, a spoon in a mug, a chair as someone
/// gets up or sits down, the coffee machine when someone reaches the lounge, a desk phone when someone starts waiting
/// for you, the printer when a job is done. Under it all, the murmur of the floor, as loud as the floor is busy.
/// Plain state and rules (no audio here), so a test can follow it; FloorScene plays what it says through IslandSounds.
public struct WorkfloorSounds {
    /// One person on the floor this frame.
    public struct Person: Equatable {
        public var id: String
        /// the pose of their loop now (type, typeB, read, point, mug, …), and which step of the loop it is
        public var pose: String, step: Int
        public var state: SessionState
        public var room: String
        public var walking: Bool, seated: Bool
        /// how long the typing at the start of their loop lasts (0: their loop doesn't start with typing)
        public var burst: Double
        /// -1 (the window's left edge) … 1 (right); whether you can see them
        public var pan: CGFloat, visible: Bool
        public init(id: String, pose: String, step: Int, state: SessionState, room: String, walking: Bool = false,
                    seated: Bool = false, burst: Double = 0, pan: CGFloat = 0, visible: Bool = true) {
            self.id = id; self.pose = pose; self.step = step; self.state = state; self.room = room
            self.walking = walking; self.seated = seated; self.burst = burst; self.pan = pan; self.visible = visible
        }
    }

    /// A sound to play now.
    public struct Cue: Equatable {
        public var sound: SoundClips.Sound, pan: CGFloat, gain: Float, seed: UInt64, length: Double?
    }

    private var seen: [String: Person] = [:]
    private var clock = 0.0
    private var last: [SoundClips.Sound: Double] = [:]
    /// when each burst of typing now sounding ends
    private var typing: [Double] = []
    private var random = SeededRandom(17)

    /// At most this many keyboards at once: a busy floor sounds busy, not like a hailstorm.
    public static let keyboards = 4
    /// The fewest seconds between two of the same: a phone, a printer, the coffee machine don't go off in a row.
    static let spacing: [SoundClips.Sound: Double] = [.phone: 15, .printer: 20, .stapler: 8, .coffee: 25, .spoon: 4, .chair: 0.6, .click: 0.3]

    public init() {}

    /// One frame, `dt` seconds after the last: what to play now, and how loud the murmur is (0 … 1).
    public mutating func step(_ people: [Person], dt: Double) -> (cues: [Cue], hum: Float) {
        clock += dt
        typing.removeAll { $0 <= clock }
        var cues: [Cue] = []
        func cue(_ s: SoundClips.Sound, _ p: Person, gain: Float = 1, length: Double? = nil) {
            if let gap = Self.spacing[s], let t = last[s], clock - t < gap { return }
            last[s] = clock
            var who = SeededRandom(p.id)
            let seed = UInt64(who.next() * 9973) &+ UInt64(clock * 10)
            cues.append(Cue(sound: s, pan: p.pan, gain: gain * (p.visible ? 1 : 0.35), seed: seed, length: length))
        }
        for p in people {
            // someone just come into view makes no sound of arriving: a floor you open doesn't go off all at once
            guard let was = seen[p.id] else { continue }
            let newStep = p.step != was.step
            if !p.walking, newStep, p.step == 0, p.burst > 0, p.pose.hasPrefix("type"), typing.count < Self.keyboards {
                typing.append(clock + p.burst)
                cue(.type, p, gain: Float(random.range(0.75, 1)), length: p.burst)
            }
            if !p.walking, newStep, p.state == .working, p.pose == "read" || p.pose == "point", random.next() < 0.45 { cue(.click, p) }
            if !p.walking, newStep, p.pose == "mug", was.pose != "mug", random.next() < 0.4 { cue(.spoon, p) }
            // up from a chair, or down into one
            if p.walking && !was.walking && was.seated { cue(.chair, p) }
            if !p.walking && was.walking && p.seated { cue(.chair, p) }
            if !p.walking && was.walking && p.room == FloorRoom.lounge.rawValue { cue(.coffee, p, gain: 0.8) }
            if p.state != was.state {
                if p.state == .waiting { cue(.phone, p) }
                if p.state == .done { random.next() < 0.6 ? cue(.printer, p) : cue(.stapler, p) }
            }
        }
        seen = Dictionary(people.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        return (cues, Self.hum(people))
    }

    /// The murmur: nothing on an empty floor, a low hum with a few people, full when the floor is crowded and at work.
    public static func hum(_ people: [Person]) -> Float {
        guard !people.isEmpty else { return 0 }
        let busy = people.reduce(0.0) { n, p in n + (p.state == .done ? 0.4 : (p.state == .working ? 1 : 0.7)) }
        return Float(min(1, 0.12 + busy / 10))
    }
}
