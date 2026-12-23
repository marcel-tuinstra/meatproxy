import SwiftUI
import UniformTypeIdentifiers
import FactoryCore
import FactoryCollector

/// Settings › General › Review rules: what the Department of Reviews checks, for every repo or for one. A rule from a
/// layer below can be changed or switched off here and goes back to what it was; one of its own can be removed.
struct ReviewRulesPage: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let back: () -> Void
    @State private var scope: ReviewRuleBook.Scope
    /// the rule in the form; "" for a new one
    @State private var editing: String?
    @State private var incoming: (name: String, rules: [ReviewRule])?
    @State private var note: (ok: Bool, line: String)?

    /// `open`: "", a repo ("acme/shop"), a rule ("#its-id") or both ("acme/shop#its-id"; "#" alone is a new one)
    init(open: String = "", back: @escaping () -> Void) {
        self.back = back
        let p = open.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false).map(String.init), repo = p.first ?? ""
        _scope = State(initialValue: ReviewSettings.isRepo(repo) ? .repo(repo) : .everywhere)
        _editing = State(initialValue: p.count > 1 ? p[1] : nil)
    }

    private var level: ReviewRuleBook.Origin { scope == .everywhere ? .everywhere : .repo }
    /// the repos you watch, and those that still have rules
    private var repos: [String] {
        let watched = model.projectSettings.reviews.repos, lower = Set(watched.map { $0.lowercased() })
        return watched + model.reviewRules.repos.keys.filter { !lower.contains($0) }.sorted()
    }

    var body: some View {
        let rules = model.reviewRules.rules(scope)
        VStack(alignment: .leading, spacing: 16) {
            if let editing {
                let now = rules.first { $0.id == editing }
                PageCrumb(parent: "Rules", title: now?.rule.title ?? "New rule", icon: "eye") { go(nil) }
                let below = model.reviewRules.below(scope).first { $0.id == editing }
                RuleForm(scope: scope, applied: now, below: below?.rule, taken: Set(rules.map(\.id)), level: level) { go(nil) }.id(editing)
            } else {
                PageCrumb(parent: "General", title: "Review rules", icon: "eye", back: back)
                Text("What the Department of Reviews checks, besides looking for what is plainly wrong. A rule for one repo wins from the same rule for every repo.").prose()
                if let problem = model.reviewRulesProblem { broken(problem) } else {
                    bar
                    if let note { StatusLine(ok: note.ok, text: note.line) }
                    if let incoming { takeOver(incoming.name, incoming.rules) }
                    list(rules)
                }
            }
        }
        .onAppear { model.loadReviewRules() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in model.loadReviewRules() }
    }

    private func go(_ id: String?) { note = nil; withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) { editing = id } }

    // MARK: the list

    private var bar: some View {
        HStack(spacing: 8) {
            Menu {
                Button("Every repo") { pick(.everywhere) }
                if !repos.isEmpty { Divider() }
                ForEach(repos, id: \.self) { r in Button(r) { pick(.repo(r)) } }
            } label: { SpelLabel(scope == .everywhere ? "Every repo" : ReviewRules.name(scope), icon: "chevd", iconColor: .inkText) }
                .menuStyle(.button).buttonStyle(SpelButtonStyle(kind: .secondary, size: .s)).fixedSize()
                .accessibilityLabel("Rules for \(ReviewRules.name(scope))")
            Spacer(minLength: 8)
            Button { choose() } label: { SpelLabel("Import…", icon: "folder", iconColor: .inkText) }.buttonStyle(SpelButtonStyle(kind: .secondary, size: .s))
                .help("Rules someone exported from their Meatproxy; you see what changes first")
            Menu {
                Button("For another Meatproxy (.json)…") { export(json: true) }
                Button("For people and other agents (.md)…") { export(json: false) }
            } label: { SpelLabel("Export", icon: "send", iconColor: .inkText) }
                .menuStyle(.button).buttonStyle(SpelButtonStyle(kind: .secondary, size: .s)).fixedSize()
                .help("Every rule as it holds for \(ReviewRules.name(scope))")
            Button { go("") } label: { SpelLabel("Add rule", icon: "plus", onYellow: true) }.buttonStyle(SpelButtonStyle(kind: .primary, size: .s))
        }
    }

    private func pick(_ s: ReviewRuleBook.Scope) { scope = s; incoming = nil; note = nil }

    @ViewBuilder private func list(_ rules: [ReviewRuleBook.Applied]) -> some View {
        if rules.isEmpty {
            Text(scope == .everywhere ? "No rules yet. The reviewer looks for wrong results, crashes, lost data and security holes; a rule adds what matters to you."
                                      : "No rules yet, for every repo or for this one alone.").prose().padding(14).frame(maxWidth: .infinity, alignment: .leading).spelWell(pad: 0)
        } else {
            SectionHead("Rules · \(rules.filter(\.rule.enabled).count) on")
            ForEach(ReviewRule.Category.allCases.map(Optional.some) + [nil], id: \.self) { c in group(c, rules.filter { $0.rule.category == c }) }
        }
        let lost = model.reviewRules.orphans(scope)
        if !lost.isEmpty { StatusLine(ok: false, text: "The file changes rules that do not exist: \(lost.joined(separator: ", ")). They do nothing.") }
    }

    @ViewBuilder private func group(_ c: ReviewRule.Category?, _ rules: [ReviewRuleBook.Applied]) -> some View {
        if !rules.isEmpty {
            RowCard(title: c?.title ?? "Other") {
                ForEach(Array(rules.enumerated()), id: \.element.id) { k, a in
                    if k > 0 { RowDivider() }
                    row(a)
                }
            }
        }
    }

    private func row(_ a: ReviewRuleBook.Applied) -> some View {
        HStack(spacing: 12) {
            Button { go(a.id) } label: {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(a.rule.title).font(.s15).foregroundStyle(a.rule.enabled ? Color.inkText : Color.muted).fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.leading)
                        Text(a.rule.when).font(.s13).foregroundStyle(Color.muted).lineLimit(1)
                        if !a.rule.paths.isEmpty { Text(a.rule.paths.joined(separator: ", ")).font(.mono12).foregroundStyle(Color.muted).lineLimit(1).truncationMode(.middle) }
                    }
                    Spacer(minLength: 8)
                    if let from = Self.from(a, level) { Tag(from) }
                    Tag(a.rule.severity == .must ? "To fix" : "To consider", tone: a.rule.severity == .must && a.rule.enabled ? .warn : .neutral)
                    PixelIcon("chev", color: .muted, size: 9)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(CardPressStyle())
            Toggle(a.rule.title, isOn: Binding(get: { a.rule.enabled }, set: { on in var r = a.rule; r.enabled = on; save { $0.set(r, in: scope) } }))
                .labelsHidden().toggleStyle(TactileToggleStyle())
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
    }

    /// where a rule comes from, as far as that is not where you are looking
    static func from(_ a: ReviewRuleBook.Applied, _ level: ReviewRuleBook.Origin) -> String? {
        if a.changedIn.contains(level) { return "Changed here" }
        if a.origin == level { return level == .repo ? "This repo" : nil }
        return a.origin == .builtIn ? "Meatproxy" : "Every repo"
    }

    private func save(_ change: @escaping (inout ReviewRuleBook) -> Void) {
        if let why = model.changeReviewRules(change) { note = (false, "Not saved: \(why)") } else { note = nil }
    }

    // MARK: a file it cannot read

    private func broken(_ why: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            StatusLine(ok: false, text: "Your rules file cannot be read, so no review starts: \(why).")
            HStack(spacing: 8) {
                Button { model.showReviewRulesFile() } label: { SpelLabel("Show in Finder", icon: "folder", iconColor: .inkText) }.buttonStyle(SpelButtonStyle(kind: .secondary, size: .s))
                Button { model.setReviewRulesAside() } label: { Text("Start a new file") }.buttonStyle(SpelButtonStyle(kind: .secondary, size: .s))
                    .help("The old one stays next to it, under another name")
            }
        }
        .spelCard()
    }

    // MARK: in and out

    private func choose() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]; panel.allowsMultipleSelection = false
        panel.prompt = "Read"; panel.message = "Choose rules exported from a Meatproxy"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { incoming = (url.lastPathComponent, try ReviewRules.readExport(Data(contentsOf: url))); note = nil }
        catch { incoming = nil; note = (false, "\(url.lastPathComponent) cannot be used: \(error.localizedDescription).") }
    }

    private func export(json: Bool) {
        let panel = NSSavePanel()
        let name = scope == .everywhere ? "review-rules" : "review-rules-" + ReviewRules.name(scope).replacingOccurrences(of: "/", with: "-")
        panel.nameFieldStringValue = name + (json ? ".json" : ".md")
        panel.message = json ? "For someone who uses Meatproxy too" : "For people, or in a repo's AGENTS.md or CLAUDE.md"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try (json ? ReviewRules.exportJSON(model.reviewRules, scope) : Data(ReviewRules.exportMarkdown(model.reviewRules, scope).utf8)).write(to: url, options: .atomic)
            note = (true, "Saved as \(url.lastPathComponent). It is a copy: export again after a change.")
        } catch { note = (false, "Not saved: \(error.localizedDescription)") }
    }

    /// What someone's rules would do here, before anything is taken over.
    private func takeOver(_ name: String, _ rules: [ReviewRule]) -> some View {
        let plan = model.reviewRules.plan(rules, into: scope), new = plan.filter { $0.kind != .same }, same = plan.count - new.count
        return VStack(alignment: .leading, spacing: 10) {
            Text("From \(name), for \(ReviewRules.name(scope))").font(.s15b).foregroundStyle(Color.inkText)
            ForEach(new) { l in
                HStack(alignment: .top, spacing: 8) {
                    if case .changed = l.kind { Tag("Changes") } else { Tag("New", tone: .done) }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(l.rule.title + (l.rule.enabled ? "" : " (off)")).font(.s13m).foregroundStyle(Color.inkText)
                        if case .changed(let f) = l.kind { Text("Its " + f.joined(separator: ", ")).font(.s13).foregroundStyle(Color.muted) }
                        Text(l.rule.when).font(.s13).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            Text(new.isEmpty ? "Nothing new: you have all of these." : (same > 0 ? "\(same) you have already. " : "") + "Your other rules stay as they are.").prose()
            HStack(spacing: 8) {
                if !new.isEmpty {
                    Button { save { b in for l in new { b.set(l.rule, in: scope) } }; incoming = nil } label: { SpelLabel("Take over \(new.count)", icon: "check", onYellow: true) }
                        .buttonStyle(SpelButtonStyle(kind: .primary, size: .s))
                }
                Button { incoming = nil } label: { Text(new.isEmpty ? "Done" : "Cancel") }.buttonStyle(SpelButtonStyle(kind: .secondary, size: .s))
            }
        }
        .spelCard()
    }
}

/// One line that says how it went: a check, or a warning with its shape.
private struct StatusLine: View {
    let ok: Bool, text: String
    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            PixelIcon(ok ? "check" : "warn", color: ok ? .done : .warn, size: 9).padding(.top, 4)
            Text(text).font(.s13).foregroundStyle(ok ? Color.done : Color.warn).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
        }
    }
}

