import CoreGraphics
import Foundation
import Testing
@testable import FactoryScenes

/// The campus's own people on the move (5 Dec), on the campus's real walk map (campus-walk.json, from the art:
/// tools/campus-walk.sh): they go from one thing to do to the next and talk with each other, and nobody ever walks into
/// anything, anyone or a road.
struct CampusLocalsTests {
    typealias Island = (walk: CampusWalk, starts: [CGPoint])
    static let islands: [IslandTheme: Island] = Dictionary(uniqueKeysWithValues: IslandTheme.allCases.map { ($0, load($0)) })
    static let fixture = islands[.town]!
    static func json(_ theme: IslandTheme) -> [String: Any] {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent(theme == .town ? "campus-walk.json" : "campus-walk-\(theme.rawValue).json")
        return (try? JSONSerialization.jsonObject(with: Data(contentsOf: url))) as? [String: Any] ?? [:]
    }
    static func load(_ theme: IslandTheme) -> Island {
        let d = json(theme)
        let starts = ((d["npcs"] as? [[String: Any]]) ?? []).map { CGPoint(x: num($0["i"]), y: num($0["j"])) }
        return (CampusWalk(d["walk"] as? [String: Any] ?? [:], theme: theme, lanes: d["lanes"]), starts)
    }
    var life: CampusLocals { CampusLocals(walk: Self.fixture.walk, starts: Self.fixture.starts) }

    @Test(arguments: IslandTheme.allCases) func everySpotCanBeReachedAndKeepsOffTheWalkersLanes(theme: IslandTheme) throws {
        let island = Self.islands[theme]!
        let l = CampusLocals(walk: island.walk, starts: island.starts)
        #expect(l.spots.count >= 25)
        #expect(l.people.count == island.starts.count && l.people.count >= 11)
        let home = try #require(l.spots.first?.from)
        for s in l.spots {
            #expect(l.map.free(s.from), "\(s.act) at \(s.at): its front is in something")
            #expect(l.walk.roads.distance(s.at) >= 0.9 && l.walk.roads.distance(s.from) >= 0.9, "\(s.act) at \(s.at) is on a walkers' lane")
            #expect(l.map.find(home, s.from) != nil, "\(s.act) at \(s.at) cannot be reached")
        }
        // two spots never so close that who stands at one is in the way of who goes to the other
        for (a, s) in l.spots.enumerated() { for t in l.spots.dropFirst(a + 1) {
            #expect(hypot(s.from.x - t.from.x, s.from.y - t.from.y) >= 0.8, "\(s.at) and \(t.at) are too close")
        } }
        // everyone starts at a spot of their own
        #expect(Set(l.people.compactMap(\.spot)).count == l.people.count)
    }

