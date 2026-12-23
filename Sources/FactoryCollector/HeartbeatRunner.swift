import Foundation
import FactoryCore

/// Runs a factory's CEO headless (D47): `claude -p` (or `codex exec`) in the project folder, with the project's own
/// permission allowlist (`.claude/settings.json`) and edits accepted, so nothing outside the allowlist can happen. One
/// run per factory at a time (a lock file, also against the launch agent), at most 45 minutes, its output in a log and
/// its outcome in a small state file under ~/Library/Application Support/Meatproxy/heartbeats. Never in the repo.
public final class HeartbeatRunner: @unchecked Sendable {
    public static let timeout: TimeInterval = 45 * 60

    /// how to start a runtime: its executable and arguments for a prompt (tests swap this)
    public struct Launch: Sendable {
        public var executable: URL
        public var arguments: [String]
        public init(executable: URL, arguments: [String]) { self.executable = executable; self.arguments = arguments }
    }
    /// what to start: the runtime, the prompt, the turn cap and the project's allowlist (its .claude/settings.json)
    public struct Request: Sendable {
        public var runtime: Heartbeat.Runtime
        public var prompt: String
        public var maxTurns: Int
        public var settings: URL?
        /// the run needs the network from inside the runtime's sandbox (the DevOps agent's ops tool)
        public var network = false
        /// the model and effort for this run (D70); nil: the runtime's default
        public var model: String? = nil
        public var effort: String? = nil
        /// only these built-in tools (Claude Code's --tools), sealed off with --restricted: your own CLAUDE.md, settings,
        /// hooks and memory stay out of the run, and file tools stay in the working folder. nil: the project's allowlist
        /// decides
        public var tools: [String]? = nil
        /// at most this much at API prices for the run (--max-budget-usd)
        public var budgetUSD: Double? = nil
        /// the answer as JSON in this schema (--json-schema, with --output-format json)
        public var jsonSchema: String? = nil
        /// false: the run keeps no session (--no-session-persistence), so it never shows on a floor or in a digest
        public var persist = true
        /// allowed on this run only, on top of the project's allowlist (--allowedTools): a merge after your yes
        public var allow: [String] = []
    }
    /// What a run may do after you said yes to a ship question: merge, from inside a repo or as `git -C <repo> merge`
    /// with the repo's exact path (a `*` before `merge` would let options such as `-c` through). The repos are the
    /// factory folder and the git repos up to two folders below it. A project that denies it keeps it denied.
    public static func mergeRules(root: String) -> [String] {
        let fm = FileManager.default
        func isRepo(_ p: String) -> Bool { fm.fileExists(atPath: (p as NSString).appendingPathComponent(".git")) }
        func dirs(_ p: String) -> [String] {
            ((try? fm.contentsOfDirectory(atPath: p)) ?? []).filter { !$0.hasPrefix(".") }.sorted()
                .map { (p as NSString).appendingPathComponent($0) }
                .filter { var d: ObjCBool = false; return fm.fileExists(atPath: $0, isDirectory: &d) && d.boolValue }
        }
        let below = dirs(root).flatMap { [$0] + dirs($0) }
        let repos = ([root] + below).filter(isRepo).filter { !$0.contains(" ") && !$0.contains(",") && !$0.contains(")") }
        return ["Bash(git merge:*)"] + repos.map { "Bash(git -C \($0) merge:*)" }
    }
    public typealias Resolve = @Sendable (Request) -> Launch?

    let folder: URL
    let resolve: Resolve
    /// the folder a run works in: the project's own (the demo swaps it for a folder that exists)
    let directory: @Sendable (String) -> URL
    private let lock = NSLock()
    private var running: [String: Process] = [:]
    /// why a run was stopped from outside (you took over), so its end says so
    private var stopReason: [String: String] = [:]

    public init(folder: URL = AppSupport.folder.appendingPathComponent("heartbeats"), resolve: @escaping Resolve = HeartbeatRunner.systemLaunch,
                directory: @escaping @Sendable (String) -> URL = { URL(fileURLWithPath: $0) }) {
        self.folder = folder
        self.resolve = resolve
        self.directory = directory
    }

    // MARK: the runtimes

