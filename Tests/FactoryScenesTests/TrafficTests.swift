import CoreGraphics
import Testing
@testable import FactoryScenes

/// The vans on the campus roads (5 Dec): they drive, wait at the junction and for people, keep their distance, and come
/// round again.
struct TrafficTests {
    func alongI(_ id: String = "car:0", at: CGFloat = 10) -> Traffic.Car {
        Traffic.Car(id: id, alongI: true, at: at, lane: 22, len: 3.2, from: 7, to: 54.5)
    }
    func alongJ(_ id: String = "car:1", at: CGFloat = 10) -> Traffic.Car {
        Traffic.Car(id: id, alongI: false, at: at, lane: 31, len: 2.6, from: 7, to: 42.5)
    }

    @Test func aVanDrivesItsRoadTheWayItFaces() {
        var t = Traffic([alongI(), alongJ()])
        t.step(1, people: [])
        #expect(t.cars[0].s == 10 + Traffic.speed)
        #expect(t.cars[1].s == 10 + Traffic.speed)
        // on screen: along i is down and to the right, along j down and to the left
        #expect(t.cars[0].shift.x > 0 && t.cars[1].shift.x < 0)
    }

    @Test func itStopsForSomeoneInTheRoadAheadButNotForSomeoneOnTheKerb() {
        var t = Traffic([alongI()])
        t.step(0.5, people: [CGPoint(x: 12.2, y: 22.3)])   // just ahead of its front (11.6), in its lane
        #expect(t.cars[0].s == 10 && t.cars[0].waiting)
        t.step(0.5, people: [CGPoint(x: 12.2, y: 20.7)])   // on the kerb beside the road
        #expect(t.cars[0].s > 10 && !t.cars[0].waiting)
        t = Traffic([alongI()])
        t.step(0.5, people: [CGPoint(x: 8, y: 22)])        // behind it
        #expect(t.cars[0].s > 10)
    }

    @Test func atTheJunctionOneWaitsWhileTheOtherCrosses() {
        // the van along i is in the junction (i 30–34); the one along j is about to come in (j 21–25)
        var t = Traffic([alongI(at: 32), alongJ(at: 19.0)])
        t.step(0.2, people: [])
        #expect(t.cars[1].s == 19.0 && t.cars[1].waiting)
        #expect(t.cars[0].s > 32)
        // once it is through, the other goes
        for _ in 0..<20 { t.step(0.2, people: []) }
        #expect(t.cars[1].s > 19.0)
    }

    @Test func itKeepsItsDistanceToTheVanAhead() {
        var t = Traffic([alongI("car:0", at: 10), alongI("car:2", at: 13.4)])
        t.step(0.3, people: [])
        // the one behind would come within a tile of the one ahead's rear: it waits, the one ahead drives
        #expect(t.cars[1].s > 13.4)
        #expect(t.cars[0].s == 10)
    }

    @Test func atTheEndItFadesAndComesRoundAgainFromTheStart() {
        var t = Traffic([alongI(at: 53)])
        for _ in 0..<40 { t.step(0.1, people: []) }
        // it faded out past the end and is back at the start, fading in
        #expect(t.cars[0].s < 20)
        #expect(t.cars[0].alpha > 0 && t.cars[0].alpha <= 1)
        // not on top of a van at the start of its lane
        var u = Traffic([alongI("car:0", at: 53), alongI("car:2", at: 8.8)])
        u.cars[0].alpha = 0
        u.step(0.1, people: [])
        #expect(u.cars[0].alpha == 0)
    }

    @Test func aVanStaysBehindTheLampOnTheNearKerbAndInFrontOfTheTreeBehindIt() {
        // a lamp on the near kerb (j 25.15) and a tree across the road behind it (j 19.5)
        let lamp = Box(i0: 15.86, j0: 25.01, i1: 16.14, j1: 25.29, key: 41.5)
        let tree = Box(i0: 15.4, j0: 19.0, i1: 16.6, j1: 20.0, key: 36.7)
        // the van beside the lamp, its front well past it
        let k = Traffic.key(alongI(at: 16.5), boxes: [lamp, tree])
        #expect(k < lamp.key)
        #expect(k > tree.key)
    }

    @Test func whatIsInFrontOfAVanWinsOverWhatItIsPast() {
        // a tall thing behind it with a key above the food truck's beside it (the art's order never says which goes
        // first): the van goes under the truck, not through it
        let tall = Box(i0: 40, j0: 18, i1: 43, j1: 20.5, key: 70)
        let truck = Box(i0: 38.1, j0: 22.9, i1: 42.3, j1: 24.9, key: 67)
        let k = Traffic.key(alongI(at: 40), boxes: [tall, truck])
        #expect(k < truck.key)
    }