/// A rule in fields. Nothing is saved until Save, and only what Meatproxy could read back.
private struct RuleForm: View {
    @EnvironmentObject private var model: AppModel
    let scope: ReviewRuleBook.Scope
    let applied: ReviewRuleBook.Applied?
    /// the rule as it is in the layers below this one, if it is there
    let below: ReviewRule?
    let taken: Set<String>
    let level: ReviewRuleBook.Origin
    let done: () -> Void
    @State private var title: String
    @State private var severity: ReviewRule.Severity
    @State private var category: ReviewRule.Category?
    @State private var paths: String
    @State private var when: String
    @State private var why: String
    @State private var good: String
    @State private var not: String
    @State private var failed: String?
    @FocusState private var focus: Field?
    enum Field { case title, paths, when, why, good, not }

    init(scope: ReviewRuleBook.Scope, applied: ReviewRuleBook.Applied?, below: ReviewRule?, taken: Set<String>, level: ReviewRuleBook.Origin, done: @escaping () -> Void) {
        self.scope = scope; self.applied = applied; self.below = below; self.taken = taken; self.level = level; self.done = done
        let r = applied?.rule
        _title = State(initialValue: r?.title ?? ""); _severity = State(initialValue: r?.severity ?? .should)
        _category = State(initialValue: r?.category)
        _paths = State(initialValue: r?.paths.joined(separator: ", ") ?? ""); _when = State(initialValue: r?.when ?? "")
        _why = State(initialValue: r?.why ?? ""); _good = State(initialValue: r?.good ?? ""); _not = State(initialValue: r?.not.joined(separator: "\n") ?? "")
    }

