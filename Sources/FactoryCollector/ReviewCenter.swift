import Foundation
import FactoryCore

/// Watches the repos you chose and hands their pull requests to the reviewer, one at a time. Works only while the app
/// is open. Not thread-safe: use it from its queue (the main one); gh, git and the disk work go elsewhere.
public final class ReviewCenter {
    /// how often GitHub is asked for the repos' open pull requests
    public static let interval: TimeInterval = 300
    public let runner: HeartbeatRunner
    public let folder: URL
    public private(set) var ledger: ReviewLedger
    /// gh and git (tests swap it)
    public var tool: ReviewDesk.Tool = ReviewDesk.systemTool
    public var queue: DispatchQueue = .main
    /// the name of Claude's provider when its status page says it is down, else nil
    public var providerDown: (() -> String?)?
    /// your rules, read again for each review; nil: none (tests)
    public let rules: ReviewRuleStore?
    /// why your rules file cannot be read, if so: no review starts without the rules you made
    public private(set) var rulesProblem: String?
    /// something changed: a pull request came in, a review began or ended
    public var changed: (() -> Void)?
    /// a review is on GitHub, waits for your Post, or failed
    public var finished: ((ReviewItem) -> Void)?
    /// when GitHub last answered, and the repos that gave nothing then
    public private(set) var checkedAt: Date?
    public private(set) var unreachable: [String] = []
    /// the pull requests being read or posted now
    public private(set) var busy: Set<String> = []

    private let work = DispatchQueue(label: "dev.tuinstra.meatproxy.reviews", qos: .utility)
    private var checking = false, preparing = false, checkedRepos: [String] = [], asked = Date.distantPast, paused = false
    /// the settings as they are now: what you switched off during a review counts when it ends
    private var settings = ReviewSettings()

    public init(runner: HeartbeatRunner, folder: URL = ReviewDesk.folder, rules: ReviewRuleStore? = nil) {
        self.runner = runner; self.folder = folder; self.rules = rules
        ledger = ReviewLedger.load(folder)
    }

    var root: String { folder.path }
    public var reviewing: ReviewItem? { ledger.items.first { $0.state == .reviewing } }

    private func save() { try? ledger.save(folder) }
    private func update(_ id: String, _ change: (inout ReviewItem) -> Void) {
        guard var it = ledger[id] else { return }
        change(&it); ledger[id] = it; save()
    }

    // MARK: watching

    /// Every few seconds: looks at GitHub when that is due (or the repos changed) and starts the next review.
    public func tick(_ s: ReviewSettings, pauseAll: Bool, now: Date = Date()) {
        settings = s
        if s.repos != checkedRepos {
            checkedRepos = s.repos; asked = .distantPast
            ledger.keep(only: s.repos); save(); changed?()
        }
        // the app was closed during a review: it waits again (a run of the old app may still hold the desk: then later)
        if reviewing != nil, !preparing, busy.isEmpty, !runner.isRunning(root), !runner.lockHeld(root) { ledger.freeStuck(now: now); save(); changed?() }
        guard s.active, !pauseAll else { return }
        if now.timeIntervalSince(asked) >= Self.interval { check(s, now: now) }
        startNext(s, now: now)
    }

    /// Asks GitHub now.
    public func check(_ s: ReviewSettings, now: Date = Date()) {
        guard !checking, s.active else { return }
        checking = true; asked = now
        let tool = self.tool, repos = s.repos
        work.async { [weak self] in
            let answers = repos.map { ($0, ReviewDesk.pulls($0, tool)) }
            self?.queue.async {
                guard let self else { return }
                self.checking = false
                for (repo, pulls) in answers where self.checkedRepos.contains(repo) { if let pulls { self.ledger.take(pulls, repo: repo, now: now) } }
                self.unreachable = answers.filter { $0.1 == nil }.map(\.0)
                if self.unreachable.count < repos.count { self.checkedAt = now }
                self.save(); self.changed?()
            }
        }
    }

    // MARK: reviewing

    /// What keeps the next review waiting, in plain words, if anything.
    public func hold(_ s: ReviewSettings, pauseAll: Bool, now: Date = Date()) -> String? {
        if pauseAll { return "everything is paused" }
        if runner.signedOut(.claude) != nil { return "Claude Code is signed out" }
        if let until = runner.planLimit(.claude, now: now) { return "Claude's plan limit, until \(until.formatted(date: .omitted, time: .shortened))" }
        if let name = providerDown?() { return "\(name) is down" }
        if rulesProblem != nil { return "your review rules cannot be read" }
        if ledger.startedToday(now) >= s.perDay, ledger.open.contains(where: { $0.state == .queued && !$0.asked }) { return "today's \(s.perDay) reviews are used up" }
        return nil
    }

