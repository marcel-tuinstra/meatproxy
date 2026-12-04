import Foundation
import FactoryCore

/// The mine (a self-improving loop with you in it): once a week a model reads a digest of your sessions, finds the
/// corrections you keep giving, and proposes at most a few changes to the agents' instruction files, each with its
/// evidence. You say yes or no to each one in Needs you; on yes Meatproxy opens a Claude chat that makes the change while
/// you watch. Meatproxy never edits an instruction file itself. Every week after, the mine counts whether a kept lesson's
/// correction still comes back. Off until you switch it on.
public struct MineSettings: Codable, Equatable, Sendable {
    public var enabled = false
    /// the day of the dig, as the calendar counts: 1 Sunday … 7 Saturday
    public var weekday = 1
    public var hour = 22
    /// at most this much per dig at API prices (passed to the run as its budget)
    public var budgetUSD = 5.0
    public var maxProposals = 3
    public var model = "sonnet"
    public var effort = "medium"
    public init() {}

    enum CodingKeys: String, CodingKey { case enabled, weekday, hour, budgetUSD, maxProposals, model, effort }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self), x = MineSettings()
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? x.enabled
        weekday = min(7, max(1, try c.decodeIfPresent(Int.self, forKey: .weekday) ?? x.weekday))
        hour = min(23, max(0, try c.decodeIfPresent(Int.self, forKey: .hour) ?? x.hour))
        budgetUSD = max(0.5, try c.decodeIfPresent(Double.self, forKey: .budgetUSD) ?? x.budgetUSD)
        maxProposals = min(5, max(1, try c.decodeIfPresent(Int.self, forKey: .maxProposals) ?? x.maxProposals))
        model = try c.decodeIfPresent(String.self, forKey: .model) ?? x.model
        effort = try c.decodeIfPresent(String.self, forKey: .effort) ?? x.effort
    }

    /// The latest dig time at or before `now` (within the last week).
    public func slot(atOrBefore now: Date, calendar cal: Calendar = .current) -> Date? {
        for back in 0...7 {
            guard let day = cal.date(byAdding: .day, value: -back, to: cal.startOfDay(for: now)), cal.component(.weekday, from: day) == weekday,
                  let t = cal.date(byAdding: .hour, value: hour, to: day), t <= now else { continue }
            return t
        }
        return nil
    }

    /// The next dig time after `now`.
    public func next(after now: Date, calendar cal: Calendar = .current) -> Date? {
        for ahead in 0...8 {
            guard let day = cal.date(byAdding: .day, value: ahead, to: cal.startOfDay(for: now)), cal.component(.weekday, from: day) == weekday,
                  let t = cal.date(byAdding: .hour, value: hour, to: day), t > now else { continue }
            return t
        }
        return nil
    }

    /// "Sundays 22:00"
    public var summary: String {
        let names = ["Sundays", "Mondays", "Tuesdays", "Wednesdays", "Thursdays", "Fridays", "Saturdays"]
        return "\(names[weekday - 1]) \(String(format: "%02d:00", hour))"
    }

    /// The heartbeat the runner gets for a dig: Claude Code, its model, the budget as the day's cost cap.
    public var heartbeat: Heartbeat {
        var h = Heartbeat(days: .everyDay, times: [], runtime: .claude, wakeOnAnswer: false, wakeOnCI: false)
        h.wakeOnSentry = false; h.wakeOnTracker = false
        h.runsPerDay = 0; h.cooldownMinutes = 30; h.maxTurns = 30; h.maxCostPerDay = budgetUSD
        let pick = ModelPolicy.Choice(model: model, effort: effort)
        h.models = ModelPolicy(routine: pick, input: pick, incident: pick)
        return h
    }
}