    /// The real CLIs: `claude -p … --permission-mode acceptEdits` or `codex exec -s workspace-write …`, found where Homebrew
    /// or the installers put them (an app started from the Finder has no shell PATH).
    /// The project's allowlist is passed with --settings: Claude Code ignores a folder's own settings until you trust
    /// that folder interactively, but always honours settings given on the command line.
    /// Where a CLI is (an app started from the Finder has no shell PATH): Homebrew, /usr/local, ~/.local, Claude's own.
    public static func cli(_ name: String) -> String? {
        let home = NSHomeDirectory()
        let candidates = ["/opt/homebrew/bin/\(name)", "/usr/local/bin/\(name)", "\(home)/.local/bin/\(name)", "\(home)/.claude/local/\(name)"]
        return candidates.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    public static let systemLaunch: Resolve = { r in
        guard let path = cli(r.runtime == .claude ? "claude" : "codex") else { return nil }
        return Launch(executable: URL(fileURLWithPath: path), arguments: arguments(r))
    }

    /// The command line for a run, without the program (testable where claude or codex is not installed).
    public static func arguments(_ r: Request) -> [String] {
        let safe = { (s: String?) -> String? in s.flatMap { $0.allSatisfy { $0.isLetter || $0.isNumber || "-._".contains($0) } && !$0.isEmpty ? $0 : nil } }
        let model = safe(r.model), effort = safe(r.effort)
        let mode = r.tools.map { ["--restricted", "--tools", $0.joined(separator: ","), "--permission-mode", "dontAsk", "--strict-mcp-config"] } ?? ["--permission-mode", "acceptEdits"]
        let output = r.jsonSchema.map { ["--output-format", "json", "--json-schema", $0] } ?? ["--output-format", "text"]
        let budget = r.budgetUSD.map { ["--max-budget-usd", String(format: "%.2f", $0)] } ?? []
        return r.runtime == .claude
            ? ["-p", r.prompt] + mode + output + ["--max-turns", String(r.maxTurns)] + budget + (r.persist ? [] : ["--no-session-persistence"])
                + (r.settings.map { ["--settings", $0.path] } ?? [])
                + (r.allow.isEmpty ? [] : ["--allowedTools", r.allow.joined(separator: ",")])
                + (model.map { ["--model", $0] } ?? []) + (effort.map { ["--effort", $0] } ?? [])
            // a factory's folder or the Server room's workspace need not be a git repo of its own
            : ["exec", "-s", "workspace-write", "--skip-git-repo-check"] + (r.network ? ["-c", "sandbox_workspace_write.network_access=true"] : [])
                + (model.map { ["-m", $0] } ?? []) + (effort.map { ["-c", "model_reasoning_effort=\"\($0)\""] } ?? []) + [r.prompt]
    }

    /// What the CEO is told on a run that may merge: which yeses, and how. Empty when no yes waits to be merged.
    static func mergePrompt(_ factory: Factory) -> String {
        let yes = factory.approvedShips
        guard !yes.isEmpty else { return "" }
        let what = yes.map { "\($0.id) (\($0.workstreams.joined(separator: ", ")))" }.joined(separator: ", ")
        return " The user said yes to \(what): this run may merge. Merge each branch into the main branch yourself now"
            + " (git merge --no-ff, from inside the repo or as git -C <the repo's full path> merge), run the tests on main, and move the"
            + " workstream on as your playbook says. A merge that conflicts or fails its tests: abort it and say so in a new decision."
    }

    /// What the CEO is told about ideas of its own, on a run nothing urgent started and as far as the mandate leaves room;
    /// empty otherwise. A playbook tends to keep ideas for when the queue is empty, which it never is.
    static func ideaPrompt(_ factory: Factory, reason: WakeReason) -> String {
        guard reason.leavesRoomForIdeas, factory.ideaRoom > 0, let mandate = factory.mandate else { return "" }
        let put = mandate.mode(.propose) == .ask
            ? "with an open plan decision for it in factory/decisions/, so the user says yes or no"
            : "and name it in the briefing (the mandate says notify: no question first)"
        return """

        The user likes ideas of your own. After the work above, ask yourself whether an obvious one stands out from what \
        you know of the product and saw on this run: something new it could do for the people who use it. A bug fix, an \
        update, CI or a clean-up is not an idea. If one stands out, put it forward now, one a run; if not, leave it and do \
        not go digging. Proposing is not building, so work that waits, pushes or releases on hold, or a playbook that \
        proposes only when there is room are no reason to hold it back, and an orchestrator may think it up itself. The \
        charter's boundary and its limit on open questions do hold. Never repeat an idea that was made before, whatever \
        the answer.
        Write it as a workstream in phase plan with type: feature and source: ceo, \(put). Say what the user will see, \
        why it is worth having and how big it is, in plain words.
        """
    }

    /// The CEO's prompt: the same playbook the factory's files describe, and why it woke.
    public static func prompt(root: String, name: String, reason: WakeReason) -> String {
        if EngineRoom.isFolder(root) { return opsPrompt(root: root, reason: reason) }
        if MineRoom.isFolder(root) { return MineRoom.request(root: root, heartbeat: MineSettings().heartbeat, reason: reason).prompt }
        // what an earlier run wrote that Meatproxy cannot read: the CEO repairs its own files
        let factory = FactoryFinder.read(root: root)
        let repair = factory.problems.isEmpty ? "" : "\nMeatproxy cannot read these files of yours, so the user does not see them; repair them first: "
            + factory.problems.map { "\($0): \(factory.problemWhy[$0] ?? "not in the format above")" }.joined(separator: "; ") + "."
        return """
        You are the CEO of the \(name) Dark Software Factory. Meatproxy's heartbeat started this run; nobody is watching it.
        This factory follows the Meatproxy factory contract (meatproxy-factory, the version in factory/contract.yml; \
        version 1 when that file is missing). Only what that contract says is agreed with Meatproxy. If factory/mandate.yml \
        exists, it is the user's mandate: what you may do on your own (ask, notify, off per item), your role (orchestrator: \
        delegate all work; hands-on: small things yourself) and their preferences. Follow it; it wins over autonomy.yml and \
        the playbook. Its team block names the helpers you may call in as sub-agents (subagent_type is the profile name, \
        defined in .claude/agents/) and at most how many of each may work at once: call in no others, and never more.
        Work from \(root). First read, in this order, and follow them exactly: factory/CHARTER.md, factory/README.md, \
        factory/CEO.md, then AGENTS.md in that folder and the AGENTS.md of the repos the playbook names.
        The user answers your yes/no questions in Meatproxy, which writes their answer into the decision file (status, \
        answered, and their note under ## Answer); read the answers there. Only the permissions in this project's \
        allowlist are available: when something you need is denied, say so in the briefing instead of working round it.
        Never ask the user for anything in the briefing's prose alone (contract v5): everything you need from them is an \
        open decision in factory/decisions/, so Meatproxy shows it under Needs you with a button. A choice is a yes/no \
        question as before. Something only they can do (sign in, allow a permission, change a setting, a manual step) is a \
        to-do: kind: todo, an imperative title, ## Why and ## How (the exact steps). Meatproxy shows Done and Not now: Done \
        (status yes) means check it on your next run and file a new to-do if it is still missing; Not now (status no) means \
        leave it until something changes. A decision with from: you was started by the user in Meatproxy and is already \
        answered yes (a release of finished work in ship): it is their own instruction and holds even where the mandate \
        keeps that item off; act on it first. In the briefing, ## Needs you lists only the open decisions, by id. \
        Work outside this project on shared infrastructure (CI runners, servers, the devops repository) is for the Server \
        room's DevOps agent (contract v6): file it as a to-do with for: devops, with ## Why and ## How written for that agent; \
        Meatproxy sends it there on its own when the DevOps agent is on, so it never waits for the user. When the agent is done, \
        Meatproxy copies its report into that to-do under ## From DevOps and wakes you: read it there. A command this \
        project's .claude/settings.json does not allow is no to-do for the user either: file a to-do for: devops that adds \
        the narrowest allow entry for it (an environment variable in front of a command needs its own entry), and go on with \
        other work. An approved new text for factory/CHARTER.md is such a to-do too, with the exact old and new lines. \
        Ask the user to do something by hand only when no agent can (sign in, a password, a device, money). Never name a specific \
        agent or tool for it; an open to-do of yours that still does, withdraw it and file it again with for: devops. \
        A ship decision asks for the user's yes; after that yes the merge is yours, never the user's: ## On yes says what \
        you will do, not commands for them to run. Meatproxy allows git merge on the runs after their yes, until the work \
        leaves ship.\(mergePrompt(factory))
        Work that is approved and not started (phase plan) is a queue: start it in the order the user approved it, and \
        their own ideas before ideas of yours, unless they gave another order. Name the whole queue, in order, in a plan \
        question and in the briefing's Next line; never leave a piece out. A piece that waits for something says in its \
        latest log line what it waits for now: when that has changed (a budget, a permission, a report that came in), add \
        a line on this run. Two open workstreams about the same thing: keep one, set the other to dropped and say why.
        Give every decision a you: line in its front matter (contract v8): one plain sentence that says exactly what the user \
        does ("Approve: …", "Run this one command: …", "Sign in to … and press Done"); Meatproxy shows it first. When \
        factory/contract.yml declares a version below 8, raise it to 8.
        Meatproxy reads your files by these exact field names; a file without a required one it cannot show:
        \(FactoryContract.formats)\(repair)\(ideaPrompt(factory, reason: reason))
        End the run with the briefing written. If questions are open, list them in your final message, numbered, each \
        answerable with yes or no.
        \(reason.prompt)
        """
    }

    /// The DevOps agent's prompt (docs/contracts/engine-room.md).
    public static func opsPrompt(root: String, reason: WakeReason) -> String {
        let tool = opsToolPath
        return """
        You are the DevOps agent of the Server room on this Mac. Meatproxy's heartbeat started this run; nobody is watching it.
        Work from \(root). This workspace follows the Meatproxy server room contract (meatproxy-engine-room, contract.yml); \
        only what that contract says is agreed with Meatproxy.
        Read README.md first: it has the exact file formats (a question is decisions/D-NNNN-<slug>.md with id, title and \
        status: open in its front matter). Then servers.json (your servers, what each allows, the last checks) and every \
        alert in alerts/ with status open.
        Reach servers only with the ops tool: run `\(tool) --ops list` first, then `\(tool) --ops <server> <action> [name]`. \
        Never use ssh, scp or sudo yourself. Diagnose with read actions. Where a server allows safe fixes, do the smallest \
        one that fixes the problem and check the result. A fix the tool refuses, or anything beyond its actions, becomes a \
        yes/no question in decisions/ (the factory decision format): what is wrong, the evidence, and the exact action on yes; \
        put that action in action: (<server> <action> [args]) and the user's yes lets it run once, within a day (contract v4). \
        A new release's image is pin-image <stack> <image@sha256:…> (with a rollback copy; pin-rollback undoes it). \
        On every run, look at your open to-dos again: one the ops tool can now do (see --ops list) is no longer the user's \
        work: withdraw it (status: withdrawn, say why under ## Why) and file a fix decision with action: instead.
        The same for a change to a factory's own files on this Mac (\(FileEdits.files.joined(separator: ", "))): \
        you cannot write them and the user never edits them by hand. File a yes/no question (kind: access, never a to-do) with \
        the exact change under ## Edits (contract v5, README.md has the format); on yes Meatproxy writes it. Withdraw an open \
        to-do of yours that asks the user for such an edit, and file this instead. After the yes, check the file and add the \
        result under ## Agent of the request it came from, so that factory hears it.
        Mark each alert you looked at status: handled, with what you found and did under ## Agent. An alert with kind: request \
        is work a factory needs on shared infrastructure, sent by the user: do what the ops tool and the servers allow, and \
        put the rest to the user as a question or a to-do with exact steps. Meatproxy hands requests to you on its own; the user \
        has not read them. Every decision you file has a you: line: one plain sentence with exactly what the user does \
        ("Approve: let DevOps …", "Run this one command: …", "Give DevOps access to …").
        Never ask the user in the journal's prose alone: what you need from them is an open decision, a yes/no question or, \
        for something only they can do, a to-do (kind: todo, with ## How); README.md has the format. A to-do is for the \
        user: never name an agent or tool to do it (who does code work is theirs to choose), and an open one of yours that \
        still does, rewrite it.
        End the run with journal/YYYY-MM-DD.md (a second run that day -2): ## Briefing (at most 5 items), ## Needs you \
        (only your open decisions, by id), ## Done.
        \(reason.prompt)
        """
    }

    /// The ops tool: this very app, in its CLI mode (the agent's allowlist names it).
    public static var opsToolPath: String { Bundle.main.executablePath ?? CommandLine.arguments[0] }

    // MARK: state

    static func key(_ root: String) -> String {
        let base = (root as NSString).lastPathComponent.lowercased().replacingOccurrences(of: #"[^a-z0-9]+"#, with: "-", options: .regularExpression)
        var h: UInt32 = 2166136261
        for b in root.utf8 { h = (h ^ UInt32(b)) &* 16777619 }
        return "\(base)-\(String(h, radix: 16))"
    }
    func stateURL(_ root: String) -> URL { folder.appendingPathComponent(Self.key(root) + ".json") }
    func lockURL(_ root: String) -> URL { folder.appendingPathComponent(Self.key(root) + ".lock") }
    public func logURL(_ root: String, started: Date) -> URL {
        let f = ISO8601DateFormatter(); f.formatOptions = [.withFullDate, .withTime, .withColonSeparatorInTime]
        return folder.appendingPathComponent("logs/\(Self.key(root))/\(f.string(from: started).replacingOccurrences(of: ":", with: "")).log")
    }

    private struct State: Codable {
        var runs: [HeartbeatRun] = []; var ciSeen: [String: Int] = [:]; var since: Date?; var hold: String?; var skipped: Date?
        /// what woke a run that failed signed out: the first run after you sign in again goes for it
        var retry: WakeReason?
        init() {}
        // tolerant: a field added later, or left out, has its default
        init(from d: Decoder) throws {
            let c = try d.container(keyedBy: CodingKeys.self)
            runs = try c.decodeIfPresent([HeartbeatRun].self, forKey: .runs) ?? []
            ciSeen = try c.decodeIfPresent([String: Int].self, forKey: .ciSeen) ?? [:]
            since = try c.decodeIfPresent(Date.self, forKey: .since)
            hold = try c.decodeIfPresent(String.self, forKey: .hold)
            skipped = try c.decodeIfPresent(Date.self, forKey: .skipped)
            retry = try c.decodeIfPresent(WakeReason.self, forKey: .retry)
        }
    }

    private func readState(_ root: String) -> State {
        guard let d = try? Data(contentsOf: stateURL(root)) else { return State() }
        let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
        return (try? dec.decode(State.self, from: d)) ?? State()
    }
    private func writeState(_ root: String, _ s: State) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let enc = JSONEncoder(); enc.dateEncodingStrategy = .iso8601; enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        try? enc.encode(s).write(to: stateURL(root), options: .atomic)
    }

    /// The latest run (still running, or how it ended).
    public func lastRun(_ root: String) -> HeartbeatRun? { runs(root).last }
    /// The last runs, newest last (at most 20 are kept). A run still marked running whose process is gone (the app was
    /// closed during it) is closed off here, so it never stays "running" forever.
    public func runs(_ root: String) -> [HeartbeatRun] {
        var s = readState(root)
        guard s.runs.last?.outcome == .running, !isRunning(root), !lockHeld(root) else { return s.runs }
        lock.lock(); defer { lock.unlock() }
        s = readState(root)
        guard var last = s.runs.last, last.outcome == .running, running[root] == nil, !lockHeld(root) else { return s.runs }
        // when it really ended is unknown: its start is the honest bound (and starts no needless cooldown)
        last.outcome = .failed; last.ended = last.ended ?? last.started; last.detail = "Meatproxy was closed during the run; see the log"
        s.runs[s.runs.count - 1] = last
        writeState(root, s)
        releaseLock(root)
        return s.runs
    }

    /// The lock is held by a live process (a CEO run, here or started by the launch agent).
    func lockHeld(_ root: String) -> Bool {
        guard let text = try? String(contentsOf: lockURL(root), encoding: .utf8),
              let pid = Int32(text.trimmingCharacters(in: .whitespacesAndNewlines)) else { return false }
        return kill(pid, 0) == 0
    }

    /// The newest CI run id already seen for a repo (so an old failure never wakes the CEO twice).
    public func ciSeen(_ root: String, repo: String) -> Int? { readState(root).ciSeen[repo] }
    public func setCISeen(_ root: String, repo: String, id: Int) {
        lock.lock(); defer { lock.unlock() }
        var s = readState(root); s.ciSeen[repo] = id; writeState(root, s)
    }

    /// Since when this factory has a heartbeat: beats before that are never caught up. Kept on disk, so the launch
    /// agent (a new process every five minutes) and the app agree.
    public func watchedSince(_ root: String, now: Date = Date()) -> Date {
        lock.lock(); defer { lock.unlock() }
        var s = readState(root)
        if let since = s.since { return since }
        s.since = now; writeState(root, s)
        return now
    }

    /// A hold on this factory that waits for you (the CI breaker), or nil.
    public func hold(_ root: String) -> String? { readState(root).hold }
    public func setHold(_ root: String, _ why: String?) {
        lock.lock(); defer { lock.unlock() }
        var s = readState(root); s.hold = why; writeState(root, s)
    }

    /// Scheduled beats up to here were skipped by a guard (the day's cap, a hold, a plan limit): never caught up later.
    public func skipped(_ root: String) -> Date? { readState(root).skipped }
    public func skip(_ root: String, through: Date) {
        lock.lock(); defer { lock.unlock() }
        var s = readState(root); s.skipped = through; writeState(root, s)
    }

    /// What woke a run that failed because its CLI was signed out; the next run takes it over.
    public func retry(_ root: String) -> WakeReason? { readState(root).retry }

    // MARK: signed out

    /// A runtime whose CLI is signed out: since when, and whether `auth status` has said so too (until then a run's
    /// words alone could be a passing hiccup).
    public struct SignedOut: Codable, Equatable, Sendable { public var since: Date; public var confirmed = false }
    var signedOutURL: URL { folder.appendingPathComponent("signed-out.json") }
    private func readSignedOut() -> [String: SignedOut] {
        let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
        return (try? Data(contentsOf: signedOutURL)).flatMap { try? dec.decode([String: SignedOut].self, from: $0) } ?? [:]
    }
    private func writeSignedOut(_ m: [String: SignedOut]) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if m.isEmpty { try? FileManager.default.removeItem(at: signedOutURL); return }
        let enc = JSONEncoder(); enc.dateEncodingStrategy = .iso8601
        try? enc.encode(m).write(to: signedOutURL, options: .atomic)
    }
    /// Since when a runtime's CLI is signed out (nil: it is not, as far as Meatproxy knows). Kept on disk, so the launch
    /// agent and the app agree.
    public func signedOut(_ r: Heartbeat.Runtime) -> SignedOut? { readSignedOut()[r.rawValue] }
    /// every runtime that waits for you to sign in, for Needs you
    public func signIns() -> [SignIn] {
        readSignedOut().compactMap { k, v in Heartbeat.Runtime(rawValue: k).map { SignIn(runtime: $0, since: v.since) } }
            .sorted { $0.since < $1.since }
    }
    public func setSignedOut(_ r: Heartbeat.Runtime, _ mark: SignedOut?) {
        var m = readSignedOut(); m[r.rawValue] = mark; writeSignedOut(m)
    }

