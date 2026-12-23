import SwiftUI
import FactoryCore
import FactoryCollector

/// The Department of Reviews in the inspector: the repos it watches (and choosing them), the pull requests with what
/// the reviewer found, and Review now.
struct ReviewsCard: View {
    @EnvironmentObject private var model: AppModel

    static func eyebrow(_ s: ReviewSettings) -> String {
        s.repos.isEmpty ? "no repos yet" : !s.enabled ? "off" : "\(s.repos.count) repo\(s.repos.count == 1 ? "" : "s")"
    }

    var body: some View {
        let s = model.projectSettings.reviews, center = model.reviews, open = center.ledger.open
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    PixelIcon("eye", color: .inkText)
                    Text(headline(s)).font(.s15b).foregroundStyle(Color.inkText).lineLimit(1)
                    Spacer(minLength: 0)
                    if center.reviewing != nil { Tag("Reading", tone: .work, icon: "dot") } else if !s.enabled { Tag("Off") }
                }
                posting(s)
                Text(status(s)).font(.s13).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    Button { model.pickingRepos.toggle() } label: { SpelLabel(model.pickingRepos ? "Done" : s.repos.isEmpty ? "Choose repos" : "Repos", icon: model.pickingRepos ? "check" : "branch") }
                        .buttonStyle(SpelButtonStyle(kind: .secondary, size: .s))
                    if !s.repos.isEmpty {
                        Button { model.checkReviews() } label: { SpelLabel("Look now", icon: "refresh") }
                            .buttonStyle(SpelButtonStyle(kind: .secondary, size: .s)).disabled(!s.enabled).help("Asks GitHub for new pull requests now (it does every five minutes)")
                    }
                    Spacer(minLength: 0)
                    Button { model.settingsPage = "general"; model.settingsOpen = true } label: { PixelIcon("gear", color: .inkText) }
                        .buttonStyle(SpelButtonStyle(kind: .secondary, size: .s, square: true))
                        .help("Posting, model and limits: Settings › General").accessibilityLabel("Review settings")
                }
            }
            .spelCard()

            if model.pickingRepos { RepoPicker() }

            if !s.repos.isEmpty {
                SectionHead("Open pull requests · \(open.count)", icon: "branch")
                if open.isEmpty {
                    Text(center.checkedAt == nil ? "Looking on GitHub…" : "None now. A new one shows here within five minutes.").font(.s13).foregroundStyle(Color.muted)
                } else {
                    VStack(alignment: .leading, spacing: 8) { ForEach(open.sorted(by: ReviewItem.listedBefore)) { ReviewRow(item: $0) } }
                }
                let past = center.ledger.items.filter(\.closed).sorted { $0.at > $1.at }.prefix(5)
                if !past.isEmpty {
                    SectionHead("Merged or closed", icon: "check")
                    VStack(alignment: .leading, spacing: 8) { ForEach(Array(past)) { ReviewRow(item: $0) } }
                }
            }
        }
    }

    private func headline(_ s: ReviewSettings) -> String {
        s.repos.isEmpty ? "Choose what it watches" : s.repos.count == 1 ? s.repos[0] : "Watches \(s.repos.count) repos"
    }
    private func status(_ s: ReviewSettings) -> String {
        guard !s.repos.isEmpty else { return "Nothing is read until you choose a repo." }
        guard s.enabled else { return "Off: switch it on in Settings › General." }
        var parts = [s.model.capitalized]
        if let t = model.reviews.checkedAt { parts.append("looked \(t.ago)") }
        parts.append("\(model.reviews.ledger.startedToday(Date())) of \(s.perDay) reviews today")
        if let h = model.reviews.hold(s, pauseAll: model.projectSettings.pauseAll) { parts.append("waits: \(h)") }
        let un = model.reviews.unreachable
        if !un.isEmpty { parts.append("GitHub gave nothing for \(un.joined(separator: ", "))") }
        return parts.joined(separator: " · ")
    }
    /// What happens with a finished review, as a label; the sentences behind it are one press away.
    @ViewBuilder private func posting(_ s: ReviewSettings) -> some View {
        let label = s.post ? "Posts by itself" : "Waits for Post"
        let why = s.post ? "Each new pull request there, and each push to one, is read by Claude. What it finds goes on the pull request from your account, signed as written by an AI. It never approves or merges."
                         : "Each new pull request there, and each push to one, is read by Claude. The review waits here until you press Post."
        let shown = model.openReviewParts.contains("posting")
        Button { model.toggleReviewPart("posting") } label: {
            HStack(spacing: 6) { Tag(label); PixelIcon("help", color: .muted, size: 9) }.frame(minHeight: 24).contentShape(Rectangle())
        }
        .buttonStyle(CardPressStyle()).help(why)
        .accessibilityLabel(label).accessibilityHint(why).accessibilityValue(shown ? "expanded" : "collapsed")
        if shown { Text(why).font(.s13).foregroundStyle(Color.inkText).fixedSize(horizontal: false, vertical: true) }
    }
}

