import Foundation
import FactoryCore

/// One thing the Department of Reviews checks. A rule is data, not a prompt: Meatproxy decides which rules hold for a
/// pull request, tells the reviewer those and no others, and checks that each finding names one of them.
public struct ReviewRule: Codable, Equatable, Sendable, Identifiable {
    public enum Severity: String, Codable, Sendable, CaseIterable {
        /// wrong: to fix before merging
        case must
        /// worth a look
        case should
    }
    /// what a rule is about; the list in Settings is grouped by it, in this order
    public enum Category: String, Codable, Sendable, CaseIterable {
        case security, reliability, tests, ux, code, scope
        public var title: String {
            switch self {
            case .ux: "UX"
            case .code: "Code structure"
            default: rawValue.capitalized
            }
        }
    }
    public var id: String
    public var title: String
    public var severity: Severity
    public var enabled: Bool
    /// only for these files (`src/**/*.ts`, `*.php`); none: for every file
    public var paths: [String]
    /// when it is broken: what the reviewer looks for
    public var when: String
    public var why: String
    /// what good looks like
    public var good: String
    /// what is never reported
    public var not: [String]
    public var category: Category?

    public init(id: String, title: String, severity: Severity = .should, enabled: Bool = true, paths: [String] = [], when: String, why: String = "", good: String = "", not: [String] = [], category: Category? = nil) {
        self.id = id; self.title = title; self.severity = severity; self.enabled = enabled; self.paths = paths
        self.when = when; self.why = why; self.good = good; self.not = not; self.category = category
    }

    enum CodingKeys: String, CodingKey, CaseIterable { case id, title, severity, enabled, paths, when, why, good, not, category }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id); title = try c.decode(String.self, forKey: .title)
        severity = try c.decode(Severity.self, forKey: .severity); when = try c.decode(String.self, forKey: .when)
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
        paths = try c.decodeIfPresent([String].self, forKey: .paths) ?? []
        why = try c.decodeIfPresent(String.self, forKey: .why) ?? ""
        good = try c.decodeIfPresent(String.self, forKey: .good) ?? ""
        not = try c.decodeIfPresent([String].self, forKey: .not) ?? []
        category = try c.decodeIfPresent(Category.self, forKey: .category)
    }
    /// what is empty stays out of the file, so it reads well
    public func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id); try c.encode(title, forKey: .title); try c.encode(severity, forKey: .severity); try c.encode(when, forKey: .when)
        if !enabled { try c.encode(enabled, forKey: .enabled) }
        if !paths.isEmpty { try c.encode(paths, forKey: .paths) }
        if !why.isEmpty { try c.encode(why, forKey: .why) }
        if !good.isEmpty { try c.encode(good, forKey: .good) }
        if !not.isEmpty { try c.encode(not, forKey: .not) }
        try c.encodeIfPresent(category, forKey: .category)
    }

    /// Whether the rule is about this file.
    public func covers(_ file: String) -> Bool { paths.isEmpty || paths.contains { ReviewRules.matches($0, file) } }
}

/// What a layer changes in a rule from below it: only the fields that differ, so the rest follows when that rule improves.
public struct ReviewRuleChange: Codable, Equatable, Sendable {
    public var title: String?, severity: ReviewRule.Severity?, enabled: Bool?, paths: [String]?, when: String?, why: String?, good: String?, not: [String]?, category: ReviewRule.Category?
    public init(enabled: Bool? = nil, severity: ReviewRule.Severity? = nil) { self.enabled = enabled; self.severity = severity }
    public init(from a: ReviewRule, to b: ReviewRule) {
        func diff<T: Equatable>(_ k: KeyPath<ReviewRule, T>) -> T? { a[keyPath: k] == b[keyPath: k] ? nil : b[keyPath: k] }
        title = diff(\.title); severity = diff(\.severity); enabled = diff(\.enabled); paths = diff(\.paths)
        when = diff(\.when); why = diff(\.why); good = diff(\.good); not = diff(\.not)
        // no category says nothing about it: an export from before there were categories takes none away
        category = a.category == b.category ? nil : b.category
    }
    public var isEmpty: Bool { fields.isEmpty }
    /// the names of what it changes
    public var fields: [String] {
        [("title", title != nil), ("severity", severity != nil), ("enabled", enabled != nil), ("paths", paths != nil), ("when", when != nil), ("why", why != nil),
         ("good", good != nil), ("not", not != nil), ("category", category != nil)].filter(\.1).map(\.0)
    }
    /// The rule with these changes laid over it.
    public func applied(to r: ReviewRule) -> ReviewRule {
        ReviewRule(id: r.id, title: title ?? r.title, severity: severity ?? r.severity, enabled: enabled ?? r.enabled, paths: paths ?? r.paths,
                   when: when ?? r.when, why: why ?? r.why, good: good ?? r.good, not: not ?? r.not, category: category ?? r.category)
    }
}

