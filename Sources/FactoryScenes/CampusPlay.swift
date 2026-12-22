import CoreGraphics
import Foundation

/// How the island's animals and the balloon move (5 Dec), as plain functions of time, so a test can follow them:
/// birds that really fly (flocks on big rounds over the island, perched birds off for a loop and back), and what
/// something does when you click it (a duck hops, the balloon fires its burner and rises, then sinks back). In art
/// units, y up.
public enum CampusPlay {
    // MARK: flying

    /// A flock's place on its round over the island, t seconds in: its offset from the island's middle, and whether
    /// it flies to the right. Each flock its own round, size and way round; a lazy figure of eight in it, so they
    /// swing out over the edge and back in.
    public static func flock(_ t: Double, _ n: Int) -> (p: CGPoint, right: Bool) {
        let rounds: [(rx: Double, ry: Double, period: Double, way: Double, start: Double)] =
            [(430, 120, 66, 1, 0), (330, 95, 54, -1, 2.2), (520, 150, 84, 1, 4.1)]
        let r = rounds[((n % rounds.count) + rounds.count) % rounds.count]
        let th = r.way * 2 * .pi * t / r.period + r.start
        let p = CGPoint(x: r.rx * cos(th), y: r.ry * sin(th) + 30 * sin(2 * th))
        let vx = -r.rx * sin(th) * r.way
        return (p, vx > 0)
    }

    /// Vultures on the warm air: slow rings to one side of the sky's middle, the rings themselves drifting a little.
    public static func soar(_ t: Double) -> (p: CGPoint, right: Bool) {
        let th = 2 * .pi * t / 24
        return (CGPoint(x: -250 + 40 * sin(t * 0.05) + 120 * cos(th), y: 210 + 52 * sin(th)), -sin(th) > 0)
    }

    /// How high the flocks fly their rounds (model units): the height of the sky's middle they circle.
    public static let flockHeight: CGFloat = 150

    /// The tile under a point in the sky (art units, y down) at height z: where it is, for the draw order.
    public static func underSky(_ p: CGPoint, z: CGFloat) -> (i: CGFloat, j: CGFloat) {
        let a = p.x / 16, b = (p.y + z * 1.08) / 8
        return ((a + b) / 2, (b - a) / 2)
    }

    /// Wings: 1 gliding, down to 0.55 at the bottom of a beat. A bird beats its wings for a while, then glides.
    public static func wings(_ t: Double, beating: Bool = false) -> CGFloat {
        let k = t.truncatingRemainder(dividingBy: 3.4)
        guard beating || k < 1.3 else { return 1 }
        return 1 - 0.45 * CGFloat(abs(sin(t * 13)))
    }

    /// How long a perched bird's flight takes.
    public static let flightLength = 7.0

    /// A perched bird's flight, s from 0 (it takes off) to 1 (it lands where it sat): out the way `way` says (+1
    /// right), a loop up and round, and back, always above its perch. Smooth at both ends: it lifts off and settles.
    public static func flight(_ s: Double, way: CGFloat, out: CGFloat = 150, lift: CGFloat = 70) -> (p: CGPoint, right: Bool) {
        let e = smooth(min(1, max(0, s))), phi = 2 * Double.pi * e
        let x = way * out * CGFloat(0.5 * (1 - cos(phi)))
        let y = lift * CGFloat(sin(phi / 2) + 0.35 * sin(phi))
        return (CGPoint(x: x, y: y), way * CGFloat(sin(phi)) >= 0)
    }

    // MARK: what a click does

    /// The balloon after you fire its burner, `age` seconds ago: how far it has risen. Up for four seconds while the
    /// burner roars, a while at the top, then a slow sink back to where it drifts.
    public static func balloonLift(_ age: Double) -> CGFloat {
        switch age {
        case ..<0: return 0
        case ..<4: return top * CGFloat(smooth(age / 4))
        case ..<7: return top
        case ..<15: return top * CGFloat(1 - smooth((age - 7) / 8))
        default: return 0
        }
    }
    public static let top: CGFloat = 70
    /// The burner's flame: lit for the first 1.8 seconds, flickering.
    public static func flame(_ age: Double) -> CGFloat {
        guard age >= 0, age < 1.8 else { return 0 }
        let fade = age < 0.1 ? age / 0.1 : (age > 1.5 ? (1.8 - age) / 0.3 : 1)
        return CGFloat(fade * (0.8 + 0.2 * sin(age * 47)))
    }
    /// Firing again while it is up: the age on a fresh rise that starts from where it is now, so it climbs on from
    /// there without a jump.
    public static func refire(lift: CGFloat) -> Double {
        guard lift > 0 else { return 0 }
        var lo = 0.0, hi = 4.0
        for _ in 0..<30 { let m = (lo + hi) / 2; if balloonLift(m) < lift { lo = m } else { hi = m } }
        return lo
    }

    /// A small jump `age` seconds after a click: up `height` and down in `length` seconds, and once more, smaller.
    public static func hop(_ age: Double, height: CGFloat, length: Double = 0.35) -> CGFloat {
        guard age >= 0 else { return 0 }
        if age < length { return height * CGFloat(sin(.pi * age / length)) }
        if age < length * 1.6 { return height * 0.35 * CGFloat(sin(.pi * (age - length) / (length * 0.6))) }
        return 0
    }

    /// A light bob that settles: down, up and still in `length` seconds (an islet, a van's horn shaking it).
    public static func bob(_ age: Double, depth: CGFloat, length: Double = 1.2) -> CGFloat {
        guard age >= 0, age < length else { return 0 }
        return -depth * CGFloat(sin(2 * .pi * 2 * age / length) * (1 - age / length))
    }

    static func smooth(_ x: Double) -> Double { let x = min(1, max(0, x)); return x * x * (3 - 2 * x) }
}