/// A pull request: how far it is, how much the reviewer found, and one line per finding that opens.
private struct ReviewRow: View {
    @EnvironmentObject private var model: AppModel
    let item: ReviewItem
    var body: some View {
        let busy = model.reviews.busy.contains(item.id)
        // one that waits for your Post shows its findings; the others when you ask
        let waits = item.state == .ready && !item.closed, shown = item.rounds > 0 && (waits || isOpen("found"))
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 8) {
                Text(item.title.isEmpty ? item.short : item.title).font(.s13m).foregroundStyle(Color.inkText).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 6)
                tag(busy)
            }
            .accessibilityElement(children: .combine)
            Text(line).font(.s12).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true).padding(.top, -4)
            if item.rounds > 0 { counts }
            HStack(spacing: 8) {
                if item.state == .ready {
                    Button { model.reviews.post(item.id) } label: { SpelLabel(busy ? "Posting" : "Post", icon: "send", onYellow: true) }
                        .buttonStyle(SpelButtonStyle(kind: .primary, size: .s)).disabled(busy).help("Puts this review on the pull request, from your account")
                        .accessibilityLabel("\(busy ? "Posting" : "Post") the review of \(item.short)")
                    Button { model.reviews.discard(item.id) } label: { SpelLabel("Discard") }.buttonStyle(SpelButtonStyle(kind: .secondary, size: .s)).disabled(busy)
                        .accessibilityLabel("Discard the review of \(item.short)")
                } else if !item.closed, item.state == .noted || item.state == .failed || (item.state == .queued && !item.asked) {
                    Button { model.reviewNow(item) } label: { SpelLabel(item.state == .queued ? "Now" : "Review", icon: "play") }
                        .buttonStyle(SpelButtonStyle(kind: .secondary, size: .s)).help("At most \(ProjectCost.format(model.projectSettings.reviews.budgetUSD)) at API prices")
                        .accessibilityLabel("Review \(item.short) now")
                } else if item.state == .reviewing, busy {
                    Button { model.reviews.stop() } label: { SpelLabel("Stop") }.buttonStyle(SpelButtonStyle(kind: .secondary, size: .s))
                        .accessibilityLabel("Stop reading \(item.short)")
                }
                if item.rounds > 0, !waits {
                    Button { toggle("found") } label: { SpelLabel(shown ? "Hide" : "What it found", icon: shown ? "chevd" : "chev") }.buttonStyle(SpelButtonStyle(kind: .secondary, size: .s))
                        .accessibilityLabel(shown ? "Hide what was found on \(item.short)" : "What was found on \(item.short)")
                }
                Spacer(minLength: 0)
                if let u = URL(string: item.reviewURL ?? item.url), u.scheme == "https", u.host == "github.com" {
                    Button { NSWorkspace.shared.open(u) } label: { PixelIcon("branch", color: .inkText) }
                        .buttonStyle(SpelButtonStyle(kind: .secondary, size: .s, square: true)).help("On GitHub: \(u.absoluteString)").accessibilityLabel("Open \(item.short) on GitHub")
                }
            }
            if shown { found }
        }
        .padding(10).frame(maxWidth: .infinity, alignment: .leading).spelWell(pad: 0)
    }

    private func isOpen(_ part: String) -> Bool { model.openReviewParts.contains(item.part(part)) }
    private func toggle(_ part: String) { model.toggleReviewPart(item.part(part)) }

    private var line: String {
        var p = [item.short]
        if !item.author.isEmpty { p.append(item.author) }
        if item.rounds > 1 { p.append("round \(item.rounds)") }
        if let c = item.costUSD { p.append(ProjectCost.format(c)) }
        if let w = item.why { p.append(w) } else { p.append(item.at.ago) }
        return p.joined(separator: " · ")
    }
    /// How much was found, at a glance: a triangle for what to fix, a ring for what to consider, a check for nothing.
    private var counts: some View {
        let must = item.findings.filter(\.isMust).count, should = item.findings.count - must
        return HStack(spacing: 6) {
            if must > 0 { Tag("\(must)", tone: .warn).help("\(must) to fix") }
            if should > 0 { Tag("\(should)", icon: "ring").help("\(should) to consider") }
            if item.findings.isEmpty { Tag("Nothing found", tone: .done, icon: "check") }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(item.tally)
    }
    @ViewBuilder private func tag(_ busy: Bool) -> some View {
        switch item.state {
        case .reviewing: Tag("Reading", tone: .work, icon: "dot")
        case .queued: Tag("In the queue")
        case .ready: Tag(busy ? "Posting" : "Waits for you", tone: busy ? .work : .quest)
        case .posted: item.findings.contains(where: \.isMust) ? Tag("To fix", tone: .warn) : Tag("Reviewed", tone: .done, icon: "check")
        case .failed: Tag("Not done", tone: .stuck)
        case .noted: Tag(item.rounds > 0 ? "Reviewed" : "Not reviewed")
        }
    }
    private var found: some View {
        let rules = model.reviewRules.rules(.repo(item.repo)).map(\.rule)
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(item.findings.enumerated()), id: \.offset) { k, f in
                finding(f, k, category: rules.first { $0.id == f.rule }?.category?.title)
            }
            if let s = item.summary, !s.isEmpty {
                Divider().overlay(Color.divider)
                opener("about", label: "About \(item.short)") {
                    Text("About this change").font(.s13).foregroundStyle(Color.muted)
                    Spacer(minLength: 4)
                }
                if isOpen("about") {
                    Text(s).font(.s13).foregroundStyle(Color.inkText).fixedSize(horizontal: false, vertical: true).textSelection(.enabled).padding(.bottom, 4)
                }
            }
        }
    }
    /// A line that opens what is under it.
    private func opener<Row: View>(_ part: String, label: String, @ViewBuilder row: () -> Row) -> some View {
        let shown = isOpen(part)
        return Button { toggle(part) } label: {
            HStack(alignment: .top, spacing: 6) {
                row()
                PixelIcon(shown ? "chevd" : "chev", color: .muted, size: 9).padding(.top, 4)
            }
            .padding(.vertical, 6).contentShape(Rectangle())
        }
        .buttonStyle(CardPressStyle()).accessibilityLabel(label).accessibilityValue(shown ? "expanded" : "collapsed")
    }
    /// One finding: its weight, title and rule's category; opened, where it is, what is wrong and the rule.
    @ViewBuilder private func finding(_ f: ReviewFinding, _ k: Int, category: String?) -> some View {
        let name = (f.file as NSString).lastPathComponent, line = f.line > 0 ? ":\(f.line)" : ""
        let spoken = [(f.isMust ? "To fix: " : "To consider: ") + f.title, name + (f.line > 0 ? ", line \(f.line)" : ""),
                      category, f.rule.map { "rule \($0)" }].compactMap { $0 }.joined(separator: ". ")
        Divider().overlay(Color.divider)
        opener("finding \(k)", label: spoken) {
            PixelIcon(f.isMust ? "warn" : "ring", color: f.isMust ? .warn : .muted, size: 9).padding(.top, 4)
            Text(f.title).font(.s13m).foregroundStyle(Color.inkText).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            if let category { Eyebrow(category).padding(.top, 2) }
        }
        .help(f.body)
        if isOpen("finding \(k)") {
            let full = isOpen("path \(k)")
            VStack(alignment: .leading, spacing: 4) {
                Button { toggle("path \(k)") } label: {
                    Text((full ? f.file : name) + line).font(.mono).foregroundStyle(Color.muted).multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true).frame(minHeight: 24).contentShape(Rectangle())
                }
                .buttonStyle(CardPressStyle()).help(f.file + line)
                .accessibilityLabel(full ? "Path \(f.file). Show the file name only" : "File \(name). Show the full path")
                Text(f.body).font(.s13).foregroundStyle(Color.inkText).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                Text((f.isMust ? "To fix" : "To consider") + (f.rule.map { " · \($0)" } ?? "")).font(.mono12).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.leading, 15).padding(.bottom, 8)
        }
    }
}

