import Foundation

/// One exact change to a file in a factory's project folder that the DevOps agent asks your yes for (engine room v5):
/// `old` is in the file once and becomes `new`, nothing else changes. Read from a decision's `## Edits`.
public struct FileEdit: Sendable, Hashable {
    /// as the agent wrote it: absolute, or starting with ~/
    public var path: String
    public var old: String
    public var new: String
    public init(path: String, old: String, new: String) { self.path = path; self.old = old; self.new = new }

    /// The change as − and + lines for the card: the lines both sides start or end with are left out.
    public var diff: String {
        var a = old.components(separatedBy: "\n"), b = new.components(separatedBy: "\n")
        while let x = a.first, x == b.first { a.removeFirst(); b.removeFirst() }
        while let x = a.last, x == b.last { a.removeLast(); b.removeLast() }
        return (a.map { "- " + $0 } + b.map { "+ " + $0 }).joined(separator: "\n")
    }

    /// The edits under `## Edits`: `### <path>`, then a fenced block marked `old` and one marked `new`. Nil when the
    /// decision has no such section; empty when it has one that does not read as whole edits (then nothing may run).
    public static func parse(_ body: String) -> [FileEdit]? {
        let lines = body.components(separatedBy: "\n")
        guard let start = lines.firstIndex(where: { $0.trimmingCharacters(in: .whitespaces).lowercased() == "## edits" }) else { return nil }
        var out: [FileEdit] = [], path: String?, old: String?, k = start + 1
        while k < lines.count {
            let t = lines[k].trimmingCharacters(in: .whitespaces)
            if t.hasPrefix("### ") {
                guard old == nil else { return [] }
                path = String(t.dropFirst(4)).trimmingCharacters(in: CharacterSet(charactersIn: "` "))
            } else if t.hasPrefix("## ") || t.hasPrefix("# ") {
                break
            } else if t.hasPrefix("```") {
                let fence = String(t.prefix { $0 == "`" }), kind = t.dropFirst(fence.count).trimmingCharacters(in: .whitespaces).lowercased()
                guard let end = lines[(k + 1)...].firstIndex(where: { $0.trimmingCharacters(in: .whitespaces) == fence }) else { return [] }
                let text = lines[(k + 1)..<end].joined(separator: "\n")
                switch (kind, path, old) {
                case ("old", .some, nil): guard !text.isEmpty else { return [] }; old = text
                case ("new", .some(let p), .some(let o)): out.append(FileEdit(path: p, old: o, new: text)); old = nil
                default: return []
                }
                k = end
            }
            k += 1
        }
        return old == nil ? out : []
    }
}
