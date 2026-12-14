import Foundation
import Testing
@testable import FactoryCollector
@testable import FactoryCore

/// A change to a factory's own files (engine room v5): the DevOps agent asks, your yes makes Meatproxy write exactly that.
/// All made up, in a temporary folder.
@Suite struct FileEditsTests {
    let fm = FileManager.default
    static let settings = """
    {
      "permissions": {
        "allow": [
          "Read",
          "Bash(npm test:*)",
          "Bash(git status:*)"
        ],
        "deny": ["Bash(rm:*)"]
      }
    }

    """
    static let charter = "# Charter\n\n## Work rules\n\n- Push once. A shared $20/month budget.\n- Test first.\n"

    func factory() throws -> (base: URL, root: String) {
        let base = fm.temporaryDirectory.appendingPathComponent("edits-\(UUID().uuidString)"), root = base.appendingPathComponent("pebble")
        for d in [".claude", "factory", "src"] { try fm.createDirectory(at: root.appendingPathComponent(d), withIntermediateDirectories: true) }
        try Self.settings.write(to: root.appendingPathComponent(".claude/settings.json"), atomically: true, encoding: .utf8)
        try Self.charter.write(to: root.appendingPathComponent("factory/CHARTER.md"), atomically: true, encoding: .utf8)
        try "let x = 1\n".write(to: root.appendingPathComponent("src/main.js"), atomically: true, encoding: .utf8)
        return (base, root.path)
    }
    func read(_ p: String) throws -> String { try String(contentsOfFile: p, encoding: .utf8) }
    func decision(_ root: String) throws -> FactoryDecision {
        try #require(FactoryText.decision("""
        ---
        id: D-0017
        title: Let Pebble run actionlint, and correct its budget line?
        kind: access
        you: "Approve: let Pebble run \\"actionlint\\""
        status: open
        ---

        ## Why
        It only reads files.

        ## Edits
        ### \(root)/.claude/settings.json
        ```old
              "Bash(npm test:*)",
        ```
        ```new
              "Bash(npm test:*)",
              "Bash(actionlint:*)",
        ```

        ### `\(root)/factory/CHARTER.md`
        ````old
        - Push once. A shared $20/month budget.
        ````
        ````new
        - Push once. A shared monthly budget:
        ## Answer
        ```
        gh api budgets
        ```
        ````

        ## On yes
        I check both.

        ## Answer
        """, file: "decisions/D-0017-x.md"))
    }

    @Test func yourYesWritesExactlyWhatTheCardShows() throws {
        let (base, root) = try factory(); defer { try? fm.removeItem(at: base) }
        let d = try decision(root), edits = try #require(d.edits)
        #expect(edits.count == 2 && d.onYes == "I check both." && d.you == #"Approve: let Pebble run "actionlint""#)
        #expect(edits[0].diff == #"+       "Bash(actionlint:*)","#)
        #expect(edits[1].diff.hasPrefix("- - Push once. A shared $20/month budget.\n+ - Push once. A shared monthly budget:"))

        let log = base.appendingPathComponent("journal/actions.log"), backups = base.appendingPathComponent("old")
        let plans = try FileEdits.plan(edits, roots: [root])
        #expect(try read(root + "/.claude/settings.json") == Self.settings)  // planning writes nothing
        try FileEdits.apply(plans, decision: d.id, backups: backups, log: log)
        #expect(try read(root + "/.claude/settings.json") == Self.settings.replacingOccurrences(of: "\"Bash(npm test:*)\",\n", with: "\"Bash(npm test:*)\",\n      \"Bash(actionlint:*)\",\n"))
        #expect(try read(root + "/factory/CHARTER.md").contains("gh api budgets\n```\n- Test first.\n"))
        // the old files are kept, and the agent reads in its log what happened
        let kept = try #require(fm.contentsOfDirectory(atPath: backups.path).first)
        #expect(kept.hasSuffix("-D-0017"))
        #expect(try read(backups.path + "/\(kept)/1-settings.json") == Self.settings)
        let lines = try read(log.path)
        #expect(lines.contains("/.claude/settings.json → done (yes on D-0017)") && lines.contains("CHARTER.md → done"))

        // already there: nothing is added twice
        let again = try FileEdits.plan([edits[0]], roots: [root])
        #expect(again.allSatisfy { $0.before == $0.after })
    }

    @Test func onlyTheFactorysOwnRuleFiles() throws {
        let (base, root) = try factory(); defer { try? fm.removeItem(at: base) }
        try "secret".write(to: base.appendingPathComponent("elsewhere.md"), atomically: true, encoding: .utf8)
        try fm.createSymbolicLink(atPath: root + "/AGENTS.md", withDestinationPath: base.path + "/elsewhere.md")
        for p in [root + "/src/main.js", root + "/factory/../src/main.js", base.path + "/elsewhere.md", "/etc/hosts", root + "/AGENTS.md", root + "/.claude/settings.local.json"] {
            #expect(throws: FileEdits.Failure.outside(p)) { try FileEdits.plan([FileEdit(path: p, old: "a", new: "b")], roots: [root]) }
        }
        // a folder that is no factory in Settings
        #expect(throws: FileEdits.Failure.self) { try FileEdits.plan([FileEdit(path: root + "/factory/CHARTER.md", old: "Test first", new: "x")], roots: []) }
    }

    @Test func permissionsOnlyGrowByNamedEntries() throws {
        let (base, root) = try factory(); defer { try? fm.removeItem(at: base) }
        let p = root + "/.claude/settings.json"
        func failure(_ old: String, _ new: String) -> FileEdits.Failure? {
            do { _ = try FileEdits.plan([FileEdit(path: p, old: old, new: new)], roots: [root]); return nil } catch { return error as? FileEdits.Failure }
        }
        #expect(failure(#""Read","#, #""Read", "Bash(actionlint:*)","#) == nil)
        for wide in ["Bash", "Bash(*)", "Bash(:*)", "*"] { #expect(failure(#""Read","#, "\"Read\", \"\(wide)\",") == .tooWide(p)) }
        #expect(failure(#""Bash(rm:*)""#, "") == .tooWide(p))             // a deny goes
        #expect(failure(#""Read","#, "") == .tooWide(p))                   // an allow goes
        #expect(failure(#"  "permissions": {"#, "  \"hooks\": {},\n  \"permissions\": {") == .tooWide(p))
        #expect(failure(#""Read","#, #""Read" "Bash(actionlint:*)","#) == .broken(p))
    }

    @Test func aFileThatChangedSinceIsLeftAlone() throws {
        let (base, root) = try factory(); defer { try? fm.removeItem(at: base) }
        let charter = root + "/factory/CHARTER.md", settings = root + "/.claude/settings.json"
        #expect(throws: FileEdits.Failure.moved(charter)) { try FileEdits.plan([FileEdit(path: charter, old: "$30/month", new: "x")], roots: [root]) }
        // text that is there twice names no one place
        #expect(throws: FileEdits.Failure.moved(charter)) { try FileEdits.plan([FileEdit(path: charter, old: "\n- ", new: "\n* ")], roots: [root]) }
        // the second file changes between the check and the write: the first goes back
        let plans = try FileEdits.plan(try #require(decision(root).edits), roots: [root])
        try "someone else".write(toFile: charter, atomically: true, encoding: .utf8)
        #expect(throws: FileEdits.Failure.self) {
            try FileEdits.apply(plans, decision: "D-0017", backups: base.appendingPathComponent("old"), log: base.appendingPathComponent("a.log"))
        }
        #expect(try read(settings) == Self.settings && read(charter) == "someone else")
    }

    @Test func halfAnEditIsNoEdit() {
        #expect(FileEdit.parse("## Why\nx") == nil)
        for broken in ["", "### /a\n```old\nx\n```", "```old\nx\n```\n```new\ny\n```", "### /a\n```old\nx", "### /a\n```old\n```\n```new\ny\n```"] {
            #expect(FileEdit.parse("## Edits\n" + broken) == [])
        }
        #expect(throws: FileEdits.Failure.unreadable) { try FileEdits.plan([], roots: []) }
    }

    /// The agent is told to ask for the change instead of handing the user a file to edit, and its own example reads.
    @Test func theAgentAsksForTheChange() throws {
        let ops = HeartbeatRunner.opsPrompt(root: "/demo", reason: .runNow)
        #expect(ops.contains("## Edits") && ops.contains("never edits them by hand") && ops.contains("Withdraw an open"))
        let example = try #require(EngineRoom.readme.components(separatedBy: "````markdown\n").last?.components(separatedBy: "\n````").first)
        #expect(FileEdit.parse(example)?.first?.diff == #"+       "Bash(actionlint:*)","#)
        for f in FileEdits.files { #expect(EngineRoom.readme.contains("`\(f)`")) }
    }
}
