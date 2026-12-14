import Foundation
import Testing
@testable import FactoryCollector
@testable import FactoryCore

/// A factory's to-do for DevOps goes to the Server room's agent on its own (contract v8): it no longer waits in Needs
/// you for a Send to DevOps press. What still needs you says so in one plain line (`you:`). Fictional data only.
struct DevOpsHandOffTests {
    private let fm = FileManager.default

    private func factory(_ decisions: [String: String]) throws -> (base: URL, root: URL, engine: URL) {
        let base = fm.temporaryDirectory.appendingPathComponent("sf-handoff-\(UUID().uuidString)")
        let root = base.appendingPathComponent("pebble"), engine = base.appendingPathComponent("engine-room")
        try fm.createDirectory(at: root.appendingPathComponent("factory/decisions"), withIntermediateDirectories: true)
        for (name, text) in decisions {
            try text.write(to: root.appendingPathComponent("factory/decisions/\(name)"), atomically: true, encoding: .utf8)
        }
        return (base, root, engine)
    }

    private func todo(_ id: String, for whom: String? = "devops", status: String = "open") -> String {
        """
        ---
        id: \(id)
        title: Pin the new web image on web-02
        kind: todo
        \(whom.map { "for: \($0)" } ?? "")
        status: \(status)
        asked: 2026-12-06T08:10:00+01:00
        answered: null
        ---

        ## Why
        The approved release waits for the image to be pinned.

        ## How
        For the DevOps agent: render the compose file with the new digest and keep a rollback copy.

        ## Answer
        """
    }

