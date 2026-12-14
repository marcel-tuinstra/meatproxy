import Foundation
import FactoryCore

/// The Server room's DevOps agent's workspace (docs/contracts/engine-room.md): a folder that belongs to Meatproxy, with
/// the servers snapshot, the alerts, the agent's decisions and its journal.
public enum EngineRoom {
    public static let contract = "meatproxy-engine-room"
    public static let version = 5
    public static let displayName = "Server room"

    public static var folder: URL { AppSupport.folder.appendingPathComponent("engine-room") }
    public static func isFolder(_ root: String) -> Bool { root.hasSuffix("/engine-room") }
    /// a path in the DevOps agent's workspace: its sessions belong to the Server room, not to a tower floor
    public static func contains(_ path: String) -> Bool { path == folder.path || path.hasPrefix(folder.path + "/") }

    /// Writes what the agent reads before it runs: the contract version, the servers with their last checks, and the
    /// allowlist (the ops tool only).
    public static func prepare(at folder: URL = folder, servers: [ServerConfig], checks: [Server], sites: [String: SiteCheck], opsTool: String) throws {
        let fm = FileManager.default
        for sub in ["alerts", "decisions", "journal", ".claude"] {
            try fm.createDirectory(at: folder.appendingPathComponent(sub), withIntermediateDirectories: true)
        }
        try "contract: \(contract)\nversion: \(version)\n".write(to: folder.appendingPathComponent("contract.yml"), atomically: true, encoding: .utf8)
        try readme.write(to: folder.appendingPathComponent("README.md"), atomically: true, encoding: .utf8)
        let iso = ISO8601DateFormatter()
        let list: [[String: Any]] = servers.map { c in
            let s = checks.first { $0.id == c.id }
            return [
                "name": c.name, "kind": c.kind.rawValue, "autonomy": c.opsAutonomy.rawValue, "alerts": c.alertsOn,
                "state": s?.state.rawValue ?? "unknown", "detail": s?.detail ?? "", "checked": s?.checkedAt.map(iso.string) ?? "",
                "sites": c.siteURLs.map { u -> [String: Any] in
                    let r = sites[u]
                    return ["url": u, "state": r?.state.rawValue ?? "unknown", "detail": r?.detail ?? "", "checked": r.map { iso.string(from: $0.checkedAt) } ?? ""]
                },
            ]
        }
        let data = try JSONSerialization.data(withJSONObject: ["servers": list], options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        try data.write(to: folder.appendingPathComponent("servers.json"), options: .atomic)
        let settings: [String: Any] = ["permissions": [
            "allow": ["Read", "Edit", "Write", "Glob", "Grep", "TodoWrite", "Bash(\(opsTool) --ops:*)", "Bash(date)"],
            // your yeses live outside the workspace, and the agent may not write them itself
            "deny": ["Bash(ssh:*)", "Bash(scp:*)", "Bash(sudo:*)", "Bash(rm -rf:*)", "Bash(curl:*)",
                     "Edit(/\(OpsGrants.defaultURL.path))", "Write(/\(OpsGrants.defaultURL.path))"],
        ]]
        try JSONSerialization.data(withJSONObject: settings, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
            .write(to: folder.appendingPathComponent(".claude/settings.json"), options: .atomic)
    }

    /// The workspace's own copy of the formats (docs/contracts/engine-room.md): what the agent writes, exactly.
    static let readme = """
    # Server room workspace (meatproxy-engine-room v5)

    Meatproxy writes contract.yml, servers.json, this README, .claude/settings.json and alerts/. You write decisions/
    and journal/. Reach servers only with the ops tool (`Meatproxy --ops list`). Formats, exactly:

    ## A question for the user: decisions/D-NNNN-<slug>.md

    The next free number, four digits (D-0001, D-0002 …), a short slug. Meatproxy shows it in Needs you and writes his
    answer into it. Only these front matter fields; required: id, title, status.

    ```markdown
    ---
    id: D-0001
    title: Let the ops tool read Docker on web-01 and web-02?   # one yes/no question
    kind: other            # other | fix | access | spend | todo
    you: "Approve: let DevOps read Docker on web-01 and web-02"   # one plain line: exactly what the user does
    action: null           # v4, a fix the ops tool refuses: the exact `<server> <action> [args]` a yes lets run once
    status: open           # open | yes | no | expired | withdrawn
    asked: 2026-11-16T09:37:00+01:00
    answered: null
    ---

    ## Why
    What is wrong, in two or three sentences.

    ## Evidence
    The ops actions you ran and what they said.

    ## On yes
    The exact action(s) you will take.

    ## On no
    What happens instead.

    ## Answer
    ```

    ## An alert: alerts/A-NNNN-<slug>.md (Meatproxy writes it)

    When you have looked at it: set `status: handled` and write what you found and did under `## Agent`.

    `kind: request` (v2) is not a check that failed but work a factory's CEO needs on shared infrastructure (subject:
    the factory; `## Why` and `## How` say what and how). Meatproxy hands it to you on its own (v3): the user has not
    read it yet. Do what the ops tool and each server allow. What is beyond that (code in a repository, a setting you
    cannot reach, an action the tool does not have) becomes one decision for the user with a `you:` line. Then handle
    the alert like any other. A request may also be about a factory's own files on this Mac, such as a command its
    `.claude/settings.json` does not allow: that is a question with `## Edits`, below.

    ## A change to a factory's own files (v5)

    You cannot write in a factory's project, and the user never edits these files by hand. File one yes/no question
    (`kind: access`, not a to-do) with the exact change. Meatproxy shows it as + and - lines, and on yes writes exactly
    that; you only check it on your next run. `### <path>` is the file's full path, then what is there now and what
    replaces it, copied exactly, indentation included. Repeat for a second change. Give no steps and no commands.

    ````markdown
    you: "Approve: let Pebble run actionlint"     # in the front matter

    ## Edits
    ### /Users/me/Projects/pebble/.claude/settings.json
    ```old
          "Bash(npm test:*)",
    ```
    ```new
          "Bash(npm test:*)",
          "Bash(actionlint:*)",
    ```
    ````

    The old text must be in the file exactly once. Only `.claude/settings.json`, `factory/CHARTER.md`,
    `factory/contract.yml`, `AGENTS.md` and `CLAUDE.md` in a factory's folder can be changed this way. In settings.json
    only the allow list can grow: add the narrowest allow entry, and leave `deny` and the rest as they are. Text that
    contains three backticks goes in a fence of four.

    ## The journal: journal/YYYY-MM-DD.md (a second run that day -2)

    `## Briefing` (at most 5 items), `## Needs you` (your open decisions, by id), `## Done`.

    ## What you need from the user (D81)

    Never ask in the journal's prose alone: everything you need from the user is an open decision, so Meatproxy shows it
    with a button. A choice is a yes/no question. Something only they can do (remove a stack, install a sudo rule, sign
    in somewhere) is a to-do: `kind: todo`, an imperative title, `## Why` and `## How` with the exact steps; Meatproxy
    shows Done and Not now. After Done, check it on your next run; after Not now, leave it until something changes.

    ## A fix on a server that only allows diagnosing (v4)

    Put the exact ops action in `action:` (`web-02 pin-image shop ghcr.io/example/shop-web@sha256:<64 hex>`), the same
    action under `## On yes`, and a `you:` line such as "Approve: let DevOps pin the new shop image on web-02". When the
    user says yes, the ops tool lets exactly that action run once, within a day; run it, then check the result.
    `pin-image <stack> <image@sha256:…>` changes the one digest-pinned image line in /var/www/<stack>/compose.yml: it keeps
    `compose.yml.before-<time>` as the rollback copy, validates the new file with `docker compose config` first, and
    restarts nothing. `pin-rollback <stack>` puts the newest copy back. A deploy stays the stack's own deploy.

    Every decision has a `you:` line (v3): one plain sentence that says exactly what the user does, and nothing else.
    Meatproxy shows it first, above Why and How. "Approve: let DevOps restart nginx on web-01", "Run this one command
    on web-02: …", "Give DevOps a sudo rule for …", "Sign in to … and press Done". Never "see below" or "read How".
    """

    /// Files an alert for the agent (a new file, never overwriting one) and returns its id.
    @discardableResult
    public static func file(_ e: AlertEvent, at folder: URL = folder, timeZone: TimeZone = .current) throws -> String {
        let fm = FileManager.default, dir = folder.appendingPathComponent("alerts")
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let used = ((try? fm.contentsOfDirectory(atPath: dir.path)) ?? []).compactMap { n -> Int? in
            n.hasPrefix("A-") ? Int(n.dropFirst(2).prefix(while: \.isNumber)) : nil
        }
        let f = ISO8601DateFormatter(); f.timeZone = timeZone; f.formatOptions = [.withInternetDateTime]
        let slug = e.title.lowercased().replacingOccurrences(of: #"[^a-z0-9]+"#, with: "-", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "-")).prefix(40)
        var n = (used.max() ?? 0) + 1
        while true {
            let id = String(format: "A-%04d", n)
            let url = dir.appendingPathComponent("\(id)-\(slug).md")
            if fm.fileExists(atPath: url.path) { n += 1; continue }
            let text = """
            ---
            id: \(id)
            title: \(e.title)
            kind: \(e.kind.rawValue)
            subject: \(e.name)
            status: open
            at: \(f.string(from: e.at))
            ---

            \(e.text)

            ## Agent

            """
            guard fm.createFile(atPath: url.path, contents: Data(text.utf8)) else { throw CocoaError(.fileWriteUnknown) }
            return id
        }
    }

    /// A factory's to-do for the DevOps agent (D86): a request in alerts/ (`kind: request`, the factory as its subject)
    /// with the to-do's why and steps, then the to-do answered with where it went. Returns the request's id. A to-do that
    /// already has a request (`from:` the same file) is not filed again: that request's id comes back. `auto`: Meatproxy
    /// sent it on its own (v3), which the answer says, so nobody reads it as the user's.
    @discardableResult
    public static func request(_ d: FactoryDecision, factory name: String, root: String, at folder: URL = folder,
                               auto: Bool = false, now: Date = Date(), timeZone: TimeZone = .current) throws -> String {
        let fm = FileManager.default, dir = folder.appendingPathComponent("alerts")
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let from = "\(root)/\(d.file)"
        let decision = URL(fileURLWithPath: root).appendingPathComponent(d.file)
        func answer(_ id: String) throws {
            let note = auto
                ? "Meatproxy handed this to the Server room's DevOps agent as \(id) on its own, because it is a to-do for DevOps (not the user's answer). The agent works on it within what each server allows and writes what it did in its journal; what it needs from the user comes back as its own question."
                : "\(sentNote) as \(id). It works on it within what each server allows and writes what it did in its journal."
            try DecisionAnswer.answer(decision, yes: true, note: note, at: now, timeZone: timeZone)
        }
        if let id = requestID(from: from, at: folder) { try answer(id); return id }
        let used = ((try? fm.contentsOfDirectory(atPath: dir.path)) ?? []).compactMap { n -> Int? in
            n.hasPrefix("A-") ? Int(n.dropFirst(2).prefix(while: \.isNumber)) : nil
        }
        let f = ISO8601DateFormatter(); f.timeZone = timeZone; f.formatOptions = [.withInternetDateTime]
        let slug = d.title.lowercased().replacingOccurrences(of: #"[^a-z0-9]+"#, with: "-", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "-")).prefix(40)
        let start = (used.max() ?? 0) + 1
        for n in start..<(start + 20) {
            let id = String(format: "A-%04d", n)
            let text = """
            ---
            id: \(id)
            title: \(d.title.replacingOccurrences(of: "\n", with: " "))
            kind: request
            subject: \(name)
            status: open
            at: \(f.string(from: now))
            from: \(from)
            ---

            A request from the \(name) factory (\(d.id)), \(auto ? "handed to you by Meatproxy on its own" : "sent by the user from Meatproxy"). \
            Do what the ops tool and each server allow; anything beyond that becomes one decision for the user in decisions/, \
            with a `you:` line that says in plain words exactly what they do (approve an action or a file change, run one command, give an \
            access). Write what you did and found under ## Agent.

            ## Why
            \(d.why)

            ## How
            \(d.how)

            ## Agent

            """
            guard try NewFile.create(dir.appendingPathComponent("\(id)-\(slug).md"), text: text) else { continue }
            try answer(id)
            return id
        }
        throw CocoaError(.fileWriteUnknown)
    }

    /// how the answer starts on a to-do the user left to DevOps
    static let sentNote = "Sent to the Server room's DevOps agent"
    /// The request already filed for a to-do (its `from:`), if any.
    static func requestID(from: String, at folder: URL) -> String? {
        let dir = folder.appendingPathComponent("alerts")
        for name in ((try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []).sorted() where name.hasPrefix("A-") && name.hasSuffix(".md") {
            guard let t = try? String(contentsOf: dir.appendingPathComponent(name), encoding: .utf8),
                  let (fm, _) = FactoryText.frontMatter(t), FactoryText.optional(fm["kind"]) == "request",
                  FactoryText.optional(fm["from"]) == from else { continue }
            return FactoryText.optional(fm["id"]) ?? String(name.prefix(6))
        }
        return nil
    }

    /// Hands every open to-do for DevOps to the Server room on its own (v3): a to-do the DevOps agent can take on never
    /// waits in Needs you for a press. The agent stays inside the ops tool and what each server allows; what it needs
    /// from the user comes back as its own decision. Returns the ids of the requests filed now.
    public static func handOff(_ factories: [(name: String, root: String, decisions: [FactoryDecision])], at folder: URL = folder,
                               now: Date = Date()) -> [String] {
        var ids: [String] = []
        for f in factories {
            for d in f.decisions where d.status == .open && d.isTodo && d.forDevOps && !d.file.isEmpty {
                if let id = try? request(d, factory: f.name, root: f.root, at: folder, auto: true, now: now) { ids.append(id) }
            }
        }
        return ids
    }

    /// What the DevOps agent did with each factory's to-do goes back into that to-do (D-0030, 13 Dec): a request it set
    /// to `status: handled` has its `## Agent` text copied under `## From DevOps` in the factory's decision, so the
    /// factory's CEO reads it instead of waiting for news that only sits in the Server room. A later update by the agent
    /// replaces the copy. Only a decision file under a factory's `factory/decisions/` that is a to-do for DevOps is
    /// written. Returns the factories (root) and decision ids written now, to wake them.
    public static func reportBack(at folder: URL = folder) -> [(root: String, id: String)] {
        let dir = folder.appendingPathComponent("alerts"), fm = FileManager.default
        var written: [(root: String, id: String)] = []
        for name in ((try? fm.contentsOfDirectory(atPath: dir.path)) ?? []).sorted() where name.hasPrefix("A-") && name.hasSuffix(".md") {
            guard let t = try? String(contentsOf: dir.appendingPathComponent(name), encoding: .utf8),
                  let (front, _) = FactoryText.frontMatter(t), FactoryText.optional(front["kind"]) == "request",
                  FactoryText.optional(front["status"]) == "handled", let from = FactoryText.optional(front["from"]),
                  let range = from.range(of: "/factory/decisions/"), from.hasSuffix(".md"),
                  !from[range.upperBound...].contains("/"), !from.contains("/../") else { continue }
            let report = DevOpsReport.agent(t)
            guard !report.isEmpty else { continue }
            let id = FactoryText.optional(front["id"]) ?? String(name.prefix(6))
            let url = URL(fileURLWithPath: from)
            guard let text = try? String(contentsOf: url, encoding: .utf8),
                  let d = FactoryText.decision(text, file: ""), d.isTodo,
                  // one written for the user, which the user left to DevOps, is as much its work
                  d.forDevOps || d.answer.hasPrefix(sentNote),
                  let out = DevOpsReport.written(text, alert: id, report: report),
                  (try? String(contentsOf: url, encoding: .utf8)) == text,
                  (try? out.write(to: url, atomically: true, encoding: .utf8)) != nil else { continue }
            written.append((String(from[..<range.lowerBound]), d.id))
        }
        return written
    }

    /// The open alerts (title only), for the HUD.
    public static func openAlerts(at folder: URL = folder) -> [(id: String, title: String)] {
        let dir = folder.appendingPathComponent("alerts")
        return ((try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []).filter { $0.hasPrefix("A-") && $0.hasSuffix(".md") }.sorted()
            .compactMap { name in
                guard let t = try? String(contentsOf: dir.appendingPathComponent(name), encoding: .utf8),
                      let (fm, _) = FactoryText.frontMatter(t), FactoryText.optional(fm["status"]) == "open" else { return nil }
                return (FactoryText.optional(fm["id"]) ?? name, FactoryText.optional(fm["title"]) ?? name)
            }
    }

    /// The open requests from factories, oldest first: work that waits for the agent's next run.
    public static func openRequests(at folder: URL = folder) -> [(title: String, at: Date?)] {
        let dir = folder.appendingPathComponent("alerts")
        return ((try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []).filter { $0.hasPrefix("A-") && $0.hasSuffix(".md") }.sorted()
            .compactMap { name in
                guard let t = try? String(contentsOf: dir.appendingPathComponent(name), encoding: .utf8), let (fm, _) = FactoryText.frontMatter(t),
                      FactoryText.optional(fm["status"]) == "open", FactoryText.optional(fm["kind"]) == "request" else { return nil }
                return (FactoryText.optional(fm["title"]) ?? name, FactoryText.date(fm["at"]))
            }
    }

    /// The newest ops action at or after `since` (D87): which server the DevOps agent works on right now.
    public static func lastAction(since: Date, at folder: URL = folder) -> (server: String, at: Date)? {
        guard let t = try? String(contentsOf: folder.appendingPathComponent("journal/actions.log"), encoding: .utf8) else { return nil }
        let iso = ISO8601DateFormatter()
        for line in t.split(separator: "\n").reversed() {
            let parts = line.split(separator: " ", maxSplits: 2).map(String.init)
            guard parts.count == 3, let at = iso.date(from: parts[0]) else { continue }
            return at >= since ? (parts[1], at) : nil
        }
        return nil
    }

    /// The last ops actions on a server, newest first ("22:40 restart nginx → exit 0").
    public static func recentActions(server name: String, limit: Int, at folder: URL = folder) -> [String] {
        guard let t = try? String(contentsOf: folder.appendingPathComponent("journal/actions.log"), encoding: .utf8) else { return [] }
        let iso = ISO8601DateFormatter(), f = DateFormatter(); f.dateFormat = "dd MMM HH:mm"; f.locale = Locale(identifier: "en_US")
        return t.split(separator: "\n").reversed().compactMap { line -> String? in
            let parts = line.split(separator: " ", maxSplits: 2).map(String.init)
            guard parts.count == 3, parts[1] == name else { return nil }
            return (iso.date(from: parts[0]).map { f.string(from: $0) } ?? parts[0]) + " " + parts[2]
        }.prefix(limit).map { $0 }
    }

    /// The agent's decisions and latest journal, read like a factory, so its questions show and are answered the same way.
    public static func read(at folder: URL = folder) -> Factory {
        let fm = FileManager.default
        var files: [String: String] = [:]
        for name in (try? fm.contentsOfDirectory(atPath: folder.appendingPathComponent("decisions").path)) ?? [] where name.hasSuffix(".md") {
            if let t = try? String(contentsOf: folder.appendingPathComponent("decisions/\(name)"), encoding: .utf8) { files["factory/decisions/\(name)"] = t }
        }
        let journals = ((try? fm.contentsOfDirectory(atPath: folder.appendingPathComponent("journal").path)) ?? []).filter { $0.hasSuffix(".md") }
            .map { ($0 as NSString).deletingPathExtension }
        if let latest = journals.max(by: { FactoryText.briefingOrderKey($0) < FactoryText.briefingOrderKey($1) }),
           let t = try? String(contentsOf: folder.appendingPathComponent("journal/\(latest).md"), encoding: .utf8) {
            files["factory/briefings/\(latest).md"] = t.replacingOccurrences(of: "## Done", with: "## Delivered")
        }
        var f = FactoryText.factory(root: folder.path, files: files)
        // its files sit in decisions/, not factory/decisions/
        f.decisions = f.decisions.map { var d = $0; d.file = d.file.replacingOccurrences(of: "factory/", with: ""); return d }
        return f
    }
}

/// The DevOps agent's report on a factory's to-do, as Meatproxy copies it into that to-do (`## From DevOps`).
public enum DevOpsReport {
    public static let heading = "## From DevOps"

    /// The text under an alert's `## Agent` heading (to the end of the file), trimmed.
    public static func agent(_ alert: String) -> String {
        let lines = alert.components(separatedBy: "\n")
        guard let h = lines.firstIndex(where: { $0.trimmingCharacters(in: .whitespaces).lowercased() == "## agent" }) else { return "" }
        return lines[(h + 1)...].joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The decision's text with the report under `## From DevOps` (replacing an earlier copy, else added at the end),
    /// or nil when it already says exactly that. The report's own headings become `###`, so its section ends where the
    /// next `#` or `##` heading of the CEO's begins.
    public static func written(_ text: String, alert id: String, report: String) -> String? {
        let body = report.components(separatedBy: "\n").map { line -> String in
            line.range(of: #"^#{1,2}\s"#, options: .regularExpression) != nil
                ? "### " + line.drop { $0 == "#" }.trimmingCharacters(in: .whitespaces) : line
        }
        let section = [heading,
                       "Meatproxy copied this from the Server room's \(id) when the DevOps agent marked it handled. It is the agent's own report on this to-do.",
                       ""] + body
        var lines = text.components(separatedBy: "\n")
        if let h = lines.firstIndex(where: { $0.trimmingCharacters(in: .whitespaces) == heading }) {
            let next = lines[(h + 1)...].firstIndex { $0.range(of: #"^#{1,2}\s+\S"#, options: .regularExpression) != nil }
            let end = next ?? lines.count
            let old = lines[h..<end].joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            if old == section.joined(separator: "\n") { return nil }
            lines.replaceSubrange(h..<end, with: section + [""])
        } else {
            while lines.last?.trimmingCharacters(in: .whitespaces).isEmpty == true { lines.removeLast() }
            lines += [""] + section + [""]
        }
        return lines.joined(separator: "\n")
    }
}

/// The only way the DevOps agent reaches a server (docs/contracts/engine-room.md): a fixed set of actions, checked
/// against what that server allows, run with ssh in batch mode, each one logged. A fix on a server that only allows
/// diagnosing runs once after your yes on a decision that names it exactly (`action:`, engine room v4).
public enum OpsTool {
    public enum Kind: String, Sendable { case read, fix }
    public struct Action: Sendable {
        public var name: String; public var kind: Kind
        /// what each argument is, for `--ops list` and the refusals ("unit", "stack", "image@sha256:…")
        public var params: [String]
        /// why these arguments are refused, or nil
        public var check: @Sendable ([String]) -> String?
        public var command: @Sendable ([String]) -> String
        public var takesArg: Bool { !params.isEmpty }
        init(name: String, kind: Kind, params: [String] = [], check: (@Sendable ([String]) -> String?)? = nil, command: @escaping @Sendable ([String]) -> String) {
            self.name = name; self.kind = kind; self.params = params; self.command = command
            self.check = check ?? { args in
                args.allSatisfy { $0.range(of: #"^[A-Za-z0-9@._:-]{1,80}$"#, options: .regularExpression) != nil } ? nil
                    : "\(name) needs a unit or container name (letters, digits, @ . _ : -)"
            }
        }
        /// one name (a unit or a container)
        init(name: String, kind: Kind, takesArg: Bool, command: @escaping @Sendable (String) -> String) {
            self.init(name: name, kind: kind, params: takesArg ? ["name"] : [], command: { command($0.first ?? "") })
        }
    }

    /// a stack: its folder under /var/www on the server
    static let stackPattern = #"^[a-z0-9][a-z0-9_-]{0,39}$"#
    /// an image pinned by digest: registry/path@sha256:<64 hex>, never a tag
    static let imagePattern = #"^[a-z0-9][a-z0-9.-]*(:[0-9]{1,5})?(/[a-z0-9][a-z0-9._-]*)+@sha256:[0-9a-f]{64}$"#
    static func checkStack(_ s: String) -> String? {
        s.range(of: stackPattern, options: .regularExpression) == nil ? "a stack is its folder name under /var/www (a-z, 0-9, - _)" : nil
    }
    static func checkImage(_ s: String) -> String? {
        s.count <= 200 && s.range(of: imagePattern, options: .regularExpression) != nil ? nil
            : "the image must be pinned by digest: registry/path@sha256:<64 hex>, never a tag"
    }

    public static let actions: [Action] = [
        .init(name: "status", kind: .read, takesArg: false) { _ in "uptime; df -h /; free -m" },
        .init(name: "disk", kind: .read, takesArg: false) { _ in "df -h" },
        .init(name: "memory", kind: .read, takesArg: false) { _ in "free -m" },
        .init(name: "services", kind: .read, takesArg: false) { _ in "systemctl --failed --no-legend --no-pager; echo ---; systemctl list-units --type=service --state=running --no-legend --no-pager | head -80" },
        // Docker reads: directly when the account may, else through the narrow sudo rule (docs/contracts/engine-room.md,
        // "On the servers"), which allows exactly these two commands and nothing else of Docker
        .init(name: "docker", kind: .read, takesArg: false) { _ in
            "docker ps -a --format '\(dockerFormat)' 2>/dev/null || sudo -n /usr/bin/docker ps -a --format '\(dockerFormat)'"
        },
        .init(name: "logs", kind: .read, takesArg: true) { a in "journalctl -u \(a) -n 200 --no-pager 2>/dev/null || sudo -n journalctl -u \(a) -n 200 --no-pager" },
        .init(name: "container-logs", kind: .read, takesArg: true) { a in
            "docker logs --tail 200 \(a) 2>&1 || sudo -n /usr/bin/docker logs --tail 200 \(a) 2>&1"
        },
        .init(name: "restart", kind: .fix, takesArg: true) { a in "sudo -n systemctl restart \(a) && systemctl is-active \(a)" },
        .init(name: "restart-container", kind: .fix, takesArg: true) { a in "docker restart \(a)" },
        .init(name: "docker-prune", kind: .fix, takesArg: false) { _ in "docker image prune -af --filter until=168h && docker builder prune -af --filter until=168h" },
        .init(name: "journal-vacuum", kind: .fix, takesArg: false) { _ in "sudo -n journalctl --vacuum-time=7d" },
        // a new release's image in a stack's compose file (v4): a rollback copy first, the new file validated before it
        // replaces the old one; nothing restarts or deploys
        .init(name: "pin-image", kind: .fix, params: ["stack", "image@sha256:…"],
              check: { a in checkStack(a[0]) ?? checkImage(a[1]) }) { a in pinScript(stack: a[0], ref: a[1]) },
        .init(name: "pin-rollback", kind: .fix, params: ["stack"], check: { a in checkStack(a[0]) }) { a in rollbackScript(stack: a[0]) },
    ]

    /// Pins `ref` in `<base>/<stack>/compose.yml`: exactly one image line pinned by digest must be there; its digest
    /// changes, nothing else. Validated (`config --quiet`, `config --images` lists it) in a temporary file next to it,
    /// then the old file is kept as `compose.yml.before-<UTC time>` and the new one moved over it (root:root, 0640).
    /// Only ever called with arguments that passed `check`.
    static func pinScript(stack: String, ref: String, base: String = "/var/www") -> String {
        #"""
        set -eu
        d='{BASE}/{STACK}'; f="$d/compose.yml"; r='{REF}'
        sudo -n test -f "$f" || { echo "refused: no $f"; exit 3; }
        if sudo -n test -L "$f"; then echo "refused: $f is a symlink"; exit 3; fi
        pat='^[[:space:]]*image:[[:space:]]*[^[:space:]]+@sha256:[0-9a-f]{64}[[:space:]]*$'
        n=$(sudo -n grep -cE "$pat" "$f" || true)
        if [ "$n" != 1 ]; then echo "refused: $f needs exactly one image pinned by digest, it has $n"; exit 3; fi
        old=$(sudo -n grep -E "$pat" "$f" | sed -E 's/^[[:space:]]*image:[[:space:]]*//; s/[[:space:]]*$//')
        if [ "$old" = "$r" ]; then echo "already pinned: $r"; exit 0; fi
        tmp=$(sudo -n mktemp "$d/.compose.yml.XXXXXX")
        trap 'sudo -n rm -f "$tmp"' EXIT
        sudo -n sed -E "s#^([[:space:]]*image:[[:space:]]*)[^[:space:]]+@sha256:[0-9a-f]{64}([[:space:]]*)\$#\\1$r\\2#" "$f" | sudo -n tee "$tmp" >/dev/null
        sudo -n chown root:root "$tmp"; sudo -n chmod 0640 "$tmp"
        sudo -n docker compose --project-name '{STACK}' --file "$tmp" config --quiet
        sudo -n docker compose --project-name '{STACK}' --file "$tmp" config --images | grep -qxF "$r" || { echo "refused: the new file does not list $r"; exit 3; }
        b="$f.before-$(date -u +%Y%m%dT%H%M%SZ)"
        sudo -n cp -p "$f" "$b"
        sudo -n mv -f "$tmp" "$f"
        trap - EXIT
        echo "pinned {STACK}: $old -> $r"
        echo "rollback copy: $b (pin-rollback {STACK} puts it back). Nothing restarted: the stack's deploy runs it."
        """#.replacingOccurrences(of: "{BASE}", with: base).replacingOccurrences(of: "{STACK}", with: stack).replacingOccurrences(of: "{REF}", with: ref)
    }

    /// Puts the newest rollback copy back (validated first); the file it replaces is kept as `compose.yml.rolled-back-…`
    /// and the copy it used is renamed, so a second rollback goes one release further back.
    static func rollbackScript(stack: String, base: String = "/var/www") -> String {
        #"""
        set -eu
        d='{BASE}/{STACK}'; f="$d/compose.yml"
        b=$(sudo -n find "$d" -maxdepth 1 -type f -name 'compose.yml.before-*Z' | sort | tail -n 1)
        if [ -z "$b" ]; then echo "refused: no rollback copy in $d"; exit 3; fi
        tmp=$(sudo -n mktemp "$d/.compose.yml.XXXXXX")
        trap 'sudo -n rm -f "$tmp"' EXIT
        sudo -n cp -p "$b" "$tmp"
        sudo -n docker compose --project-name '{STACK}' --file "$tmp" config --quiet
        sudo -n cp -p "$f" "$f.rolled-back-$(date -u +%Y%m%dT%H%M%SZ)"
        sudo -n mv -f "$tmp" "$f"
        trap - EXIT
        sudo -n mv "$b" "$b.used"
        echo "rolled back {STACK} to $b. Nothing restarted: the stack's deploy runs it."
        """#.replacingOccurrences(of: "{BASE}", with: base).replacingOccurrences(of: "{STACK}", with: stack)
    }

    public enum Decision: Equatable, Sendable { case run(String), refused(String) }

    /// what `docker` lists per container (the sudo rule allows `docker ps -a --format` with any format)
    static let dockerFormat = "{{.Names}}\\t{{.Status}}\\t{{.Image}}"

    /// What would run for an action with one argument (or none) on a server with this autonomy, or why not.
    public static func plan(action name: String, arg: String?, autonomy: OpsAutonomy) -> Decision {
        plan(action: name, args: arg.map { [$0] } ?? [], autonomy: autonomy)
    }

    /// What would run for an action on a server with this autonomy, or why not. `granted`: you said yes to exactly
    /// this action on this server (a server left alone stays alone).
    public static func plan(action name: String, args: [String], autonomy: OpsAutonomy, granted: Bool = false) -> Decision {
        guard let a = actions.first(where: { $0.name == name }) else { return .refused("unknown action \(name); see --ops list") }
        guard args.count == a.params.count else {
            return .refused(a.params.isEmpty ? "\(name) takes no argument" : "\(name) needs \(a.params.map { "<\($0)>" }.joined(separator: " "))")
        }
        if let why = a.check(args) { return .refused(why) }
        switch (autonomy, a.kind) {
        case (.off, _): return .refused("this server is left alone: nothing runs here")
        case (.observe, .fix) where !granted:
            return .refused("this server allows diagnosing only: file a decision with action: <server> \(name)\(args.map { " " + $0 }.joined()) for the user's yes")
        default: return .run(a.command(args))
        }
    }

    /// Whether `<server> <action> [args…]` names a fix with valid arguments: what a yes may grant.
    public static func grantable(_ line: String) -> (server: String, action: String, args: [String])? {
        let parts = line.split(whereSeparator: \.isWhitespace).map(String.init)
        guard parts.count >= 2, actions.first(where: { $0.name == parts[1] })?.kind == .fix,
              case .run = plan(action: parts[1], args: Array(parts.dropFirst(2)), autonomy: .safeFixes) else { return nil }
        return (parts[0], parts[1], Array(parts.dropFirst(2)))
    }

    /// Runs an action with one argument (or none); see the other `run`.
    public static func run(server: ServerConfig, action: String, arg: String?, log: URL = EngineRoom.folder.appendingPathComponent("journal/actions.log"),
                           ssh: ServerProbe.Runner = ServerProbe.run) -> (Int32, String) {
        run(server: server, action: action, args: arg.map { [$0] } ?? [], log: log, ssh: ssh)
    }

    /// Runs an action (the CLI's job): returns the exit code and the output, and logs it. A fix the server's autonomy
    /// refuses runs when your yes granted exactly this one, and uses that yes up.
    public static func run(server: ServerConfig, action: String, args: [String], log: URL = EngineRoom.folder.appendingPathComponent("journal/actions.log"),
                           grants: OpsGrants = OpsGrants(), ssh: ServerProbe.Runner = ServerProbe.run) -> (Int32, String) {
        var p = plan(action: action, args: args, autonomy: server.opsAutonomy)
        var yes: String?
        if case .refused = p, server.opsAutonomy == .observe,
           case .run = plan(action: action, args: args, autonomy: server.opsAutonomy, granted: true),
           let id = grants.consume(server: server.name, action: action, args: args) {
            yes = id
            p = plan(action: action, args: args, autonomy: server.opsAutonomy, granted: true)
        }
        let (code, out): (Int32, String)
        switch p {
        case .refused(let why): (code, out) = (2, "refused: \(why)")
        case .run(let cmd):
            let r = ssh(["-o", "BatchMode=yes", "-o", "ConnectTimeout=10", server.host, "--", cmd], 60)
            (code, out) = (r.timedOut ? 124 : r.status, (r.stdout + (r.stderr.isEmpty ? "" : "\n" + r.stderr)).trimmingCharacters(in: .whitespacesAndNewlines))
        }
        // a digest is long: the log keeps its first 12 characters
        let shown = args.map { $0.replacingOccurrences(of: #"@sha256:([0-9a-f]{12})[0-9a-f]{52}"#, with: "@sha256:$1…", options: .regularExpression) }
        let result = code == 2 && out.hasPrefix("refused") ? "refused" : "exit \(code)" + (yes.map { " (yes on \($0))" } ?? "")
        let line = "\(ISO8601DateFormatter().string(from: Date())) \(server.name) \(action)\(shown.map { " " + $0 }.joined()) → \(result)\n"
        try? FileManager.default.createDirectory(at: log.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let h = try? FileHandle(forWritingTo: log) { h.seekToEndOfFile(); h.write(Data(line.utf8)); try? h.close() }
        else { try? line.write(to: log, atomically: true, encoding: .utf8) }
        return (code, out)
    }

    /// `--ops list`: the servers, what each allows, and the actions.
    public static func listing(_ servers: [ServerConfig]) -> String {
        var out = "Servers (name, kind, autonomy):\n"
        for s in servers { out += "  \(s.name)  \(s.kind.rawValue)  \(s.opsAutonomy.rawValue)\n" }
        out += "Actions (read: allowed on observe and safeFixes; fix: on safeFixes, or once on observe after the user's yes on a decision with action: <server> <action> [args])\n"
        for a in actions { out += "  \(a.name)\(a.params.map { " <\($0)>" }.joined())  \(a.kind.rawValue)\n" }
        return out
    }
}

/// Your yeses on the DevOps agent's fixes (engine room v4): a yes on a decision with `action:` lets exactly that ops
/// action run once on a server that only allows diagnosing, within a day. Kept outside the agent's workspace, in
/// ~/Library/Application Support/Meatproxy/ops-grants.json; only Meatproxy writes it (the answer, and the ops tool
/// using a yes up).
public struct OpsGrants: Sendable {
    public struct Grant: Codable, Sendable, Equatable {
        public var server: String, action: String, args: [String], decision: String
        public var granted: Date, expires: Date
        public var used: Date?
    }
    public static var defaultURL: URL { AppSupport.folder.appendingPathComponent("ops-grants.json") }
    public static let lifetime: TimeInterval = 24 * 3600
    public let url: URL
    public init(url: URL = OpsGrants.defaultURL) { self.url = url }

    public func load() -> [Grant] {
        guard let d = try? Data(contentsOf: url) else { return [] }
        let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
        return (try? dec.decode([Grant].self, from: d)) ?? []
    }
    private func save(_ g: [Grant]) throws {
        let enc = JSONEncoder(); enc.dateEncodingStrategy = .iso8601; enc.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try enc.encode(g).write(to: url, options: .atomic)
    }

    /// Your yes on `d`: grants its `action:` when that names a fix with valid arguments. Returns whether it granted.
    /// Grants older than a week are dropped on the way.
    @discardableResult
    public func grant(_ d: FactoryDecision, now: Date = Date()) throws -> Bool {
        guard let line = d.opsAction, let a = OpsTool.grantable(line) else { return false }
        var all = load().filter { $0.expires > now.addingTimeInterval(-7 * 24 * 3600) }
        all.append(Grant(server: a.server, action: a.action, args: a.args, decision: d.id, granted: now, expires: now.addingTimeInterval(Self.lifetime)))
        try save(all)
        return true
    }

    /// Uses up an unused, unexpired yes on exactly this action; returns its decision's id, or nil.
    public func consume(server: String, action: String, args: [String], now: Date = Date()) -> String? {
        var all = load()
        guard let k = all.firstIndex(where: { $0.server == server && $0.action == action && $0.args == args && $0.used == nil && $0.expires > now }) else { return nil }
        all[k].used = now
        guard (try? save(all)) != nil else { return nil }
        return all[k].decision
    }
}
