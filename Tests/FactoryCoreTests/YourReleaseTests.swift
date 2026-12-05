import Foundation
import Testing
@testable import FactoryCore

/// A to-do that carries on a release you started yourself says so (5 Dec): with shipping off, a to-do about a release
/// otherwise reads as the CEO overstepping its mandate.
struct YourReleaseTests {
    let utc = TimeZone(identifier: "UTC")!
    func day(_ d: Int, _ h: Int = 12) -> Date {
        var c = DateComponents(); c.year = 2026; c.month = 12; c.day = d; c.hour = h
        var cal = Calendar(identifier: .gregorian); cal.timeZone = utc
        return cal.date(from: c)!
    }
    func release(_ id: String, _ ws: [String], on d: Int, kind: String = "ship", status: DecisionStatus = .yes) -> FactoryDecision {
        FactoryDecision(id: id, title: "Release", kind: kind, gate: kind, status: status, workstream: ws.first,
                        asked: day(d), answered: day(d), from: "you", workstreams: ws)
    }
    func todo(_ ws: [String]) -> FactoryDecision {
        FactoryDecision(id: "D-0026", title: "Pin the new web image", kind: "todo", status: .open, workstream: ws.first, workstreams: ws)
    }

    @Test func aToDoAfterYourReleasesNamesThemAndWhyItGoesWithShippingOff() {
        let f = Factory(root: "/demo", decisions: [release("D-0022", ["W-008"], on: 3), release("D-0025", ["W-006"], on: 4), todo(["W-008", "W-006"])])
        let line = f.yourReleaseLine(behind: todo(["W-008", "W-006"]), shippingOff: true, timeZone: utc)
        #expect(line == "Follows your own release of W-008 and W-006 (Thu 3 Dec, Fri 4 Dec). Shipping is off: the CEO carries this on only because you released it.")
        // with shipping on, only where it comes from
        #expect(f.yourReleaseLine(behind: todo(["W-006"]), shippingOff: false, timeZone: utc) == "Follows your own release of W-006 (Fri 4 Dec)")
    }

    @Test func onlyYourOwnYesOnAReleaseOfTheSameWorkCounts() {
        let ceoAsked = FactoryDecision(id: "D-0030", title: "Ship W-009?", kind: "ship", status: .yes, workstream: "W-009", answered: day(4))
        let f = Factory(root: "/demo", decisions: [
            release("D-0022", ["W-008"], on: 3),
            release("D-0031", ["W-010"], on: 4, status: .withdrawn),   // withdrawn: not a release
            release("D-0032", ["W-011"], on: 4, kind: "todo"),         // not a release kind
            ceoAsked,                                                 // the CEO's own question, not yours
        ])
        #expect(f.yourReleases(behind: todo(["W-007"])).isEmpty)       // other work
        #expect(f.yourReleases(behind: todo(["W-009"])).isEmpty)
        #expect(f.yourReleases(behind: todo(["W-010"])).isEmpty)
        #expect(f.yourReleases(behind: todo(["W-011"])).isEmpty)
        #expect(f.yourReleases(behind: todo([])).isEmpty)
        // your release itself does not "follow" from itself
        #expect(f.yourReleases(behind: release("D-0022", ["W-008"], on: 3)).isEmpty)
        // a store release of yours counts too
        let store = Factory(root: "/demo", decisions: [release("D-0021", ["W-002", "W-003"], on: 2, kind: "store")])
        #expect(store.yourReleaseLine(behind: todo(["W-003"]), shippingOff: false, timeZone: utc) == "Follows your own release of W-002 and W-003 (Wed 2 Dec)")
    }
}
