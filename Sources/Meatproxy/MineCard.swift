import SwiftUI
import FactoryCore
import FactoryCollector

/// The mine in the inspector: the weekly dig (when, what it cost, Dig now and its log), the proposals that wait for
/// you, and the lessons you kept with how often their correction still comes back.
struct MineCard: View {
    @EnvironmentObject private var model: AppModel
    var body: some View {
        let ledger = model.mineLedger, st = model.mineState, settings = model.projectSettings.mine, digging = model.mineDigging
        let open = model.world.mine?.factory?.openDecisions ?? []
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    PixelIcon("pick", color: .inkText)
                    Text("Weekly dig").font(.s15b).foregroundStyle(Color.inkText)
                    Spacer(minLength: 0)
                    if digging { Tag("Digging", tone: .work, icon: "dot") } else if !settings.enabled { Tag("Off") }
                }
                Text(Self.status(settings, state: st, ledger: ledger)).font(.s13).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
                if !digging, let said = ledger.digs.last?.summary {
                    Text("“\(said)”").font(.s13).foregroundStyle(Color.inkText).fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel("The last dig said: \(said)")
                }
                Text(digging ? "Digging now: it reads this week's digest and writes what it finds as proposals."
                                : "Reads a week of your sessions in your factories and saved projects for corrections you keep giving and places where agents got stuck, and proposes at most \(settings.maxProposals) changes to your agents' instructions, each with its evidence. Nothing changes without your yes.")
                    .font(.s13).foregroundStyle(Color.inkText).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    Button { model.digNow() } label: { SpelLabel(digging ? "Digging" : "Dig now", icon: "play") }
                        .buttonStyle(SpelButtonStyle(kind: .secondary, size: .s)).disabled(digging)
                        .help("Digs through this week's sessions now, at most \(ProjectCost.format(settings.budgetUSD))")
                    if st.last != nil || digging {
                        Button { model.watchRun(root: model.heartbeats.mineFolder.path, name: "The mine") } label: { SpelLabel("Log", icon: "log") }
                            .buttonStyle(SpelButtonStyle(kind: .secondary, size: .s)).help("The last dig's log, in the terminal")
                    }
                    Spacer(minLength: 0)
                    Button { model.settingsPage = "general"; model.settingsOpen = true } label: { PixelIcon("gear", color: .inkText) }
                        .buttonStyle(SpelButtonStyle(kind: .secondary, size: .s, square: true))
                        .help("When it digs and what it may spend: Settings › General").accessibilityLabel("Mine settings")
                }
            }
            .spelCard()

            if !open.isEmpty {
                SectionHead("Proposals · \(open.count)", icon: "bang")
                ForEach(open) { d in
                    Button { model.controller.select(decision: d.id, in: World.mineID) } label: {
                        HStack(alignment: .top, spacing: 8) {
                            QuestMarker(glyph: "pick", size: 20)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(d.title).font(.s13m).foregroundStyle(Color.inkText).multilineTextAlignment(.leading).lineLimit(2)
                                if let t = d.target { Text((t as NSString).abbreviatingWithTildeInPath).font(.s12).foregroundStyle(Color.muted).lineLimit(1).truncationMode(.middle) }
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(10).frame(maxWidth: .infinity, alignment: .leading).spelWell(pad: 0).contentShape(Rectangle())
                    }
                    .buttonStyle(CardPressStyle())
                }
            }

            let kept = ledger.kept
            SectionHead("Lessons kept · \(kept.count)", icon: "check")
            if kept.isEmpty {
                Text("None yet. A lesson you say yes to shows here, with how often its correction still comes back.")
                    .font(.s13).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(alignment: .leading, spacing: 8) { ForEach(kept, id: \.id) { LessonRow(lesson: $0) } }
            }
            Text("Once a week, while it is on, excerpts of those sessions go to Claude with secrets and e-mail addresses taken out. Digests are kept four weeks.")
                .font(.s12).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
        }
    }

    /// "Sundays 22:00 · last dig 2 days ago: 23 sessions, 2 proposals, $1.84"
    static func status(_ s: MineSettings, state: HeartbeatState, ledger: MineLedger) -> String {
        var parts = [s.enabled ? "\(s.summary) · \(s.model.capitalized)" : "Off: switch it on in Settings › General"]
        if let d = ledger.digs.last {
            let what = d.proposals == 1 ? "1 proposal" : "\(d.proposals) proposals"
            parts.append("last dig \(d.at.ago): \(d.sessions) sessions, \(what)" + (d.costUSD.map { ", " + ProjectCost.format($0) } ?? ""))
        } else if let last = state.last, last.outcome != .running {
            parts.append("last dig \(last.started.ago): \(last.detail ?? last.outcome.rawValue)")
        }
        if s.enabled, !state.running, let n = state.next { parts.append("next " + HeartbeatCard.when(n)) }
        return parts.joined(separator: " · ")
    }
}