    @Test func anOpenDevOpsToDoIsHandedOverOnItsOwn() throws {
        let (base, root, engine) = try factory(["D-0030-pin.md": todo("D-0030")])
        defer { try? fm.removeItem(at: base) }
        let f = FactoryFinder.read(root: root.path)
        let ids = EngineRoom.handOff([(name: "Pebble Puzzles", root: root.path, decisions: f.decisions)], at: engine)
        #expect(ids == ["A-0001"])
        let alert = try String(contentsOf: try #require(fm.contentsOfDirectory(at: engine.appendingPathComponent("alerts"), includingPropertiesForKeys: nil).first), encoding: .utf8)
        #expect(alert.contains("kind: request") && alert.contains("subject: Pebble Puzzles"))
        #expect(alert.contains("from: \(root.path)/factory/decisions/D-0030-pin.md"))
        // it tells the agent to put what it needs from the user in one plain line
        #expect(alert.contains("you:"))
        // the to-do left Needs you, and says it was Meatproxy, not the user, that sent it
        let after = try #require(FactoryFinder.read(root: root.path).decisions.first)
        #expect(after.status == .yes)
        #expect(after.answer.contains("A-0001") && after.answer.contains("not the user's answer"))
    }

    @Test func onlyOpenToDosForDevOpsGo() throws {
        let (base, root, engine) = try factory([
            "D-0001-mine.md": todo("D-0001", for: nil),              // a to-do for the user stays with the user
            "D-0002-done.md": todo("D-0002", status: "yes"),         // already handled
            "D-0003-gone.md": todo("D-0003", status: "withdrawn"),
        ])
        defer { try? fm.removeItem(at: base) }
        let f = FactoryFinder.read(root: root.path)
        #expect(EngineRoom.handOff([(name: "Pebble Puzzles", root: root.path, decisions: f.decisions)], at: engine).isEmpty)
        #expect(EngineRoom.openAlerts(at: engine).isEmpty)
        #expect(FactoryFinder.read(root: root.path).decisions.filter { $0.status == .open }.map(\.id) == ["D-0001"])
    }

    /// A request already filed for this to-do (the answer write failed, or two looks raced) is not filed twice.
    @Test func aToDoIsNeverFiledTwice() throws {
        let (base, root, engine) = try factory(["D-0030-pin.md": todo("D-0030")])
        defer { try? fm.removeItem(at: base) }
        let d = try #require(FactoryFinder.read(root: root.path).decisions.first)
        let first = try EngineRoom.request(d, factory: "Pebble Puzzles", root: root.path, at: engine)
        // the to-do as it was before the first send answered it
        try todo("D-0030").write(to: root.appendingPathComponent("factory/decisions/D-0030-pin.md"), atomically: true, encoding: .utf8)
        let again = try EngineRoom.request(d, factory: "Pebble Puzzles", root: root.path, at: engine)
        #expect(again == first)
        #expect(try fm.contentsOfDirectory(atPath: engine.appendingPathComponent("alerts").path).count == 1)
    }

    @Test func theYouLineIsRead() throws {
        let text = """
        ---
        id: D-0008
        title: Let DevOps pin the Sudoku image on web-02?
        kind: fix
        you: Approve: let DevOps pin the image on web-02
        status: open
        ---

        ## Why
        Needs a yes.
        """
        let d = try #require(FactoryText.decision(text, file: "decisions/D-0008-pin.md"))
        #expect(d.you == "Approve: let DevOps pin the image on web-02")
        #expect(FactoryContract.current >= FactoryContract.youLine)
    }

    /// The card leads with what the user does: their own line when there is one, else one from the kind.
    @Test func everyToDoSaysWhatYouDo() {
        var d = FactoryDecision(id: "D-0001", title: "Sign in to the store", kind: "todo")
        #expect(d.yourStep(devopsOn: true) == "Do the steps below, then press Done.")
        d.you = "Sign in to the store as the team account"
        #expect(d.yourStep(devopsOn: true) == "Sign in to the store as the team account")
        var ops = FactoryDecision(id: "D-0002", title: "Pin the image", kind: "todo")
        ops.forWhom = "devops"
        #expect(ops.yourStep(devopsOn: false) == "Switch on the DevOps agent so it can do this, or do the steps yourself.")
        #expect(ops.yourStep(devopsOn: true) == "Send it to the DevOps agent: it does the steps.")
        // a yes/no question is its own title: no line unless the agent wrote one
        #expect(FactoryDecision(id: "D-0003", title: "Ship it?", kind: "ship").yourStep(devopsOn: true) == nil)
    }

    @Test func theAgentsAreToldAboutTheYouLine() {
        #expect(EngineRoom.readme.contains("you:"))
        let ceo = HeartbeatRunner.prompt(root: "/demo/pebble", name: "Pebble", reason: .runNow)
        #expect(ceo.contains("you:") && ceo.contains("sends it there on its own"))
        let ops = HeartbeatRunner.opsPrompt(root: "/demo/engine-room", reason: .runNow)
        #expect(ops.contains("you:"))
    }

    // MARK: what DevOps did goes back to the factory (13 Dec)

    /// The agent sets the request to handled with its report under ## Agent, as the Server room's README asks.
    private func handle(_ engine: URL, report: String) throws {
        let url = try #require(fm.contentsOfDirectory(at: engine.appendingPathComponent("alerts"), includingPropertiesForKeys: nil).first)
        let t = try String(contentsOf: url, encoding: .utf8)
        try (t.replacingOccurrences(of: "status: open", with: "status: handled") + report + "\n").write(to: url, atomically: true, encoding: .utf8)
    }

    @Test func whatDevOpsDidGoesBackIntoTheToDo() throws {
        let (base, root, engine) = try factory(["D-0030-pin.md": todo("D-0030")])
        defer { try? fm.removeItem(at: base) }
        let decision = root.appendingPathComponent("factory/decisions/D-0030-pin.md")
        let f = FactoryFinder.read(root: root.path)
        _ = EngineRoom.handOff([(name: "Pebble Puzzles", root: root.path, decisions: f.decisions)], at: engine)
        // nothing to report while the agent has not handled it
        #expect(EngineRoom.reportBack(at: engine).isEmpty)

        try handle(engine, report: "Pinned the new digest on web-02.\n\n## Checks\nThe compose file validates.")
        let written = EngineRoom.reportBack(at: engine)
        #expect(written.map(\.root) == [root.path] && written.map(\.id) == ["D-0030"])
        let text = try String(contentsOf: decision, encoding: .utf8)
        #expect(text.contains("## From DevOps") && text.contains("A-0001") && text.contains("Pinned the new digest on web-02."))
        // the agent's own heading stays inside the section
        #expect(text.contains("### Checks") && !text.contains("\n## Checks"))
        // the rest of the to-do is untouched, and it still reads as a decision with the hand-off answer
        let d = try #require(FactoryFinder.read(root: root.path).decisions.first)
        #expect(d.status == .yes && d.answer.contains("A-0001") && d.why.contains("approved release"))

        // once is enough: a second look writes and wakes nothing
        #expect(EngineRoom.reportBack(at: engine).isEmpty)

        // a later update by the agent replaces the copy
        try handle(engine, report: "Update: the factory may deploy now.")
        #expect(EngineRoom.reportBack(at: engine).map(\.id) == ["D-0030"])
        let after = try String(contentsOf: decision, encoding: .utf8)
        #expect(after.components(separatedBy: "## From DevOps").count == 2)
        #expect(after.contains("Update: the factory may deploy now.") && after.contains("Pinned the new digest"))
    }

    @Test func onlyAFactorysToDoForDevOpsIsWritten() throws {
        let (base, root, engine) = try factory(["D-0007-ask.md": todo("D-0007", for: nil, status: "yes")])
        defer { try? fm.removeItem(at: base) }
        try fm.createDirectory(at: engine.appendingPathComponent("alerts"), withIntermediateDirectories: true)
        func alert(_ id: String, from: String, kind: String = "request") throws {
            try """
            ---
            id: \(id)
            title: Something
            kind: \(kind)
            subject: Pebble Puzzles
            status: handled
            at: 2026-12-06T12:00:15+01:00
            from: \(from)
            ---

            ## Agent
            Done.
            """.write(to: engine.appendingPathComponent("alerts/\(id)-x.md"), atomically: true, encoding: .utf8)
        }
        let user = root.appendingPathComponent("factory/decisions/D-0007-ask.md")
        let before = try String(contentsOf: user, encoding: .utf8)
        try alert("A-0001", from: user.path)                                      // not a to-do for DevOps
        try alert("A-0002", from: root.appendingPathComponent("CHARTER.md").path) // not a decision
        try alert("A-0003", from: root.path + "/factory/decisions/../../CHARTER.md")
        try alert("A-0004", from: user.path, kind: "down")                        // a failed check, not a request
        #expect(EngineRoom.reportBack(at: engine).isEmpty)
        #expect(try String(contentsOf: user, encoding: .utf8) == before)
    }

    @Test func theCEOIsWokenAndToldWhereTheReportIs() {
        let r = WakeReason.devops(["D-0030"])
        #expect(r.prompt.contains("D-0030") && r.prompt.contains("## From DevOps"))
        #expect(!r.leavesRoomForIdeas)
        #expect(ModelPolicy.kind(r) == .input)
        #expect(HeartbeatRunner.prompt(root: "/demo/pebble", name: "Pebble", reason: .runNow).contains("## From DevOps"))
    }

    // MARK: what an agent can do never waits for the user (13 Dec)

    /// A command the project's allowlist refuses goes to DevOps as an allow entry, not to the user as a command to run.
    @Test func aRefusedCommandGoesToDevOpsNotToTheUser() {
        let ceo = HeartbeatRunner.prompt(root: "/demo/pebble", name: "Pebble", reason: .runNow)
        #expect(ceo.contains("does not allow is no to-do for the user") && ceo.contains("narrowest allow entry"))
        let book = FactoryScaffold.playbook(tests: [])
        #expect(book.contains("allowlist") && book.contains("narrowest allow entry"))
        #expect(EngineRoom.readme.contains(".claude/settings.json") && EngineRoom.readme.contains("narrowest allow entry"))
    }

    /// Let DevOps do it: a to-do written for the user goes to the Server room like one for DevOps, sent by the user.
    @Test func aToDoForYouCanBeLeftToDevOps() throws {
        let (base, root, engine) = try factory(["D-0014-contract.md": todo("D-0014", for: nil)])
        defer { try? fm.removeItem(at: base) }
        let d = try #require(FactoryFinder.read(root: root.path).decisions.first)
        #expect(!d.forDevOps)
        // Meatproxy does not send it on its own: that is the user's call
        #expect(EngineRoom.handOff([(name: "Pebble Puzzles", root: root.path, decisions: [d])], at: engine).isEmpty)
        let id = try EngineRoom.request(d, factory: "Pebble Puzzles", root: root.path, at: engine)
        #expect(id == "A-0001")
        let alert = try String(contentsOf: try #require(fm.contentsOfDirectory(at: engine.appendingPathComponent("alerts"), includingPropertiesForKeys: nil).first), encoding: .utf8)
        #expect(alert.contains("sent by the user from Meatproxy"))
        #expect(try #require(FactoryFinder.read(root: root.path).decisions.first).status == .yes)
        // and what DevOps did comes back to the CEO, as for a to-do written for DevOps
        let url = try #require(fm.contentsOfDirectory(at: engine.appendingPathComponent("alerts"), includingPropertiesForKeys: nil).first)
        try (alert.replacingOccurrences(of: "status: open", with: "status: handled") + "\nDone: the line is there.\n").write(to: url, atomically: true, encoding: .utf8)
        #expect(EngineRoom.reportBack(at: engine).map(\.id) == ["D-0014"])
    }
}