/// What the mine remembers between digs (ledger.json): every lesson it proposed and what became of it, how often its
/// correction came up in each dig, and the digs themselves.
public struct MineLedger: Codable, Equatable, Sendable {
    public struct Lesson: Codable, Equatable, Sendable {
        public var id: String
        public var title: String
        public var target: String
        /// a few words that name the correction, to count it in later digs
        public var signal: String
        /// open | accepted | declined
        public var status: String
        public var asked: Date
        public var answered: Date?
        /// in how many sessions the correction came up, per dig day ("2026-12-06": 3); the first is its evidence
        public var seen: [String: Int]
        public init(id: String, title: String, target: String, signal: String, status: String = "open", asked: Date, answered: Date? = nil, seen: [String: Int] = [:]) {
            self.id = id; self.title = title; self.target = target; self.signal = signal; self.status = status
            self.asked = asked; self.answered = answered; self.seen = seen
        }
        /// how often before it was kept (its evidence) and in the latest dig after; nil until a dig counted it again
        public var beforeAfter: (before: Int, after: Int)? {
            let days = seen.keys.sorted()
            guard days.count >= 2, let b = seen[days[0]], let a = seen[days[days.count - 1]] else { return nil }
            return (b, a)
        }
    }
    public struct Dig: Codable, Equatable, Sendable {
        public var at: Date
        public var sessions: Int
        public var proposals: Int
        public var costUSD: Double?
        public var note: String?
        /// the dig's own sentence on what it found (or why it found nothing)
        public var summary: String?
        public init(at: Date, sessions: Int, proposals: Int, costUSD: Double? = nil, note: String? = nil, summary: String? = nil) {
            self.at = at; self.sessions = sessions; self.proposals = proposals; self.costUSD = costUSD; self.note = note; self.summary = summary
        }
    }
    public var lessons: [Lesson] = []
    public var digs: [Dig] = []
    public init(lessons: [Lesson] = [], digs: [Dig] = []) { self.lessons = lessons; self.digs = digs }

    public var kept: [Lesson] { lessons.filter { $0.status == "accepted" } }

    public static func load(_ folder: URL) -> MineLedger {
        let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
        return (try? dec.decode(MineLedger.self, from: Data(contentsOf: folder.appendingPathComponent("ledger.json")))) ?? MineLedger()
    }
    public func save(_ folder: URL) throws {
        let enc = JSONEncoder(); enc.dateEncodingStrategy = .iso8601; enc.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try enc.encode(self).write(to: folder.appendingPathComponent("ledger.json"), options: .atomic)
    }
}

public enum MineRoom {
    public static let contract = "meatproxy-mine"
    public static let version = 1
    public static let displayName = "The mine"
    public static var folder: URL { AppSupport.folder.appendingPathComponent("mine") }
    /// the mine's own folder (any Meatproxy support folder's `mine`): its runs are digs, not a CEO's
    public static func isFolder(_ root: String) -> Bool { root.hasSuffix("/Meatproxy/mine") }
    public static func contains(_ path: String) -> Bool { path == folder.path || path.hasPrefix(folder.path + "/") }
    /// digests older than this many days are deleted
    static let keepDigestDays = 28

    // MARK: before a dig

    /// The folders whose sessions the mine reads: your factories and saved projects, and the Server room's workspace.
    public static func scope(_ s: ProjectSettings) -> [String] {
        Array(Set(s.projects.map(\.root) + [EngineRoom.folder.path])).sorted()
    }