    /// The end of a failed run's output says its CLI is not signed in (an expired or missing login).
    static func signedOut(in log: String) -> Bool {
        let end = String(log.suffix(600)).lowercased()
        return ["failed to authenticate", "oauth session expired", "oauth token has expired", "please run /login", "not logged in",
                "invalid api key", "please log in", "please sign in again", "log in again", "login required"].contains { end.contains($0) }
    }

    /// A Claude Code from before --restricted refuses the whole command line.
    static func tooOld(in log: String) -> Bool { log.suffix(600).contains("unknown option '--restricted'") }

    // MARK: plan limits

    var limitsURL: URL { folder.appendingPathComponent("plan-limits.json") }
    /// Until when a runtime's plan limit holds every factory on it (nil: free).
    public func planLimit(_ runtime: Heartbeat.Runtime, now: Date = Date()) -> Date? {
        guard let d = try? Data(contentsOf: limitsURL), let m = try? JSONDecoder().decode([String: Date].self, from: d),
              let until = m[runtime.rawValue], until > now else { return nil }
        return until
    }
    func setPlanLimit(_ runtime: Heartbeat.Runtime, until: Date) {
        var m = (try? JSONDecoder().decode([String: Date].self, from: Data(contentsOf: limitsURL))) ?? [:]
        m[runtime.rawValue] = until
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? JSONEncoder().encode(m).write(to: limitsURL, options: .atomic)
    }