/// One layer of rules on top of another: changes to rules from below, and rules of its own.
public struct ReviewRuleLayer: Codable, Equatable, Sendable {
    public var change: [String: ReviewRuleChange]
    public var add: [ReviewRule]
    public init(change: [String: ReviewRuleChange] = [:], add: [ReviewRule] = []) { self.change = change; self.add = add }
    public var isEmpty: Bool { change.isEmpty && add.isEmpty }
    enum CodingKeys: String, CodingKey { case change, add }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        change = try c.decodeIfPresent([String: ReviewRuleChange].self, forKey: .change) ?? [:]
        add = try c.decodeIfPresent([ReviewRule].self, forKey: .add) ?? []
    }
}

/// Your rules, in three layers: the set Meatproxy ships with, yours for every repo, and yours for one repo. The last
/// one wins. Only your two layers are in the file.
public struct ReviewRuleBook: Codable, Equatable, Sendable {
    /// where a rule is looked at or changed
    public enum Scope: Hashable, Sendable {
        case everywhere
        case repo(String)
        /// GitHub does not tell Acme/Shop from acme/shop
        var key: String? { if case .repo(let r) = self { r.lowercased() } else { nil } }
    }
    /// which layer a rule comes from
    public enum Origin: Equatable, Sendable { case builtIn, everywhere, repo }
    /// A rule as it holds somewhere, where it came from and which layers changed it.
    public struct Applied: Equatable, Sendable, Identifiable {
        public var rule: ReviewRule
        public var origin: Origin
        public var changedIn: [Origin] = []
        public var id: String { rule.id }
    }

    public var everywhere: ReviewRuleLayer
    public var repos: [String: ReviewRuleLayer]
    public init(everywhere: ReviewRuleLayer = .init(), repos: [String: ReviewRuleLayer] = [:]) { self.everywhere = everywhere; self.repos = repos }