/// A kept lesson: what it says, and how often its correction came up before and in the latest dig.
private struct LessonRow: View {
    let lesson: MineLedger.Lesson
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(lesson.title).font(.s13m).foregroundStyle(Color.inkText).fixedSize(horizontal: false, vertical: true)
                Text(line).font(.s12.monospacedDigit()).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 6)
            tag
        }
        .padding(10).frame(maxWidth: .infinity, alignment: .leading).spelWell(pad: 0)
        .accessibilityElement(children: .combine)
        .help(lesson.target)
    }
    private var line: String {
        guard let ba = lesson.beforeAfter else { return "Came up in \(lesson.seen.values.first ?? 0) sessions · counted from the next dig" }
        return "Came up in \(ba.before) sessions before · \(ba.after) in the last dig"
    }
    @ViewBuilder private var tag: some View {
        if let ba = lesson.beforeAfter {
            if ba.after == 0 { Tag("Gone", tone: .done) }
            else if ba.after < ba.before { Tag("−\(Int((Double(ba.before - ba.after) / Double(max(ba.before, 1)) * 100).rounded()))%", tone: .done) }
            else { Tag("Still comes back", tone: .warn) }
        } else { Tag("New") }
    }
}

/// A lesson's change: the file it goes into, then the lines added (+) and taken out (−).
struct ChangeBlock: View {
    let target: String?
    let change: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let target {
                HStack(spacing: 6) {
                    PixelIcon("folder", color: .muted, size: 9)
                    Text((target as NSString).abbreviatingWithTildeInPath).font(.mono).foregroundStyle(Color.inkText).lineLimit(1).truncationMode(.middle)
                }
                .help(target)
            }
            VStack(alignment: .leading, spacing: 2) {
                ForEach(Array(lines.enumerated()), id: \.offset) { _, l in
                    HStack(alignment: .top, spacing: 6) {
                        Text(l.added ? "+" : "−").font(.mono).foregroundStyle(l.added ? Color.done : Color.stuck).frame(width: 10)
                        Text(l.text).font(.mono).foregroundStyle(Color.inkText).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel((l.added ? "Added: " : "Removed: ") + l.text)
                }
            }
            .padding(10).frame(maxWidth: .infinity, alignment: .leading).spelWell(pad: 0)
        }
    }
    private var lines: [(added: Bool, text: String)] {
        change.components(separatedBy: .newlines).compactMap { raw in
            let l = raw.trimmingCharacters(in: .whitespaces)
            if l.hasPrefix("+ ") { return (true, String(l.dropFirst(2))) }
            if l.hasPrefix("- ") { return (false, String(l.dropFirst(2))) }
            return l.isEmpty ? nil : (true, l)
        }
    }
}

/// The mine in Settings › General: on or off, when it digs, what it may spend, how many proposals, which model.
struct MineSettingsCard: View {
    @EnvironmentObject private var model: AppModel
    private static let days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
    var body: some View {
        let m = model.projectSettings.mine
        RowCard(title: "The mine") {
            SwitchRow("Weekly dig for lessons", "Once a week a model reads your sessions in your factories and saved projects, and proposes changes to your agents' instructions. You say yes or no to each one.",
                      isOn: Binding(get: { m.enabled }, set: { v in model.setMine { $0.enabled = v } }))
            if m.enabled {
                RowDivider()
                FieldRow(title: "Day", text: "Its digest covers the seven days before.") {
                    LiftedSegments(items: (1...7).map { .init(id: $0, title: Self.days[$0 - 1]) }, selected: m.weekday, size: .s) { d in model.setMine { $0.weekday = d } }
                        .accessibilityLabel("Day of the dig")
                }
                RowDivider()
                FieldRow(title: "Time", text: "A dig missed while the Mac slept runs when Meatproxy is back.") {
                    LiftedSegments(items: [7, 12, 18, 22].map { .init(id: $0, title: String(format: "%02d:00", $0)) }, selected: m.hour, size: .s) { h in model.setMine { $0.hour = h } }
                        .accessibilityLabel("Time of the dig")
                }
                RowDivider()
                FieldRow(title: "At most per dig", text: "At API list price; the dig stops there.") {
                    LiftedSegments(items: [2.0, 5, 10].map { .init(id: $0, title: ProjectCost.format($0)) }, selected: m.budgetUSD, size: .s) { b in model.setMine { $0.budgetUSD = b } }
                        .accessibilityLabel("Budget per dig")
                }
                RowDivider()
                FieldRow(title: "Proposals", text: "At most this many a week, the most useful first.") {
                    LiftedSegments(items: [1, 3, 5].map { .init(id: $0, title: "\($0)") }, selected: m.maxProposals, size: .s) { n in model.setMine { $0.maxProposals = n } }
                        .accessibilityLabel("Proposals per week")
                }
                RowDivider()
                FieldRow(title: "Model", text: "Claude Code, reading only the digest.") {
                    LiftedSegments(items: ["haiku", "sonnet", "opus"].map { .init(id: $0, title: $0.capitalized) }, selected: m.model, size: .s) { v in model.setMine { $0.model = v } }
                        .accessibilityLabel("Model")
                }
            }
        }
    }
}