    /// Makes the folder and writes this week's digest (and its index). Returns the index: no sessions means no dig.
    @discardableResult
    public static func prepare(at folder: URL = folder, roots: [String], maxProposals: Int, home: URL = FileManager.default.homeDirectoryForCurrentUser,
                               now: Date = Date(), calendar: Calendar = .current) throws -> MineDigest.Index {
        let fm = FileManager.default
        for sub in ["proposals", "digest"] { try fm.createDirectory(at: folder.appendingPathComponent(sub), withIntermediateDirectories: true) }
        try "contract: \(contract)\nversion: \(version)\n".write(to: folder.appendingPathComponent("contract.yml"), atomically: true, encoding: .utf8)
        var ledger = MineLedger.load(folder)
        sync(&ledger, at: folder)
        try? ledger.save(folder)
        let (text, index) = MineDigest.build(roots: roots, exclude: [folder.path], home: home, since: now.addingTimeInterval(-7 * 86_400), now: now,
                                             ledger: ledger, maxProposals: maxProposals, calendar: calendar)
        let dir = folder.appendingPathComponent("digest")
        try text.write(to: dir.appendingPathComponent("\(index.day).md"), atomically: true, encoding: .utf8)
        let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try enc.encode(index).write(to: dir.appendingPathComponent("\(index.day).json"), options: .atomic)
        // old digests go: they hold excerpts of your sessions
        let cutoff = now.addingTimeInterval(-Double(keepDigestDays) * 86_400)
        for f in (try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [] {
            if let d = (try? f.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate, d < cutoff { try? fm.removeItem(at: f) }
        }
        return index
    }

    /// The newest digest's index, if any.
    public static func latestIndex(at folder: URL = folder) -> MineDigest.Index? {
        let dir = folder.appendingPathComponent("digest")
        guard let name = ((try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []).filter({ $0.hasSuffix(".json") }).max(),
              let d = try? Data(contentsOf: dir.appendingPathComponent(name)) else { return nil }
        return try? JSONDecoder().decode(MineDigest.Index.self, from: d)
    }

    /// what a dig writes its answer to (the runner sends the run's output here, not to its log)
    public static func outputURL(_ root: String) -> URL { URL(fileURLWithPath: root).appendingPathComponent("last-dig.json") }

    // MARK: the run

    /// What the runner starts for a dig: Claude Code that may only read this folder, with a budget, a JSON answer in
    /// the schema below, and no session kept (so its own words never land in a later digest).
    public static func request(root: String, heartbeat: Heartbeat, reason: WakeReason) -> HeartbeatRunner.Request {
        let pick = heartbeat.models.choice(for: reason)
        let index = latestIndex(at: URL(fileURLWithPath: root))
        var r = HeartbeatRunner.Request(runtime: .claude, prompt: prompt(day: index?.day ?? "", maxProposals: index?.maxProposals ?? 3),
                                        maxTurns: heartbeat.maxTurns, settings: nil, model: pick.model, effort: pick.effort)
        r.tools = ["Read"]
        r.budgetUSD = heartbeat.maxCostPerDay
        r.jsonSchema = schema
        r.persist = false
        return r
    }

    public static func prompt(day: String, maxProposals: Int) -> String {
        """
        You are the miner of Meatproxy's mine. Meatproxy started this run; nobody is watching it. You can only read files \
        in this folder, and you change nothing: your answer is the JSON the schema asks for.
        Read digest/\(day).md. It holds excerpts of a week of the user's coding-agent sessions (what they typed, the end \
        of what the agent said just before, tool errors, and a friction line where the agent got stuck), the \
        instruction files those agents follow, and the lessons already proposed.
        Look for two things, each seen in at least two different sessions:
        1. Corrections the user gives again and again: the same kind of instruction, complaint or reminder, which the \
        instruction files do not cover yet, or cover in a way the agents keep missing.
        2. Friction: where the agents got stuck or worked clumsily. The same command or edit failing again and again, \
        going in circles until the user interrupted, long stretches of work that ended in a correction, context running \
        full, or a fact they had to find out the hard way each time (the command that builds or tests, where something \
        lives, a tool or step that does not work here). Propose the instruction that would have spared it: the command \
        that works, a step to take first, something never to try.
        Propose at most \(maxProposals) changes to those files, the most useful first. For each:
        - title: the rule itself, short and imperative, in English;
        - target: one path from the digest's list of instruction files, exactly as written there; the most specific file \
        that covers all its sessions (a project's AGENTS.md before the global one);
        - add: the exact text to add, in the target file's own language and style, as few lines as do the job;
        - remove: lines of that file that become redundant or contradict it, exactly as they are there, else empty;
        - signal: a few words that name the correction, to count it in later weeks;
        - evidence: at least two different sessions by their id (S-03), each with a short quote (at most 200 \
        characters) of what the user said, or of the error or friction line that shows where the agent got stuck;
        - why: two or three sentences.
        Never propose a change to tests, hooks, settings, permissions, a factory's mandate or this mine, and never put a \
        secret, a token or personal data in a proposal. Skip anything listed under Lessons, whatever its status. Propose \
        nothing rather than something weak: an empty list is a fine answer.
        For every lesson listed as accepted, count in how many sessions of this digest the user had to give that \
        correction again (0 when it did not come back), and return it under recurrence by its id.
        summary: one or two sentences on what you found, corrections and friction both (and, when you propose nothing, \
        where agents got stuck most even if it did not come back often enough).
        """
    }

    public static let schema = """
    {"type":"object","additionalProperties":false,"required":["summary","proposals","recurrence"],"properties":{\
    "summary":{"type":"string"},\
    "proposals":{"type":"array","maxItems":5,"items":{"type":"object","additionalProperties":false,\
    "required":["title","target","add","remove","signal","evidence","why"],"properties":{\
    "title":{"type":"string"},"target":{"type":"string"},"add":{"type":"string"},"remove":{"type":"string"},\
    "signal":{"type":"string"},"why":{"type":"string"},\
    "evidence":{"type":"array","minItems":2,"items":{"type":"object","additionalProperties":false,"required":["session","quote"],\
    "properties":{"session":{"type":"string"},"quote":{"type":"string"}}}}}}},\
    "recurrence":{"type":"array","items":{"type":"object","additionalProperties":false,"required":["id","count"],\
    "properties":{"id":{"type":"string"},"count":{"type":"integer","minimum":0}}}}}}
    """

    // MARK: after a dig

    public struct Proposal: Codable, Equatable, Sendable {
        public struct Quote: Codable, Equatable, Sendable { public var session: String; public var quote: String }
        public var title: String
        public var target: String
        public var add: String
        public var remove: String
        public var signal: String
        public var evidence: [Quote]
        public var why: String
    }
    struct Answer: Codable {
        struct Count: Codable { var id: String; var count: Int }
        var summary: String
        var proposals: [Proposal]
        var recurrence: [Count]
    }

    /// What a dig came to: the proposals written, the ones refused and why, and what it cost.
    public struct Harvest: Equatable, Sendable {
        public var written: [String] = []
        public var refused: [String] = []
        public var costUSD: Double?
        public var summary = ""
        public var text: String {
            let n = written.count
            return n == 0 ? "No proposals this week" : n == 1 ? "1 proposal" : "\(n) proposals"
        }
        /// what the dig's log says of it
        public var report: String {
            var lines = ["The dig: " + text + (costUSD.map { " · " + ProjectCost.format($0) } ?? "")]
            if !summary.isEmpty { lines.append(summary) }
            lines += written.map { "Proposed: \($0)" } + refused.map { "Refused: \($0)" }
            return lines.joined(separator: "\n") + "\n"
        }
    }

    /// Reads a dig's output (Claude Code's JSON with the structured answer in it), checks every proposal and writes the
    /// ones that pass as P-files, counts the kept lessons' corrections, and notes the dig in the ledger.
    @discardableResult
    public static func harvest(at folder: URL = folder, output: Data, now: Date = Date(), timeZone: TimeZone = .current) -> Harvest {
        var h = Harvest()
        let top = (try? JSONSerialization.jsonObject(with: output)) as? [String: Any] ?? [:]
        h.costUSD = top["total_cost_usd"] as? Double
        var ledger = MineLedger.load(folder)
        sync(&ledger, at: folder)
        let index = latestIndex(at: folder)
        if let raw = top["structured_output"], let data = try? JSONSerialization.data(withJSONObject: raw),
           let answer = try? JSONDecoder().decode(Answer.self, from: data), let index {
            h.summary = answer.summary
            for p in answer.proposals {
                if h.written.count >= index.maxProposals { h.refused.append("\(p.title): over this week's limit"); continue }
                switch check(p, index: index, ledger: ledger) {
                case .some(let why): h.refused.append("\(p.title): \(why)")
                case .none:
                    if let id = try? write(p, index: index, at: folder, now: now, timeZone: timeZone) {
                        h.written.append(id)
                        ledger.lessons.append(.init(id: id, title: p.title, target: p.target, signal: p.signal, asked: now,
                                                    seen: [index.day: Set(p.evidence.map(\.session)).count]))
                    }
                }
            }
            for c in answer.recurrence {
                if let k = ledger.lessons.firstIndex(where: { $0.id == c.id && $0.status == "accepted" }) { ledger.lessons[k].seen[index.day] = max(0, c.count) }
            }
        } else {
            h.summary = (top["result"] as? String).map { String($0.prefix(200)) } ?? "The dig gave no answer"
        }
        ledger.digs.append(.init(at: now, sessions: index?.sessions.count ?? 0, proposals: h.written.count, costUSD: h.costUSD,
                                 note: h.refused.isEmpty ? nil : "refused: " + h.refused.joined(separator: "; "),
                                 summary: h.summary.isEmpty ? nil : clip(h.summary, 700)))
        ledger.digs = Array(ledger.digs.suffix(52))
        try? ledger.save(folder)
        return h
    }

    /// Why a proposal is refused, or nil when it may be put to you. Checked here, not by the model.
    public static func check(_ p: Proposal, index: MineDigest.Index, ledger: MineLedger) -> String? {
        let title = p.title.trimmingCharacters(in: .whitespacesAndNewlines)
        if title.isEmpty || title.count > 140 { return "no title, or too long" }
        if p.add.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "nothing to add" }
        guard index.targets.contains(p.target), MineDigest.instructionNames.contains((p.target as NSString).lastPathComponent) else {
            return "its target is not one of the instruction files"
        }
        let known = Set(index.sessions.map(\.id))
        let cited = Set(p.evidence.map { $0.session.trimmingCharacters(in: .whitespaces) })
        if cited.count < 2 { return "fewer than two sessions as evidence" }
        if !cited.isSubset(of: known) { return "it cites a session the digest does not have" }
        for text in [p.title, p.add, p.remove, p.why, p.signal] + p.evidence.map(\.quote) where MineDigest.scrub(text) != text {
            return "it holds what looks like a secret or an e-mail address"
        }
        let key = norm(title), signal = norm(p.signal)
        if ledger.lessons.contains(where: { norm($0.title) == key || (!signal.isEmpty && norm($0.signal) == signal) }) {
            return "it was proposed before"
        }
        return nil
    }

    /// At most `n` characters, cut after a sentence or a word (with … when cut).
    static func clip(_ s: String, _ n: Int) -> String {
        guard s.count > n else { return s }
        let head = String(s.prefix(n))
        if let r = head.range(of: ". ", options: .backwards), head.distance(from: head.startIndex, to: r.lowerBound) > n / 2 { return String(head[..<r.lowerBound]) + "." }
        return (head.range(of: " ", options: .backwards).map { String(head[..<$0.lowerBound]) } ?? head) + "…"
    }

    static func norm(_ s: String) -> String { s.lowercased().filter { $0.isLetter || $0.isNumber } }

    /// Writes one proposal as proposals/P-NNNN-<slug>.md (a new file, never over another). Returns its id.
    static func write(_ p: Proposal, index: MineDigest.Index, at folder: URL, now: Date, timeZone: TimeZone) throws -> String {
        let dir = folder.appendingPathComponent("proposals")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let used = ((try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []).compactMap { n -> Int? in
            n.hasPrefix("P-") ? Int(n.dropFirst(2).prefix(while: \.isNumber)) : nil
        }
        let f = ISO8601DateFormatter(); f.timeZone = timeZone; f.formatOptions = [.withInternetDateTime]
        let slug = p.title.lowercased().replacingOccurrences(of: #"[^a-z0-9]+"#, with: "-", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "-")).prefix(40)
        let refs = Dictionary(index.sessions.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let evidence = p.evidence.map { q -> String in
            let r = refs[q.session.trimmingCharacters(in: .whitespaces)]
            let place = r.map { "\($0.id) · \($0.folder) · \($0.day)" } ?? q.session
            return "- \(place): “\(MineDigest.flat(String(q.quote.prefix(200))))”"
        }.joined(separator: "\n")
        let change = lines(p.add).map { "+ " + $0 } + lines(p.remove).map { "- " + $0 }
        let dirName = (p.target as NSString).deletingLastPathComponent
        let start = (used.max() ?? 0) + 1
        for n in start..<(start + 20) {
            let id = String(format: "P-%04d", n)
            let text = """
            ---
            id: \(id)
            title: \(MineDigest.flat(p.title))
            kind: lesson
            status: open
            asked: \(f.string(from: now))
            answered: null
            target: \(p.target)
            ---

            ## Why
            \(p.why.trimmingCharacters(in: .whitespacesAndNewlines))

            ## Evidence
            \(evidence)

            ## Change
            \(change.joined(separator: "\n"))

            ## On yes
            Meatproxy opens a Claude chat in \(dirName) that makes this change to \((p.target as NSString).lastPathComponent). You watch it, and can stop it.

            ## On no
            The mine never proposes it again.

            ## Answer

            """
            if try NewFile.create(dir.appendingPathComponent("\(id)-\(slug).md"), text: text) { return id }
        }
        throw CocoaError(.fileWriteUnknown)
    }

    static func lines(_ s: String) -> [String] {
        s.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    /// Takes your answers from the P-files into the ledger (yes: accepted, no: declined).
    static func sync(_ ledger: inout MineLedger, at folder: URL) {
        for d in read(at: folder).decisions {
            guard let k = ledger.lessons.firstIndex(where: { $0.id == d.id }) else { continue }
            let status = d.status == .yes ? "accepted" : d.status == .no ? "declined" : d.status == .open ? "open" : ledger.lessons[k].status
            ledger.lessons[k].status = status
            ledger.lessons[k].answered = d.answered
        }
    }

    /// Notes your answer in the ledger at once (the P-file already has it).
    public static func recordAnswer(at folder: URL = folder) {
        var ledger = MineLedger.load(folder)
        sync(&ledger, at: folder)
        try? ledger.save(folder)
    }

    // MARK: reading

    /// The proposals, read like a factory's questions, so they show and are answered the same way.
    public static func read(at folder: URL = folder) -> Factory {
        var f = Factory(root: folder.path)
        let dir = folder.appendingPathComponent("proposals")
        for name in ((try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []).sorted() where name.hasPrefix("P-") && name.hasSuffix(".md") {
            guard let t = try? String(contentsOf: dir.appendingPathComponent(name), encoding: .utf8) else { continue }
            if let d = FactoryText.decision(t, file: "proposals/\(name)") { f.decisions.append(d) } else { f.problems.append(name) }
        }
        return f
    }

    // MARK: on yes

    /// The Claude chat that makes an accepted change, in the target's folder, for the terminal drawer.
    public static func applyCommand(_ d: FactoryDecision, at folder: URL = folder, cli: (String) -> String? = HeartbeatRunner.cli) -> TerminalCommand? {
        guard let target = d.target, let exe = cli("claude") else { return nil }
        let dir = (target as NSString).deletingLastPathComponent
        return TerminalCommand(title: "The mine · \(d.id)", executable: exe, args: [applyPrompt(d, proposal: folder.appendingPathComponent(d.file).path)], cwd: dir)
    }

    public static func applyPrompt(_ d: FactoryDecision, proposal: String) -> String {
        """
        Meatproxy's mine proposed a lesson and I accepted it: \(d.id), "\(d.title)" (the proposal is \(proposal)). \
        Make this change to \(d.target ?? "the target file"), where a line with + is added and a line with - goes:

        \(d.change)

        Keep the file's own language, style and order, and make the smallest edit that carries the lesson. If the file \
        already says this, tell me and change nothing. If my answer at the end of the proposal has a note, follow it. \
        Show me the diff when you are done. Do not commit.
        """
    }
}
