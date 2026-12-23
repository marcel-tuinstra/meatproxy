import Foundation
import FactoryCore

/// The Department of Reviews: Meatproxy watches the GitHub repos you choose and reviews their pull requests. A reviewer
/// is a Claude Code run that can only read a copy of the code in its own folder: it runs nothing, changes nothing and
/// never sees a token. It answers in JSON; Meatproxy checks that answer and posts it as a review comment from your own
/// `gh` login, signed as written by an AI. It never approves, never asks for changes and never merges.
public struct ReviewSettings: Codable, Equatable, Sendable {
    public var enabled = true
    /// the repos you chose, as owner/name; none: the department has nothing to do
    public var repos: [String] = []
    /// a finished review goes on the pull request by itself; off: it waits in the app until you press Post
    public var post = true
    public var model = "opus"
    public var effort = "medium"
    /// at most this much per review at API prices (passed to the run as its budget)
    public var budgetUSD = 3.0
    /// at most this many reviews a day that start on their own
    public var perDay = 10
    public init() {}

    public var active: Bool { enabled && !repos.isEmpty }

    enum CodingKeys: String, CodingKey { case enabled, repos, post, model, effort, budgetUSD, perDay }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self), x = ReviewSettings()
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? x.enabled
        repos = (try c.decodeIfPresent([String].self, forKey: .repos) ?? []).filter(Self.isRepo)
        post = try c.decodeIfPresent(Bool.self, forKey: .post) ?? x.post
        model = try c.decodeIfPresent(String.self, forKey: .model) ?? x.model
        effort = try c.decodeIfPresent(String.self, forKey: .effort) ?? x.effort
        budgetUSD = max(0.5, try c.decodeIfPresent(Double.self, forKey: .budgetUSD) ?? x.budgetUSD)
        perDay = min(100, max(1, try c.decodeIfPresent(Int.self, forKey: .perDay) ?? x.perDay))
    }

    /// owner/name and nothing else: it ends up in a command line and a web address
    public static func isRepo(_ s: String) -> Bool {
        s.range(of: #"^[A-Za-z0-9][A-Za-z0-9-]{0,38}/[A-Za-z0-9._-]{1,100}$"#, options: .regularExpression) != nil && !s.hasSuffix("/..") && !s.hasSuffix("/.")
    }

    /// The heartbeat the runner gets for a review: Claude Code, its model, the budget as the cost cap.
    public var heartbeat: Heartbeat {
        var h = Heartbeat(days: .everyDay, times: [], runtime: .claude, wakeOnAnswer: false, wakeOnCI: false)
        h.wakeOnSentry = false; h.wakeOnTracker = false
        h.runsPerDay = perDay; h.cooldownMinutes = 0; h.maxTurns = 60; h.maxCostPerDay = budgetUSD
        let pick = ModelPolicy.Choice(model: model, effort: effort)
        h.models = ModelPolicy(routine: pick, input: pick, incident: pick)
        return h
    }
}

/// One thing a reviewer found.
public struct ReviewFinding: Codable, Equatable, Sendable {
    public var file: String
    /// the line in the new version of the file; 0: the file as a whole
    public var line: Int
    /// must (wrong, to fix before merging) or should (worth a look)
    public var severity: String
    public var title: String
    public var body: String
    /// the id of the rule it breaks; nil: wrong, but no rule is about it (or it is from before there were rules)
    public var rule: String?
    public var isMust: Bool { severity == "must" }
    public init(file: String, line: Int, severity: String, title: String, body: String, rule: String? = nil) {
        self.file = file; self.line = line; self.severity = severity; self.title = title; self.body = body; self.rule = rule
    }
}