/// Every repo your gh login may see, the chosen ones on top, with a field to narrow it.
private struct RepoPicker: View {
    @EnvironmentObject private var model: AppModel
    @State private var text = ""
    @FocusState private var focused: Bool
    var body: some View {
        let chosen = model.projectSettings.reviews.repos, all = model.repoChoices ?? []
        let q = text.trimmingCharacters(in: .whitespaces).lowercased()
        let rows = (chosen.map { n in all.first { $0.name == n } ?? .init(name: n, isPrivate: false) } + all.filter { !chosen.contains($0.name) })
            .filter { q.isEmpty || $0.name.lowercased().contains(q) }
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                PixelIcon("search", color: .muted)
                TextField("", text: $text, prompt: Text("Find a repo, or type owner/name").foregroundStyle(Color.muted)).textFieldStyle(.plain).font(.s13).focused($focused)
                    .accessibilityLabel("Find a repo")
            }
            .padding(.horizontal, 10).frame(height: 30).spelWell(pad: 0)
            if model.repoChoices == nil {
                Text(model.repoError ?? "Asking GitHub for your repos…").font(.s13).foregroundStyle(model.repoError == nil ? Color.muted : Color.warn).fixedSize(horizontal: false, vertical: true)
            }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    // one that is not in the list: someone else's repo you may comment on
                    let typed = text.trimmingCharacters(in: .whitespaces)
                    if ReviewSettings.isRepo(typed), !rows.contains(where: { $0.name.lowercased() == typed.lowercased() }) { row(.init(name: typed, isPrivate: false), on: false) }
                    ForEach(rows.prefix(80)) { r in row(r, on: chosen.contains(r.name)) }
                }
            }
            .frame(maxHeight: 230).fixedSize(horizontal: false, vertical: true)
            Text("Pull requests that are open when you choose a repo are not reviewed by themselves; press Review on one.")
                .font(.s12).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
        }
        .spelCard()
        .onAppear { model.loadRepoChoices(); focused = true }
    }
    private func row(_ r: ReviewDesk.Repo, on: Bool) -> some View {
        Button { model.watchRepo(r.name, !on) } label: {
            HStack(spacing: 8) {
                PixelIcon(on ? "check" : "plus", color: on ? .done : .muted, size: 11).frame(width: 14)
                Text(r.name).font(on ? .s13m : .s13).foregroundStyle(Color.inkText).lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 4)
                if r.isPrivate { PixelIcon("lock", color: .muted, size: 9).help("Private") }
            }
            .padding(.horizontal, 6).frame(minHeight: 28).contentShape(Rectangle())
        }
        .buttonStyle(CardPressStyle()).accessibilityLabel("\(r.name)\(r.isPrivate ? ", private" : "")").accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// The department in Settings › General: posting, model, and what it may spend.
