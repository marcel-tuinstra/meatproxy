import Foundation
import FactoryCore

/// Makes the file changes you said yes to (engine room v5). Meatproxy does it, not the agent: what you read on the card
/// is what is written, so the agent never gets write access to a project. Only the files that hold an agent's own rules,
/// which no agent may change for itself; code goes through a branch and a PR.
public enum FileEdits {
    public static let files = [".claude/settings.json", "factory/CHARTER.md", "factory/contract.yml", "AGENTS.md", "CLAUDE.md"]

    public enum Failure: Error, Equatable, LocalizedError {
        case unreadable, outside(String), missing(String), moved(String), broken(String), tooWide(String)
        public var errorDescription: String? {
            switch self {
            case .unreadable: "Nothing was changed: the question's ## Edits could not be read. Say no, and the DevOps agent asks again."
            case .outside(let p): "Nothing was changed: \(p) is not a file Meatproxy may edit for a factory."
            case .missing(let p): "Nothing was changed: \(p) could not be read."
            case .moved(let p): "Nothing was changed: \(p) no longer has the text this change replaces. Say no, and the DevOps agent asks again."
            case .broken(let p): "Nothing was changed: \(p) would no longer be valid JSON."
            case .tooWide(let p): "Nothing was changed: in \(p) only new entries in the allow list can be added this way, and none that allows every command."
            }
        }
    }

    public struct Plan: Sendable { public var url: URL, root: String, before: String, after: String }

    /// What the edits make of each file, checked; writes nothing. A change that is already there is fine.
    public static func plan(_ edits: [FileEdit], roots: [String]) throws -> [Plan] {
        guard !edits.isEmpty else { throw Failure.unreadable }
        var plans: [Plan] = []
        for e in edits {
            let path = (e.path as NSString).expandingTildeInPath
            guard let root = roots.first(where: { r in files.contains { path == r + "/" + $0 } }),
                  // a link may not lead out of its own place in the project
                  real(path) == real(root) + path.dropFirst(root.count) else { throw Failure.outside(e.path) }
            let k: Int
            if let i = plans.firstIndex(where: { $0.url.path == path }) { k = i } else {
                guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { throw Failure.missing(e.path) }
                plans.append(Plan(url: URL(fileURLWithPath: path), root: root, before: text, after: text)); k = plans.count - 1
            }
            let text = plans[k].after, found = text.components(separatedBy: e.old).count - 1
            if !e.new.isEmpty, e.new.contains(e.old) || found == 0, text.contains(e.new) { continue }
            guard found == 1, let r = text.range(of: e.old) else { throw Failure.moved(e.path) }
            plans[k].after = text.replacingCharacters(in: r, with: e.new)
        }
        for p in plans where p.url.lastPathComponent == "settings.json" { try checkSettings(p) }
        return plans
    }

    /// Writes the planned files, each with a copy of the old one in `backups`; when one fails, the ones before it go back.
    /// Every file is a line in the Server room's journal/actions.log.
    public static func apply(_ plans: [Plan], decision: String, backups: URL = AppSupport.folder.appendingPathComponent("file-edits"),
                             log: URL = EngineRoom.folder.appendingPathComponent("journal/actions.log"), now: Date = Date()) throws {
        let fm = FileManager.default, iso = ISO8601DateFormatter()
        let keep = backups.appendingPathComponent("\(iso.string(from: now).replacingOccurrences(of: ":", with: ""))-\(decision)")
        try fm.createDirectory(at: keep, withIntermediateDirectories: true)
        var done: [Plan] = []
        do {
            for (n, p) in plans.enumerated() where p.after != p.before {
                // an agent may have written it since the plan: only replace what was checked
                guard (try? String(contentsOf: p.url, encoding: .utf8)) == p.before else { throw Failure.moved(p.url.path) }
                try p.before.write(to: keep.appendingPathComponent("\(n + 1)-\(p.url.lastPathComponent)"), atomically: true, encoding: .utf8)
                try p.after.write(to: p.url, atomically: true, encoding: .utf8)
                done.append(p)
            }
        } catch {
            for p in done { try? p.before.write(to: p.url, atomically: true, encoding: .utf8) }
            throw error
        }
        let lines = plans.map { "\(iso.string(from: now)) this-mac edit \($0.url.path) → \($0.after == $0.before ? "already there" : "done") (yes on \(decision))\n" }.joined()
        try? fm.createDirectory(at: log.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let h = try? FileHandle(forWritingTo: log) { h.seekToEndOfFile(); h.write(Data(lines.utf8)); try? h.close() }
        else { try? lines.write(to: log, atomically: true, encoding: .utf8) }
    }

    private static func real(_ p: String) -> String { URL(fileURLWithPath: p).resolvingSymlinksInPath().path }

    /// A project's permissions only grow by named entries: deny, hooks and everything else stay as they are.
    private static func checkSettings(_ p: Plan) throws {
        func object(_ t: String) -> [String: Any]? { (try? JSONSerialization.jsonObject(with: Data(t.utf8))) as? [String: Any] }
        guard let a = object(p.before), let b = object(p.after) else { throw Failure.broken(p.url.path) }
        func split(_ o: [String: Any]) -> (allow: [String], rest: NSDictionary) {
            var o = o, perms = o["permissions"] as? [String: Any] ?? [:]
            let allow = perms.removeValue(forKey: "allow") as? [String] ?? []
            o["permissions"] = perms
            return (allow, o as NSDictionary)
        }
        let (x, y) = (split(a), split(b)), added = Set(y.allow).subtracting(x.allow)
        let wide = added.contains { $0.range(of: #"^(\*|Bash(\([\s:*]*\))?)$"#, options: .regularExpression) != nil }
        guard x.rest == y.rest, Set(x.allow).isSubset(of: y.allow), !wide else { throw Failure.tooWide(p.url.path) }
    }
}