/// A pull request the department knows, and how far it is with it.
public struct ReviewItem: Codable, Equatable, Sendable, Identifiable {
    public enum State: String, Codable, Sendable {
        /// open, but not reviewed by itself (it was there before you chose the repo, a draft, a bot's, or its rounds are up)
        case noted
        /// waits for a reviewer
        case queued
        case reviewing
        /// reviewed; the review waits for your Post
        case ready
        /// the review is on the pull request
        case posted
        case failed
    }
    public var repo: String
    public var number: Int
    public var title: String
    public var author: String
    public var url: String
    public var head: String
    public var state: State
    /// why it is noted or failed, in plain words
    public var why: String?
    /// since when this state holds (a queued one: since its last push)
    public var at: Date
    /// you asked for it: no day limit, no waiting for the branch to go quiet
    public var asked: Bool
    public var rounds: Int
    public var reviewedHead: String?
    public var summary: String?
    public var findings: [ReviewFinding]
    public var costUSD: Double?
    public var reviewURL: String?
    /// merged or closed on GitHub: kept for a while as history
    public var closed: Bool
    public var id: String { "\(repo)#\(number)" }
    /// "meatproxy #58"
    public var short: String { "\(repo.split(separator: "/").last.map(String.init) ?? repo) #\(number)" }
    public init(repo: String, number: Int, title: String, author: String = "", url: String = "", head: String, state: State, why: String? = nil, at: Date,
                asked: Bool = false, rounds: Int = 0, reviewedHead: String? = nil, summary: String? = nil, findings: [ReviewFinding] = [],
                costUSD: Double? = nil, reviewURL: String? = nil, closed: Bool = false) {
        self.repo = repo; self.number = number; self.title = title; self.author = author; self.url = url; self.head = head; self.state = state
        self.why = why; self.at = at; self.asked = asked; self.rounds = rounds; self.reviewedHead = reviewedHead; self.summary = summary
        self.findings = findings; self.costUSD = costUSD; self.reviewURL = reviewURL; self.closed = closed
    }
    /// "2 to fix, 1 to consider" or "nothing found"
    public var tally: String { ReviewDesk.tally(findings) }
    /// The order of the open pull requests: what waits for your Post, then what is being read, the queue, what failed,
    /// and the rest; within each the latest change first.
    public static func listedBefore(_ a: ReviewItem, _ b: ReviewItem) -> Bool {
        func rank(_ s: State) -> Int { switch s { case .ready: 0; case .reviewing: 1; case .queued: 2; case .failed: 3; case .posted: 4; case .noted: 5 } }
        return (rank(a.state), b.at) < (rank(b.state), a.at)
    }
}

/// An open pull request as `gh pr list` gives it.
public struct OpenPull: Equatable, Sendable {
    public var number: Int, title: String, author: String, isBot: Bool, head: String, isDraft: Bool, url: String
    public init(number: Int, title: String, author: String = "", isBot: Bool = false, head: String, isDraft: Bool = false, url: String = "") {
        self.number = number; self.title = title; self.author = author; self.isBot = isBot; self.head = head; self.isDraft = isDraft; self.url = url
    }
    static let fields = "number,title,author,headRefOid,isDraft,url"
    static func list(_ data: Data) -> [OpenPull]? {
        guard let rows = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] else { return nil }
        return rows.compactMap { r in
            guard let n = r["number"] as? Int, let head = r["headRefOid"] as? String, ReviewDesk.isCommit(head) else { return nil }
            let a = r["author"] as? [String: Any], login = a?["login"] as? String ?? ""
            return OpenPull(number: n, title: r["title"] as? String ?? "", author: login, isBot: a?["is_bot"] as? Bool ?? login.hasSuffix("[bot]"),
                            head: head, isDraft: r["isDraft"] as? Bool ?? false, url: r["url"] as? String ?? "")
        }
    }
}

/// What the department remembers (ledger.json): the pull requests, when each repo was first looked at, and the reviews
/// that started on their own, for the day's limit.
public struct ReviewLedger: Codable, Equatable, Sendable {
    public var seen: [String: Date] = [:]
    public var items: [ReviewItem] = []
    public var started: [Date] = []
    public init() {}

    /// a pull request gets at most this many reviews that start on their own
    public static let maxRounds = 3
    /// a branch must have been quiet this long: an agent that is still pushing is not reviewed three times
    public static let quiet: TimeInterval = 180
    static let keepClosed = 30

    public static func load(_ folder: URL) -> ReviewLedger {
        let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
        return (try? dec.decode(ReviewLedger.self, from: Data(contentsOf: folder.appendingPathComponent("ledger.json")))) ?? ReviewLedger()
    }
    public func save(_ folder: URL) throws {
        let enc = JSONEncoder(); enc.dateEncodingStrategy = .iso8601; enc.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try enc.encode(self).write(to: folder.appendingPathComponent("ledger.json"), options: .atomic)
    }