    /// Six minutes at 30 frames a second, with two of the team walking a lane among them.
    @Test(arguments: IslandTheme.allCases, ["", "b", "c", "d"]) func theyWalkTalkAndNeverRunIntoAnything(theme: IslandTheme, seed: String) throws {
        let island = Self.islands[theme]!
        var l = CampusLocals(walk: island.walk, starts: island.starts, seed: seed)
        var visited = Array(repeating: Set<Int>(), count: l.people.count)
        var talks = 0, wasTalking = Set<Int>()
        var closest = CGFloat.infinity, worstSeat = CGFloat.infinity, nearest = CGFloat.infinity
        var stuck = Array(repeating: 0.0, count: l.people.count), longestStill = 0.0
        var over: [String: Double] = [:], longestOver = 0.0
        // how long two on foot were drawn well into each other (one walking through the other), all pairs together
        var through = 0.0
        // two walkers pacing the north sidewalk of the west road (a lane), to and fro
        // (in a village, the two lanes of its longest street along i)
        let street = try #require(l.walk.roads.lanes.filter { abs($0.0.y - $0.1.y) < 0.001 }.max { abs($0.1.x - $0.0.x) < abs($1.1.x - $1.0.x) })
        let mid = theme == .town ? 20 : street.0.y + (street.1.x > street.0.x ? -0.4 : 0.4)
        let range = theme == .town ? 11.5...27 : min(street.0.x, street.1.x) + 0.5...max(street.0.x, street.1.x) - 0.5
        var walkers = [CGPoint(x: range.lowerBound + 0.5, y: mid + 0.4), CGPoint(x: range.upperBound - 1, y: mid - 0.4)], dirs: [CGFloat] = [1, -1], held = [0.0, 0.0]
        let dt = 1.0 / 30, solids = l.walk.solids
        for frame in 0..<(360 * 30) {
            for n in walkers.indices {
                let next = CGPoint(x: walkers[n].x + dirs[n] * 0.1, y: walkers[n].y)
                // as the scene does: a walker held up for long by one of them only keeps its distance on the ground
                if !l.inWay(walkers[n], to: next, groundOnly: held[n] > CampusScene.localPatience) { walkers[n].x += dirs[n] * CGFloat(dt); held[n] = 0 } else { held[n] += dt }
                if walkers[n].x > range.upperBound { dirs[n] = -1 } else if walkers[n].x < range.lowerBound { dirs[n] = 1 }
            }
            let before = l.people.map(\.pos)
            l.step(dt, walkers: walkers)
            for (k, p) in l.people.enumerated() {
                if let s = p.spot, p.mode == .sit || p.mode == .stand { visited[k].insert(s) }
                if p.mode == .chat, !wasTalking.contains(k) { talks += 1 }
                if p.mode == .chat { wasTalking.insert(k) } else { wasTalking.remove(k) }
                // on foot: on open ground (never in a road but on a zebra, never in water or off the island), clear of what stands
                if [.walk, .stand, .chat].contains(p.mode) {
                    // (an #expect for each of a hundred thousand steps is most of the time this takes: only a miss is recorded)
                    var gap: CGFloat = 9
                    for r in solids where r.minX - p.pos.x < 1 && p.pos.x - r.maxX < 1 && r.minY - p.pos.y < 1 && p.pos.y - r.maxY < 1 {
                        gap = min(gap, hypot(max(r.minX - p.pos.x, 0, p.pos.x - r.maxX), max(r.minY - p.pos.y, 0, p.pos.y - r.maxY)))
                    }
                    nearest = min(nearest, gap)
                    if gap < 0.12 { Issue.record("\(p.key) in something at \(p.pos), frame \(frame)") }
                    let tile = l.walk.tile(p.pos)
                    if tile != 1, tile != 2 { Issue.record("\(p.key) off the ground at \(p.pos), frame \(frame)") }
                }
                // somebody walking who has not moved for long is stuck
                if p.mode == .walk, hypot(p.pos.x - before[k].x, p.pos.y - before[k].y) < 0.0001 { stuck[k] += dt } else { stuck[k] = 0 }
                longestStill = max(longestStill, stuck[k])
            }
            // nobody on foot comes near anyone else on foot or a walker on the ground; nobody stands about over someone
            // on screen (one right behind the other, both still) for more than a moment; nobody stands on someone sitting
            let feet = l.people.enumerated().filter { !$0.element.atSeat }
            let still = Set(feet.filter { hypot($0.element.pos.x - before[$0.offset].x, $0.element.pos.y - before[$0.offset].y) < 0.0001 }.map(\.offset))
            var overNow = Set<String>()
            for (a, (n, p)) in feet.enumerated() {
                for (m, q) in feet.dropFirst(a + 1) {
                    closest = min(closest, hypot(p.pos.x - q.pos.x, p.pos.y - q.pos.y))
                    if CampusLocals.screenRoom(p.pos, q.pos) < 0.7 { through += dt }
                    if CampusLocals.room(p.pos, q.pos) < 0.95, still.contains(n), still.contains(m) { overNow.insert(p.key + q.key) }
                }
                for w in walkers { closest = min(closest, hypot(p.pos.x - w.x, p.pos.y - w.y)) }
                for q in l.people where q.atSeat { worstSeat = min(worstSeat, hypot(p.pos.x - q.pos.x, p.pos.y - q.pos.y)) }
            }
            for key in overNow { over[key, default: 0] += dt }
            for key in over.keys where !overNow.contains(key) { over[key] = 0 }
            longestOver = max(longestOver, over.values.max() ?? 0)
        }
        print("locals \(theme.rawValue) \(seed): closest \(closest), to a thing \(nearest), longest one over another \(longestOver), through \(through), talks \(talks)")
        #expect(closest >= 0.58, "two came within \(closest) of each other")
        #expect(longestOver < 1.5, "two stood one over the other on screen for \(longestOver) s")
        // 6 Dec: nobody walks through anybody on screen (a step away along the line of sight used to)
        #expect(through < 0.5, "two were drawn into each other for \(through) s")
        #expect(worstSeat >= 0.3, "someone stood \(worstSeat) from someone sitting")
        #expect(longestStill < 25, "someone stood still on their way for \(longestStill) s")
        // everyone got about: most did three things or more, and they talked
        #expect(visited.filter { $0.count >= 3 }.count >= l.people.count * 2 / 3, "\(visited.map(\.count))")
        #expect(talks >= 4, "only \(talks) talks")
    }