    enum CodingKeys: String, CodingKey { case version, everywhere, repos }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        everywhere = try c.decodeIfPresent(ReviewRuleLayer.self, forKey: .everywhere) ?? .init()
        repos = Dictionary((try c.decodeIfPresent([String: ReviewRuleLayer].self, forKey: .repos) ?? [:]).map { ($0.key.lowercased(), $0.value) }) { a, _ in a }
    }
    public func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: CodingKeys.self)
        try c.encode(ReviewRules.version, forKey: .version); try c.encode(everywhere, forKey: .everywhere)
        try c.encode(repos.filter { !$0.value.isEmpty }, forKey: .repos)
    }

    /// What the file says for that scope; empty when it says nothing.
    public func layer(_ s: Scope) -> ReviewRuleLayer { s.key.map { repos[$0] ?? .init() } ?? everywhere }
    private mutating func setLayer(_ s: Scope, _ l: ReviewRuleLayer) { if let k = s.key { repos[k] = l.isEmpty ? nil : l } else { everywhere = l } }

    /// Every rule that exists there, also the ones that are off, in the order of the layers.
    public func rules(_ s: Scope, builtIn: [ReviewRule] = ReviewRules.builtIn) -> [Applied] {
        var out = below(s, builtIn: builtIn)
        let l = layer(s), origin: Origin = s == .everywhere ? .everywhere : .repo
        for r in l.add {
            // a rule of your own with the name of one below it takes its place
            if let k = out.firstIndex(where: { $0.id == r.id }) { out[k] = Applied(rule: r, origin: origin) } else { out.append(Applied(rule: r, origin: origin)) }
        }
        for (id, c) in l.change { if let k = out.firstIndex(where: { $0.id == id }) { out[k].rule = c.applied(to: out[k].rule); out[k].changedIn.append(origin) } }
        return out
    }
    /// What holds there before its own layer: what a reset goes back to.
    public func below(_ s: Scope, builtIn: [ReviewRule] = ReviewRules.builtIn) -> [Applied] {
        s == .everywhere ? builtIn.map { Applied(rule: $0, origin: .builtIn) } : rules(.everywhere, builtIn: builtIn)
    }
    /// The rules for a pull request that changes these files.
    public func active(repo: String, files: [String], builtIn: [ReviewRule] = ReviewRules.builtIn) -> [ReviewRule] {
        rules(.repo(repo), builtIn: builtIn).map(\.rule).filter { r in r.enabled && (r.paths.isEmpty || files.contains(where: r.covers)) }
    }
    /// The rules whose weight you set yourself for that repo: all of your own, and shipped ones you made heavier or lighter.
    public func weighed(repo: String) -> [String] {
        Set([layer(.everywhere), layer(.repo(repo))].flatMap { l in l.add.map(\.id) + l.change.filter { $0.value.severity != nil }.map(\.key) }).sorted()
    }
    /// Changes to rules that no longer exist (an update took one out, or a typing mistake in the file).
    public func orphans(_ s: Scope, builtIn: [ReviewRule] = ReviewRules.builtIn) -> [String] {
        let known = Set(rules(s, builtIn: builtIn).map(\.id))
        return layer(s).change.keys.filter { !known.contains($0) }.sorted()
    }

    /// Makes a rule read like this there: a new one is added, one from below keeps only what differs.
    public mutating func set(_ r: ReviewRule, in s: Scope, builtIn: [ReviewRule] = ReviewRules.builtIn) {
        var l = layer(s)
        if let k = l.add.firstIndex(where: { $0.id == r.id }) { l.add[k] = r; l.change[r.id] = nil }
        else if let base = below(s, builtIn: builtIn).first(where: { $0.id == r.id })?.rule {
            let c = ReviewRuleChange(from: base, to: r)
            l.change[r.id] = c.isEmpty ? nil : c
        } else { l.add.append(r) }
        setLayer(s, l)
    }
    /// Takes away what this layer says about a rule: a changed one is as it was, one of its own is gone.
    public mutating func clear(_ id: String, in s: Scope) {
        var l = layer(s)
        l.change[id] = nil; l.add.removeAll { $0.id == id }
        setLayer(s, l)
        // a rule that is gone everywhere leaves nothing behind in the repos
        if s == .everywhere, !rules(.everywhere).contains(where: { $0.id == id }) { for k in repos.keys { repos[k]?.change[id] = nil }; repos = repos.filter { !$0.value.isEmpty } }
    }

    // MARK: taking over someone's rules

    public struct ImportLine: Equatable, Sendable, Identifiable {
        public enum Kind: Equatable, Sendable { case new, changed([String]), same }
        public var rule: ReviewRule
        public var kind: Kind
        public var id: String { rule.id }
    }
    /// What taking over these rules would do there. Rules of yours that are not among them stay as they are.
    public func plan(_ incoming: [ReviewRule], into s: Scope, builtIn: [ReviewRule] = ReviewRules.builtIn) -> [ImportLine] {
        let now = rules(s, builtIn: builtIn)
        return incoming.map { r in
            guard let mine = now.first(where: { $0.id == r.id })?.rule else { return ImportLine(rule: r, kind: .new) }
            let c = ReviewRuleChange(from: mine, to: r)
            return ImportLine(rule: r, kind: c.isEmpty ? .same : .changed(c.fields))
        }
    }
}

public enum ReviewRules {
    /// the version of the file and of an export; a file from a later one is refused, never half read
    public static let version = 1
    static let format = "meatproxy-review-rules"
    /// what a finding names when it breaks no rule but is wrong all the same
    public static let general = "general"
    static let maxRules = 100, maxTitle = 120, maxText = 800, maxList = 20, maxFile = 1_000_000

    public struct Failure: Error, Equatable, Sendable, LocalizedError {
        public var problems: [String]
        public init(_ p: [String]) { problems = p }
        public var errorDescription: String? { problems.prefix(3).joined(separator: "; ") + (problems.count > 3 ? "; and \(problems.count - 3) more" : "") }
    }