    public subscript(_ id: String) -> ReviewItem? {
        get { items.first { $0.id == id } }
        set {
            if let k = items.firstIndex(where: { $0.id == id }) { if let newValue { items[k] = newValue } else { items.remove(at: k) } }
            else if let newValue { items.append(newValue) }
        }
    }
    public var open: [ReviewItem] { items.filter { !$0.closed } }
    /// how many wait for a reviewer or are being read
    public var waiting: Int { open.filter { $0.state == .queued || $0.state == .reviewing }.count }
    /// reviews that wait for your Post
    public var ready: [ReviewItem] { open.filter { $0.state == .ready } }
    public func startedToday(_ now: Date, calendar: Calendar = .current) -> Int { started.filter { calendar.isDate($0, inSameDayAs: now) }.count }

    /// Takes in a repo's open pull requests. The first look only notes what is there; a new pull request, or a push to
    /// one, after that is queued. Drafts and bots are noted, never queued by themselves.
    public mutating func take(_ pulls: [OpenPull], repo: String, now: Date) {
        let first = seen[repo] == nil
        if first { seen[repo] = now }
        for p in pulls {
            let id = "\(repo)#\(p.number)"
            guard var it = self[id] else {
                var it = ReviewItem(repo: repo, number: p.number, title: p.title, author: p.author, url: p.url, head: p.head, state: .queued, at: now)
                Self.settle(&it, p, first: first)
                self[id] = it
                continue
            }
            it.title = p.title; it.url = p.url; it.author = p.author; it.closed = false
            let moved = it.head != p.head
            it.head = p.head
            // a run that reads an older commit goes on; its end sees that the branch moved
            if it.state != .reviewing {
                if moved, !(it.state == .queued && it.asked) {
                    it.at = now; it.state = .queued; it.why = nil
                    Self.settle(&it, p, first: false)
                } else if moved { it.at = now }
                // out of draft: now it may be reviewed
                else if it.state == .noted, it.why == Self.draft, !p.isDraft { it.state = .queued; it.why = nil; it.at = now }
                else if it.state == .queued, !it.asked, p.isDraft { it.state = .noted; it.why = Self.draft }
            }
            self[id] = it
        }
        let numbers = Set(pulls.map(\.number))
        for k in items.indices where items[k].repo == repo && !numbers.contains(items[k].number) && !items[k].closed && items[k].state != .reviewing {
            items[k].closed = true; items[k].at = now
        }
        // closed ones that were never reviewed say nothing; of the rest the newest stay
        items.removeAll { $0.closed && $0.rounds == 0 }
        let old = items.filter(\.closed).sorted { $0.at > $1.at }.dropFirst(Self.keepClosed).map(\.id)
        items.removeAll { old.contains($0.id) }
        started.removeAll { now.timeIntervalSince($0) > 2 * 86_400 }
    }
    public static let draft = "a draft: it is reviewed once it is ready"
    private static func settle(_ it: inout ReviewItem, _ p: OpenPull, first: Bool) {
        if p.isDraft { it.state = .noted; it.why = draft }
        else if p.isBot { it.state = .noted; it.why = "opened by a bot" }
        else if first { it.state = .noted; it.why = "was open before you chose this repo" }
        else if it.rounds >= maxRounds { it.state = .noted; it.why = "reviewed \(it.rounds) times; new pushes no longer start one" }
    }

    /// A repo you no longer watch: what waited for a review is forgotten, and choosing it again starts afresh.
    public mutating func keep(only repos: [String]) {
        items.removeAll { !repos.contains($0.repo) && $0.state != .reviewing }
        for r in seen.keys where !repos.contains(r) { seen[r] = nil }
    }

    /// The next one to review: what you asked for first, then the one that waited longest and went quiet.
    public func next(now: Date, perDay: Int) -> ReviewItem? {
        let queue = open.filter { $0.state == .queued }
        if let a = queue.filter(\.asked).min(by: { $0.at < $1.at }) { return a }
        guard startedToday(now) < perDay else { return nil }
        return queue.filter { now.timeIntervalSince($0.at) >= Self.quiet }.min { $0.at < $1.at }
    }

    /// Nothing reads any more (the app was closed during a review): what was being read waits again.
    public mutating func freeStuck(now: Date) {
        for k in items.indices where items[k].state == .reviewing { items[k].state = .queued; items[k].at = now }
    }
}