struct ReviewSettingsCard: View {
    @EnvironmentObject private var model: AppModel
    let openRules: () -> Void
    var body: some View {
        let r = model.projectSettings.reviews
        RowCard(title: "Department of Reviews") {
            FieldRow(title: "Repos", text: r.repos.isEmpty ? "None yet: choose the repos whose pull requests it reviews." : r.repos.joined(separator: ", ")) {
                Button { model.settingsOpen = false; model.pickingRepos = true; model.goReviews() } label: { SpelLabel("Choose repos", icon: "branch") }.buttonStyle(SpelButtonStyle(kind: .secondary, size: .s))
            }
            RowDivider()
            FieldRow(title: "Rules", text: rulesLine) {
                Button(action: openRules) { SpelLabel("Edit rules", icon: "pencil", iconColor: .inkText) }.buttonStyle(SpelButtonStyle(kind: .secondary, size: .s))
            }
            if !r.repos.isEmpty {
                RowDivider()
                SwitchRow("Review pull requests", "New ones and new pushes, while Meatproxy is open. At most three times per pull request; drafts and bots wait.",
                          isOn: Binding(get: { r.enabled }, set: { v in model.setReviews { $0.enabled = v } }))
                RowDivider()
                SwitchRow("Post by itself", "On: the review goes on the pull request from your account, signed as written by an AI. Off: it waits until you press Post.",
                          isOn: Binding(get: { r.post }, set: { v in model.setReviews { $0.post = v } }), disabled: !r.enabled)
                RowDivider()
                FieldRow(title: "Model", text: "Claude Code, which can read a copy of the code and nothing else.") {
                    LiftedSegments(items: ["haiku", "sonnet", "opus"].map { .init(id: $0, title: $0.capitalized) }, selected: r.model, size: .s) { v in model.setReviews { $0.model = v } }
                        .accessibilityLabel("Model")
                }
                RowDivider()
                FieldRow(title: "At most per review", text: "At API list price; the review stops there.") {
                    LiftedSegments(items: [1.0, 3, 6].map { .init(id: $0, title: ProjectCost.format($0)) }, selected: r.budgetUSD, size: .s) { b in model.setReviews { $0.budgetUSD = b } }
                        .accessibilityLabel("Budget per review")
                }
                RowDivider()
                FieldRow(title: "Reviews a day", text: "At most this many start by themselves. Review on a pull request always works.") {
                    LiftedSegments(items: [5, 10, 25].map { .init(id: $0, title: "\($0)") }, selected: r.perDay, size: .s) { n in model.setReviews { $0.perDay = n } }
                        .accessibilityLabel("Reviews a day")
                }
            }
        }
    }
}

