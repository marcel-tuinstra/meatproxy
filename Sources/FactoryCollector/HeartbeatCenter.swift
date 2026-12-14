import Foundation
import FactoryCore

/// Decides when each factory's CEO wakes (D47) and asks the runner to start it: on its heartbeat (a beat missed while
/// the app was closed runs once, "caught up"), a few minutes after your answers (a window, so several answers make one
/// run), at once for "Run now", and on a new failed CI run on a main branch. A factory you just switched on does not
/// catch up beats from before. Not thread-safe: use it from the main queue.
public final class HeartbeatCenter {
    public let runner: HeartbeatRunner
    /// wake-ups waiting for their moment, per project folder
    public private(set) var pending: [String: (reason: WakeReason, at: Date)] = [:]
    /// what a factory's work cost today at API prices (D61), for its cost cap; nil: no cap is checked
    public var costToday: ((String) -> Double)?
    /// the name of the runtime's provider when its status page says it is down (D69), else nil
    public var providerDown: ((Heartbeat.Runtime) -> String?)?
    /// whether a factory has its starter files (D76); nil: every factory counts as set up
    public var isSetUp: ((String) -> Bool)?
    private let ciQueue = DispatchQueue(label: "dev.tuinstra.meatproxy.ci", qos: .utility)
    private var ciChecking = false
    /// a CI look is under way (its answer comes back on the main queue)
    public var isCheckingCI: Bool { ciChecking }
    /// the queue the center is used from, where a CI look reports back (the main queue in the app)
    public var queue: DispatchQueue = .main
    /// the gh command (tests swap it): the JSON of `gh run list` for a repo folder, or nil
    public var ghRuns: @Sendable (URL) -> Data? = HeartbeatCenter.systemGHRuns

    public init(runner: HeartbeatRunner = HeartbeatRunner()) { self.runner = runner }

    // MARK: signed out

    /// Whether a runtime's CLI is signed in now (`claude auth status`, `codex login status`); nil when it cannot tell.
    /// Tests and the demo swap it.
    public var isSignedIn: @Sendable (Heartbeat.Runtime) -> Bool? = HeartbeatCenter.systemSignedIn
    /// called on the center's queue when a runtime is signed in again (the app reads the world again)
    public var signedInAgain: ((Heartbeat.Runtime) -> Void)?
    private var signInLooked: [Heartbeat.Runtime: Date] = [:]
    private var signInLooking: Set<Heartbeat.Runtime> = []
    /// how often a signed-out runtime is looked at again
    public static let signInEvery: TimeInterval = 15
    /// a run's words alone ("Failed to authenticate") lift once `auth status` says signed in after this long; once
    /// `auth status` has said signed out, they lift as soon as it says signed in
    public static let unconfirmedFor: TimeInterval = 600

