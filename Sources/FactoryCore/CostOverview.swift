import Foundation

/// One model's part of the cost (W-001): at list price, with the tokens no price was known for.
public struct ModelCost: Hashable, Sendable {
    public var name: String
    public var usd: Double
    public var tokens: Int
    public var unpricedTokens: Int
    public init(name: String, usd: Double = 0, tokens: Int = 0, unpricedTokens: Int = 0) {
        self.name = name; self.usd = usd; self.tokens = tokens; self.unpricedTokens = unpricedTokens
    }
    /// a model without a known price: its tokens count, its dollars cannot
    public var isUnpriced: Bool { unpricedTokens > 0 && usd == 0 }
    /// its part of a total in dollars, 0 to 1
    public func share(of total: Double) -> Double { total > 0 ? min(1, usd / total) : 0 }
}

/// What all agent work cost at API list prices (D61, W-001): the whole campus today, in the last 7 days and the last
/// 30, and the week and the month split per model.
public struct CostOverview: Hashable, Sendable {
    public var today: Double = 0, week: Double = 0, month: Double = 0
    public var unpricedWeek = 0, unpricedMonth = 0
    public var weekModels: [ModelCost] = []
    public var monthModels: [ModelCost] = []
    public init() {}
}

extension ApiPrices {
    /// The name a model's sums are kept under: the price table's fragment ("opus-5-5", so "claude-opus-5-5" and
    /// "claude-opus-5-5[1m]" are one), or the model's own name when it has no price.
    public static func modelKey(_ model: String) -> String {
        let m = model.lowercased()
        if let hit = table.first(where: { m.contains($0.0) }) { return hit.0 }
        return m.isEmpty ? "unknown" : m
    }

    /// "opus-5-5" gives "Opus 5.5", "gpt-6.1-sol" gives "GPT-6.1 Sol"; an unpriced model keeps its own name
    public static func displayName(_ key: String) -> String {
        guard table.contains(where: { $0.0 == key }) else { return key }
        let parts = key.split(separator: "-").map(String.init)
        if parts.first == "gpt" {
            return (["GPT-" + (parts.dropFirst().first ?? "")] + parts.dropFirst(2).map(\.capitalized)).joined(separator: " ")
        }
        let rest = Array(parts.dropFirst())
        let digits = rest.filter { $0.allSatisfy(\.isNumber) }.joined(separator: ".")
        let words = rest.filter { !$0.allSatisfy(\.isNumber) }.map(\.capitalized)
        return ([parts[0].capitalized + (digits.isEmpty ? "" : " " + digits)] + words).joined(separator: " ")
    }
}