extension ReviewSettingsCard {
    private var rulesLine: String {
        if model.reviewRulesProblem != nil { return "The file with your rules cannot be read: no review starts until it is." }
        let on = model.reviewRules.rules(.everywhere).filter(\.rule.enabled).count, own = model.reviewRules.repos.count
        if on == 0, own == 0 { return "None yet: it looks for what is plainly wrong. Add what matters to you, for every repo or for one." }
        return "\(on) for every repo" + (own > 0 ? ", and \(own) repo\(own == 1 ? "" : "s") with rules of \(own == 1 ? "its" : "their") own." : ".")
    }
}

extension ReviewItem {
    /// The name of a part you can open on its card. A new round starts closed again.
    func part(_ name: String) -> String { "\(id) \(rounds) \(name)" }
}

extension AppModel {
    func toggleReviewPart(_ part: String) { openReviewParts.formSymmetricDifference([part]) }
    func goReviews() { settingsOpen = false; controller.openReviews() }
    func setReviews(_ change: (inout ReviewSettings) -> Void) { changeProjects { change(&$0.reviews) }; tickReviews() }
    func watchRepo(_ name: String, _ on: Bool) {
        setReviews { s in
            s.repos.removeAll { $0.lowercased() == name.lowercased() }
            if on, ReviewSettings.isRepo(name) { s.repos.append(name) }
        }
    }
    /// what the island shows of it
    var reviewLook: World.ReviewLook {
        let s = projectSettings.reviews
        guard s.active else { return World.ReviewLook() }
        return World.ReviewLook(repos: s.repos.count, waiting: reviews.ledger.waiting, reading: reviews.reviewing?.short, ready: reviews.ledger.ready.count)
    }
    func tickReviews() { if !fixture { reviews.tick(projectSettings.reviews, pauseAll: projectSettings.pauseAll) } }
    func checkReviews() { if !fixture { reviews.check(projectSettings.reviews) } }
    func reviewNow(_ item: ReviewItem) {
        reviews.ask(item.id); tickReviews()
        if let h = reviews.hold(projectSettings.reviews, pauseAll: projectSettings.pauseAll), reviews.reviewing?.id != item.id {
            show(FieldNote(title: "Review of \(item.short): waits", line: "It starts by itself later: \(h).", foot: "Department of Reviews", icon: "eye", lead: "Reviews"))
        }
    }
    func reviewFinished(_ it: ReviewItem) {
        refresh()
        let title: String, line: String
        switch it.state {
        case .posted: title = it.tally; line = it.summary ?? "The review is on the pull request."
        case .ready: title = it.why == nil ? "\(it.tally), waits for your Post" : "not posted"; line = it.why.map { "\($0.prefix(1).uppercased() + $0.dropFirst()). The review is kept; Post tries again." } ?? it.summary ?? ""
        case .failed: title = "not done"; line = it.why ?? "Its log says why."
        default: return
        }
        show(FieldNote(title: "Review of \(it.short): \(title)", line: line, foot: "Department of Reviews" + (it.costUSD.map { " · " + ProjectCost.format($0) } ?? ""), icon: "eye", lead: "Reviews"))
    }
    /// Asks GitHub which repos there are to choose from, once per opening of the list.
    func loadRepoChoices() {
        if fixture { repoChoices = Self.demoRepos.map { .init(name: $0, isPrivate: $0.hasSuffix("payroll")) }; return }
        repoError = nil
        DispatchQueue.global(qos: .userInitiated).async {
            let r = ReviewDesk.repos()
            DispatchQueue.main.async {
                if let r { self.repoChoices = r } else if self.repoChoices == nil { self.repoError = "GitHub gave no list. Is gh installed and signed in (gh auth login)? You can still type owner/name." }
            }
        }
    }

