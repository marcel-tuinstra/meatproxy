import SwiftUI
import AppKit
import FactoryCore

// W-001: what all agent work cost at API list price (D61). The button sits in the toolbar like every other tool, and its
// panel is a side panel like Needs you and the Inspector: the same frame, head, wells, segments and meter (Spel+, D80).
// An estimate, not an invoice; while the first count runs it says so instead of showing $0.

/// "$2,830 · 7 days" in the toolbar; a click opens the panel under the bar.
struct CostButton: View {
    @EnvironmentObject private var model: AppModel
    /// a narrow window: the dollars without "7 days"
    var compact = false

    var body: some View {
        let counting = !model.costCounted && model.costOverview.week == 0
        let week = ProjectCost.format(model.costOverview.week)
        Button { model.costOpen.toggle() } label: {
            HStack(spacing: 7) {
                PixelIcon("coin", color: model.costOpen ? .onSignal : .muted)
                Text(counting ? "Counting…" : week).font(.s13b.monospacedDigit())
                if !counting && !compact { Text("7 days").font(.s12).foregroundStyle(model.costOpen ? Color.onSignal.opacity(0.7) : Color.muted) }
            }
            .padding(.leading, 9).padding(.trailing, 10).frame(height: 34)
        }
        .buttonStyle(ToolButtonStyle(on: model.costOpen))
        .help("What all work cost in the last 7 days at API list price (\(ApiPrices.asOf)). An estimate, not an invoice.")
        .accessibilityLabel(counting ? "Costs, still counting" : "Costs, \(week) in the last 7 days")
        .accessibilityValue(model.costOpen ? "Open" : "")
    }
}

/// The panel when it is open, placed under the toolbar on the side panels' top line.
struct CostDropDown: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .topTrailing) {
            if model.costOpen {
                CostPanel()
                    .frame(width: Shell.side)
                    .fixedSize(horizontal: false, vertical: true)
                    .offset(y: Shell.top - Shell.gutter)
                    .transition(.slide(from: .top, reduce: reduceMotion))
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: model.costOpen)
    }
}

/// Today, the last 7 and the last 30 days, and per model what it cost and its share.
struct CostPanel: View {
    @EnvironmentObject private var model: AppModel
    @State private var month = false