    /// The set Meatproxy ships with (ReviewRulesDefault.swift).
    public static let builtIn: [ReviewRule] = (try? readExport(Data(builtInJSON.utf8))) ?? []

    // MARK: files whose rules it covers

    /// `*` is anything but a slash, `**` any folders, `?` one character. A pattern without a slash is about the file's name.
    public static func matches(_ glob: String, _ file: String) -> Bool {
        let g = Array(glob.contains("/") ? glob : "**/" + glob)
        var re = "^", k = 0
        while k < g.count {
            if g[k] == "*", k + 1 < g.count, g[k + 1] == "*" {
                k += 2
                if k < g.count, g[k] == "/" { re += "(?:[^/]+/)*"; k += 1 } else { re += ".*" }
                continue
            }
            re += g[k] == "*" ? "[^/]*" : g[k] == "?" ? "[^/]" : NSRegularExpression.escapedPattern(for: String(g[k]))
            k += 1
        }
        return file.range(of: re + "$", options: .regularExpression) != nil
    }

    // MARK: strict reading

    /// Reads your rules file. Anything it does not know or cannot use is an error that says where, never a guess.
    public static func readBook(_ data: Data) throws -> ReviewRuleBook {
        var c = Check()
        let top = try c.top(data, keys: ["version", "everywhere", "repos"])
        if let l = top["everywhere"] { c.layer(l, "everywhere") }
        if let r = top["repos"] {
            if let all = r as? [String: Any] {
                var seen: Set<String> = []
                for (name, l) in all.sorted(by: { $0.key < $1.key }) {
                    if !seen.insert(name.lowercased()).inserted { c.say("repos", "“\(name)” is there twice: capitals make no difference") }
                    if !ReviewSettings.isRepo(name) { c.say("repos", "“\(name)” is not owner/name") }
                    c.layer(l, name)
                }
            } else { c.say("repos", "must be an object") }
        }
        try c.done()
        return try JSONDecoder().decode(ReviewRuleBook.self, from: data)
    }
    /// Reads an export: the rules someone sent you.
    public static func readExport(_ data: Data) throws -> [ReviewRule] {
        var c = Check()
        let top = try c.top(data, keys: ["format", "version", "name", "exported", "rules"])
        guard top["format"] as? String == format else { throw Failure(["this is not an export of Meatproxy's review rules"]) }
        if let l = top["rules"] { c.rules(l, "rules") } else { c.say("rules", "missing") }
        try c.done()
        struct File: Decodable { var rules: [ReviewRule] }
        return try JSONDecoder().decode(File.self, from: data).rules
    }
    /// What is wrong with a rule you typed, if anything.
    public static func problems(_ r: ReviewRule) -> [String] {
        guard let d = try? JSONEncoder().encode(r), let o = try? JSONSerialization.jsonObject(with: d) else { return ["cannot be saved"] }
        var c = Check(); c.rule(o, "")
        return c.problems
    }
    /// Small letters, digits and dashes, at most 60, and not the word a finding without a rule carries.
    public static func isID(_ s: String) -> Bool { s != general && s.count <= 60 && s.range(of: "^[a-z0-9]+(-[a-z0-9]+)*$", options: .regularExpression) != nil }
    /// "Every query filters on tenant" → "every-query-filters-on-tenant"
    public static func id(from title: String) -> String {
        let plain = title.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en")).lowercased()
        let words = plain.split { !($0.isASCII && ($0.isLetter || $0.isNumber)) }
        var out = ""
        for w in words where out.count + w.count < 50 { out += (out.isEmpty ? "" : "-") + w }
        return out.isEmpty ? "rule" : out
    }

    private struct Check {
        enum Kind { case line, text, bool, severity, category, list, paths }
        static let fields: [String: Kind] = ["title": .line, "severity": .severity, "enabled": .bool, "paths": .paths, "when": .text, "why": .text, "good": .text, "not": .list, "category": .category]
        var problems: [String] = []
        mutating func say(_ at: String, _ what: String) { problems.append(at.isEmpty ? what : "\(at): \(what)") }
        func done() throws { if !problems.isEmpty { throw Failure(problems) } }