    /// Looks again at each signed-out runtime (at most every 15 s, or now with `force`): signed in again lifts the wait,
    /// and the runs that waited go. Off the queue, or in line with `wait` (the launch agent).
    public func checkSignIn(now: Date = Date(), force: Bool = false, wait: Bool = false) {
        for r in Heartbeat.Runtime.allCases {
            guard runner.signedOut(r) != nil, !signInLooking.contains(r) else { continue }
            if !force, let t = signInLooked[r], now.timeIntervalSince(t) < Self.signInEvery { continue }
            signInLooked[r] = now
            let look = isSignedIn
            if wait { settle(r, look(r), now: now); continue }
            signInLooking.insert(r)
            DispatchQueue.global(qos: .utility).async { [weak self] in
                let answer = look(r)
                self?.queue.async { self?.signInLooking.remove(r); self?.settle(r, answer, now: Date()) }
            }
        }
    }
    func settle(_ r: Heartbeat.Runtime, _ signedIn: Bool?, now: Date) {
        guard let mark = runner.signedOut(r), let signedIn else { return }
        if !signedIn {
            if !mark.confirmed { runner.setSignedOut(r, .init(since: mark.since, confirmed: true)) }
        } else if mark.confirmed || now.timeIntervalSince(mark.since) >= Self.unconfirmedFor {
            runner.setSignedOut(r, nil)
            signedInAgain?(r)
        }
    }
    /// `claude auth status` (JSON, loggedIn) or `codex login status` (exit 0): nil when the CLI is missing or says nothing
    public static let systemSignedIn: @Sendable (Heartbeat.Runtime) -> Bool? = { r in
        guard let exe = HeartbeatRunner.cli(r == .claude ? "claude" : "codex") else { return nil }
        let p = Process(), out = Pipe()
        p.executableURL = URL(fileURLWithPath: exe)
        p.arguments = r == .claude ? ["auth", "status"] : ["login", "status"]
        var env = UserEnvironment.withSSHAgent()
        for k in env.keys where k.hasPrefix("CLAUDE") || k == "ANTHROPIC_BASE_URL" { env[k] = nil }
        p.environment = env
        p.standardOutput = out; p.standardError = FileHandle.nullDevice; p.standardInput = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return nil }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        if r == .codex { return p.terminationStatus == 0 }
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let on = json["loggedIn"] as? Bool else { return nil }
        return on
    }

    /// the mine's folder (tests swap it) and how its digest is written before a dig: off the queue in the app, in line
    /// for the launch agent, which waits for what it started
    public var mineFolder = MineRoom.folder
    public var mineInline = false
    /// the digest for a dig is being written: no second one starts meanwhile
    public private(set) var minePreparing = false
    /// a dig is being prepared or runs: Dig now has nothing to add then
    public var mineBusy: Bool { minePreparing || runner.isRunning(mineFolder.path) }
    /// once its digest is written: how many sessions it holds and whether the dig started (it may not: no sessions
    /// this week, or another dig holds the lock), on the center's queue
    public var mineStarted: ((_ sessions: Int, _ started: Bool) -> Void)?
    public var prepareMine: @Sendable (URL, ProjectSettings, Date) -> Int = { folder, s, now in
        (try? MineRoom.prepare(at: folder, roots: MineRoom.scope(s), maxProposals: s.mine.maxProposals, now: now))?.sessions.count ?? 0
    }

    /// factories you took over in the terminal: their heartbeat waits until you close that tab (D57)
    public private(set) var takenOver: Set<String> = []
    /// You take over: a running run stops (it is yours now), and nothing starts until you hand it back.
    public func takeOver(_ root: String) {
        takenOver.insert(root)
        runner.stop(root, because: "you took over in the terminal")
    }
    public func handBack(_ root: String) { takenOver.remove(root) }

    // MARK: wake-ups

    /// A reason to wake a factory: your answers wait for the window (and merge), anything else is due at once.
    public func wake(_ root: String, _ reason: WakeReason, now: Date = Date()) {
        // a wake that waits for its window never pushes aside another kind already pending (that run reads both)
        if let p = pending[root] {
            switch (p.reason, reason) {
            case (.answered, .answered), (.idea, .idea): break
            case (_, .answered), (_, .idea): return
            default: break
            }
        }
        if case .answered(let ids) = reason {
            var all = ids
            if case .answered(let before)? = pending[root]?.reason { all = before + ids.filter { !before.contains($0) } }
            pending[root] = (.answered(all), now.addingTimeInterval(Heartbeat.answerWindow))
        } else if case .idea(let ids) = reason {
            var all = ids
            if case .idea(let before)? = pending[root]?.reason { all = before + ids.filter { !before.contains($0) } }
            pending[root] = (.idea(all), now.addingTimeInterval(Heartbeat.answerWindow))
        } else {
            pending[root] = (reason, now)
        }
    }

    /// What wakes this factory next and when, for the HUD.
    public func state(_ root: String, heartbeat: Heartbeat, pauseAll: Bool = false, now: Date = Date()) -> HeartbeatState {
        let all = runner.runs(root), runs = Self.counted(all)
        return HeartbeatState(config: heartbeat, last: all.last, next: heartbeat.next(after: now), pending: pending[root],
                              blocked: all.last?.outcome == .running ? nil : block(root, heartbeat, pauseAll: pauseAll, runs: runs, now: now),
                              runsToday: Self.automaticToday(runs, now: now))
    }

    /// Lifts the hold on a factory (Resume) and wakes it.
    public func resume(_ root: String, now: Date = Date()) {
        runner.setHold(root, nil)
        wake(root, .runNow, now: now)
    }

    // MARK: guards (D48)

    /// this many CI wakes in a row trip the breaker: the factory waits for you
    public static let ciBreaker = 2
    /// this many Sentry wakes in a row trip the same kind of breaker (D61)
    public static let sentryBreaker = 3

    /// The runs that count for the day's cap, the cooldown and the breakers: a run that failed signed out never got going.
    static func counted(_ runs: [HeartbeatRun]) -> [HeartbeatRun] { runs.filter { $0.signedOut != true } }

    static func automaticToday(_ runs: [HeartbeatRun], now: Date, calendar cal: Calendar = .current) -> Int {
        runs.filter { cal.isDate($0.started, inSameDayAs: now) && $0.reason != .runNow }.count
    }

    /// What keeps an automatic wake from starting now, if anything. "Run now" only waits for "Pause all".
    func block(_ root: String, _ hb: Heartbeat, pauseAll: Bool, runs: [HeartbeatRun], runNow: Bool = false, now: Date) -> Block? {
        if pauseAll { return .allPaused }
        if let isSetUp, !isSetUp(root) { return .notSetUp }
        if takenOver.contains(root) { return .takenOver }
        // signed out: Run now too would only fail; it waits with the rest and goes once you sign in again
        if runner.signedOut(hb.runtime) != nil { return .signedOut(hb.runtime) }
        if !runNow {
            if let why = runner.hold(root) { return .held(why) }
            if let until = runner.planLimit(hb.runtime, now: now) { return .planLimit(hb.runtime, until: until) }
            if !hb.unlimitedRuns, Self.automaticToday(runs, now: now) >= hb.runsPerDay { return .dailyCap(hb.runsPerDay) }
            if let cap = hb.maxCostPerDay, let spent = costToday?(root), spent >= cap { return .costCap(spent: spent, cap: cap) }
            if let name = providerDown?(hb.runtime) { return .providerDown(name) }
            if let last = runs.last?.ended ?? runs.last?.started {
                let until = last.addingTimeInterval(TimeInterval(hb.cooldownMinutes * 60))
                if until > now { return .coolingDown(until: until) }
            }
        }
        // every factory has its own CEO: factories never wait for each other, only for their own run (the lock)
        return nil
    }

    /// Starts every factory whose moment has come. Call it every few seconds. `names` gives a factory its display name.
    /// Returns the folders that started.
    @discardableResult
    public func tick(_ settings: ProjectSettings, names: [String: String] = [:], now: Date = Date(),
                     done: (@Sendable (String, HeartbeatRun) -> Void)? = nil) -> [String] {
        var started: [String] = []
        if settings.pauseAll { return [] }
        var entries = settings.projects.filter(\.factory)
        if settings.devops.enabled {
            entries.append(.init(root: EngineRoom.folder.path, pinned: false, factory: true, heartbeat: settings.devops.heartbeat))
        }
        for e in entries {
            guard !runner.isRunning(e.root), !takenOver.contains(e.root) else { continue }
            var reason: WakeReason?
            if let p = pending[e.root], p.at <= now { reason = p.reason }
            else if let beat = scheduledBeat(e, now: now) { reason = beat }
            // what a signed-out run left goes with this run (or is this run, once you are signed in again)
            if let left = runner.retry(e.root) { reason = reason.map { WakeReason.merged(left, $0) } ?? left }
            guard let reason else { continue }
            let runNow = reason == .runNow
            let runs = Self.counted(runner.runs(e.root))
            // the CI breaker: the CEO already woke for CI twice in a row and CI fails again. It waits for you.
            if case .ciFailed = reason, runs.suffix(Self.ciBreaker).count == Self.ciBreaker,
               runs.suffix(Self.ciBreaker).allSatisfy({ if case .ciFailed = $0.reason { return true }; return false }) {
                runner.setHold(e.root, "Held: CI woke the CEO \(Self.ciBreaker) times in a row and still fails")
                pending[e.root] = nil
                continue
            }
            // the Sentry breaker: three Sentry wakes in a row and still new errors. It waits for you.
            if case .sentry = reason, runs.suffix(Self.sentryBreaker).count == Self.sentryBreaker,
               runs.suffix(Self.sentryBreaker).allSatisfy({ if case .sentry = $0.reason { return true }; return false }) {
                runner.setHold(e.root, "Held: Sentry woke the CEO \(Self.sentryBreaker) times in a row and errors keep coming")
                pending[e.root] = nil
                continue
            }
            // a guard: the wake waits (it stays pending, a scheduled beat stays due) until the guard lifts
            if !e.heartbeat.paused || runNow, let b = block(e.root, e.heartbeat, pauseAll: false, runs: runs, runNow: runNow, now: now) {
                // a beat that only has to wait for the cooldown stays due; one a guard stops is skipped
                switch (b, reason) {
                case (.coolingDown, _), (.signedOut, _): break
                case (_, .schedule), (_, .caughtUp): runner.skip(e.root, through: now)
                default: break
                }
                continue
            }
            if !e.heartbeat.paused || runNow {
                let name = names[e.root] ?? (EngineRoom.isFolder(e.root) ? EngineRoom.displayName : WorldBuilder.pretty((e.root as NSString).lastPathComponent))
                if runner.start(root: e.root, name: name, heartbeat: e.heartbeat, reason: reason, now: now,
                                done: done.map { d in let root = e.root; return { @Sendable run in d(root, run) } }) {
                    started.append(e.root)
                }
            }
            // a wake-up is used up whether the run started or was refused (a run already going covers it)
            if let p = pending[e.root], p.at <= now { pending[e.root] = nil }
        }
        if settings.mine.enabled || pending[mineFolder.path].map({ $0.reason == .runNow }) == true {
            if let root = dig(settings, now: now, done: done) { started.append(root) }
        }
        return started
    }

    /// The mine's dig when it is due (its weekly time has passed since the last one) or asked for (Dig now): writes the
    /// digest, then starts the run. Nothing in the digest means no dig this week. Returns the folder when it started.
    func dig(_ settings: ProjectSettings, now: Date, done: (@Sendable (String, HeartbeatRun) -> Void)?) -> String? {
        let root = mineFolder.path, folder = mineFolder
        guard !mineBusy else {
            // Dig now while it digs: the dig that runs covers it (no second, paid one afterwards)
            if pending[root]?.reason == .runNow { pending[root] = nil }
            return nil
        }
        var reason: WakeReason?
        if let p = pending[root], p.at <= now { reason = p.reason }
        else if let left = runner.retry(root) { reason = left }
        else if let slot = mineDue(settings.mine, now: now) { reason = now.timeIntervalSince(slot) > 600 ? .caughtUp(slot) : .schedule(slot) }
        guard let reason else { return nil }
        // signed out: the dig waits (Dig now too) and goes once you sign in again
        if runner.signedOut(.claude) != nil { return nil }
        pending[root] = nil
        let hb = settings.mine.heartbeat
        if let until = runner.planLimit(.claude, now: now) { _ = until; if reason != .runNow { runner.skip(root, through: now) }; return nil }
        if reason != .runNow, providerDown?(.claude) != nil { return nil }
        minePreparing = true
        let prepare = prepareMine, runner = self.runner
        let finish = { [weak self] (sessions: Int) -> Bool in
            self?.minePreparing = false
            var started = false
            if sessions > 0 {
                started = runner.start(root: root, name: MineRoom.displayName, heartbeat: hb, reason: reason, now: now,
                                       done: done.map { d in { @Sendable run in d(root, run) } })
            } else { runner.skip(root, through: now) }
            self?.mineStarted?(sessions, started)
            return started
        }
        if mineInline { return finish(prepare(folder, settings, now)) ? root : nil }
        let home = queue
        DispatchQueue.global(qos: .utility).async {
            let n = prepare(folder, settings, now)
            home.async { _ = finish(n) }
        }
        return nil
    }

    /// The dig time that is due: the latest weekly time after the last dig (or after the mine was switched on).
    func mineDue(_ m: MineSettings, now: Date) -> Date? {
        let root = mineFolder.path
        var last = runner.lastRun(root)?.started ?? runner.watchedSince(root, now: now)
        if let s = runner.skipped(root), s > last { last = s }
        guard let slot = m.slot(atOrBefore: now), slot > last else { return nil }
        return slot
    }

    /// The mine as the HUD shows it: its last dig and the next.
    public func mineState(_ m: MineSettings, pauseAll: Bool = false, now: Date = Date()) -> HeartbeatState {
        let root = mineFolder.path, runs = runner.runs(root)
        return HeartbeatState(config: m.heartbeat, last: runs.last, next: m.enabled ? m.next(after: now) : nil, pending: pending[root],
                              blocked: pauseAll ? .allPaused : nil, runsToday: Self.automaticToday(runs, now: now))
    }

    /// The scheduled beat that is due for a factory, if any: after its last run (or after we started watching it).
    func scheduledBeat(_ e: ProjectSettings.Entry, now: Date) -> WakeReason? {
        var last = runner.lastRun(e.root)?.started ?? runner.watchedSince(e.root, now: now)
        if let s = runner.skipped(e.root), s > last { last = s }
        guard let beat = e.heartbeat.due(lastRun: last, now: now) else { return nil }
        // more than ten minutes late: the app was closed or asleep at the time
        return now.timeIntervalSince(beat) > 600 ? .caughtUp(beat) : .schedule(beat)
    }

    // MARK: CI

    /// Looks for new failed CI runs on main, master or develop in each factory's repos (its folder, or the repos in
    /// code/). The first look only notes what is there; a failure after that wakes the CEO. Runs off the main queue
    /// and reports back on it.
    public func checkCI(_ settings: ProjectSettings, now: Date = Date()) {
        guard !ciChecking else { return }
        let factories = settings.projects.filter { $0.factory && $0.heartbeat.wakeOnCI && !$0.heartbeat.paused }
        guard !factories.isEmpty else { return }
        ciChecking = true
        let runner = self.runner, gh = ghRuns, home = queue
        ciQueue.async {
            var wakes: [(String, WakeReason)] = []
            for e in factories {
                for repo in Self.repos(in: e.root) {
                    guard let data = gh(repo), let runs = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] else { continue }
                    let main = runs.filter { ["main", "master", "develop"].contains($0["headBranch"] as? String ?? "") }
                    let newest = main.compactMap { $0["databaseId"] as? Int }.max() ?? 0
                    let name = repo.lastPathComponent
                    guard let seen = runner.ciSeen(e.root, repo: name) else {
                        if newest > 0 { runner.setCISeen(e.root, repo: name, id: newest) }
                        continue
                    }
                    let failed = main.filter { ($0["databaseId"] as? Int ?? 0) > seen && ($0["conclusion"] as? String) == "failure" }
                        .compactMap { $0["databaseId"] as? Int }.max()
                    if newest > seen { runner.setCISeen(e.root, repo: name, id: newest) }
                    if let failed { wakes.append((e.root, .ciFailed(repo: name, run: String(failed)))) }
                }
            }
            home.async {
                self.ciChecking = false
                for (root, reason) in wakes { self.wake(root, reason, now: now) }
            }
        }
    }

    /// The git repos of a project: the folder itself, or its code/<repo> folders.
    static func repos(in root: String) -> [URL] {
        let fm = FileManager.default, r = URL(fileURLWithPath: root)
        if fm.fileExists(atPath: r.appendingPathComponent(".git").path) { return [r] }
        let code = r.appendingPathComponent("code")
        return ((try? fm.contentsOfDirectory(at: code, includingPropertiesForKeys: nil)) ?? [])
            .filter { fm.fileExists(atPath: $0.appendingPathComponent(".git").path) }.sorted { $0.path < $1.path }
    }

    /// `gh run list` in a repo folder, with the user's own gh login; nil when gh is missing or fails (20 s at most).
    public static let systemGHRuns: @Sendable (URL) -> Data? = { repo in
        let gh = ["/opt/homebrew/bin/gh", "/usr/local/bin/gh"].first { FileManager.default.isExecutableFile(atPath: $0) }
        guard let gh else { return nil }
        let p = Process(), out = Pipe()
        p.executableURL = URL(fileURLWithPath: gh)
        p.arguments = ["run", "list", "--limit", "15", "--json", "databaseId,conclusion,headBranch,status"]
        p.currentDirectoryURL = repo
        p.standardOutput = out; p.standardError = FileHandle.nullDevice; p.standardInput = FileHandle.nullDevice
        do { try p.run() } catch { return nil }
        let deadline = Date().addingTimeInterval(20)
        while p.isRunning && Date() < deadline { Thread.sleep(forTimeInterval: 0.1) }
        if p.isRunning { p.terminate(); return nil }
        guard p.terminationStatus == 0 else { return nil }
        return out.fileHandleForReading.readDataToEndOfFile()
    }
}
