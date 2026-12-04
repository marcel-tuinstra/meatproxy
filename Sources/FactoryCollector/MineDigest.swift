import Foundation
import FactoryCore

/// What the mine reads (no model involved): a week of your sessions in the projects you keep on the campus, cut down to
/// what you typed, the agent's last words before each of your turns and the tool errors, with anything that looks like
/// a secret taken out. Plus the instruction files those agents follow and the lessons already proposed.
public enum MineDigest {
    /// a session as the digest names it (S-03), so a proposal's evidence can be checked against it
    public struct SessionRef: Codable, Equatable, Sendable {
        public var id: String
        public var provider: String
        public var folder: String
        public var day: String
    }
    /// what Meatproxy keeps next to the digest: which sessions and instruction files it named, and the most proposals
    public struct Index: Codable, Equatable, Sendable {
        public var day: String
        public var sessions: [SessionRef]
        public var targets: [String]
        public var maxProposals: Int
    }

    /// One session's excerpt before it is numbered.
    struct Excerpt {
        var provider: Provider
        var cwd: String
        var last: Date
        var lines: [String]
        var turns: Int
    }

    public static let maxBytes = 250_000
    static let maxTurns = 60, maxErrors = 5, userChars = 600, agentChars = 300, errorChars = 160
    static let instructionNames = ["AGENTS.md", "CLAUDE.md"]
    static let maxFiles = 16, fileChars = 12_000

    // MARK: building

    /// The digest's text and its index. `roots` are the folders whose sessions count; `exclude` the ones that never do.
    public static func build(roots: [String], exclude: [String], home: URL, since: Date, now: Date, ledger: MineLedger,
                             maxProposals: Int, maxBytes: Int = maxBytes, calendar: Calendar = .current) -> (text: String, index: Index) {
        let day = dayKey(now, calendar)
        let inScope = { (cwd: String) -> Bool in
            !exclude.contains { cwd == $0 || cwd.hasPrefix($0 + "/") } && roots.contains { cwd == $0 || cwd.hasPrefix($0 + "/") }
        }
        let excerpts = files(home: home, since: since).compactMap { f -> Excerpt? in
            // a file outside the kept projects is not read through: its first lines say where it works
            guard let cwd = firstCwd(f.url, provider: f.provider), inScope(cwd),
                  let e = read(f.url, provider: f.provider, since: since), e.turns > 0, inScope(e.cwd) else { return nil }
            return e
        }.sorted { $0.last > $1.last }

        let targets = instructionFiles(roots: roots, home: home)
        var head = """
        # Mine digest \(day)

        Excerpts of the user's coding-agent sessions since \(dayKey(since, calendar)), newest first: what the user typed \
        ("you"), the end of what the agent said just before ("agent"), and tool errors ("error"). Propose at most \
        \(maxProposals) changes. Text that looked like a secret is shown as [redacted].

        ## Instruction files

        These are the only files a proposal may change (its target is one of these paths, exactly).

        """
        for t in targets {
            let text = (try? String(contentsOfFile: t, encoding: .utf8)) ?? ""
            let cut = text.count > fileChars ? String(text.prefix(fileChars)) + "\n… (cut)" : text
            head += "### \(t)\n\n````text\n\(scrub(cut))\n````\n\n"
        }
        head += "## Lessons\n\n"
        if ledger.lessons.isEmpty { head += "None yet.\n" }
        for l in ledger.lessons {
            head += "- \(l.id) · \(l.status) · \(l.title) · signal: \(l.signal) · target: \(l.target)\n"
        }
        head += "\n## Sessions\n"

        var text = head, refs: [SessionRef] = []
        for e in excerpts {
            let id = String(format: "S-%02d", refs.count + 1)
            let folder = shortFolder(e.cwd, home: home.path)
            let block = "\n### \(id) · \(e.provider == .claude ? "Claude Code" : "Codex") · \(folder) · \(dayKey(e.last, calendar))\n\n" + e.lines.joined(separator: "\n") + "\n"
            if text.utf8.count + block.utf8.count > maxBytes { break }
            text += block
            refs.append(SessionRef(id: id, provider: e.provider.rawValue, folder: folder, day: dayKey(e.last, calendar)))
        }
        if refs.isEmpty { text += "\nNo sessions in this week.\n" }
        return (text, Index(day: day, sessions: refs, targets: targets, maxProposals: maxProposals))
    }

