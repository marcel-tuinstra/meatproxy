import SwiftUI
import AppKit
import FactoryCore

// W-001: what all agent work cost at API list price (D61), in the top bar. Blocky and game-like (D32, D80): boxes only,
// a hover on the meter, a short drop-down, Esc closes it. An estimate, not an invoice.

/// A plain box: a flat face, a 2 pt edge and a hard plinth under it. No rounded shapes.
private struct BoxFrame: ViewModifier {
    var fill: Color = .panel
    var edge: Color = .divider
    func body(content: Content) -> some View {
        content
            .background(fill)
            .overlay(Rectangle().strokeBorder(edge, lineWidth: 2))
            .background(Rectangle().fill(Color.plinth).offset(y: 4))
    }
}

/// The meter in the top bar: this week's total at list price. A click drops the detail panel down under it.
struct CostMeter: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hover = false

    var body: some View {
        let week = ProjectCost.format(model.costOverview.week)
        Button { model.costOpen.toggle() } label: { label(week) }
            .buttonStyle(.plain)
            .onHover { hover = $0 }
            .help("What all work cost this week at API list price (\(ApiPrices.asOf)). An estimate, not an invoice.")
            .accessibilityLabel("Cost this week, \(week), at API list price")
            .accessibilityHint("Shows the cost per model")
            .overlay(alignment: .topTrailing) { if model.costOpen { dropDown } }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: hover)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: model.costOpen)
    }

    private func label(_ week: String) -> some View {
        HStack(spacing: 8) {
            PixelIcon("pulse", color: hover || model.costOpen ? .inkText : .muted)
            Text(week).font(.s15b.monospacedDigit()).foregroundStyle(Color.inkText)
            Text("7 d").font(.spel(11, weight: .semibold)).foregroundStyle(Color.muted)
        }
        .padding(.horizontal, 12).frame(height: Shell.bar)
        .modifier(BoxFrame(fill: hover || model.costOpen ? .raised : .panel, edge: hover || model.costOpen ? .inputEdge : .divider))
        .contentShape(Rectangle())
    }

    private var dropDown: some View {
        CostPanel()
            .fixedSize(horizontal: false, vertical: true)
            .offset(y: Shell.bar + 10)
            .transition(.slide(from: .top, reduce: reduceMotion))
            .zIndex(5)
    }
}

/// The drop-down: today, the week and the month, and a row per model with its cost and share.
struct CostPanel: View {
    @EnvironmentObject private var model: AppModel
    @State private var month = false

    private var o: CostOverview { model.costOverview }
    private var rows: [ModelCost] { month ? o.monthModels : o.weekModels }
    private var total: Double { month ? o.month : o.week }
    private var unpriced: Int { month ? o.unpricedMonth : o.unpricedWeek }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            totals
            periodSwitch
            modelList
            note
            // Esc closes it (the HUD's own Esc stands aside while it is open)
            Button("") { model.costOpen = false }.keyboardShortcut(.escape, modifiers: []).opacity(0).frame(width: 0, height: 0).accessibilityHidden(true)
        }
        .padding(16).frame(width: 340)
        .modifier(BoxFrame())
        .accessibilityElement(children: .contain).accessibilityLabel("Cost per model")
        .accessibilityAddTraits(.isModal)
    }

    private var header: some View {
        HStack {
            Text("Cost at list price").font(.s15b).foregroundStyle(Color.inkText)
            Spacer(minLength: 0)
            Button { model.costOpen = false } label: { PixelIcon("close", color: .muted) }
                .buttonStyle(.plain).help("Close (Esc)").accessibilityLabel("Close")
        }
    }

    private var totals: some View {
        HStack(spacing: 8) {
            Total(title: "Today", value: o.today)
            Total(title: "This week", value: o.week)
            Total(title: "This month", value: o.month)
        }
    }

    private var periodSwitch: some View {
        HStack(spacing: 8) {
            PeriodButton(title: "Week", on: !month) { month = false }
            PeriodButton(title: "Month", on: month) { month = true }
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder private var modelList: some View {
        if rows.isEmpty {
            Text("Nothing yet.").font(.s13).foregroundStyle(Color.muted)
        } else {
            VStack(spacing: 6) { ForEach(rows, id: \.name) { ModelRow(cost: $0, total: total) } }
        }
    }

    @ViewBuilder private var note: some View {
        if unpriced > 0 {
            Text("\(unpriced.formatted()) tokens of models without a known price are not in these sums.")
                .font(.s13).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
        }
        Text("An estimate at API list prices of \(ApiPrices.asOf), not an invoice.")
            .font(.s13).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true)
    }
}

private struct Total: View {
    let title: String
    let value: Double
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.spel(11, weight: .semibold)).foregroundStyle(Color.muted).lineLimit(1)
            Text(ProjectCost.format(value)).font(.s15b.monospacedDigit()).foregroundStyle(Color.inkText).lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(8).frame(maxWidth: .infinity, alignment: .leading)
        .modifier(BoxFrame(fill: .well))
        .accessibilityElement(children: .combine)
    }
}

private struct PeriodButton: View {
    let title: String
    let on: Bool
    let action: () -> Void
    @State private var hover = false
    var body: some View {
        Button(action: action) {
            Text(title).font(.s13b).foregroundStyle(on ? Color.onSignal : Color.inkText)
                .padding(.horizontal, 12).frame(height: 28)
                .background(on ? Color.lit : (hover ? Color.raised : Color.surface))
                .overlay(Rectangle().strokeBorder(on ? Color.litLedge : Color.border, lineWidth: 2))
        }
        .buttonStyle(.plain).onHover { hover = $0 }
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// One model: its name, what it cost, its share, and a bar of that share.
private struct ModelRow: View {
    let cost: ModelCost
    let total: Double
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text(cost.name).font(.s13).foregroundStyle(Color.inkText).lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 0)
                Text(cost.isUnpriced ? "no price" : ProjectCost.format(cost.usd)).font(.s13m.monospacedDigit()).foregroundStyle(Color.inkText)
                Text(cost.isUnpriced ? "" : share).font(.s13m.monospacedDigit()).foregroundStyle(Color.muted).frame(width: 44, alignment: .trailing)
            }
            Bar(fraction: cost.share(of: total))
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(cost.name), \(cost.isUnpriced ? "no known price" : ProjectCost.format(cost.usd) + ", " + share)")
    }
    private var share: String { "\(Int((cost.share(of: total) * 100).rounded())) %" }
}

private struct Bar: View {
    let fraction: Double
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Rectangle().fill(Color.well)
                Rectangle().fill(Color.working).frame(width: max(fraction > 0 ? 2 : 0, g.size.width * fraction))
            }
        }
        .frame(height: 6)
    }
}