    private func parts(_ s: String, _ by: CharacterSet) -> [String] { s.components(separatedBy: by).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty } }
    private var rule: ReviewRule {
        let t = { (s: String) in s.trimmingCharacters(in: .whitespacesAndNewlines) }
        var id = applied?.id ?? (title.isEmpty ? "" : ReviewRules.id(from: title))
        if applied == nil, taken.contains(id) { id += "-" + String((2...).first { !taken.contains("\(id)-\($0)") } ?? 2) }
        return ReviewRule(id: id, title: t(title), severity: severity, enabled: applied?.rule.enabled ?? true, paths: parts(paths, CharacterSet(charactersIn: ",").union(.newlines)),
                          when: t(when), why: t(why), good: t(good), not: parts(not, .newlines), category: category)
    }
    /// “Other” is no category. A change cannot take one away, so a rule that has one below offers no “Other”.
    private var categories: [LiftedSegments<ReviewRule.Category?>.Item] {
        let none = applied?.origin == level || below?.category == nil
        return ReviewRule.Category.allCases.map { .init(id: $0, title: $0.title) } + (none ? [.init(id: nil, title: "Other")] : [])
    }

    var body: some View {
        let r = rule, blank = r.title.isEmpty || r.when.isEmpty, wrong = blank ? [] : ReviewRules.problems(r)
        VStack(alignment: .leading, spacing: 14) {
            field("Rule", .title, "What should be true, in a few words.", "Every query filters on tenant", $title, lines: 1...1)
            VStack(alignment: .leading, spacing: 6) {
                Text("How heavy").font(.s13m).foregroundStyle(Color.inkText)
                LiftedSegments(items: [.init(id: .must, title: "To fix"), .init(id: .should, title: "To consider")], selected: severity) { severity = $0 }.accessibilityLabel("How heavy")
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("Category").font(.s13m).foregroundStyle(Color.inkText)
                LiftedSegments(items: categories, selected: category) { category = $0 }.accessibilityLabel("Category")
            }
            field("Broken when", .when, "What the reviewer looks for.", "A database query has no tenantId in its where.", $when, lines: 2...6)
            field("Why (optional)", .why, "", "One customer would see another's data.", $why, lines: 1...4)
            field("Good is (optional)", .good, "", "tenantId is in the where.", $good, lines: 1...4)
            field("Do not report (optional)", .not, "One exception on each line.", "The table countries, which everyone shares.", $not, lines: 1...8)
            field("Only for these files (optional)", .paths, "From the repo's top folder, with a comma in between: `src/**/*.ts`, `*.php`.", "Every file", $paths, lines: 1...4, mono: true)
            if let line = failed ?? wrong.first { StatusLine(ok: false, text: line.prefix(1).uppercased() + line.dropFirst() + ".") }
            HStack(spacing: 10) {
                Button { save(r) } label: { Text(applied == nil ? "Add rule" : "Save changes") }.buttonStyle(SpelButtonStyle(kind: .primary, size: .s)).disabled(blank || !wrong.isEmpty)
                Button(action: done) { Text("Cancel") }.buttonStyle(SpelButtonStyle(kind: .secondary, size: .s))
                Spacer(minLength: 8)
                if let a = applied {
                    if a.origin == level { Button { clear(a.id) } label: { Text("Remove rule") }.buttonStyle(SpelButtonStyle(kind: .secondary, size: .s)) }
                    else if a.changedIn.contains(level) {
                        Button { clear(a.id) } label: { SpelLabel("Undo changes", icon: "back", iconColor: .inkText) }.buttonStyle(SpelButtonStyle(kind: .secondary, size: .s))
                            .help(a.origin == .builtIn && level == .everywhere ? "Back to the rule as Meatproxy ships it" : "Back to the rule as it is for every repo")
                    }
                }
            }
            if !r.id.isEmpty { Text(code("A finding names it as `\(r.id)`.")).prose() }
        }
        .spelCard(pad: 16)
        .textFieldStyle(.plain)
        .onChange(of: focus) { _, f in model.typing = f != nil }
        .onAppear { if applied == nil { focus = .title } }
        .onDisappear { model.typing = false }
    }

    private func field(_ label: String, _ f: Field, _ hint: String, _ example: String, _ text: Binding<String>, lines: ClosedRange<Int>, mono: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.s13m).foregroundStyle(Color.inkText)
            TextField("", text: text, prompt: Text(applied == nil || f == .paths ? example : "").foregroundStyle(Color.muted), axis: .vertical).lineLimit(lines).focused($focus, equals: f)
                .font(mono ? .mono : .s13).padding(.horizontal, 10).padding(.vertical, 8).lifted(focused: focus == f).accessibilityLabel(label)
            if !hint.isEmpty { Text(code(hint)).prose() }
        }
    }

    private func save(_ r: ReviewRule) { finish { $0.set(r, in: scope) } }
    private func clear(_ id: String) { finish { $0.clear(id, in: scope) } }
    private func finish(_ change: @escaping (inout ReviewRuleBook) -> Void) { if let why = model.changeReviewRules(change) { failed = why } else { done() } }
}

