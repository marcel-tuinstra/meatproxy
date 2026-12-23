import Foundation
import Testing
@testable import FactoryCollector
@testable import FactoryCore

/// The mine: the digest of a week of sessions, the checks on what a dig proposes, the ledger, and the weekly schedule.
/// Made-up sessions and a fake runtime only: no model runs here.
struct MineTests {
    private let fm = FileManager.default
    private var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Amsterdam")!; return c }
    private func at(_ s: String) -> Date {
        let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime]
        return f.date(from: s)!
    }
    private func tempDir(_ name: String = "sf-mine") throws -> URL {
        let u = fm.temporaryDirectory.appendingPathComponent("\(name)-\(UUID().uuidString)")
        try fm.createDirectory(at: u, withIntermediateDirectories: true)
        return u.resolvingSymlinksInPath()
    }
    private func json(_ o: [String: Any]) -> String {
        String(decoding: try! JSONSerialization.data(withJSONObject: o), as: UTF8.self)
    }

    /// A fake home: a Claude Code session in the project, one outside it, a heartbeat's own run, and a Codex session.
    private func home(now: Date) throws -> (home: URL, root: String) {
        let home = try tempDir("sf-mine-home")
        let root = home.appendingPathComponent("Projects/pebble").path
        try fm.createDirectory(atPath: root, withIntermediateDirectories: true)
        try "# Pebble\n\nUse tabs.\n".write(toFile: root + "/AGENTS.md", atomically: true, encoding: .utf8)
        try fm.createDirectory(at: home.appendingPathComponent(".agents/shared"), withIntermediateDirectories: true)
        try "# Global\n\nBe brief.\n".write(to: home.appendingPathComponent(".agents/shared/AGENTS.md"), atomically: true, encoding: .utf8)
        let ts = ISO8601DateFormatter().string(from: now.addingTimeInterval(-3600))
        let old = ISO8601DateFormatter().string(from: now.addingTimeInterval(-10 * 86_400))
        let dir = home.appendingPathComponent(".claude/projects/-pebble")
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let mine = [
            json(["type": "user", "cwd": root, "timestamp": old, "message": ["content": "an old turn from before the week"]]),
            json(["type": "assistant", "cwd": root, "timestamp": ts, "message": ["content": [["type": "text", "text": "I pushed the branch to origin."]]]]),
            json(["type": "user", "cwd": root, "timestamp": ts, "message": ["content": "Never push without running the tests first. My key is sk-ant-abcdefghijklmnopqrstuvwxyz0123"]]),
            json(["type": "user", "cwd": root, "timestamp": ts, "message": ["content": "<system-reminder>injected</system-reminder>"]]),
            json(["type": "user", "cwd": root, "timestamp": ts, "message": ["content": "Another Claude session sent a message: relayed text"]]),
            json(["type": "user", "cwd": root, "timestamp": ts, "message": ["content": [["type": "tool_result", "is_error": true, "content": "npm ERR! missing script"]]]]),
            json(["type": "user", "cwd": root, "timestamp": ts, "isSidechain": true, "message": ["content": "a helper's own prompt"]]),
        ]
        try mine.joined(separator: "\n").write(to: dir.appendingPathComponent("a.jsonl"), atomically: true, encoding: .utf8)
        let elsewhere = json(["type": "user", "cwd": home.appendingPathComponent("Other").path, "timestamp": ts, "message": ["content": "not in a kept project"]])
        try elsewhere.write(to: dir.appendingPathComponent("b.jsonl"), atomically: true, encoding: .utf8)
        let ceo = json(["type": "user", "cwd": root, "timestamp": ts, "message": ["content": "You are the CEO. Meatproxy's heartbeat started this run; nobody is watching it."]])
        try ceo.write(to: dir.appendingPathComponent("c.jsonl"), atomically: true, encoding: .utf8)
        let codex = home.appendingPathComponent(".codex/sessions/2026/12/05")
        try fm.createDirectory(at: codex, withIntermediateDirectories: true)
        let rollout = [
            json(["type": "session_meta", "timestamp": ts, "payload": ["cwd": root, "id": "x"]]),
            json(["type": "event_msg", "timestamp": ts, "payload": ["type": "item_completed", "item": ["type": "AgentMessage", "content": [["text": "Done, I wrote it in English."]]]]]),
            json(["type": "event_msg", "timestamp": ts, "payload": ["type": "item_completed", "item": ["type": "UserMessage", "content": [["text": "Write the copy in Dutch, mail me at someone@example.com"]]]]]),
        ]
        try rollout.joined(separator: "\n").write(to: codex.appendingPathComponent("rollout-1.jsonl"), atomically: true, encoding: .utf8)
        return (home, root)
    }

    // MARK: the digest

    @Test func theDigestKeepsYourTurnsInKeptProjectsAndNothingElse() throws {
        let now = at("2026-12-06T22:00:00+01:00")
        let (home, root) = try home(now: now)
        let (text, index) = MineDigest.build(roots: [root], exclude: [], home: home, since: now.addingTimeInterval(-7 * 86_400), now: now,
                                             ledger: MineLedger(), maxProposals: 3, calendar: cal)
        #expect(index.sessions.count == 2)
        #expect(text.contains("- you: Never push without running the tests first."))
        #expect(text.contains("agent: …I pushed the branch to origin."))
        #expect(text.contains("error: npm ERR! missing script"))
        #expect(text.contains("- you: Write the copy in Dutch"))
        #expect(text.contains("agent: …Done, I wrote it in English."))
        // what is not yours, not this week, not in a kept project, or a heartbeat's own run stays out
        for absent in ["injected", "relayed text", "a helper's own prompt", "not in a kept project", "an old turn", "You are the CEO"] { #expect(!text.contains(absent)) }
        // secrets and e-mail addresses are taken out
        #expect(!text.contains("sk-ant-abcdef") && !text.contains("someone@example.com"))
        #expect(text.contains("[redacted]"))
        // the instruction files: the global one and the project's, with their text
        #expect(index.targets == [home.appendingPathComponent(".agents/shared/AGENTS.md").path, root + "/AGENTS.md"])
        #expect(text.contains("Use tabs.") && text.contains("Be brief."))
        #expect(index.maxProposals == 3 && index.day == "2026-12-06")
    }

    /// A session where the agent got stuck: the same build failing again and again, an edit that missed, you stopping
    /// it, its context compacted, and a long stretch without you.
    @Test func theDigestShowsWhereAnAgentGotStuck() throws {
        let now = at("2026-12-06T22:00:00+01:00")
        let (home, root) = try home(now: now)
        let iso = ISO8601DateFormatter()
        func t(_ min: Double) -> String { iso.string(from: now.addingTimeInterval(-7200 + min * 60)) }
        var lines = [json(["type": "user", "cwd": root, "timestamp": t(0), "message": ["content": "Fix the build"]])]
        for k in 0..<4 {
            lines.append(json(["type": "assistant", "cwd": root, "timestamp": t(Double(k) * 10 + 1), "message": ["content": [
                ["type": "tool_use", "id": "b\(k)", "name": "Bash", "input": ["command": "swift build -c release 2>&1 | tail"]]]]]))
            lines.append(json(["type": "user", "cwd": root, "timestamp": t(Double(k) * 10 + 2), "message": ["content": [
                ["type": "tool_result", "tool_use_id": "b\(k)", "is_error": true, "content": "error: cannot find 'Foo' in scope"]]]]))
        }
        lines.append(json(["type": "assistant", "cwd": root, "timestamp": t(45), "message": ["content": [
            ["type": "tool_use", "id": "e1", "name": "Edit", "input": ["file_path": root + "/Sources/App.swift", "old_string": "x", "new_string": "y"]]]]]))
        lines.append(json(["type": "user", "cwd": root, "timestamp": t(46), "message": ["content": [
            ["type": "tool_result", "tool_use_id": "e1", "is_error": true, "content": "String to replace not found in file."]]]]))
        lines.append(json(["type": "assistant", "cwd": root, "timestamp": t(50), "message": ["content": [
            ["type": "tool_use", "id": "r1", "name": "Read", "input": ["file_path": root + "/Sources/App.swift"]]]]]))
        lines.append(json(["type": "user", "cwd": root, "timestamp": t(51), "message": ["content": [["type": "tool_result", "tool_use_id": "r1", "content": "ok"]]]]))
        lines.append(json(["type": "user", "cwd": root, "timestamp": t(52), "isCompactSummary": true, "message": ["content": "This session is being continued…"]]))
        lines.append(json(["type": "user", "cwd": root, "timestamp": t(53), "message": ["content": [["type": "text", "text": "[Request interrupted by user]"]]]]))
        lines.append(json(["type": "user", "cwd": root, "timestamp": t(54), "message": ["content": "Stop, you are going in circles"]]))
        let dir = home.appendingPathComponent(".claude/projects/-pebble")
        try lines.joined(separator: "\n").write(to: dir.appendingPathComponent("stuck.jsonl"), atomically: true, encoding: .utf8)
        let (text, _) = MineDigest.build(roots: [root], exclude: [], home: home, since: now.addingTimeInterval(-7 * 86_400), now: now,
                                         ledger: MineLedger(), maxProposals: 3, calendar: cal)
        let block = try #require(text.components(separatedBy: "\n### ").first { $0.contains("Fix the build") })
        let f = try #require(block.split(separator: "\n").first { $0.hasPrefix("friction: ") })
        #expect(f.contains("6 tool calls, 5 failed (Bash 4, Edit 1)"))
        #expect(f.contains("failed again and again: Bash `swift build -c release 2>&1 | tail` 4×"))
        #expect(f.contains("you interrupted it 1×"))
        #expect(f.contains("context compacted 1×"))
        // its working time: the 13 minutes between two calls count as at most 10
        #expect(f.contains("longest stretch of work without you: 48 min, 6 tool calls"))
        // a session that went smoothly has no friction line
        let smooth = try #require(text.components(separatedBy: "\n### ").first { $0.contains("Never push without") })
        #expect(!smooth.contains("friction: "))
    }

    @Test func aLongSummaryIsCutAtASentence() {
        #expect(MineRoom.clip("Short.", 10) == "Short.")
        #expect(MineRoom.clip("One two three. Four five six seven", 25) == "One two three.")
        #expect(MineRoom.clip("One two three four five six seven", 20) == "One two three four…")
    }

    /// A session left open for days is not days of work: a long quiet gap does not count.
    @Test func aSessionLeftOpenIsNoLongStretch() {
        let t0 = at("2026-12-01T10:00:00+01:00")
        var f = MineDigest.Friction()
        f.prompt(at: t0)
        f.call("a", name: "Bash", input: ["command": "ls"], at: t0.addingTimeInterval(60))
        f.result("a", error: false, at: t0.addingTimeInterval(3 * 86_400))
        f.prompt(at: t0.addingTimeInterval(3 * 86_400 + 60))
        #expect(f.longest.seconds == 60 + 600)
        #expect(f.line() == nil)
    }

    @Test func aDigLooksForFrictionToo() {
        let p = MineRoom.prompt(day: "2026-12-06", maxProposals: 3)
        #expect(p.contains("friction") && p.contains("got stuck"))
    }

    @Test func theDigestStopsAtItsSize() throws {
        let now = at("2026-12-06T22:00:00+01:00")
        let (home, root) = try home(now: now)
        let (whole, all) = MineDigest.build(roots: [root], exclude: [], home: home, since: now.addingTimeInterval(-7 * 86_400), now: now,
                                            ledger: MineLedger(), maxProposals: 3, calendar: cal)
        let cap = whole.utf8.count - 10
        let (small, index) = MineDigest.build(roots: [root], exclude: [], home: home, since: now.addingTimeInterval(-7 * 86_400), now: now,
                                              ledger: MineLedger(), maxProposals: 3, maxBytes: cap, calendar: cal)
        #expect(all.sessions.count == 2 && index.sessions.count == 1)
        #expect(small.utf8.count <= cap)
    }

    @Test func theMinesOwnFolderNeverCounts() throws {
        let now = at("2026-12-06T22:00:00+01:00")
        let (home, root) = try home(now: now)
        let (_, index) = MineDigest.build(roots: [root], exclude: [root], home: home, since: now.addingTimeInterval(-7 * 86_400), now: now,
                                          ledger: MineLedger(), maxProposals: 3, calendar: cal)
        #expect(index.sessions.isEmpty)
    }

    @Test func scrubTakesSecretsOutAndLeavesPathsAlone() {
        #expect(MineDigest.scrub("token: abcd1234efgh") == "[redacted]")
        #expect(MineDigest.scrub("ghp_abcdefghijklmnopqrstuvwxyz012345").contains("[redacted]"))
        let path = "/Users/someone/Projects/meatproxy/code/meatproxy/Sources/FactoryCollector/Mine.swift"
        #expect(MineDigest.scrub(path) == path)
        #expect(MineDigest.scrub("Run the tests before you push.") == "Run the tests before you push.")
    }

    // MARK: the command line

    @Test func aDigReadsOnlyAndAnswersInJSON() {
        var r = HeartbeatRunner.Request(runtime: .claude, prompt: "P", maxTurns: 30, settings: nil, model: "sonnet", effort: "medium")
        r.tools = ["Read"]; r.budgetUSD = 5; r.jsonSchema = "{}"; r.persist = false
        #expect(HeartbeatRunner.arguments(r) == ["-p", "P", "--restricted", "--tools", "Read", "--permission-mode", "dontAsk", "--strict-mcp-config",
                                                 "--output-format", "json", "--json-schema", "{}", "--max-turns", "30", "--max-budget-usd", "5.00",
                                                 "--no-session-persistence", "--model", "sonnet", "--effort", "medium"])
        // a CEO's run is as before
        let ceo = HeartbeatRunner.Request(runtime: .claude, prompt: "P", maxTurns: 60, settings: nil)
        #expect(HeartbeatRunner.arguments(ceo) == ["-p", "P", "--permission-mode", "acceptEdits", "--output-format", "text", "--max-turns", "60"])
    }

    // MARK: the checks

    private let index = MineDigest.Index(day: "2026-12-06", sessions: [
        .init(id: "S-01", provider: "claude", folder: "~/Projects/pebble", day: "2026-12-06"),
        .init(id: "S-02", provider: "chatgpt", folder: "~/Projects/pebble", day: "2026-12-05"),
    ], targets: ["/u/.agents/shared/AGENTS.md", "/u/Projects/pebble/AGENTS.md"], maxProposals: 2)

    private func proposal(_ title: String = "Run the tests before every push", target: String = "/u/Projects/pebble/AGENTS.md",
                          sessions: [String] = ["S-01", "S-02"], add: String = "- Run the tests before every push.") -> MineRoom.Proposal {
        .init(title: title, target: target, add: add, remove: "", signal: title == "Run the tests before every push" ? "push without tests" : title,
              evidence: sessions.map { .init(session: $0, quote: "Never push without running the tests first.") }, why: "You said it twice.")
    }

    @Test func aProposalNeedsAKnownTargetTwoSessionsAndNoSecrets() {
        #expect(MineRoom.check(proposal(), index: index, ledger: MineLedger()) == nil)
        #expect(MineRoom.check(proposal(target: "/u/Projects/pebble/.claude/settings.json"), index: index, ledger: MineLedger()) != nil)
        #expect(MineRoom.check(proposal(target: "/u/Projects/pebble/README.md"), index: index, ledger: MineLedger()) != nil)
        #expect(MineRoom.check(proposal(sessions: ["S-01", "S-01"]), index: index, ledger: MineLedger()) != nil)
        #expect(MineRoom.check(proposal(sessions: ["S-01", "S-09"]), index: index, ledger: MineLedger()) != nil)
        #expect(MineRoom.check(proposal(add: "- The key is sk-ant-abcdefghijklmnopqrstuvwxyz0123"), index: index, ledger: MineLedger()) != nil)
        #expect(MineRoom.check(proposal(add: "  "), index: index, ledger: MineLedger()) != nil)
    }

    @Test func aDeclinedOrKeptLessonIsNeverProposedAgain() {
        let ledger = MineLedger(lessons: [.init(id: "P-0001", title: "Run the tests before every push!", target: "x", signal: "other", status: "declined", asked: Date())])
        #expect(MineRoom.check(proposal(), index: index, ledger: ledger) != nil)
        let bySignal = MineLedger(lessons: [.init(id: "P-0001", title: "Something else", target: "x", signal: "Push without tests", status: "accepted", asked: Date())])
        #expect(MineRoom.check(proposal(), index: index, ledger: bySignal) != nil)
    }

    // MARK: the harvest

    private func output(_ proposals: [MineRoom.Proposal], recurrence: [(String, Int)] = [], cost: Double = 0.42) -> Data {
        let ps = proposals.map { p -> [String: Any] in
            ["title": p.title, "target": p.target, "add": p.add, "remove": p.remove, "signal": p.signal, "why": p.why,
             "evidence": p.evidence.map { ["session": $0.session, "quote": $0.quote] }]
        }
        let answer: [String: Any] = ["summary": "Found one.", "proposals": ps, "recurrence": recurrence.map { ["id": $0.0, "count": $0.1] }]
        return try! JSONSerialization.data(withJSONObject: ["type": "result", "total_cost_usd": cost, "structured_output": answer])
    }

    private func mineFolder(index: MineDigest.Index) throws -> URL {
        let folder = try tempDir().appendingPathComponent("Meatproxy/mine")
        try fm.createDirectory(at: folder.appendingPathComponent("digest"), withIntermediateDirectories: true)
        try JSONEncoder().encode(index).write(to: folder.appendingPathComponent("digest/\(index.day).json"))
        return folder
    }

    @Test func aDigWritesTheProposalsThatPassAndNotesTheRest() throws {
        let folder = try mineFolder(index: index)
        let now = at("2026-12-06T22:05:00+01:00")
        let h = MineRoom.harvest(at: folder, output: output([
            proposal(),
            proposal("Write all copy in Dutch", target: "/u/.agents/shared/AGENTS.md", add: "- Write user-facing copy in Dutch."),
            proposal("A third one over the limit", add: "- x"),
            proposal("Touch the settings", target: "/u/Projects/pebble/.claude/settings.json"),
        ]), now: now)
        #expect(h.written == ["P-0001", "P-0002"])
        #expect(h.refused.count == 2 && h.costUSD == 0.42 && h.text == "2 proposals")
        let f = MineRoom.read(at: folder)
        let d = try #require(f.decisions.first { $0.id == "P-0001" })
        #expect(d.kind == "lesson" && d.status == .open && d.target == "/u/Projects/pebble/AGENTS.md")
        #expect(d.change == "+ - Run the tests before every push.")
        #expect(d.evidence.contains("S-01 · ~/Projects/pebble · 2026-12-06"))
        #expect(d.plainKind == "keep this lesson?")
        #expect(d.file.hasPrefix("proposals/P-0001-"))
        let ledger = MineLedger.load(folder)
        #expect(ledger.lessons.map(\.id) == ["P-0001", "P-0002"] && ledger.lessons[0].seen == ["2026-12-06": 2])
        #expect(ledger.digs.count == 1 && ledger.digs[0].proposals == 2 && ledger.digs[0].sessions == 2)
        #expect(ledger.digs[0].summary == "Found one.")
    }

    @Test func aDigWithoutProposalsStillSaysWhatItFound() throws {
        let folder = try mineFolder(index: index)
        let h = MineRoom.harvest(at: folder, output: output([]), now: at("2026-12-06T22:05:00+01:00"))
        #expect(h.text == "No proposals this week" && h.summary == "Found one.")
        #expect(h.report == "The dig: No proposals this week · $0.42\nFound one.\n")
        #expect(MineLedger.load(folder).digs.last?.summary == "Found one.")
    }

    @Test func yourAnswerReachesTheLedgerAndTheNextDigCountsAKeptLesson() throws {
        let folder = try mineFolder(index: index)
        MineRoom.harvest(at: folder, output: output([proposal()]), now: at("2026-12-06T22:05:00+01:00"))
        let d = try #require(MineRoom.read(at: folder).decisions.first)
        try DecisionAnswer.answer(folder.appendingPathComponent(d.file), yes: true, note: nil)
        MineRoom.recordAnswer(at: folder)
        #expect(MineLedger.load(folder).kept.map(\.id) == ["P-0001"])
        // a week later the correction came back once
        let next = MineDigest.Index(day: "2026-12-13", sessions: index.sessions, targets: index.targets, maxProposals: 2)
        try JSONEncoder().encode(next).write(to: folder.appendingPathComponent("digest/2026-12-13.json"))
        MineRoom.harvest(at: folder, output: output([], recurrence: [("P-0001", 1)]), now: at("2026-12-13T22:05:00+01:00"))
        let l = try #require(MineLedger.load(folder).kept.first)
        #expect(l.beforeAfter?.before == 2 && l.beforeAfter?.after == 1)
        // a yes opens a Claude chat in the target's folder that makes the change
        let c = try #require(MineRoom.applyCommand(MineRoom.read(at: folder).decisions[0], at: folder, cli: { _ in "/bin/claude" }))
        #expect(c.cwd == "/u/Projects/pebble" && c.executable == "/bin/claude" && c.title == "The mine · P-0001")
        #expect(c.args.count == 1 && c.args[0].contains("+ - Run the tests before every push.") && c.args[0].contains("Do not commit."))
    }

    @Test func anAnswerWithoutJSONWritesNothing() throws {
        let folder = try mineFolder(index: index)
        let h = MineRoom.harvest(at: folder, output: Data("{\"result\":\"I could not read the digest\"}".utf8))
        #expect(h.written.isEmpty && h.summary.contains("could not read"))
        #expect(MineRoom.read(at: folder).decisions.isEmpty)
    }

    // MARK: the schedule

    @Test func theDigIsWeekly() {
        var m = MineSettings()
        // Sunday 6 Dec 2026, 22:00 in Amsterdam
        #expect(m.slot(atOrBefore: at("2026-12-07T09:00:00+01:00"), calendar: cal) == at("2026-12-06T22:00:00+01:00"))
        #expect(m.slot(atOrBefore: at("2026-12-06T21:59:00+01:00"), calendar: cal) == at("2026-11-29T22:00:00+01:00"))
        #expect(m.next(after: at("2026-12-06T22:00:00+01:00"), calendar: cal) == at("2026-12-13T22:00:00+01:00"))
        #expect(m.summary == "Sundays 22:00")
        m.weekday = 4; m.hour = 7
        #expect(m.summary == "Wednesdays 07:00")
    }

    @Test func settingsReadTolerantlyAndTheMineIsOffByDefault() throws {
        let s = try JSONDecoder().decode(ProjectSettings.self, from: Data("{\"mine\":{\"enabled\":true,\"hour\":99}}".utf8))
        #expect(s.mine.enabled && s.mine.hour == 23 && s.mine.weekday == 1 && s.mine.budgetUSD == 5)
        #expect(!ProjectSettings().mine.enabled)
        #expect(MineSettings().heartbeat.maxCostPerDay == 5 && MineSettings().heartbeat.models.routine.model == "sonnet")
    }

    /// The whole loop with a fake runtime: the dig is due, the digest is written, the run answers, proposals appear.
    @Test func aDueDigRunsAndItsAnswerBecomesProposals() throws {
        let now = Date()
        let (home, root) = try home(now: now)
        let folder = try tempDir().appendingPathComponent("Meatproxy/mine")
        let answer = try tempDir().appendingPathComponent("answer.json")
        let ix = MineDigest.Index(day: "x", sessions: [.init(id: "S-01", provider: "claude", folder: "p", day: "d"), .init(id: "S-02", provider: "chatgpt", folder: "p", day: "d")],
                                  targets: [root + "/AGENTS.md"], maxProposals: 3)
        try output([proposal(target: root + "/AGENTS.md")]).write(to: answer)
        let runner = HeartbeatRunner(folder: try tempDir(), resolve: { _ in
            HeartbeatRunner.Launch(executable: URL(fileURLWithPath: "/bin/cat"), arguments: [answer.path])
        })
        let center = HeartbeatCenter(runner: runner)
        center.mineFolder = folder
        center.mineInline = true
        center.prepareMine = { f, s, n in
            let i = (try? MineRoom.prepare(at: f, roots: [root], maxProposals: 3, home: home, now: n)) ?? ix
            // the fake answer cites S-01 and S-02 and the project's AGENTS.md: keep the digest's own index in line with it
            var fixed = i; fixed.sessions = ix.sessions; fixed.targets = ix.targets
            try? JSONEncoder().encode(fixed).write(to: f.appendingPathComponent("digest/\(i.day).json"))
            return i.sessions.count
        }
        var s = ProjectSettings(projects: [.init(root: root)])
        // switched on now: last week's time has passed before it was on, so nothing is due yet
        s.mine.enabled = true
        #expect(center.tick(s, now: now).isEmpty)
        // Dig now
        center.wake(folder.path, .runNow, now: now)
        #expect(center.tick(s, now: now) == [folder.path])
        runner.wait(folder.path)
        let last = try #require(runner.lastRun(folder.path))
        #expect(last.outcome == .ok && last.detail?.hasPrefix("1 proposal") == true)
        let log = try String(contentsOf: runner.logURL(folder.path, started: last.started), encoding: .utf8)
        #expect(log.contains("The dig: 1 proposal") && log.contains("Proposed: P-0001"))
        #expect(MineRoom.read(at: folder).decisions.map(\.id) == ["P-0001"])
        #expect(fm.fileExists(atPath: folder.appendingPathComponent("contract.yml").path))
        // Pause all stops the mine as well
        s.pauseAll = true
        center.wake(folder.path, .runNow, now: now)
        #expect(center.tick(s, now: now.addingTimeInterval(3600)).isEmpty)
    }

    @Test func digNowWhileADigRunsStartsNoSecondOne() throws {
        let folder = try tempDir().appendingPathComponent("Meatproxy/mine")
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        let runner = HeartbeatRunner(folder: try tempDir(), resolve: { _ in HeartbeatRunner.Launch(executable: URL(fileURLWithPath: "/bin/sleep"), arguments: ["0.4"]) })
        let center = HeartbeatCenter(runner: runner)
        center.mineFolder = folder; center.mineInline = true
        center.prepareMine = { _, _, _ in 3 }
        var starts: [Bool] = []
        center.mineStarted = { _, started in starts.append(started) }
        let s = ProjectSettings()
        center.wake(folder.path, .runNow)
        #expect(center.tick(s) == [folder.path])
        #expect(center.mineBusy && starts == [true])
        // pressed again while it digs: the dig that runs covers it, no second (paid) one afterwards
        center.wake(folder.path, .runNow)
        #expect(center.tick(s).isEmpty)
        runner.wait(folder.path)
        #expect(!center.mineBusy)
        #expect(center.tick(s).isEmpty)
        #expect(runner.runs(folder.path).count == 1)
    }

    @Test func aWeekWithoutSessionsDigsNothing() throws {
        let folder = try tempDir().appendingPathComponent("Meatproxy/mine")
        let runner = HeartbeatRunner(folder: try tempDir(), resolve: { _ in HeartbeatRunner.Launch(executable: URL(fileURLWithPath: "/usr/bin/true"), arguments: []) })
        let center = HeartbeatCenter(runner: runner)
        center.mineFolder = folder; center.mineInline = true
        center.prepareMine = { _, _, _ in 0 }
        var s = ProjectSettings(); s.mine.enabled = true
        var starts: [Int] = []
        center.mineStarted = { sessions, _ in starts.append(sessions) }
        center.wake(folder.path, .runNow)
        #expect(center.tick(s).isEmpty)
        #expect(runner.lastRun(folder.path) == nil)
        #expect(starts == [0] && !center.mineBusy)
    }
}