        mutating func top(_ data: Data, keys: Set<String>) throws -> [String: Any] {
            guard data.count <= maxFile else { throw Failure(["the file is too big"]) }
            let o: Any
            do { o = try JSONSerialization.jsonObject(with: data) } catch {
                throw Failure(["not valid JSON: " + ((error as NSError).userInfo[NSDebugDescriptionErrorKey] as? String ?? "it cannot be read")])
            }
            guard let top = o as? [String: Any] else { throw Failure(["must be an object"]) }
            guard let v = top["version"] as? Int else { throw Failure(["version: missing"]) }
            guard v == version else { throw Failure(["version \(v) is not one this Meatproxy knows: update it"]) }
            unknown(top, keys, "")
            return top
        }
        mutating func unknown(_ o: [String: Any], _ keys: Set<String>, _ at: String) {
            for k in o.keys.sorted() where !keys.contains(k) { say(at, "“\(k)” is not a field it knows") }
        }
        mutating func layer(_ x: Any, _ at: String) {
            guard let l = x as? [String: Any] else { say(at, "must be an object"); return }
            unknown(l, ["change", "add"], at)
            if let c = l["change"] {
                guard let all = c as? [String: Any] else { say(at + ".change", "must be an object"); return }
                for (id, v) in all.sorted(by: { $0.key < $1.key }) {
                    let here = "\(at).change.\(id)"
                    guard let o = v as? [String: Any] else { say(here, "must be an object"); continue }
                    if !isID(id) { say(here, "is not a rule's id") }
                    unknown(o, Set(Self.fields.keys), here); values(o, here)
                }
            }
            if let a = l["add"] { rules(a, at + ".add") }
        }
        mutating func rules(_ x: Any, _ at: String) {
            guard let all = x as? [Any] else { say(at, "must be a list"); return }
            if all.count > maxRules { say(at, "more than \(maxRules) rules") }
            var seen: Set<String> = []
            for (k, r) in all.prefix(maxRules).enumerated() {
                let id = (r as? [String: Any])?["id"] as? String
                rule(r, "\(at).\(id ?? String(k + 1))")
                if let id, !seen.insert(id).inserted { say(at, "“\(id)” is there twice") }
            }
        }
        mutating func rule(_ x: Any, _ at: String) {
            guard let o = x as? [String: Any] else { say(at, "must be an object"); return }
            unknown(o, Set(Self.fields.keys).union(["id"]), at)
            if let id = o["id"] as? String { if !isID(id) { say(at, "the id must be small letters, digits and dashes, and not “\(general)”") } } else { say(at, "id is missing") }
            for k in ["title", "severity", "when"] where o[k] == nil { say(at, "\(k) is missing") }
            for k in ["title", "when"] { if let s = o[k] as? String, s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { say(at, "\(k) is empty") } }
            values(o, at)
        }
        mutating func values(_ o: [String: Any], _ at: String) {
            for (k, kind) in Self.fields.sorted(by: { $0.key < $1.key }) {
                guard let v = o[k] else { continue }
                switch kind {
                case .line, .text:
                    guard let s = v as? String else { say(at, "\(k) must be text"); continue }
                    if s.count > (kind == .line ? maxTitle : maxText) { say(at, "\(k) is longer than \(kind == .line ? maxTitle : maxText) characters") }
                    if kind == .line, s.contains(where: \.isNewline) { say(at, "\(k) must be one line") }
                case .bool: if CFGetTypeID(v as CFTypeRef) != CFBooleanGetTypeID() { say(at, "\(k) must be true or false") }
                case .severity: if (v as? String).flatMap(ReviewRule.Severity.init) == nil { say(at, "\(k) must be must or should") }
                case .category: if (v as? String).flatMap(ReviewRule.Category.init) == nil { say(at, "\(k) must be one of " + ReviewRule.Category.allCases.map(\.rawValue).joined(separator: ", ")) }
                case .list, .paths:
                    guard let l = v as? [String] else { say(at, "\(k) must be a list of texts"); continue }
                    if l.count > maxList { say(at, "\(k) has more than \(maxList) entries") }
                    for s in l {
                        if s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || s.count > maxText || s.contains(where: \.isNewline) { say(at, "\(k) has an entry that is empty, too long or more than one line") }
                        else if kind == .paths, s.hasPrefix("/") || s.hasPrefix("./") || s.contains("..") || s.contains(where: { "[]{}!\\".contains($0) }) {
                            say(at, "“\(s)” is not a pattern it knows: write it from the repo's top folder, with *, ** or ?")
                        }
                    }
                }
            }
        }
    }