extension AppModel {
    /// Reads the rules file as it is now: you may have edited it by hand.
    func loadReviewRules() {
        guard let s = reviews.rules else { return }
        do { let b = try s.load(); if b != reviewRules { reviewRules = b }; reviewRulesProblem = nil } catch { reviewRulesProblem = error.localizedDescription }
    }
    /// Changes your rules and saves them. Returns why not, if so. The demo keeps them in memory.
    func changeReviewRules(_ change: (inout ReviewRuleBook) -> Void) -> String? {
        guard let s = reviews.rules else { change(&reviewRules); return nil }
        do { reviewRules = try s.change(change); return nil } catch { return error.localizedDescription }
    }
    func showReviewRulesFile() { if let u = reviews.rules?.url { NSWorkspace.shared.activateFileViewerSelecting([u]) } }
    func setReviewRulesAside() {
        do { _ = try reviews.rules?.setAside() } catch { status = "Could not move the rules file: \(error.localizedDescription)" }
        loadReviewRules(); tickReviews()
    }
    func openReviewRules(_ at: String = "") { settingsPage = "rules:" + at; settingsOpen = true }

    /// The demo's rules: made up, for the made-up repos.
    nonisolated static var demoReviewRules: ReviewRuleBook {
        var b = ReviewRuleBook()
        b.set(ReviewRule(id: "test-proves-it", title: "A test checks the outcome", severity: .should, when: "A new test passes whether or not the change works.", why: "It looks covered and is not.", good: "It compares the result with what you expect.", not: ["Snapshots of a whole screen."], category: .tests), in: .everywhere)
        let empty = ReviewRule(id: "empty-list", title: "An empty list is handled", severity: .should, when: "Code divides by, or takes the first of, a list that can be empty.", why: "New customers have no orders yet.", category: .reliability)
        b.set(empty, in: .everywhere)
        let shop = ReviewRuleBook.Scope.repo("acme/shopfront")
        var heavier = empty; heavier.severity = .must; b.set(heavier, in: shop)
        b.set(ReviewRule(id: "money-in-cents", title: "Money is a whole number of cents", severity: .must, paths: ["src/basket/**", "src/checkout/**"], when: "A price or a total is kept or worked out with decimals.", why: "Rounding loses cents.", good: "Cents in the code, a comma only on the screen.", not: ["Percentages and exchange rates."]), in: shop)
        return b
    }
}
