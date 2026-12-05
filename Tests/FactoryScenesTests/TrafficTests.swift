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

    @Test func someoneStandingLooksAsideNowAndThenSomeoneSittingDoesNot() {
        let times = stride(from: 0.0, to: 24, by: 0.5)
        #expect(times.contains { CampusScene.looksAside(pose: "read", t: $0) })
        #expect(times.contains { !CampusScene.looksAside(pose: "read", t: $0) })
        #expect(!times.contains { CampusScene.looksAside(pose: "sit", t: $0) })
    }
}
