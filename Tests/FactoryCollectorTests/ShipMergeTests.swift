import Foundation
import Testing
@testable import FactoryCollector
@testable import FactoryCore

/// After your yes on a ship question the CEO merges itself (13 Dec): Huisbaas's D-015 asked you to run two git commands
/// in Terminal because its allowlist had no `git merge`. The run after a yes may merge, the runs before it may not, and a
/// decision card shows a table as a table. Fictional data only.
struct ShipMergeTests {
    private let fm = FileManager.default

    private func day(_ d: Int) -> Date { Date(timeIntervalSince1970: 1_796_000_000 + Double(d) * 86_400) }
    private func ship(_ id: String, _ w: String, _ status: DecisionStatus, on d: Int) -> FactoryDecision {
        FactoryDecision(id: id, title: "Merge \(w)?", kind: "ship", gate: "ship", status: status, workstream: w,
                        asked: day(d), answered: status == .open ? nil : day(d), workstreams: [w])
    }

    @Test func onlyAYesOnWorkStillInShipMayBeMerged() {
        let f = Factory(root: "/demo", workstreams: [
            Workstream(id: "W-004", title: "On leaving", phase: .ship),
            Workstream(id: "W-005", title: "Night mode", phase: .ship),
            Workstream(id: "W-006", title: "Shipped", phase: .done),
            Workstream(id: "W-007", title: "Asked again", phase: .ship),
        ], decisions: [
            ship("D-015", "W-004", .yes, on: 1),
            ship("D-016", "W-005", .open, on: 1),    // not answered yet
            ship("D-017", "W-006", .yes, on: 1),     // merged already: the work left ship
            ship("D-018", "W-007", .yes, on: 1),
            ship("D-019", "W-007", .no, on: 2),      // a later no wins over the earlier yes
        ])
        #expect(f.approvedShips.map(\.id) == ["D-015"])
    }

    @Test func theRunAfterAYesMayMergeAndIsToldSo() throws {
        let base = fm.temporaryDirectory.appendingPathComponent("sf-merge-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: base) }
        let root = base.appendingPathComponent("huis")
        try fm.createDirectory(at: root.appendingPathComponent("code/huis/.git"), withIntermediateDirectories: true)
        try fm.createDirectory(at: root.appendingPathComponent("docs"), withIntermediateDirectories: true)

        let rules = HeartbeatRunner.mergeRules(root: root.path)
        #expect(rules == ["Bash(git merge:*)", "Bash(git -C \(root.path)/code/huis merge:*)"])
        #expect(!rules.contains { $0.contains("*") && !$0.hasSuffix(":*)") })   // no wildcard before merge
        let args = HeartbeatRunner.arguments(.init(runtime: .claude, prompt: "p", maxTurns: 5, settings: nil, allow: rules))
        #expect(args.contains("--allowedTools"))
        #expect(!HeartbeatRunner.arguments(.init(runtime: .claude, prompt: "p", maxTurns: 5, settings: nil)).contains("--allowedTools"))

        let ws = Workstream(id: "W-004", title: "On leaving", phase: .ship)
        let told = HeartbeatRunner.mergePrompt(Factory(root: root.path, workstreams: [ws], decisions: [ship("D-015", "W-004", .yes, on: 1)]))
        #expect(told.contains("The user said yes to D-015 (W-004): this run may merge"))
        #expect(HeartbeatRunner.mergePrompt(Factory(root: root.path, workstreams: [ws], decisions: [ship("D-015", "W-004", .open, on: 1)])).isEmpty)
        // every run hears that the merge after a yes is its own, never the user's
        #expect(HeartbeatRunner.prompt(root: root.path, name: "Huis", reason: .runNow).contains("after that yes the merge is yours, never the user's"))
        #expect(FactoryScaffold.playbook(tests: []).contains("After the user's yes the merge"))
    }

    @Test func aTableIsATableNotALineOfPipes() {
        let pieces = FactoryText.prose("""
        The branch has two commits:

        | Commit | What |
        |---|:--:|
        | `b5e8e97` | **Kit**: presence model |
        | `a663405` | docs |

        After the table.
        """)
        #expect(pieces == [
            .text("The branch has two commits:"),
            .table([["Commit", "What"], ["b5e8e97", "Kit: presence model"], ["a663405", "docs"]]),
            .text("After the table."),
        ])
    }
}