    /// 6 Dec (Henk): at the junction one van's nose went under another's. Each van was sorted against the art only,
    /// never against the other vans: one waiting past a big building behind it took that building's key and was drawn
    /// over the van crossing in front of it.
    @Test func aVanInFrontOfAnotherIsDrawnInFrontOfIt() {
        let building = Box(i0: 24, j0: 15, i1: 29, j1: 19.5, key: 80)
        let waiting = alongI(at: 28), crossing = alongJ(at: 22)      // i 26.4–29.6 | i 30.22–31.78, j 20.7–23.3
        #expect(Traffic.key(waiting, boxes: [building]) > Traffic.key(crossing, boxes: [building]))   // each on its own: wrong
        let k = Traffic.keys([waiting, crossing], boxes: [building])
        #expect(k[1] > k[0])
        #expect(k[0] > building.key)
        // a lamp in front of the crossing one keeps it under the lamp: then the waiting one goes under it instead
        let lamp = Box(i0: 32.2, j0: 21, i1: 32.5, j1: 21.3, key: 81)
        let l = Traffic.keys([waiting, crossing], boxes: [building, lamp])
        #expect(l[1] > l[0] && l[1] < lamp.key)
        // two already in the right order keep their own keys
        let far = alongJ(at: 14)
        #expect(Traffic.keys([waiting, far], boxes: []) == [Traffic.key(waiting, boxes: []), Traffic.key(far, boxes: [])])
    }

    /// 6 Dec (Henk): someone on foot beside a van's near half flipped in front of it for a frame. People are sorted against
    /// the vans too: under one in front of them, over one they stand in front of, as they were when apart.
    @MainActor @Test func someoneOnFootIsSortedAgainstTheVans() {
        let scene = CampusScene(size: CGSize(width: 1200, height: 800))
        let van = alongI(at: 10)                                       // i 8.4–11.6, j 21.22–22.78
        scene.carKeys = [(van.box, 40)]
        #expect(scene.besideVans(CGPoint(x: 11, y: 20.8), z: 500) < 400)   // on the kerb behind it
        #expect(scene.besideVans(CGPoint(x: 11, y: 23.2), z: 300) > 400)   // in the road in front of it
        #expect(scene.besideVans(CGPoint(x: 20, y: 20.8), z: 123) == 123)   // far along the road: their own key
    }

    @Test func someoneOnFootWaitsForAVanAndNeverWalksIntoIt() {
        let t = Traffic([alongI(at: 20)])                     // the van spans i 18.4–21.6, j 21.22–22.78
        // at the kerb, about to step into its side: wait
        #expect(t.blocks(CGPoint(x: 20, y: 20.6), to: CGPoint(x: 20, y: 24)))
        // crossing ahead of it, or walking away from it: go
        #expect(!t.blocks(CGPoint(x: 23, y: 20.6), to: CGPoint(x: 23, y: 24)))
        #expect(!t.blocks(CGPoint(x: 20, y: 20.6), to: CGPoint(x: 20, y: 18)))
        // already right beside it (it stopped there for someone): step on, away
        #expect(!t.blocks(CGPoint(x: 20, y: 20.95), to: CGPoint(x: 20, y: 18)))
        // a van that has faded out is not there
        var gone = t; gone.cars[0].alpha = 0
        #expect(!gone.blocks(CGPoint(x: 20, y: 20.6), to: CGPoint(x: 20, y: 24)))
    }

    @Test func aWalkerAheadAndTheVanNeverWaitForEachOther() {
        // someone crossing just ahead of the van: the van waits, they walk on
        var t = Traffic([alongI(at: 20)])
        let p = CGPoint(x: 22.2, y: 21.0), next = CGPoint(x: 22.2, y: 25)
        t.step(0.2, people: [p])
        #expect(t.cars[0].waiting)
        #expect(!t.blocks(p, to: next))
    }

    func parker(_ id: String = "car:0", at: CGFloat = 10, bay: CGFloat = 14) -> Traffic.Car {
        var c = Traffic.Car(id: id, alongI: true, at: at, lane: 22, len: 3.2, from: 7, to: 54.5, bays: [bay])
        c.bay = bay
        return c
    }