    /// The session files changed since `since`: Claude Code's sessions (not its sub-agents) and Codex's rollouts.
    static func files(home: URL, since: Date) -> [(url: URL, provider: Provider)] {
        let fm = FileManager.default
        func children(_ u: URL) -> [URL] { (try? fm.contentsOfDirectory(at: u, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [] }
        func recent(_ u: URL) -> Bool {
            ((try? u.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate).map { $0 >= since } ?? false
        }
        var out: [(URL, Provider)] = []
        for dir in children(home.appendingPathComponent(".claude/projects")) {
            for f in children(dir) where f.pathExtension == "jsonl" && recent(f) { out.append((f, .claude)) }
        }
        for y in children(home.appendingPathComponent(".codex/sessions")) {
            for m in children(y) { for d in children(m) {
                for f in children(d) where f.lastPathComponent.hasPrefix("rollout-") && f.pathExtension == "jsonl" && recent(f) { out.append((f, .chatgpt)) }
            } }
        }
        return out
    }

    /// messages that reach a session from elsewhere (another session, a hook, a sub-agent's report), not typed by you
    static let injected = ["<agent-message", "<task-notification", "<system-reminder", "<command-", "<ci-monitor-event", "<side-sessions-event",
                           "[Subagent hand-back]", "Another Claude session sent a message", "<local-command", "<user-memory-input"]

    /// The folder a session works in, from its first lines (nil when they do not say).
    static func firstCwd(_ url: URL, provider: Provider) -> String? {
        guard let fh = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? fh.close() }
        let head = (try? fh.read(upToCount: 256 * 1024)) ?? Data()
        for line in head.split(separator: 10) {
            guard let o = (try? JSONSerialization.jsonObject(with: Data(line))) as? [String: Any] else { continue }
            if provider == .claude, let c = o["cwd"] as? String, !c.isEmpty { return c }
            if provider == .chatgpt, o["type"] as? String == "session_meta", let c = (o["payload"] as? [String: Any])?["cwd"] as? String { return c }
        }
        return nil
    }

    /// One session file, cut down to its excerpt; nil for a heartbeat's own run or a Codex sub-agent.
    static func read(_ url: URL, provider: Provider, since: Date) -> Excerpt? {
        var e = Excerpt(provider: provider, cwd: "", last: .distantPast, lines: [], turns: 0)
        var agent: String?, errors = 0, skip = false
        var turns: [[String]] = []
        func say(_ text: String) {
            let t = flat(text)
            guard SessionReader.isPrompt(t), !injected.contains(where: { t.contains($0) }) else { return }
            if t.contains("Meatproxy's heartbeat started this run") || t.contains("Meatproxy started this run") { skip = true; return }
            var turn: [String] = []
            if let a = agent { turn.append("  agent: …" + scrub(String(a.suffix(agentChars)))) }
            turn.append("- you: " + scrub(String(t.prefix(userChars))) + (t.count > userChars ? "…" : ""))
            turns.append(turn); agent = nil
        }
        func error(_ text: String) {
            guard errors < maxErrors, !turns.isEmpty else { return }
            errors += 1
            turns[turns.count - 1].append("  error: " + scrub(String(flat(text).prefix(errorChars))))
        }
        let needles = (provider == .claude ? [#""type":"user""#, #""type":"assistant""#]
                                           : [#""session_meta""#, #""item_completed""#]).map { Data($0.utf8) }
        eachLine(url, only: needles) { o in
            if skip { return }
            if provider == .claude {
                if let c = o["cwd"] as? String, !c.isEmpty, e.cwd.isEmpty { e.cwd = c }
                if o["isSidechain"] as? Bool == true { return }
                guard let at = SessionReader.date(o["timestamp"]), at >= since else { return }
                let t = o["type"] as? String, content = (o["message"] as? [String: Any])?["content"]
                if t == "user" {
                    e.last = max(e.last, at)
                    if let s = content as? String { say(s) }
                    for b in (content as? [[String: Any]]) ?? [] {
                        if b["type"] as? String == "text", let s = b["text"] as? String { say(s) }
                        if b["type"] as? String == "tool_result", b["is_error"] as? Bool == true { error(resultText(b["content"])) }
                    }
                } else if t == "assistant" {
                    let said = ((content as? [[String: Any]]) ?? []).compactMap { $0["type"] as? String == "text" ? $0["text"] as? String : nil }
                        .joined(separator: " ")
                    if !said.isEmpty { agent = flat(said) }
                }
            } else {
                let t = o["type"] as? String, p = o["payload"] as? [String: Any] ?? [:]
                if t == "session_meta" {
                    if let c = p["cwd"] as? String { e.cwd = c }
                    if let src = p["source"] as? [String: Any], src["subagent"] != nil { skip = true }
                    return
                }
                guard t == "event_msg", p["type"] as? String == "item_completed", let at = SessionReader.date(o["timestamp"]), at >= since else { return }
                let it = p["item"] as? [String: Any] ?? [:]
                let text = ((it["content"] as? [[String: Any]]) ?? []).compactMap { $0["text"] as? String }.joined(separator: " ")
                switch it["type"] as? String {
                case "UserMessage": e.last = max(e.last, at); say(text)
                case "AgentMessage": if !text.isEmpty { agent = flat(text) }
                case "CommandExecution":
                    if let code = it["exit_code"] as? Int, code != 0 {
                        error("exit \(code): " + ((it["command"] as? [String])?.joined(separator: " ") ?? ""))
                    }
                default: break
                }
            }
        }
        guard !skip, !e.cwd.isEmpty else { return nil }
        let kept = turns.suffix(maxTurns)
        e.turns = kept.count
        e.lines = kept.flatMap { $0 }
        return e
    }

    /// Calls `body` with each JSON line of a file, read in chunks (a session file can be large).
    static func eachLine(_ url: URL, only needles: [Data] = [], _ body: ([String: Any]) -> Void) {
        guard let fh = try? FileHandle(forReadingFrom: url) else { return }
        defer { try? fh.close() }
        var rest = Data()
        while let chunk = try? fh.read(upToCount: 4 << 20), !chunk.isEmpty {
            rest.append(chunk)
            guard let end = rest.lastIndex(of: 10) else { continue }
            for line in rest[rest.startIndex..<end].split(separator: 10) {
                // most lines are tool calls and their output: skip them before parsing
                if !needles.isEmpty, !needles.contains(where: { line.range(of: $0) != nil }) { continue }
                if let o = (try? JSONSerialization.jsonObject(with: Data(line))) as? [String: Any] { body(o) }
            }
            rest = Data(rest[(end + 1)...])
        }
        if !rest.isEmpty, let o = (try? JSONSerialization.jsonObject(with: rest)) as? [String: Any] { body(o) }
    }

    static func resultText(_ v: Any?) -> String {
        if let s = v as? String { return s }
        return ((v as? [[String: Any]]) ?? []).compactMap { $0["text"] as? String }.joined(separator: " ")
    }

    /// The instruction files the agents in these folders follow: the global ones, then AGENTS.md and CLAUDE.md in each
    /// folder and the folders above it (up to your home folder). Each once, at most 16.
    public static func instructionFiles(roots: [String], home: URL) -> [String] {
        let fm = FileManager.default
        var out: [String] = [], seen = Set<String>()
        func add(_ path: String) {
            var dir: ObjCBool = false
            guard out.count < maxFiles, fm.fileExists(atPath: path, isDirectory: &dir), !dir.boolValue else { return }
            let real = URL(fileURLWithPath: path).resolvingSymlinksInPath().path
            if seen.insert(real).inserted { out.append(path) }
        }
        add(home.appendingPathComponent(".agents/shared/AGENTS.md").path)
        add(home.appendingPathComponent(".claude/CLAUDE.md").path)
        for root in roots.sorted() {
            var dir = root
            var chain: [String] = []
            while dir.hasPrefix(home.path + "/"), dir != home.path {
                chain.append(dir)
                dir = (dir as NSString).deletingLastPathComponent
            }
            for d in chain.reversed() { for n in instructionNames { add(d + "/" + n) } }
        }
        return out
    }

    // MARK: text

    static func flat(_ s: String) -> String { s.split(whereSeparator: \.isWhitespace).joined(separator: " ") }

    static func shortFolder(_ path: String, home: String) -> String {
        path.hasPrefix(home + "/") ? "~/" + path.dropFirst(home.count + 1) : path
    }

    nonisolated(unsafe) private static let secretPatterns: [NSRegularExpression] = [
        #"-----BEGIN [A-Z ]*PRIVATE KEY-----[\s\S]*?(-----END [A-Z ]*PRIVATE KEY-----|$)"#,
        #"\b(sk|rk|pk)-(ant-|proj-|live-|test-)?[A-Za-z0-9_\-]{16,}"#,
        #"\b(ghp|gho|ghu|ghs|ghr)_[A-Za-z0-9]{20,}"#, #"\bgithub_pat_[A-Za-z0-9_]{20,}"#,
        #"\bxox[abprs]-[A-Za-z0-9\-]{10,}"#, #"\bAKIA[0-9A-Z]{16}\b"#, #"\bAIza[0-9A-Za-z_\-]{30,}"#,
        #"(?i)\bbearer\s+[A-Za-z0-9._\-~+/]{16,}=*"#,
        #"(?i)\b(password|passwd|secret|token|api[_-]?key|client[_-]?secret)\b\s*[:=]\s*["']?[^\s"',;]{4,}"#,
        #"\beyJ[A-Za-z0-9_\-]{10,}\.[A-Za-z0-9_\-]{10,}\.[A-Za-z0-9_\-]{10,}"#,
        #"[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}"#,
        #"\b(?=[A-Za-z0-9+_\-]*[0-9])(?=[A-Za-z0-9+_\-]*[A-Za-z])[A-Za-z0-9+_\-]{40,}={0,2}"#,
    ].map { try! NSRegularExpression(pattern: $0) }

    /// The text with anything that looks like a secret (a key, a token, a password, an e-mail address) as [redacted].
    public static func scrub(_ s: String) -> String {
        var out = s
        for re in secretPatterns {
            out = re.stringByReplacingMatches(in: out, range: NSRange(out.startIndex..., in: out), withTemplate: "[redacted]")
        }
        return out
    }

    static func dayKey(_ d: Date, _ cal: Calendar) -> String {
        let c = cal.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }
}
