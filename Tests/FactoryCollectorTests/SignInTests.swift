import Foundation
import Testing
@testable import FactoryCollector
@testable import FactoryCore

/// Claude Code's login expired on 14 Dec: from 04:40 every run of every factory failed within seconds, Needs you said
/// nothing needed you, and what woke the runs was used up. Now a signed-out run holds every run on that runtime, heads
/// Needs you, and keeps its wake for the first run after you sign in again. Fictional data only.
struct SignInTests {
    private let fm = FileManager.default
    private func tempDir() throws -> URL {
        let u = fm.temporaryDirectory.appendingPathComponent("sf-signin-\(UUID().uuidString)")
        try fm.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }
    private func runtime(_ script: String) -> HeartbeatRunner.Resolve {
        { _ in HeartbeatRunner.Launch(executable: URL(fileURLWithPath: "/bin/sh"), arguments: ["-c", script]) }
    }
    private let expired = "echo 'Failed to authenticate: OAuth session expired and could not be refreshed' >&2; exit 1"

    @Test func theCLIsOwnWordsAtTheEndOfAFailedRunMeanSignedOut() {
        #expect(HeartbeatRunner.signedOut(in: "Ignoring 8 permissions.allow entries…\nFailed to authenticate: OAuth session expired and could not be refreshed\n"))
        #expect(HeartbeatRunner.signedOut(in: "Invalid API key · Please run /login"))
        #expect(!HeartbeatRunner.signedOut(in: "All tests passed"))
        // the CEO quoting it early in a long run is not the end of the run
        #expect(!HeartbeatRunner.signedOut(in: "The hub said: not logged in.\n" + String(repeating: "Working on W-004.\n", count: 60)))
    }

    @Test func aSignedOutRunHoldsEveryRunAndKeepsWhatWokeIt() throws {
        let folder = try tempDir(), a = try tempDir(), b = try tempDir()
        defer { for u in [folder, a, b] { try? fm.removeItem(at: u) } }
        let s = ProjectSettings(projects: [.init(root: a.path, factory: true), .init(root: b.path, factory: true)])
        let out = HeartbeatCenter(runner: HeartbeatRunner(folder: folder, resolve: runtime(expired)))
        out.isSignedIn = { _ in nil }

        out.wake(a.path, .answered(["D-015"]), now: Date().addingTimeInterval(-Heartbeat.answerWindow))
        #expect(out.tick(s) == [a.path]); out.runner.wait(a.path)
        let failed = try #require(out.runner.lastRun(a.path))
        #expect(failed.signedOut == true && failed.detail == "Claude Code is signed out")
        #expect(out.runner.signedOut(.claude) != nil && out.runner.signedOut(.codex) == nil)
        #expect(out.runner.retry(a.path) == .answered(["D-015"]))
        #expect(out.runner.signIns().map(\.runtime) == [.claude])

        // nothing else starts on it, not even Run now: it waits with the rest
        out.wake(b.path, .runNow); out.wake(a.path, .answered(["D-016"]), now: Date().addingTimeInterval(-Heartbeat.answerWindow))
        #expect(out.tick(s).isEmpty)
        #expect(out.state(b.path, heartbeat: Heartbeat()).blocked == .signedOut(.claude))
        // a signed-out run is no run of the day's and starts no cooldown
        #expect(out.state(a.path, heartbeat: Heartbeat()).runsToday == 0)

        // `auth status` says signed in, but only the run's words said otherwise and that was just now: it keeps waiting
        out.settle(.claude, true, now: Date())
        #expect(out.runner.signedOut(.claude) != nil)
        // it says signed out: confirmed; then signed in: the wait lifts at once
        var again: [Heartbeat.Runtime] = []
        out.signedInAgain = { again.append($0) }
        out.settle(.claude, false, now: Date())
        #expect(out.runner.signedOut(.claude)?.confirmed == true)
        out.isSignedIn = { _ in true }
        out.checkSignIn(force: true, wait: true)
        #expect(out.runner.signedOut(.claude) == nil && again == [.claude])

        // signed in again (a new process, as the launch agent is): the first run goes for what the lost one was for
        let back = HeartbeatCenter(runner: HeartbeatRunner(folder: folder, resolve: runtime("exit 0")))
        #expect(back.tick(s).contains(a.path)); back.runner.wait(a.path)
        #expect(back.runner.lastRun(a.path)?.reason == .answered(["D-015"]))
        #expect(back.runner.retry(a.path) == nil)
    }

    @Test func twoWakesMakeOneRunThatSaysTheMost() {
        #expect(WakeReason.merged(.answered(["D-1"]), .answered(["D-2", "D-1"])) == .answered(["D-1", "D-2"]))
        #expect(WakeReason.merged(.schedule(Date(timeIntervalSince1970: 0)), .alert(["A-1"])) == .alert(["A-1"]))
        #expect(WakeReason.merged(.answered(["D-1"]), .runNow) == .answered(["D-1"]))
        #expect(WakeReason.merged(.runNow, .caughtUp(Date(timeIntervalSince1970: 0))) == .runNow)
    }

    @Test func aSignInHeadsNeedsYouAndItsButtonRunsTheLogin() {
        var w = World(now: Date(), buildings: [])
        w.signIns = [SignIn(runtime: .claude, since: Date())]
        let first = w.needsYou.first
        #expect(first?.isSignIn == true && first?.title == "Sign in to Claude Code again" && first?.group == .signIn)
        let cmd = TerminalCommand.signIn(.claude) { _ in "/opt/homebrew/bin/claude" }
        #expect(cmd?.args == ["auth", "login"] && cmd?.executable == "/opt/homebrew/bin/claude")
        #expect(TerminalCommand.signIn(.codex) { _ in "/opt/homebrew/bin/codex" }?.args == ["login"])
        #expect(TerminalCommand.signIn(.claude) { _ in nil } == nil)
    }
}
