import Foundation
import Testing
@testable import FactoryCollector
import FactoryCore

/// Setting up a factory: Meatproxy offers starter files, shows each one, and writes only what you approve and what is
/// missing. Never an overwrite.
@Suite struct FactoryScaffoldTests {
    func tempProject(_ files: [String: String] = [:]) throws -> String {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("scaffold-\(UUID().uuidString)")
        for (rel, text) in files {
            let u = root.appendingPathComponent(rel)
            try FileManager.default.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true)
            try text.write(to: u, atomically: true, encoding: .utf8)
        }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        return root.path
    }

    @Test func aNewProjectGetsTheStarterSetAndAnOptionalAllowlist() throws {
        let root = try tempProject(["Package.swift": "// swift-tools-version: 6.0"])
        #expect(!FactoryScaffold.isSetUp(root))
        let plan = FactoryScaffold.plan(root: root, name: "Pebble")
        #expect(plan.map(\.path) == ["factory/contract.yml", "factory/CHARTER.md", "factory/README.md", "factory/CEO.md",
                                     "factory/autonomy.yml", "factory/mandate.yml", ".claude/settings.json"])
        #expect(plan.allSatisfy { !$0.exists })
        #expect(plan.filter(\.optional).map(\.path) == [".claude/settings.json"])
        // the files say what they are and fit the contract
        let text = Dictionary(uniqueKeysWithValues: plan.map { ($0.path, $0.text) })
        #expect(FactoryText.contract(text["factory/contract.yml"]!) == FactoryContract.current)
        #expect(text["factory/CHARTER.md"]!.contains("Pebble"))
        #expect(text["factory/mandate.yml"]!.contains("level: assistant"))
        // the allowlist knows the project's test command, and never lets the CEO push or merge
        let allow = text[".claude/settings.json"]!
        #expect(allow.contains("Bash(swift test:*)") && allow.contains("\"Bash(git push:*)\"") && allow.contains("deny"))
        #expect((try? JSONSerialization.jsonObject(with: Data(allow.utf8))) != nil)
    }

    @Test func createWritesOnlyWhatIsApprovedAndMissing() throws {
        let root = try tempProject(["factory/CHARTER.md": "# Mine\n"])
        let plan = FactoryScaffold.plan(root: root, name: "Pebble")
        #expect(plan.first { $0.path == "factory/CHARTER.md" }?.exists == true)
        // approve everything except the allowlist; the existing charter is left alone
        let written = try FactoryScaffold.create(plan.filter { !$0.optional }, root: root)
        #expect(!written.contains("factory/CHARTER.md") && written.contains("factory/CEO.md") && !written.contains(".claude/settings.json"))
        #expect(try String(contentsOfFile: root + "/factory/CHARTER.md", encoding: .utf8) == "# Mine\n")
        #expect(!FileManager.default.fileExists(atPath: root + "/.claude/settings.json"))
        // the queue folders are there for the CEO
        for d in ["decisions", "workstreams", "ideas", "briefings"] {
            var dir: ObjCBool = false
            #expect(FileManager.default.fileExists(atPath: root + "/factory/" + d, isDirectory: &dir) && dir.boolValue)
        }
        #expect(FactoryScaffold.isSetUp(root))
        // a second create writes nothing
        #expect(try FactoryScaffold.create(FactoryScaffold.plan(root: root, name: "Pebble"), root: root) == [".claude/settings.json"])
        #expect(try FactoryScaffold.create(FactoryScaffold.plan(root: root, name: "Pebble"), root: root).isEmpty)
    }

    @Test func theTestCommandFollowsTheProject() throws {
        #expect(FactoryScaffold.testCommands(try tempProject(["package.json": "{}"])) == ["npm test", "npm run build"])
        #expect(FactoryScaffold.testCommands(try tempProject(["Cargo.toml": ""])) == ["cargo test", "cargo build"])
        #expect(FactoryScaffold.testCommands(try tempProject(["go.mod": ""])) == ["go test", "go build"])
        #expect(FactoryScaffold.testCommands(try tempProject(["pyproject.toml": ""])) == ["pytest"])
        #expect(FactoryScaffold.testCommands(try tempProject([:])).isEmpty)
    }

    /// 7 Dec: a project folder with its repository in code/<repo>/ got an allowlist without its tests.
    @Test func theTestCommandIsFoundInsideARepository() throws {
        #expect(FactoryScaffold.testCommands(try tempProject(["code/pebble/package.json": "{}"])) == ["npm test", "npm run build"])
        #expect(FactoryScaffold.testCommands(try tempProject(["code/pebble/Packages/Kit/Package.swift": "", "code/pebble/hub/Package.swift": ""])) == ["swift test", "swift build"])
        // more than one kind: all of them; the root's own file still decides alone
        #expect(FactoryScaffold.testCommands(try tempProject(["code/app/Package.swift": "", "code/web/package.json": "{}"])) == ["swift test", "swift build", "npm test", "npm run build"])
        #expect(FactoryScaffold.testCommands(try tempProject(["go.mod": "", "code/web/package.json": "{}"])) == ["go test", "go build"])
        // not what was only fetched or built
        #expect(FactoryScaffold.testCommands(try tempProject(["code/web/node_modules/x/package.json": "{}", "code/app/.build/Package.swift": ""])).isEmpty)
    }

    /// The CEO knows the files' formats without the web, in its own folder and in every run's prompt; what it wrote that
    /// Meatproxy cannot read, it is told to repair.
    @Test func theCEOIsToldTheFormatsAndWhatToRepair() throws {
        let readme = try #require(FactoryScaffold.plan(root: try tempProject(), name: "Pebble").first { $0.path == "factory/README.md" })
        #expect(readme.text.contains(FactoryContract.formats))
        let fine = try tempProject(["factory/workstreams/W-001-a.md": "---\nid: W-001\ntitle: A\nphase: plan\n---\n"])
        let ok = HeartbeatRunner.prompt(root: fine, name: "Pebble", reason: .runNow)
        #expect(ok.contains(FactoryContract.formats) && !ok.contains("cannot read"))
        let broken = try tempProject(["factory/workstreams/W-001-a.md": "---\nid: W-001\ntitle: A\nstatus: plan\n---\n"])
        let told = HeartbeatRunner.prompt(root: broken, name: "Pebble", reason: .runNow)
        #expect(told.contains("cannot read") && told.contains("W-001-a.md: no phase:"))
    }

    /// 7 Dec: a CEO whose queue waits for weeks never came up with anything. Once a day it is asked to, queue or not.
    @Test func onceADayTheCEOIsAskedForIdeasOfItsOwn() throws {
        func factory(_ propose: String, _ more: [String: String] = [:]) throws -> Factory {
            FactoryFinder.read(root: try tempProject(more.merging([
                "factory/CEO.md": "x", "factory/mandate.yml": "level: custom\nitems:\n  propose: \(propose)\npreferences:\n  proposals_per_run: 2\n"]) { a, _ in a }))
        }
        let now = Date()
        func asked(_ f: Factory, _ reason: WakeReason = .schedule(now), last: Date? = nil) -> Int {
            HeartbeatRunner.ideaRound(f, reason: reason, last: last, now: now)
        }
        // approved work that waits takes no room; a question that waits for you does, an answered one does not
        let waits = ["factory/workstreams/W-001-a.md": "---\nid: W-001\ntitle: A\nphase: plan\nsource: ceo\n---\n"]
        func question(_ status: String) -> [String: String] {
            ["factory/decisions/D-0001-a.md": "---\nid: D-0001\ntitle: Build A?\nkind: plan\nstatus: \(status)\n---\n"]
        }
        #expect(asked(try factory("ask", waits)) == 2)
        #expect(asked(try factory("ask", question("open"))) == 1)
        #expect(asked(try factory("ask", question("yes"))) == 2)
        // without a question first, its own ideas that still have to be built take the room
        #expect(asked(try factory("notify")) == 2)
        #expect(asked(try factory("notify", waits)) == 1)
        // never when it is off, the factory is stopped or there is no mandate
        #expect(asked(try factory("off")) == 0)
        #expect(asked(try factory("ask", ["factory/autonomy.yml": "STOP\nlevel: assistant\n"])) == 0)
        #expect(asked(FactoryFinder.read(root: try tempProject(["factory/CEO.md": "x"]))) == 0)
        // once a day, and not on a run that something else started
        #expect(asked(try factory("ask"), last: now) == 0)
        #expect(asked(try factory("ask"), last: now.addingTimeInterval(-86_400)) == 2)
        #expect(asked(try factory("ask"), .runNow) == 2)
        #expect(asked(try factory("ask"), .answered(["D-0001"])) == 0)
        #expect(asked(try factory("ask"), .sentry(["APP-1"])) == 0)
    }

    @Test func theIdeaRoundIsInThePromptAndCountsOnceItEndedWell() throws {
        let root = try tempProject(["factory/mandate.yml": "level: custom\nitems:\n  propose: ask\n"])
        let state = URL(fileURLWithPath: try tempProject())
        func run(_ script: String) throws -> String {
            let runner = HeartbeatRunner(folder: state, resolve: { r in
                HeartbeatRunner.Launch(executable: URL(fileURLWithPath: "/bin/sh"), arguments: ["-c", script, "sh", r.prompt]) })
            let heard = state.appendingPathComponent("heard").path
            #expect(runner.start(root: root, name: "Pebble", heartbeat: Heartbeat(), reason: .runNow))
            runner.wait(root)
            let end = Date().addingTimeInterval(5)
            while runner.isRunning(root), Date() < end { Thread.sleep(forTimeInterval: 0.02) }
            return try String(contentsOfFile: heard, encoding: .utf8)
        }
        let out = "printf %s \"$1\" > '\(state.path)/heard'"
        #expect(try run(out + "; exit 3").contains("today's idea round"))
        #expect(try run(out).contains("today's idea round"))          // the failed run did not count
        #expect(try !run(out).contains("today's idea round"))         // this one did
    }
}

/// What the CEO can really do: the project's allowlist, not the mandate, is the lock.
@Suite struct AllowlistTests {
    @Test func theStarterAllowlistTestsAndCommitsButNeverPushesOrMerges() {
        let a = Allowlist(json: FactoryScaffold.allowlist(tests: ["swift test", "swift build"]))
        #expect(a.exists && a.tests && a.commit && !a.push && !a.merge && a.rules > 20)
        #expect(a.line == "Tests yes · commit yes · push no · merge no")
    }

    @Test func broadRulesCountAndADenyWins() {
        let all = Allowlist(json: #"{"permissions":{"allow":["Bash"]}}"#)
        #expect(all.push && all.merge && all.commit)
        let denied = Allowlist(json: #"{"permissions":{"allow":["Bash(git:*)"],"deny":["Bash(git push:*)"]}}"#)
        #expect(denied.commit && !denied.push)
        #expect(!Allowlist(json: nil).exists && Allowlist(json: nil).line == "No allowlist: it can only read and edit files")
        #expect(!Allowlist(json: "not json").exists)
    }
}