    private var o: CostOverview { model.costOverview }
    private var counting: Bool { !model.costCounted }
    private var empty: Bool { o.month == 0 && o.monthModels.isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            head
            if counting && empty {
                countingNote
            } else {
                totals
                perModel
            }
            Text("At API list prices of \(ApiPrices.asOf). An estimate, not an invoice.")
                .font(.s12).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
            // Esc closes it (the HUD's own Esc stands aside while it is open)
            Button("") { model.costOpen = false }.keyboardShortcut(.escape, modifiers: []).opacity(0).frame(width: 0, height: 0).accessibilityHidden(true)
        }
        .spelPanel()
        .accessibilityElement(children: .contain).accessibilityLabel("Costs")
        .accessibilityAddTraits(.isModal)
    }

    private var head: some View {
        HStack(spacing: 10) {
            Socket(size: 36) { PixelIcon("coin", color: .inkText) }
            VStack(alignment: .leading, spacing: 2) {
                Text("Costs").font(.s19).foregroundStyle(Color.inkText).accessibilityAddTraits(.isHeader)
                Text("All agent work, every project").font(.s12).foregroundStyle(Color.muted)
            }
            Spacer(minLength: 0)
            if counting && !empty { Tag("Updating", icon: "clock") }
            CloseButton { model.costOpen = false }
        }
    }

    private var countingNote: some View {
        VStack(alignment: .leading, spacing: 6) {
            Tag("Counting", icon: "clock")
            Text("Reading the sessions of the last 35 days. That takes a few minutes, once; after that only what is new.")
                .font(.s13).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
        }
        .spelWell(pad: 12)
    }

    private var totals: some View {
        HStack(spacing: 8) {
            Total(title: "Today", value: o.today)
            Total(title: "7 days", value: o.week)
            Total(title: "30 days", value: o.month)
        }
    }

    private var perModel: some View {
        let rows = CostRows(month ? o.monthModels : o.weekModels, total: month ? o.month : o.week)
        return VStack(alignment: .leading, spacing: 10) {
            SectionHead("Per model") {
                LiftedSegments(items: [.init(id: false, title: "7 days"), .init(id: true, title: "30 days")], selected: month, size: .s) { month = $0 }
            }
            VStack(alignment: .leading, spacing: 12) {
                if rows.priced.isEmpty && rows.unpriced.isEmpty {
                    Text("No work in this period.").font(.s13).foregroundStyle(Color.muted)
                }
                ForEach(rows.priced, id: \.name) { m in
                    Meter(label: m.name, value: "\(ProjectCost.format(m.usd)) · \(CostRows.percent(m.share(of: rows.total)))",
                          fraction: m.share(of: rows.total), tint: .inkText)
                }
                if let other = rows.other {
                    HStack {
                        Text(other.label).font(.s13).foregroundStyle(Color.muted)
                        Spacer(minLength: 6)
                        Text(ProjectCost.format(other.usd)).font(.s13m.monospacedDigit()).foregroundStyle(Color.inkText)
                    }
                    .help(other.names)
                    .accessibilityElement(children: .combine)
                }
                ForEach(rows.unpriced, id: \.name) { m in
                    HStack(spacing: 8) {
                        Text(m.name).font(.s13).foregroundStyle(Color.inkText).lineLimit(1).truncationMode(.middle)
                        Spacer(minLength: 6)
                        Tag("No price", tone: .warn)
                    }
                    .help("\(CostRows.tokens(m.unpricedTokens)) tokens of a model without a known price: not in these sums.")
                    .accessibilityElement(children: .combine)
                }
            }
            .spelWell(pad: 12)
            if rows.unpricedTokens > 0 {
                Text("\(CostRows.tokens(rows.unpricedTokens)) tokens of models without a known price are not counted.")
                    .font(.s12).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// One total in a well: what it covers above, the dollars below.
private struct Total: View {
    let title: String
    let value: Double
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Eyebrow(title)
            Text(ProjectCost.format(value)).font(.s19.monospacedDigit()).foregroundStyle(Color.inkText).lineLimit(1).minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .spelWell(pad: 10)
        .accessibilityElement(children: .combine)
    }
}

/// The model rows of a period: the ones worth a bar, the small ones together, and the ones without a price apart.
struct CostRows {
    var priced: [ModelCost] = []
    var other: (label: String, usd: Double, names: String)?
    var unpriced: [ModelCost] = []
    var unpricedTokens = 0
    let total: Double

    /// below this share a model joins "Other models" (one is never alone there)
    static let small = 0.01

    init(_ models: [ModelCost], total: Double) {
        self.total = total
        let withPrice = models.filter { !$0.isUnpriced }
        unpriced = models.filter(\.isUnpriced)
        unpricedTokens = models.reduce(0) { $0 + $1.unpricedTokens }
        let tiny = withPrice.filter { $0.share(of: total) < Self.small }
        if tiny.count >= 2 {
            priced = withPrice.filter { $0.share(of: total) >= Self.small }
            other = ("Other models · \(tiny.count)", tiny.reduce(0) { $0 + $1.usd }, tiny.map(\.name).joined(separator: ", "))
        } else {
            priced = withPrice
        }
    }

    /// "99 %", and "<1 %" rather than a 0 for something that did cost
    static func percent(_ f: Double) -> String {
        if f > 0 && f < 0.01 { return "<1 %" }
        return "\(Int((f * 100).rounded())) %"
    }

    /// 116,402,637 → "116.4M", in the app's English
    static func tokens(_ n: Int) -> String {
        let d = Double(n)
        func one(_ v: Double, _ unit: String) -> String {
            let s = String(format: "%.1f", locale: Locale(identifier: "en_US"), v)
            return (s.hasSuffix(".0") ? String(s.dropLast(2)) : s) + unit
        }
        if d >= 1e9 { return one(d / 1e9, "B") }
        if d >= 1e6 { return one(d / 1e6, "M") }
        if d >= 1e3 { return one(d / 1e3, "K") }
        return "\(n)"
    }
}