    // MARK: the demo

    nonisolated static let demoRepos = ["acme/pebble-puzzles", "acme/shopfront", "acme/harbor-api", "acme/payroll", "acme/website", "acme/docs"]
    /// The demo's department: made-up pull requests in every state; nothing is fetched or posted.
    nonisolated static func demoReviews(_ folder: URL) -> ReviewCenter {
        let c = ReviewCenter(runner: demoHeartbeat, folder: folder), now = Date(), h = String(repeating: "a", count: 40)
        c.tool = { _, args in
            let o: [String: Any] = args.contains("POST") ? ["html_url": "https://github.com/acme/shopfront/pull/42"] : ["state": "OPEN", "headRefOid": h]
            return .init(status: 0, out: (try? JSONSerialization.data(withJSONObject: o)) ?? Data())
        }
        var l = ReviewLedger()
        func item(_ repo: String, _ n: Int, _ title: String, _ who: String, _ s: ReviewItem.State, ago: Double, why: String? = nil, rounds: Int = 0, summary: String? = nil, findings: [ReviewFinding] = [], cost: Double? = nil, closed: Bool = false) -> ReviewItem {
            ReviewItem(repo: "acme/" + repo, number: n, title: title, author: who, url: "https://github.com/acme/\(repo)/pull/\(n)", head: h, state: s, why: why, at: now.addingTimeInterval(-ago * 60),
                       rounds: rounds, reviewedHead: rounds > 0 ? h : nil, summary: summary, findings: findings, costUSD: cost, closed: closed)
        }
        l.items = [
            item("pebble-puzzles", 118, "Sharper hint arrows on small boards", "sam", .reviewing, ago: 1),
            item("harbor-api", 77, "Retry a failed webhook with backoff", "robin", .queued, ago: 4),
            item("shopfront", 42, "Average the basket price per item", "sam", .posted, ago: 38, rounds: 1,
                 summary: "Shows the average price per item under the basket. The sum is right, but an empty basket divides by zero.",
                 findings: [.init(file: "src/basket/total.ts", line: 31, severity: "must", title: "An empty basket shows NaN", body: "With no items the count is 0, so the average is NaN and the line under the basket reads “NaN each”. Return early when there are no items.", rule: "empty-list"),
                            .init(file: "src/basket/total.test.ts", line: 12, severity: "should", title: "The new test never checks the average", body: "It only checks that the line is there, so a wrong average still passes. Compare the number.", rule: "test-proves-it")], cost: 0.61),
            item("harbor-api", 74, "Bump the date library", "dependabot", .noted, ago: 300, why: "opened by a bot"),
            item("shopfront", 40, "Keep the filter when you go back", "robin", .posted, ago: 1500, rounds: 2, summary: "Keeps the filter in the address, so Back restores it. What round 1 found is solved.", cost: 0.94, closed: true),
        ]
        l.started = [now.addingTimeInterval(-60), now.addingTimeInterval(-2280)]
        c.setLedger(l)
        return c
    }
}