    private func startNext(_ s: ReviewSettings, now: Date) {
        guard !preparing, busy.isEmpty, reviewing == nil, !runner.isRunning(root), !runner.lockHeld(root),
              runner.signedOut(.claude) == nil, runner.planLimit(.claude, now: now) == nil, providerDown?() == nil,
              let item = ledger.next(now: now, perDay: s.perDay) else { return }
        let book: ReviewRuleBook
        do { book = try rules?.load() ?? ReviewRuleBook(); rulesProblem = nil } catch {
            let why = error.localizedDescription
            if rulesProblem != why { rulesProblem = why; changed?() }
            return
        }
        preparing = true; busy.insert(item.id)
        if !item.asked { ledger.started.append(now) }
        update(item.id) { $0.state = .reviewing; $0.at = now; $0.why = nil }
        changed?()
        let tool = self.tool, folder = self.folder
        work.async { [weak self] in
            var why: String?
            do { try ReviewDesk.prepare(item, rules: book, at: folder, tool: tool) } catch { why = (error as? ReviewDesk.Failure)?.why ?? "could not lay out the job: \(error.localizedDescription)" }
            self?.queue.async { [why] in
                guard let self else { return }
                self.preparing = false
                if let why { self.fail(item.id, why); return }
                let ok = self.runner.start(root: self.root, name: ReviewDesk.displayName, heartbeat: s.heartbeat, reason: .review(repo: item.repo, number: item.number)) { run in
                    // the runner reports on the main queue; the center may live on another
                    self.queue.async { self.ended(item, run) }
                }
                if !ok, self.busy.contains(item.id) { self.fail(item.id, "the reviewer did not start") }
            }
        }
    }

    private func fail(_ id: String, _ why: String) {
        busy.remove(id)
        ReviewDesk.clear(at: folder)
        update(id) { $0.state = .failed; $0.why = why; $0.at = Date(); $0.asked = false }
        if let it = ledger[id] { finished?(it) }
        changed?()
    }

    private func ended(_ item: ReviewItem, _ run: HeartbeatRun) {
        guard busy.contains(item.id) else { return }
        let review = run.outcome == .ok ? ReviewDesk.review(at: folder) : nil
        ReviewDesk.clear(at: folder)
        // signed out or at the plan's limit: nothing was read, it waits for its turn again
        let again = paused; paused = false
        if again || run.signedOut == true || runner.planLimit(.claude) != nil, review == nil {
            busy.remove(item.id)
            update(item.id) { $0.state = .queued; $0.asked = item.asked; $0.at = item.at }
            changed?(); return
        }
        guard let review, review.job.head == item.head, review.job.number == item.number, review.job.repo == item.repo else {
            fail(item.id, run.outcome == .ok ? "the reviewer gave no usable answer" : run.detail ?? run.outcome.rawValue); return
        }
        update(item.id) {
            $0.rounds += 1; $0.reviewedHead = item.head; $0.summary = review.summary; $0.findings = review.findings
            $0.costUSD = ($0.costUSD ?? 0) + (review.costUSD ?? 0); $0.state = .ready; $0.at = Date(); $0.asked = false; $0.reviewURL = nil
        }
        if settings.post, settings.active { post(item.id) } else {
            busy.remove(item.id)
            if let it = ledger[item.id] { finished?(it) }
            changed?()
        }
    }

    /// Puts a finished review on its pull request (Post, or by itself).
    public func post(_ id: String) {
        guard let item = ledger[id], item.state == .ready else { busy.remove(id); changed?(); return }
        busy.insert(id); changed?()
        let tool = self.tool, folder = self.folder
        work.async { [weak self] in
            let r = ReviewDesk.post(item, at: folder, tool: tool)
            self?.queue.async {
                guard let self else { return }
                self.busy.remove(id)
                self.update(id) {
                    $0.at = Date()
                    switch r {
                    case .done(let url): $0.state = .posted; $0.reviewURL = url; $0.why = nil
                    // read an older commit: the newer one is reviewed instead
                    case .moved:
                        if $0.rounds >= ReviewLedger.maxRounds { $0.state = .noted; $0.why = "a new push came in; reviewed \($0.rounds) times already" }
                        else { $0.state = .queued; $0.why = "a new push came in during the review" }
                    case .closed: $0.closed = true; $0.state = .noted; $0.why = "closed before the review was done"
                    // the review is kept: Post tries again
                    case .failed(let why): $0.why = why
                    }
                }
                if let it = self.ledger[id] { self.finished?(it) }
                self.changed?()
            }
        }
    }

    /// You ask for a review of this one now.
    public func ask(_ id: String, now: Date = Date()) {
        guard !busy.contains(id) else { return }
        update(id) { $0.state = .queued; $0.asked = true; $0.why = nil; $0.at = now }
        changed?()
    }
    /// A finished review you do not want on GitHub.
    public func discard(_ id: String) {
        guard !busy.contains(id) else { return }
        update(id) { $0.state = .noted; $0.why = "you kept the review off GitHub"; $0.at = Date() }
        changed?()
    }
    /// Everything pauses: the review that runs stops, and waits for its turn again.
    public func pause() { if runner.isRunning(root) { paused = true; stop() } }
    public func stop() { runner.stop(root, because: "you stopped it") }
    /// The demo's made-up ledger.
    public func setLedger(_ l: ReviewLedger) { ledger = l }
}
