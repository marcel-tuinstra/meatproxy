import Foundation
import Testing
@testable import FactoryCollector
import FactoryCore

/// D61: what work would have cost at API prices. Made-up session files only.
@Suite struct CostTests {
    private func tempHome() throws -> URL {
        let u = FileManager.default.temporaryDirectory.appendingPathComponent("meatproxy-cost-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }

    private func write(_ lines: [[String: Any]], to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let text = try lines.map { String(decoding: try JSONSerialization.data(withJSONObject: $0), as: UTF8.self) }.joined(separator: "\n") + "\n"
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    private func append(_ lines: [[String: Any]], to url: URL) throws {
        let fh = try FileHandle(forWritingTo: url); defer { try? fh.close() }
        try fh.seekToEnd()
        for l in lines { try fh.write(contentsOf: try JSONSerialization.data(withJSONObject: l)); try fh.write(contentsOf: Data([10])) }
    }

    private var stamp: String { ISO8601DateFormatter().string(from: Date()) }

    private func claudeMessage(_ id: String, model: String = "claude-opus-5-5", input: Int = 0, write: Int = 0, write1h: Int = 0, read: Int = 0, output: Int = 0) -> [String: Any] {
        ["type": "assistant", "cwd": "/demo/shopfront", "timestamp": stamp,
         "message": ["id": id, "model": model,
                     "usage": ["input_tokens": input, "cache_creation_input_tokens": write, "cache_read_input_tokens": read, "output_tokens": output,
                               "cache_creation": ["ephemeral_5m_input_tokens": write - write1h, "ephemeral_1h_input_tokens": write1h]]]]
    }

    @Test func claudePricesFollowTheModelTable() {
        // Opus 5.5: $4 in, $20 out, $0.20 cache read, writes 1.25× and 2× input
        let u = TokenUsage(input: 1_000_000, cacheWriteShort: 1_000_000, cacheWriteLong: 1_000_000, cacheRead: 1_000_000, output: 1_000_000)
        #expect(abs(ApiPrices.cost(model: "claude-opus-5-5", u)! - (4 + 5 + 8 + 0.2 + 20)) < 1e-9)
        // the most specific name wins: Opus 5 is not Opus 5.5
        #expect(ApiPrices.cost(model: "claude-opus-5", TokenUsage(input: 1_000_000)) == 5)
        #expect(ApiPrices.cost(model: "claude-sonnet-5-5[1m]", TokenUsage(output: 1_000_000)) == 10)
        // fast mode is twice the price
        #expect(ApiPrices.cost(model: "claude-opus-5-5", TokenUsage(output: 1_000_000, fast: true)) == 40)
        // an unknown model is unpriced, never free
        #expect(ApiPrices.cost(model: "codex-auto-review", TokenUsage(input: 10)) == nil)
    }

    @Test func longContextUsesTheDearerRate() {
        // GPT-6.1 Sol above 272K input: $4 in instead of $2
        let short = TokenUsage(input: 200_000)
        #expect(abs(ApiPrices.cost(model: "gpt-6.1-sol", short)! - 0.4) < 1e-9)
        #expect(abs(ApiPrices.cost(model: "gpt-6.1-sol", short, prompt: 300_000)! - 0.8) < 1e-9)
        // GPT-6.2 Sol is priced like 6.1 Sol, GPT-6.1 Terra at half
        #expect(abs(ApiPrices.cost(model: "gpt-6.2-sol", short, prompt: 300_000)! - 0.8) < 1e-9)
        #expect(abs(ApiPrices.cost(model: "gpt-6.1-terra", TokenUsage(input: 100_000, output: 1_000_000))! - 5.1) < 1e-9)
        // Haiku 5.5 above 100K
        #expect(abs(ApiPrices.cost(model: "claude-haiku-5-5", TokenUsage(input: 150_000))! - 0.075) < 1e-9)
    }

    @Test func claudeSessionCountsEachMessageOnceAndKeepsReadingNewLines() throws {
        let home = try tempHome()
        let file = home.appendingPathComponent(".claude/projects/-demo-shopfront/aaaaaaaa-0000-0000-0000-000000000001.jsonl")
        // one API message is written as two lines with the same id: count it once
        try write([["type": "user", "cwd": "/demo/shopfront", "timestamp": stamp],
                   claudeMessage("msg_1", output: 1_000_000), claudeMessage("msg_1", output: 1_000_000)], to: file)
        let ledger = CostLedger(home: home, store: nil)
        ledger.update()
        var c = ledger.costs { c, _ in c }["/demo/shopfront"]
        #expect(abs((c?.today ?? 0) - 20) < 1e-9)
        // appended lines are read on the next pass, the old ones not again
        try append([claudeMessage("msg_2", input: 1_000_000)], to: file)
        ledger.update()
        c = ledger.costs { c, _ in c }["/demo/shopfront"]
        #expect(abs((c?.today ?? 0) - 24) < 1e-9)
        #expect(abs((c?.week ?? 0) - 24) < 1e-9)
    }

    @Test func subAgentsCountForTheirSessionsFolder() throws {
        let home = try tempHome()
        let sub = home.appendingPathComponent(".claude/projects/-demo-shopfront/aaaaaaaa-0000-0000-0000-000000000002/subagents/agent-1.jsonl")
        try write([claudeMessage("msg_s", model: "claude-sonnet-5-5", output: 1_000_000)], to: sub)
        let ledger = CostLedger(home: home, store: nil)
        ledger.update()
        #expect(abs((ledger.costs { c, _ in c }["/demo/shopfront"]?.today ?? 0) - 10) < 1e-9)
    }

    @Test func codexCountsTheGrowthOfItsTotalsOnce() throws {
        let home = try tempHome()
        let f = DateFormatter(); f.dateFormat = "yyyy/MM/dd"
        let file = home.appendingPathComponent(".codex/sessions/\(f.string(from: Date()))/rollout-demo.jsonl")
        func count(_ input: Int, cached: Int, output: Int) -> [String: Any] {
            ["type": "event_msg", "timestamp": stamp, "payload": ["type": "token_count", "info": [
                "total_token_usage": ["input_tokens": input, "cached_input_tokens": cached, "cache_write_input_tokens": 0, "output_tokens": output],
                "last_token_usage": ["input_tokens": 1000]]]]
        }
        try write([["type": "session_meta", "timestamp": stamp, "payload": ["cwd": "/demo/harbor-api"]],
                   ["type": "turn_context", "timestamp": stamp, "payload": ["cwd": "/demo/harbor-api", "model": "gpt-6.1-sol"]],
                   count(100_000, cached: 0, output: 0),
                   count(100_000, cached: 0, output: 0),          // the same count again: nothing new
                   count(200_000, cached: 100_000, output: 10_000)], to: file)
        let ledger = CostLedger(home: home, store: nil)
        ledger.update()
        // 100K uncached ($0.20) + 100K cached ($0.01) + 10K out ($0.10), all under the long-context line
        #expect(abs((ledger.costs { c, _ in c }["/demo/harbor-api"]?.today ?? 0) - 0.31) < 1e-9)
    }

    @Test func unknownModelsAreUnpricedAndTheSumsSurviveARestart() throws {
        let home = try tempHome(), store = home.appendingPathComponent("ledger.json")
        let file = home.appendingPathComponent(".claude/projects/-demo-tide/aaaaaaaa-0000-0000-0000-000000000003.jsonl")
        try write([claudeMessage("m1", model: "claude-future-9", output: 500), claudeMessage("m2", output: 1_000_000)], to: file)
        CostLedger(home: home, store: store).update()
        let again = CostLedger(home: home, store: store)
        let c = again.costs { _, _ in "/demo/tide" }["/demo/tide"]
        #expect(abs((c?.month ?? 0) - 20) < 1e-9)
        #expect(c?.unpricedTokens == 500)
    }

    // MARK: W-001, the cost overview per model

    private func codexFile(_ home: URL, model: String, input: Int, output: Int) throws {
        let f = DateFormatter(); f.dateFormat = "yyyy/MM/dd"
        let file = home.appendingPathComponent(".codex/sessions/\(f.string(from: Date()))/rollout-\(UUID().uuidString).jsonl")
        let count: [String: Any] = ["type": "event_msg", "timestamp": stamp, "payload": ["type": "token_count", "info": [
            "total_token_usage": ["input_tokens": input, "cached_input_tokens": 0, "cache_write_input_tokens": 0, "output_tokens": output],
            "last_token_usage": ["input_tokens": 1000]]]]
        try write([["type": "session_meta", "timestamp": stamp, "payload": ["cwd": "/demo/harbor-api"]],
                   ["type": "turn_context", "timestamp": stamp, "payload": ["cwd": "/demo/harbor-api", "model": model]], count], to: file)
    }

    @Test func overviewSumsPerModelForClaudeAndCodex() throws {
        let home = try tempHome()
        let a = home.appendingPathComponent(".claude/projects/-demo-shopfront/aaaaaaaa-0000-0000-0000-000000000010.jsonl")
        let b = home.appendingPathComponent(".claude/projects/-demo-tide/aaaaaaaa-0000-0000-0000-000000000011.jsonl")
        // two folders, one model: it is one row; "[1m]" is the same model
        try write([claudeMessage("a1", output: 1_000_000), claudeMessage("a2", model: "claude-sonnet-5-5", output: 1_000_000)], to: a)
        try write([claudeMessage("b1", model: "claude-opus-5-5[1m]", output: 500_000)], to: b)
        try codexFile(home, model: "gpt-6.1-sol", input: 100_000, output: 10_000)
        let ledger = CostLedger(home: home, store: nil)
        ledger.update()
        let o = ledger.overview()
        // Opus 5.5: 20 + 10; Sonnet 5.5: 10; GPT-6.1 Sol: 0.2 + 0.1
        #expect(o.weekModels.map(\.name) == ["Opus 5.5", "Sonnet 5.5", "GPT-6.1 Sol"])
        #expect(abs(o.weekModels[0].usd - 30) < 1e-9)
        #expect(abs(o.weekModels[1].usd - 10) < 1e-9)
        #expect(abs(o.weekModels[2].usd - 0.3) < 1e-9)
        #expect(abs(o.week - 40.3) < 1e-9 && abs(o.today - 40.3) < 1e-9 && abs(o.month - 40.3) < 1e-9)
        #expect(abs(o.weekModels[0].share(of: o.week) - 30 / 40.3) < 1e-9)
        // the per-model rows add up to the per-floor sums
        let floors = ledger.costs { c, _ in c }.values.reduce(0) { $0 + $1.month }
        #expect(abs(floors - o.month) < 1e-9)
    }

    @Test func weekAndMonthWindows() throws {
        let home = try tempHome()
        try write([claudeMessage("w1", output: 1_000_000)],
                  to: home.appendingPathComponent(".claude/projects/-demo-shopfront/aaaaaaaa-0000-0000-0000-000000000012.jsonl"))
        let ledger = CostLedger(home: home, store: nil)
        ledger.update()
        let now = Date()
        func overview(daysLater d: Double) -> CostOverview { ledger.overview(now: now.addingTimeInterval(d * 86_400)) }
        #expect(abs(overview(daysLater: 0).today - 20) < 1e-9)
        // 6 days on it is still in the week, 7 days on only in the month, 30 days on in neither
        #expect(abs(overview(daysLater: 6).week - 20) < 1e-9)
        #expect(overview(daysLater: 7).today == 0 && overview(daysLater: 7).week == 0 && overview(daysLater: 7).weekModels.isEmpty)
        #expect(abs(overview(daysLater: 7).month - 20) < 1e-9 && overview(daysLater: 7).monthModels.count == 1)
        #expect(overview(daysLater: 30).month == 0 && overview(daysLater: 30).monthModels.isEmpty)
    }

    @Test func unpricedModelsCountTokensNotDollars() throws {
        let home = try tempHome()
        try write([claudeMessage("u1", model: "claude-future-9", output: 500), claudeMessage("u2", output: 1_000_000)],
                  to: home.appendingPathComponent(".claude/projects/-demo-tide/aaaaaaaa-0000-0000-0000-000000000013.jsonl"))
        try codexFile(home, model: "", input: 2_000, output: 0)
        let ledger = CostLedger(home: home, store: nil)
        ledger.update()
        let o = ledger.overview()
        #expect(abs(o.week - 20) < 1e-9)
        #expect(o.unpricedWeek == 2_500 && o.unpricedMonth == 2_500)
        let future = o.weekModels.first { $0.name == "claude-future-9" }
        #expect(future?.isUnpriced == true && future?.usd == 0 && future?.tokens == 500)
        #expect(o.weekModels.first { $0.name == "unknown" }?.isUnpriced == true)
        #expect(o.weekModels.first?.name == "Opus 5.5")
    }

    @Test func aStoreFromBeforePerModelSumsIsReadAgainWithoutDoubleCounting() throws {
        let home = try tempHome(), store = home.appendingPathComponent("ledger.json")
        let file = home.appendingPathComponent(".claude/projects/-demo-tide/aaaaaaaa-0000-0000-0000-000000000014.jsonl")
        try write([claudeMessage("m1", output: 1_000_000)], to: file)
        let size = try FileManager.default.attributesOfItem(atPath: file.path)[.size] as! NSNumber
        // version 1: per-day totals only, and the file already read to its end
        let day = CostLedger.dayKey(Date())
        let old: [String: Any] = ["version": 1, "files": [file.path: [
            "offset": size, "size": size, "codex": false, "cwd": "/demo/tide", "totals": [String: Int](),
            "days": [day: ["usd": 20.0, "tokens": 1_000_000, "unpricedTokens": 0]]]]]
        try JSONSerialization.data(withJSONObject: old).write(to: store)
        let ledger = CostLedger(home: home, store: store)
        // before the first pass the old history still answers
        #expect(abs((ledger.costs { _, _ in "t" }["t"]?.month ?? 0) - 20) < 1e-9)
        #expect(ledger.overview().monthModels.isEmpty)
        ledger.update()
        // after it the file is read again: the per-day and per-model sums agree and nothing is counted twice
        #expect(abs((ledger.costs { _, _ in "t" }["t"]?.month ?? 0) - 20) < 1e-9)
        #expect(abs(ledger.overview().month - 20) < 1e-9 && ledger.overview().monthModels.first?.name == "Opus 5.5")
        // and the new store reloads with its per-model sums, not read again
        let again = CostLedger(home: home, store: store)
        #expect(abs(again.overview().month - 20) < 1e-9)
        again.update()
        #expect(abs(again.overview().month - 20) < 1e-9)
    }

    @Test func aModelThatGotAPriceIsReadAgainTheRestKeepsItsSums() throws {
        let home = try tempHome(), store = home.appendingPathComponent("ledger.json")
        let terra = home.appendingPathComponent(".claude/projects/-demo-tide/aaaaaaaa-0000-0000-0000-000000000015.jsonl")
        let opus = home.appendingPathComponent(".claude/projects/-demo-tide/aaaaaaaa-0000-0000-0000-000000000016.jsonl")
        try write([claudeMessage("t1", model: "gpt-6.1-terra", output: 1_000_000)], to: terra)
        try write([claudeMessage("o1", output: 1_000_000)], to: opus)
        func state(_ url: URL, _ day: [String: Any], model: String) throws -> [String: Any] {
            let size = try FileManager.default.attributesOfItem(atPath: url.path)[.size] as! NSNumber
            return ["offset": size, "size": size, "codex": false, "cwd": "/demo/tide", "totals": [String: Int](),
                    "days": [CostLedger.dayKey(Date()): day], "modelDays": [CostLedger.dayKey(Date()): [model: day]]]
        }
        // summed under a price table without Terra: its tokens unpriced; the Opus file marked at $99 to see it is not read again
        // keyed the way the ledger finds the files: a first pass says (the temporary folder sits behind a symlink)
        let probe = home.appendingPathComponent("probe.json")
        CostLedger(home: home, store: probe).update()
        let keys = try (JSONSerialization.jsonObject(with: Data(contentsOf: probe)) as! [String: Any])["files"] as! [String: Any]
        func key(_ url: URL) -> String { keys.keys.first { $0.hasSuffix(url.lastPathComponent) }! }
        let old: [String: Any] = ["version": 2, "prices": "opus-5-5", "files": [
            key(terra): try state(terra, ["usd": 0.0, "tokens": 1_000_000, "unpricedTokens": 1_000_000], model: "gpt-6.1-terra"),
            key(opus): try state(opus, ["usd": 99.0, "tokens": 1_000_000, "unpricedTokens": 0], model: "opus-5-5")]]
        try JSONSerialization.data(withJSONObject: old).write(to: store)
        let ledger = CostLedger(home: home, store: store)
        ledger.update()
        let o = ledger.overview()
        // Terra: $5 a million out; the Opus file kept its own sum
        #expect(abs((o.weekModels.first { $0.name == "GPT-6.1 Terra" }?.usd ?? 0) - 5) < 1e-9)
        #expect(abs((o.weekModels.first { $0.name == "Opus 5.5" }?.usd ?? 0) - 99) < 1e-9)
        #expect(o.unpricedWeek == 0)
        // the saved store now names this table, so a restart reads nothing again
        let again = CostLedger(home: home, store: store)
        #expect(abs(again.overview().week - 104) < 1e-9)
    }

    @Test func modelNames() {
        #expect(ApiPrices.displayName(ApiPrices.modelKey("claude-opus-5-5")) == "Opus 5.5")
        #expect(ApiPrices.displayName(ApiPrices.modelKey("claude-haiku-4-5-20251001")) == "Haiku 4.5")
        #expect(ApiPrices.displayName(ApiPrices.modelKey("gpt-5.3-codex")) == "GPT-5.3 Codex")
        #expect(ApiPrices.displayName(ApiPrices.modelKey("Some-New-Model")) == "some-new-model")
    }

    @Test func formatsDollars() {
        #expect(ProjectCost.format(0) == "$0")
        #expect(ProjectCost.format(0.004) == "<$0.01")
        #expect(ProjectCost.format(12.4) == "$12.40")
        #expect(ProjectCost.format(1240) == "$1,240")
    }
}