    // MARK: handing rules to someone else

    private static func day(_ d: Date) -> String { String(ISO8601DateFormatter().string(from: d).prefix(10)) }
    static func encoder() -> JSONEncoder { let e = JSONEncoder(); e.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]; return e }

    /// Every rule as it holds there, the shipped ones included, for another Meatproxy. One that is off is in it as off.
    public static func exportJSON(_ book: ReviewRuleBook, _ s: ReviewRuleBook.Scope, now: Date = Date()) throws -> Data {
        struct File: Encodable { var format: String, version: Int, name: String, exported: String, rules: [ReviewRule] }
        return try encoder().encode(File(format: format, version: version, name: name(s), exported: day(now), rules: book.rules(s).map(\.rule)))
    }
    /// The rules that are on, for a person, or for an agent that reads AGENTS.md or CLAUDE.md.
    public static func exportMarkdown(_ book: ReviewRuleBook, _ s: ReviewRuleBook.Scope, now: Date = Date()) -> String {
        let on = book.rules(s).map(\.rule).filter(\.enabled)
        let head = "# Review rules: \(name(s))\n\nWhat a review of a change checks. Exported from Meatproxy on \(day(now)); later changes there are not in this copy.\n"
        return on.isEmpty ? head + "\nNo rules yet.\n" : ([head] + on.map { "## \($0.title)\n\n" + text($0) + "\n" }).joined(separator: "\n")
    }
    /// The repo, or "every repo".
    public static func name(_ s: ReviewRuleBook.Scope) -> String { if case .repo(let r) = s { r } else { "every repo" } }

    static func text(_ r: ReviewRule) -> String {
        var l = ["- Rule: `\(r.id)`, \(r.severity == .must ? "must be fixed before merging" : "worth a look")"]
        if !r.paths.isEmpty { l.append("- Only for: " + r.paths.map { "`\($0)`" }.joined(separator: ", ")) }
        l.append("- Broken when: \(r.when)")
        if !r.why.isEmpty { l.append("- Why: \(r.why)") }
        if !r.good.isEmpty { l.append("- Good: \(r.good)") }
        for n in r.not { l.append("- Do not report: \(n)") }
        return l.joined(separator: "\n")
    }
    /// The rules as the reviewer reads them.
    static func prompt(_ rules: [ReviewRule]) -> String { rules.map { "### \($0.title)\n" + text($0) }.joined(separator: "\n\n") }
}

/// Your rules on disk: ~/Library/Application Support/Meatproxy/review-rules.json. Its own file, outside the folder a
/// reviewer can read: the rules of one repo are no business of a pull request in another.
public struct ReviewRuleStore: Sendable {
    public let url: URL
    public init(folder: URL = AppSupport.folder) { url = folder.appendingPathComponent("review-rules.json") }

    /// No file: no rules of your own yet. A file that cannot be read is an error, never an empty set.
    public func load() throws -> ReviewRuleBook {
        guard FileManager.default.fileExists(atPath: url.path) else { return ReviewRuleBook() }
        return try ReviewRules.readBook(Data(contentsOf: url))
    }
    /// Reads the file as it is now, changes it and writes it: what you edited by hand in between is kept.
    @discardableResult
    public func change(_ change: (inout ReviewRuleBook) -> Void) throws -> ReviewRuleBook {
        var b = try load(); change(&b)
        let data = try ReviewRules.encoder().encode(b)
        // never a file it would refuse the next time
        _ = try ReviewRules.readBook(data)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
        return b
    }
    /// A file that cannot be read makes room for a new one; it is kept under another name.
    public func setAside(now: Date = Date()) throws -> URL {
        let to = url.deletingLastPathComponent().appendingPathComponent("review-rules-unread-\(Int(now.timeIntervalSince1970)).json")
        try FileManager.default.moveItem(at: url, to: to)
        return to
    }
}