    /// A run's output says the plan's limit was hit: until when (the reset it names, or an hour from now). Nil otherwise.
    static func planLimit(in log: String, now: Date) -> Date? {
        let lower = log.lowercased()
        let hit = ["usage limit", "rate limit", "limit reached", "hit your limit", "limit will reset", "quota exceeded"].contains { lower.contains($0) }
        guard hit else { return nil }
        // "Claude AI usage limit reached|1763215200": the reset as epoch seconds
        if let r = log.range(of: #"\|(\d{10})\b"#, options: .regularExpression),
           let t = TimeInterval(log[r].dropFirst()), t > now.timeIntervalSince1970 { return Date(timeIntervalSince1970: t) }
        return now.addingTimeInterval(3600)
    }

    // MARK: the lock

    /// Takes the factory's lock: a file holding our process id. A lock left by a process that is gone is taken over.
    func takeLock(_ root: String) -> Bool {
        let url = lockURL(root)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if let text = try? String(contentsOf: url, encoding: .utf8), let pid = Int32(text.trimmingCharacters(in: .whitespacesAndNewlines)),
           pid != getpid(), kill(pid, 0) == 0 {
            return false
        }
        return (try? "\(getpid())".write(to: url, atomically: true, encoding: .utf8)) != nil
    }
    func releaseLock(_ root: String) { try? FileManager.default.removeItem(at: lockURL(root)) }

    /// Stops a factory's run from outside (you take over in the terminal); its end records why.
    public func stop(_ root: String, because why: String) {
        lock.lock(); let p = running[root]; if p != nil { stopReason[root] = why }; lock.unlock()
        if p?.isRunning == true { p?.terminate() }
    }

    /// Stops every run this process started ("Pause all").
    public func stopAll() {
        lock.lock(); let ps = Array(running.values); lock.unlock()
        for p in ps where p.isRunning { p.terminate() }
    }

    public func isRunning(_ root: String) -> Bool {
        lock.lock(); defer { lock.unlock() }
        return running[root] != nil
    }

    // MARK: running

    /// Starts a run unless one is already running for this factory (here or in the launch agent). Returns false when it
    /// did not start. `done` is called on the main queue when the run ends.
    @discardableResult
    public func start(root: String, name: String, heartbeat: Heartbeat, reason: WakeReason, now: Date = Date(),
                      done: (@Sendable (HeartbeatRun) -> Void)? = nil) -> Bool {
        // whole seconds: the state file keeps dates in ISO 8601 without fractions, and a run is found back by its start
        let now = Date(timeIntervalSince1970: now.timeIntervalSince1970.rounded(.down))
        lock.lock()
        guard running[root] == nil, takeLock(root) else { lock.unlock(); return false }
        var run = HeartbeatRun(started: now, reason: reason, outcome: .running)
        var state = readState(root)
        // this run goes for what a signed-out run left (the heartbeat passed it in, merged with its own wake)
        state.retry = nil
        let settings = URL(fileURLWithPath: root).appendingPathComponent(".claude/settings.json")
        let allowlist = FileManager.default.fileExists(atPath: settings.path) ? settings : nil
        if heartbeat.runtime == .claude, allowlist == nil {
            run.warning = "No allowlist: without .claude/settings.json in the project the CEO can only read and edit files"
        }
        let pick = heartbeat.models.choice(for: reason)
        let used = [pick.model, pick.effort].compactMap { $0 }.joined(separator: " · ")
        run.model = used.isEmpty ? nil : used
        // a dig in the mine reads only its own folder and answers in JSON (see MineRoom)
        let mine = MineRoom.isFolder(root), desk = ReviewDesk.isFolder(root), sealed = mine || desk
        if sealed { run.warning = nil }
        var request = mine ? MineRoom.request(root: root, heartbeat: heartbeat, reason: reason)
            // so does a review at the Department of Reviews (see ReviewDesk)
            : desk ? ReviewDesk.request(root: root, heartbeat: heartbeat, reason: reason)
            : Request(runtime: heartbeat.runtime, prompt: Self.prompt(root: root, name: name, reason: reason),
                      maxTurns: heartbeat.maxTurns, settings: allowlist, network: EngineRoom.isFolder(root),
                      model: pick.model, effort: pick.effort)
        if !sealed, !EngineRoom.isFolder(root), !FactoryFinder.read(root: root).approvedShips.isEmpty { request.allow = Self.mergeRules(root: root) }
        guard let launch = resolve(request) else {
            run.ended = now; run.outcome = .failed; run.detail = "\(heartbeat.runtime.label) is not installed"
            state.runs = Array((state.runs + [run]).suffix(20)); writeState(root, state)
            releaseLock(root); lock.unlock()
            if let done { DispatchQueue.main.async { done(run) } }
            return false
        }
        let log = logURL(root, started: now)
        try? FileManager.default.createDirectory(at: log.deletingLastPathComponent(), withIntermediateDirectories: true)
        FileManager.default.createFile(atPath: log.path, contents: nil)
        let p = Process()
        p.executableURL = launch.executable
        p.arguments = launch.arguments
        // a reviewer works in its job's folder, not in the department's: the file tools reach all of the working folder
        p.currentDirectoryURL = directory(desk ? ReviewDesk.jobFolder(URL(fileURLWithPath: root)).path : root)
        var env = UserEnvironment.withSSHAgent()
        // a CEO is its own session: nothing of a Claude Code session the app may have been started from leaks in
        for k in env.keys where k.hasPrefix("CLAUDE") || k == "ANTHROPIC_BASE_URL" { env[k] = nil }
        env["PATH"] = ["/opt/homebrew/bin", "/usr/local/bin", "/usr/bin", "/bin", "/usr/sbin", "/sbin", NSHomeDirectory() + "/.local/bin", env["PATH"] ?? ""].joined(separator: ":")
        p.environment = env
        if let fh = try? FileHandle(forWritingTo: log) { p.standardOutput = fh; p.standardError = fh }
        let output = desk ? ReviewDesk.outputURL(root) : MineRoom.outputURL(root)
        if sealed {
            FileManager.default.createFile(atPath: output.path, contents: nil)
            if let out = try? FileHandle(forWritingTo: output) { p.standardOutput = out }
        }
        p.standardInput = FileHandle.nullDevice
        state.runs = Array((state.runs + [run]).suffix(20)); writeState(root, state)
        running[root] = p
        lock.unlock()

        let timer = DispatchWorkItem { [weak p] in if p?.isRunning == true { p?.terminate() } }
        p.terminationHandler = { [weak self] proc in
            timer.cancel()
            guard let self else { return }
            self.lock.lock()
            var s = self.readState(root)
            let timedOut = proc.terminationReason == .uncaughtSignal && Date().timeIntervalSince(now) >= Self.timeout - 1
            run.ended = Date()
            run.outcome = timedOut ? .timedOut : proc.terminationStatus == 0 ? .ok : .failed
            run.detail = timedOut ? "stopped after \(Int(Self.timeout / 60)) minutes" : "exit \(proc.terminationStatus)"
            if let why = self.stopReason.removeValue(forKey: root) { run.outcome = .takenOver; run.detail = why }
            if let fh = try? FileHandle(forReadingFrom: log) {
                let size = (try? fh.seekToEnd()) ?? 0
                try? fh.seek(toOffset: size > 8192 ? size - 8192 : 0)
                var tail = String(decoding: fh.readDataToEndOfFile(), as: UTF8.self)
                // a dig or a review says why it failed in its answer, not in the log
                if sealed, run.outcome != .ok, let d = try? Data(contentsOf: output) { tail += String(decoding: d.suffix(2000), as: UTF8.self) }
                try? fh.close()
                // the plan's limit: every factory on this runtime waits for its reset, no retries (D48)
                if run.outcome != .ok, let until = Self.planLimit(in: tail, now: Date()) {
                    self.setPlanLimit(heartbeat.runtime, until: until)
                    run.detail = "\(heartbeat.runtime.label) plan limit reached"
                } else if run.outcome == .failed,
                          Self.signedOut(in: tail) || (sealed && Self.signedOut(in: String(decoding: (try? Data(contentsOf: output)) ?? Data(), as: UTF8.self))) {
                    // signed out: every run on this runtime waits for you, and what woke this one is kept for the next
                    if self.signedOut(heartbeat.runtime) == nil { self.setSignedOut(heartbeat.runtime, SignedOut(since: Date())) }
                    run.signedOut = true
                    run.detail = "\(heartbeat.runtime.label) is signed out"
                    s.retry = s.retry.map { WakeReason.merged($0, reason) } ?? reason
                } else if run.outcome == .failed, sealed, Self.tooOld(in: tail) {
                    // never without the seal: an older Claude Code that does not know it reads nothing at all
                    run.detail = "this Claude Code is too old: run claude update"
                }
            }
            // a dig's answer becomes proposals (checked by Meatproxy) and a line in the mine's ledger
            if mine, run.outcome == .ok, let data = try? Data(contentsOf: output) {
                let h = MineRoom.harvest(at: URL(fileURLWithPath: root), output: data)
                run.detail = h.text + (h.costUSD.map { " · " + ProjectCost.format($0) } ?? "")
                // the log (otherwise empty: the answer goes to its own file) says what the dig came to
                if let fh = try? FileHandle(forWritingTo: log) {
                    _ = try? fh.seekToEnd(); try? fh.write(contentsOf: Data(h.report.utf8)); try? fh.close()
                }
            }
            // a reviewer's answer is checked against the change here; ReviewCenter posts it
            if desk, run.outcome == .ok, let data = try? Data(contentsOf: output) {
                let r = ReviewDesk.harvest(at: URL(fileURLWithPath: root), output: data)
                run.detail = (r.map { ReviewDesk.tally($0.review.findings) } ?? "no usable answer") + (r?.review.costUSD.map { " · " + ProjectCost.format($0) } ?? "")
                if let fh = try? FileHandle(forWritingTo: log), let r {
                    let f = r.review.findings.map { "- \(ReviewDesk.label($0)): \($0.title) (\($0.file):\($0.line))" } + r.dropped.map { "Left out: \($0)" }
                    _ = try? fh.seekToEnd()
                    try? fh.write(contentsOf: Data(([reason.label + ": " + (run.detail ?? ""), r.review.summary] + f).joined(separator: "\n").utf8 + [10])); try? fh.close()
                }
            }
            if let k = s.runs.lastIndex(where: { $0.started == now }) { s.runs[k] = run } else { s.runs.append(run) }
            self.writeState(root, s)
            self.running[root] = nil
            self.releaseLock(root)
            self.lock.unlock()
            if let done { DispatchQueue.main.async { done(run) } }
        }
        do {
            try p.run()
        } catch {
            lock.lock()
            running[root] = nil
            run.ended = Date(); run.outcome = .failed; run.detail = "could not start: \(error.localizedDescription)"
            var s = readState(root)
            if let k = s.runs.lastIndex(where: { $0.started == now }) { s.runs[k] = run }
            writeState(root, s); releaseLock(root); lock.unlock()
            if let done { DispatchQueue.main.async { done(run) } }
            return false
        }
        // the lock now names the CEO process itself: if the app closes, the run still holds it until it really ends
        try? "\(p.processIdentifier)".write(to: lockURL(root), atomically: true, encoding: .utf8)
        DispatchQueue.global().asyncAfter(deadline: .now() + Self.timeout, execute: timer)
        return true
    }

    /// Waits for a factory's run to end (the launch agent's headless mode).
    public func wait(_ root: String) {
        lock.lock(); let p = running[root]; lock.unlock()
        p?.waitUntilExit()
        // the termination handler runs on another queue: give it a moment to write the state
        for _ in 0..<50 where isRunning(root) { Thread.sleep(forTimeInterval: 0.05) }
    }
}
