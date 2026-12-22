import CoreGraphics
import Foundation
import Testing
@testable import FactoryScenes

/// The sums behind what the islands move by themselves (CampusMotion.swift).
struct CampusMotionTests {
    @Test func theTrainStandsLeavesAndComesHome() {
        #expect(CampusMotion.train(0) == 0 && CampusMotion.train(29.9) == 0)
        #expect(CampusMotion.train(50) == 1 && CampusMotion.train(59) == 1)
        #expect(CampusMotion.train(80) == 0 && CampusMotion.train(100) == 0)
        // never a jump: a tenth of a second moves it at most a sixtieth of its way, round the clock
        for k in 0..<2000 {
            let a = CampusMotion.train(Double(k) / 10), b = CampusMotion.train(Double(k + 1) / 10)
            #expect(abs(a - b) < 1 / 60.0 && (0...1).contains(a))
        }
    }

    @Test func aLeapStartsAndEndsInTheWater() {
        let start = CampusMotion.leap(0), top = CampusMotion.leap(0.5), end = CampusMotion.leap(1)
        #expect(start.up == 0 && start.pose == 0 && start.along == 0)
        #expect(top.up == 1 && top.pose == 2)
        #expect(end.up == 0 && end.pose == 4 && end.along == 1)
    }

    @Test func aSlantedWheelIsTurnStretchTurn() {
        let (a, b, c, d) = (CGFloat(1), CGFloat(0), CGFloat(-0.5), CGFloat(1.08)), m = CampusMotion.split(a, b, c, d)
        // outer · stretch · inner gives the matrix back
        func rot(_ t: CGFloat) -> [CGFloat] { [cos(t), -sin(t), sin(t), cos(t)] }
        func mul(_ p: [CGFloat], _ q: [CGFloat]) -> [CGFloat] { [p[0] * q[0] + p[1] * q[2], p[0] * q[1] + p[1] * q[3], p[2] * q[0] + p[3] * q[2], p[2] * q[1] + p[3] * q[3]] }
        let back = mul(mul(rot(m.outer), [m.sx, 0, 0, m.sy]), rot(m.inner))
        for (x, y) in zip(back, [a, b, c, d]) { #expect(abs(x - y) < 1e-9) }
    }

    @Test func aPointAlongAWire() {
        let pts = [CGPoint(x: 0, y: 0), CGPoint(x: 10, y: 0), CGPoint(x: 10, y: 10)], at: [CGFloat] = [0, 10, 20]
        #expect(CampusMotion.along(pts, at, 5).p == CGPoint(x: 5, y: 0))
        #expect(CampusMotion.along(pts, at, 15).p == CGPoint(x: 10, y: 5) && CampusMotion.along(pts, at, 15).k == 1)
        #expect(CampusMotion.along(pts, at, 25).p == CGPoint(x: 10, y: 10))
        #expect(CampusMotion.hull(pts + [CGPoint(x: 0, y: 10), CGPoint(x: 5, y: 5)]).count == 4)
    }

    @Test func aMapThatDoesNotFitIsLeftOut() {
        let good: [String: Any] = ["i0": -2, "j0": 3, "ni": 2, "nj": 1, "w": 2, "h": 1, "z": 1.8, "data": Data([7, 9]).base64EncodedString()]
        var bad = good; bad["w"] = 3
        let art = MotionArt(["sand": good, "sea": bad, "devils": [[[1, 2], [3, 4], [5, 6]], [[1, 2]]], "rolls": [[[1, 2], [3, 4]]]])
        #expect(art.sand?.data == Data([7, 9]) && art.sand?.i0 == -2)
        #expect(art.sea == nil)
        #expect(art.devils.count == 1 && art.rolls.first?.to == CGPoint(x: 3, y: 4))
        #expect(MotionArt([:]).wires.isEmpty)
    }
}