    /// 6 Dec: a sitter is sorted by their seat's front, outside the bench, not by the seat inside it (drawn behind
    /// their own bench, the backrest across their face); who stands, by where they stand.
    @Test func aSitterIsDrawnByTheirSeatsFront() {
        let l = life
        var sitters = 0, benches = 0
        for (k, p) in l.people.enumerated() {
            if p.mode == .sit, let s = p.spot {
                sitters += 1
                let f = l.spots[s].from
                // a bench is sat down on from its front; a picnic blanket from behind, where the seat itself is the front
                #expect(l.depthPoint(k) == (f.x + f.y > p.pos.x + p.pos.y ? f : p.pos))
                if f.x + f.y > p.pos.x + p.pos.y { benches += 1 }
            } else { #expect(l.depthPoint(k) == p.pos) }
        }
        #expect(sitters >= 3 && benches >= 1)
    }

    @Test func twoWhoTalkFaceEachOther() {
        var l = life
        var seen = 0
        for _ in 0..<(240 * 10) {
            l.step(0.1)
            for p in l.people where p.mode == .chat {
                guard let h = p.talk else { continue }
                let host = l.people[h]
                let d = CGPoint(x: host.pos.x - p.pos.x, y: host.pos.y - p.pos.y), dist = hypot(d.x, d.y)
                #expect(dist >= 0.8 && dist <= 1.2)
                // side by side on screen, never one over the other
                #expect(CampusLocals.besideOnScreen(d), "\(p.key) stands over \(host.key)")
                // the visitor faces the host, a host who stands faces them back
                #expect(Facing.vector(p.dir).x * d.x + Facing.vector(p.dir).y * d.y > 0.5 * dist)
                if host.mode == .stand { #expect(Facing.opposite(p.dir, host.dir)) }
                #expect(host.talk == l.people.firstIndex { $0.key == p.key })
                seen += 1
            }
        }
        #expect(seen > 0)
    }

    @Test func aWalkerWaitsForOneOfThemInTheWayButNotForOneBehind() throws {
        let l = life
        // one who stands on their own
        let p = try #require(l.people.first { p in p.mode == .stand && !l.people.contains { $0.key != p.key && hypot($0.pos.x - p.pos.x, $0.pos.y - p.pos.y) < 2.5 } })
        // walking straight at them from 0.65 away: wait; walking away: go
        let w = CGPoint(x: p.pos.x - 0.62, y: p.pos.y)
        #expect(l.inWay(w, to: CGPoint(x: p.pos.x, y: p.pos.y)))
        #expect(!l.inWay(w, to: CGPoint(x: w.x - 1, y: w.y)))
    }

    /// 6 Dec (Henk): a walker waiting at the kerb right in front of one who stands about made the two one figure. Who
    /// stands about moves on when someone stays over them on screen; someone further off changes nothing.
    @Test func oneWhoStandsMovesOnWhenSomeoneStaysOverThemOnScreen() throws {
        let start = life
        let k = try #require(start.people.indices.first { k in
            let p = start.people[k]
            return p.mode == .stand && p.visitor == nil && p.until - start.clock > 6
                && !start.people.contains { $0.key != p.key && CampusLocals.screenRoom($0.pos, p.pos) < 1.5 }
        })
        let at = start.people[k].pos
        var alone = start, covered = start
        for _ in 0..<30 {
            alone.step(0.1, walkers: [CGPoint(x: at.x + 3, y: at.y + 3)])
            covered.step(0.1, walkers: [CGPoint(x: at.x + 0.7, y: at.y + 0.7)])
        }
        #expect(alone.people[k].mode == .stand && alone.people[k].pos == at)
        #expect(covered.people[k].mode == .walk || covered.people[k].pos != at)
    }
}