    @Test func aVanSlowsIntoItsBayStandsThereAWhileAndDrivesOn() {
        var t = Traffic([parker()])
        var stood = 0.0, last = t.cars[0].s, fastest: CGFloat = 0, slowestIn = CGFloat.infinity
        for _ in 0..<(40 * 10) {
            t.step(0.1, people: [])
            let c = t.cars[0], v = (c.s - last) / 0.1
            if c.isParked { stood += 0.1; #expect(c.s == 14) }
            if c.s > 13, c.s < 14, v > 0 { slowestIn = min(slowestIn, v) }
            fastest = max(fastest, v); last = c.s
        }
        // it came to a stop in its bay without a jolt, stood 8–20 s, then drove on (and up to speed)
        #expect(slowestIn < Traffic.speed / 2)
        #expect(stood >= 8 && stood <= 20.1)
        #expect(t.cars[0].s > 20 || t.cars[0].lap > 0)
        #expect(fastest <= Traffic.speed + 0.001)
    }

    @Test func aParkedVanPullsOutForOneBehindItAndOneCloseBehindNeverParks() {
        // parked in its bay with long to go; a van comes up behind: it pulls out, the one behind never waits long
        var p = parker(at: 14); p.parked = 30
        var t = Traffic([p, alongI("car:2", at: 6)])
        var waited = 0.0
        for _ in 0..<100 { t.step(0.1, people: []); if t.cars[1].waiting { waited += 0.1 } }
        #expect(!t.cars[0].isParked && t.cars[0].s > 14)
        #expect(waited < 2)
        // about to park with another van right behind it: it drives on instead
        var u = Traffic([parker(at: 12), alongI("car:2", at: 8.5)])
        for _ in 0..<30 { u.step(0.1, people: []) }
        #expect(!u.cars[0].isParked && u.cars[0].s > 14)
    }

    @Test func overTheirLapsTheVansParkSometimesAndOnlyInTheirBays() {
        let bays: [CGFloat] = [14, 45.5]
        var t = Traffic([Traffic.Car(id: "car:0", alongI: true, at: 16, lane: 22, len: 3.2, from: 8, to: 53.2, bays: bays),
                         Traffic.Car(id: "car:2", alongI: true, at: 48, lane: 22, len: 2.6, from: 8, to: 53.2, bays: bays),
                         Traffic.Car(id: "car:1", alongI: false, at: 36, lane: 31, len: 2.6, from: 8, to: 41.2, bays: [13.5, 34])])
        var parkedTime = 0.0, moving = 0.0, parks = Set<String>()
        var was = t.cars.map(\.isParked)
        for _ in 0..<(600 * 10) {
            t.step(0.1, people: [])
            for (k, c) in t.cars.enumerated() {
                if c.isParked { parkedTime += 0.1; #expect(c.bays.contains(c.s), "\(c.id) parked at \(c.s)") } else { moving += 0.1 }
                if c.isParked, !was[k] { parks.insert("\(c.id)@\(c.s)") }
                // two vans in one lane never overlap
                for o in t.cars where o.id != c.id && o.alongI == c.alongI && o.lane == c.lane && o.alpha > 0 && c.alpha > 0 {
                    #expect(o.rear >= c.front || o.front <= c.rear, "\(o.id) ran into \(c.id)")
                }
            }
            was = t.cars.map(\.isParked)
        }
        // each van parked now and then, in more than one bay between them, but drove most of the time
        #expect(Set(parks.map { $0.split(separator: "@")[0] }).count == 3, "\(parks)")
        #expect(parks.count >= 3)
        #expect(parkedTime > 0.15 * (parkedTime + moving) && parkedTime < 0.6 * (parkedTime + moving))
    }

    @Test func someoneStandingLooksAsideNowAndThenSomeoneSittingDoesNot() {
        let times = stride(from: 0.0, to: 24, by: 0.5)
        #expect(times.contains { CampusLocals.looksAside(t: $0) })
        #expect(times.contains { !CampusLocals.looksAside(t: $0) })
        // a sitter on the campus keeps facing the way the seat faces
        var walk = CampusWalk()
        walk.spots = [CampusLocals.Spot(act: "sit", at: CGPoint(x: 5, y: 5), z: 4, dir: "down", from: CGPoint(x: 5, y: 5.6))]
        let life = CampusLocals(walk: walk, starts: [CGPoint(x: 5, y: 5)])
        #expect(!times.contains { life.pose(0, t: $0).dir != "down" })
    }
}
