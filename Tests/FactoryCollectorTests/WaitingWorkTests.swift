import Foundation
import Testing
@testable import FactoryCollector
@testable import FactoryCore

/// What waits without you seeing it (14 Dec): a DevOps agent out of runs, finished work on top of what still goes, and
/// short outages that used up the agent's day.
struct WaitingWorkTests {
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func aDailyLimitWithOpenRequestsIsInNeedsYou() {
        let requests = [(title: "Pin the image", at: Optional(t0)), (title: "Look at the runner", at: Optional(t0.addingTimeInterval(60)))]
        var w = World(now: t0, buildings: [])
        w.opsHeld = OpsHeld(blocked: .dailyCap(6), requests: requests)
        #expect(w.needsYou.map(\.id) == ["opsheld"])
        #expect(w.needsYou.first?.title == "2 requests wait for DevOps until tomorrow" && w.needsYou.first?.group == .serverRoom)
        #expect(w.opsHeld?.since == t0 && w.opsHeld?.limit == "6 of 6 automatic runs used today")
        // nothing waits, or another guard that lifts by itself: nothing to say
        #expect(OpsHeld(blocked: .dailyCap(6), requests: []) == nil)
        #expect(OpsHeld(blocked: .coolingDown(until: t0), requests: requests) == nil)
        #expect(OpsHeld(blocked: nil, requests: requests) == nil)
    }

    @Test func onlyOpenRequestsFromFactoriesCount() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("sf-wait-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir.appendingPathComponent("alerts"), withIntermediateDirectories: true)
        for (id, kind, status) in [("A-0001", "request", "handled"), ("A-0002", "request", "open"), ("A-0003", "down", "open")] {
            try "---\nid: \(id)\ntitle: Title \(id)\nkind: \(kind)\nstatus: \(status)\nat: 2026-12-14T09:15:19+01:00\n---\n\n## Agent\n"
                .write(to: dir.appendingPathComponent("alerts/\(id)-x.md"), atomically: true, encoding: .utf8)
        }
        let open = EngineRoom.openRequests(at: dir)
        #expect(open.map(\.title) == ["Title A-0002"] && open.first?.at != nil)
    }

    @Test func aShortOutageNeverWakesTheAgentALastingOneDoes() {
        func e(_ kind: AlertEvent.Kind, _ key: String = "web", at: TimeInterval = 0) -> AlertEvent {
            AlertEvent(key: key, name: key, kind: kind, text: "", at: t0.addingTimeInterval(at))
        }
        var p = DownPatience()
        // back within two minutes: neither the outage nor its recovery reaches the agent
        #expect(p.take(e(.down)) == nil)
        #expect(p.due(now: t0.addingTimeInterval(60)).isEmpty)
        #expect(p.take(e(.recovered, at: 110)) == nil)
        #expect(p.due(now: t0.addingTimeInterval(900)).isEmpty)
        // still down after five minutes: once, and then its recovery too
        #expect(p.take(e(.down)) == nil)
        #expect(p.due(now: t0.addingTimeInterval(300)).map(\.key) == ["web"])
        #expect(p.due(now: t0.addingTimeInterval(600)).isEmpty)
        #expect(p.take(e(.recovered, at: 700))?.kind == .recovered)
        // a warning (a full disk) does not wait
        #expect(p.take(e(.warn))?.kind == .warn)
        // everything down at once is this Mac's connection; one that is still down afterwards is real
        #expect(p.take(e(.down)) == nil && p.take(e(.down, "db")) == nil)
        #expect(p.due(now: t0.addingTimeInterval(400), everythingDown: true).isEmpty)
        #expect(p.take(e(.recovered, "db", at: 420)) == nil)
        #expect(p.due(now: t0.addingTimeInterval(460)).map(\.key) == ["web"])
    }

    @Test func theWorkTabGroupsWorkAndSaysWhatWaitsForDevOps() {
        func d(_ extra: String) -> FactoryDecision {
            FactoryText.decision("---\nid: D-0043\ntitle: Look at the runner\nkind: todo\nfor: devops\nstatus: yes\nworkstream: W-3\n---\n\n## How\nReport under ## From DevOps.\n\(extra)", file: "")!
        }
        func w(_ id: String, _ phase: String, _ day: String) -> Workstream {
            FactoryText.workstream("---\nid: \(id)\ntitle: T\ntype: bug\nphase: \(phase)\nupdated: \(day)\n---\n")!
        }
        var f = Factory(root: "/x")
        f.workstreams = [w("W-1", "done", "2026-12-01"), w("W-2", "done", "2026-12-05"), w("W-3", "test", "2026-12-14"), w("W-4", "plan", "2026-12-06"), w("W-5", "dropped", "2026-12-07")]
        #expect(f.workInProgress.map(\.id) == ["W-3"] && f.workPlanned.map(\.id) == ["W-4"] && f.workDone.map(\.id) == ["W-2", "W-1"])
        f.decisions = [d("")]
        #expect(f.waitsForDevOps(f.workstreams[2])?.id == "D-0043" && f.waitsForDevOps(f.workstreams[3]) == nil)
        f.decisions = [d("\n## From DevOps\nFixed the runner.\n")]
        #expect(f.waitsForDevOps(f.workstreams[2]) == nil)
    }
}
