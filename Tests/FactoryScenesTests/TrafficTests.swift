import CoreGraphics
import Testing
@testable import FactoryScenes

/// The vans on the campus roads (5 Dec): they drive, wait at the junction and for people, keep their distance, and come
/// round again.
struct TrafficTests {
    func alongI(_ id: String = "car:0", at: CGFloat = 10) -> Traffic.Car {
        Traffic.Car(id: id, alongI: true, at: at, lane: 24.2, len: 3.2, from: 7, to: 54.5)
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
        t.step(0.5, people: [CGPoint(x: 12.2, y: 24.0)])   // just ahead of its front (11.6), in its lane
        #expect(t.cars[0].s == 10 && t.cars[0].waiting)
        t.step(0.5, people: [CGPoint(x: 12.2, y: 27.0)])   // on the sidewalk across
        #expect(t.cars[0].s > 10 && !t.cars[0].waiting)
        t = Traffic([alongI()])
        t.step(0.5, people: [CGPoint(x: 8, y: 24.2)])      // behind it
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

    @Test func someoneStandingLooksAsideNowAndThenSomeoneSittingDoesNot() {
        let times = stride(from: 0.0, to: 24, by: 0.5)
        #expect(times.contains { CampusScene.looksAside(pose: "read", t: $0) })
        #expect(times.contains { !CampusScene.looksAside(pose: "read", t: $0) })
        #expect(!times.contains { CampusScene.looksAside(pose: "sit", t: $0) })
    }
}
