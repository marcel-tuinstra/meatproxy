import Foundation
import Testing
@testable import FactoryCollector
@testable import FactoryCore

/// The review rules: three layers, a strict file, and what the reviewer is told. Made-up rules; nothing of yours is read.
struct ReviewRulesTests {
    static let lookup = ReviewRule(id: "unchecked-lookup", title: "A lookup is checked", severity: .must, when: "The result of a find is used without a check.", why: "Ids go stale.")
    static let tests = ReviewRule(id: "missing-test", title: "New logic has a test", when: "A new branch has no test.")
    static let tenant = ReviewRule(id: "tenant-filter", title: "Every query filters on tenant", severity: .must, paths: ["src/**/*.ts"], when: "A query has no tenantId.", not: ["The table countries."])
    private let shipped = [lookup, tests], shop = ReviewRuleBook.Scope.repo("acme/shop"), a = ReviewsTests.a
    private func folder() throws -> URL {
        let u = FileManager.default.temporaryDirectory.appendingPathComponent("sf-rules-\(UUID().uuidString)").resolvingSymlinksInPath()
        try FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }

    // MARK: layers

    @Test func theLastLayerWinsAndKeepsOnlyWhatDiffers() {
        var b = ReviewRuleBook()
        var mine = Self.lookup; mine.severity = .should
        b.set(mine, in: .everywhere, builtIn: shipped)
        var off = Self.tests; off.enabled = false
        b.set(off, in: shop, builtIn: shipped); b.set(Self.tenant, in: shop, builtIn: shipped)
        #expect(b.everywhere.change["unchecked-lookup"]?.fields == ["severity"] && b.everywhere.add.isEmpty)
        // the shipped rule gets a better text in an update: it comes through, your severity stays
        var better = Self.lookup; better.when = "Better."
        let now = b.rules(shop, builtIn: [better, Self.tests])
        #expect(now.map(\.id) == ["unchecked-lookup", "missing-test", "tenant-filter"])
        #expect(now[0].rule.when == "Better." && now[0].rule.severity == .should && now[0].changedIn == [.everywhere] && now[2].origin == .repo)
        #expect(b.active(repo: "Acme/Shop", files: ["src/a/b.ts"], builtIn: shipped).map(\.id) == ["unchecked-lookup", "tenant-filter"])
        #expect(b.active(repo: "acme/shop", files: ["README.md"], builtIn: shipped).map(\.id) == ["unchecked-lookup"])
        // another repo has none of it
        #expect(b.active(repo: "acme/api", files: ["src/a/b.ts"], builtIn: shipped).map(\.id) == ["unchecked-lookup", "missing-test"])
    }

    @Test func aResetGoesBackToTheLayerBelow() {
        var b = ReviewRuleBook(), mine = Self.lookup; mine.severity = .should
        b.set(mine, in: .everywhere, builtIn: shipped)
        var here = mine; here.title = "Here"; b.set(here, in: shop, builtIn: shipped)
        #expect(b.layer(shop).change["unchecked-lookup"]?.fields == ["title"])
        b.clear("unchecked-lookup", in: shop)
        #expect(b.rules(shop, builtIn: shipped)[0].rule == mine && b.repos.isEmpty)
        // set back by hand: nothing is kept either
        b.set(Self.lookup, in: .everywhere, builtIn: shipped)
        #expect(b == ReviewRuleBook())
        // a rule of yours that goes takes its changes in the repos with it
        b.set(Self.tenant, in: .everywhere); var off = Self.tenant; off.enabled = false; b.set(off, in: shop)
        b.clear("tenant-filter", in: .everywhere)
        #expect(b == ReviewRuleBook())
    }

    @Test func aChangeToARuleThatIsGoneIsNamed() {
        let b = ReviewRuleBook(everywhere: .init(change: ["unchekced-lookup": .init(enabled: false)]))
        #expect(b.orphans(.everywhere, builtIn: shipped) == ["unchekced-lookup"] && b.rules(.everywhere, builtIn: shipped).allSatisfy(\.rule.enabled))
    }

    @Test func patternsFollowFolders() {
        for (g, f) in [("src/**/*.ts", "src/a.ts"), ("src/**/*.ts", "src/a/b/c.ts"), ("*.php", "app/x/Y.php"), ("src/**", "src/a/b"), ("**/api/*.go", "x/api/m.go"), ("a?.md", "docs/a1.md")] { #expect(ReviewRules.matches(g, f), "\(g) \(f)") }
        for (g, f) in [("src/**/*.ts", "lib/src/a.ts"), ("src/*.ts", "src/a/b.ts"), ("*.php", "a.phpx"), ("a.c", "abc"), ("src/**/*.ts", "src/a.tsx")] { #expect(!ReviewRules.matches(g, f), "\(g) \(f)") }
    }

    // MARK: the file

    private func refused(_ json: String) -> String {
        do { _ = try ReviewRules.readBook(Data(json.utf8)); return "" } catch { return (error as? ReviewRules.Failure)?.problems.joined(separator: " | ") ?? "another error: \(error)" }
    }
    @Test func aFileItCannotReadFullyIsRefusedAndSaysWhere() {
        #expect(refused(#"{"version":1,"everywhere":{"change":{"missing-test":{"enabled":false}}},"repos":{"acme/shop":{"add":[{"id":"x","title":"T","severity":"must","when":"W"}]}}}"#) == "")
        let cases = [
            ("{", "not valid JSON"), (#"{"everywhere":{}}"#, "version: missing"), (#"{"version":2}"#, "update it"),
            (#"{"version":1,"rules":[]}"#, "“rules” is not a field"),
            (#"{"version":1,"everywhere":{"change":{"a":{"severty":"must"}}}}"#, "everywhere.change.a: “severty”"),
            (#"{"version":1,"everywhere":{"change":{"a":{"severity":"high"}}}}"#, "must be must or should"),
            (#"{"version":1,"everywhere":{"change":{"a":{"enabled":1}}}}"#, "true or false"),
            (#"{"version":1,"everywhere":{"change":{"a":{"category":"style"}}}}"#, "category must be one of"),
            (#"{"version":1,"everywhere":{"add":[{"id":"a","title":"T","severity":"must","when":"W","category":"other"}]}}"#, "category must be one of"),
            (#"{"version":1,"everywhere":{"change":{"a":{"id":"b"}}}}"#, "“id” is not a field"),
            (#"{"version":1,"repos":{"shop":{}}}"#, "not owner/name"),
            (#"{"version":1,"repos":{"acme/shop":{},"Acme/Shop":{}}}"#, "there twice"),
            (#"{"version":1,"everywhere":{"add":[{"id":"general","title":"T","severity":"must","when":"W"}]}}"#, "not “general”"),
            (#"{"version":1,"everywhere":{"add":[{"id":"a","title":"T","severity":"must"}]}}"#, "when is missing"),
            (#"{"version":1,"everywhere":{"add":[{"id":"a","title":"T","severity":"must","when":"W","paths":["/etc/*"]}]}}"#, "is not a pattern"),
            (#"{"version":1,"everywhere":{"add":[{"id":"a","title":"T","severity":"must","when":"W"},{"id":"a","title":"T","severity":"must","when":"W"}]}}"#, "there twice"),
        ]
        for (json, says) in cases { #expect(refused(json).contains(says), "\(json) → \(refused(json))") }
        #expect(ReviewRules.problems(Self.tenant).isEmpty && !ReviewRules.problems(ReviewRule(id: "", title: " ", when: "")).isEmpty)
        #expect(ReviewRules.id(from: "日本") == "rule")
        #expect(ReviewRules.id(from: "Élke query, filtert op “tenant”!") == "elke-query-filtert-op-tenant")
    }

    @Test func aBrokenFileIsNeverWrittenOver() throws {
        let store = ReviewRuleStore(folder: try folder())
        #expect(try store.load() == ReviewRuleBook())
        try store.change { $0.set(Self.tenant, in: .repo("Acme/Shop")) }
        #expect(try store.load().rules(shop).map(\.id).contains("tenant-filter"))
        try "{ oops".write(to: store.url, atomically: true, encoding: .utf8)
        #expect(throws: ReviewRules.Failure.self) { try store.change { $0.set(Self.lookup, in: .everywhere) } }
        #expect(try String(contentsOf: store.url, encoding: .utf8) == "{ oops")
        // put aside on your say, not thrown away
        let kept = try store.setAside()
        #expect(try String(contentsOf: kept, encoding: .utf8) == "{ oops" && store.load() == ReviewRuleBook())
        // and it never writes what it would refuse
        #expect(throws: ReviewRules.Failure.self) { try store.change { $0.set(ReviewRule(id: "Bad id", title: "", when: ""), in: .everywhere) } }
        #expect(!FileManager.default.fileExists(atPath: store.url.path))
    }

    @Test func theShippedSetIsReadable() throws {
        #expect(try ReviewRules.readExport(Data(ReviewRules.builtInJSON.utf8)) == ReviewRules.builtIn)
        #expect(ReviewRules.builtIn.allSatisfy { $0.category != nil })
    }

    // MARK: handing them over

    @Test func anExportGivesSomeoneElseTheSameRules() throws {
        var b = ReviewRuleBook(); b.set(Self.lookup, in: .everywhere); b.set(Self.tenant, in: shop)
        var off = Self.lookup; off.enabled = false; b.set(off, in: shop)
        let sent = try ReviewRules.readExport(ReviewRules.exportJSON(b, shop, now: Date(timeIntervalSince1970: 0)))
        var theirs = ReviewRuleBook(); theirs.set(Self.lookup, in: .everywhere); theirs.set(Self.tests, in: .everywhere)
        // the shipped rules travel along and are already there; only yours differ
        #expect(theirs.plan(sent, into: shop).filter { $0.kind != .same }.map(\.kind) == [.changed(["enabled"]), .new])
        for r in sent { theirs.set(r, in: shop) }
        #expect(theirs.plan(sent, into: shop).allSatisfy { $0.kind == .same } && theirs.rules(shop).map(\.id) == ReviewRules.builtIn.map(\.id) + ["unchecked-lookup", "missing-test", "tenant-filter"])
        // for people and other agents: only what is on
        let md = ReviewRules.exportMarkdown(b, shop, now: Date(timeIntervalSince1970: 0))
        #expect(md.contains("## Every query filters on tenant") && md.contains("`src/**/*.ts`") && md.contains("1970-01-01") && !md.contains("A lookup is checked"))
        #expect(throws: ReviewRules.Failure.self) { try ReviewRules.readExport(Data(#"{"version":1,"rules":[]}"#.utf8)) }
    }

    @Test func aCategoryYouChangeTravelsAlong() throws {
        var b = ReviewRuleBook(), mine = ReviewRules.builtIn[0]; mine.category = .ux
        b.set(mine, in: .everywhere)
        let read = try ReviewRules.readBook(ReviewRules.encoder().encode(b))
        let sent = try ReviewRules.readExport(ReviewRules.exportJSON(read, shop))
        var theirs = ReviewRuleBook()
        #expect(theirs.plan(sent, into: shop).filter { $0.kind != .same }.map(\.kind) == [.changed(["category"])])
        for r in sent { theirs.set(r, in: shop) }
        #expect(theirs.rules(shop).first?.rule == mine)
    }

    // MARK: in a review

    @Test func theReviewerIsToldOnlyTheRulesThatHold() throws {
        let d = try folder(), f = ReviewsTests.Fake(), item = ReviewItem(repo: "acme/shop", number: 7, title: "t", head: a, state: .queued, at: Date())
        func request(_ b: ReviewRuleBook) throws -> HeartbeatRunner.Request {
            try ReviewDesk.prepare(item, rules: b, at: d, tool: f.tool)
            return ReviewDesk.request(root: d.path, heartbeat: ReviewSettings().heartbeat, reason: .review(repo: "acme/shop", number: 7))
        }
        // nothing of your own: the reviewer gets the shipped set
        let shipped = try request(ReviewRuleBook()).prompt
        #expect(ReviewRules.builtIn.allSatisfy { shipped.contains("Rule: `\($0.id)`") } && !ReviewRules.builtIn.isEmpty)
        // no rules: the review is what it was
        var none = ReviewRuleBook()
        for var r in ReviewRules.builtIn { r.enabled = false; none.set(r, in: .everywhere) }
        let plain = try request(none)
        #expect(!plain.prompt.contains("# Rules") && plain.jsonSchema?.contains("\"rule\"") == false)
        var b = none; b.set(Self.lookup, in: .everywhere); b.set(Self.tenant, in: shop)
        let r = try request(b), schema = try #require(r.jsonSchema)
        // the change is in src/cart.js: a rule about .ts files stays out
        #expect(r.prompt.contains("# Rules") && r.prompt.contains(Self.lookup.when) && !r.prompt.contains("tenantId"))
        #expect(schema.contains(#""enum":["unchecked-lookup","general"]"#) && !schema.contains("tenant-filter"))
        for s in [schema, plain.jsonSchema ?? ""] { #expect((try? JSONSerialization.jsonObject(with: Data(s.utf8))) != nil) }
    }

    @Test func aFindingCarriesItsRuleAndTheRulesWeight() throws {
        let d = try folder()
        try ReviewsTests.diff.write(to: d.appendingPathComponent("diff.patch"), atomically: true, encoding: .utf8)
        try JSONEncoder().encode(ReviewDesk.Job(repo: "acme/shop", number: 7, head: a, round: 1, rules: [Self.tests, Self.tenant], weighed: ["missing-test"])).write(to: d.appendingPathComponent("job.json"))
        func f(_ rule: String) -> [String: Any] { ["file": "src/cart.js", "line": 12, "severity": "must", "title": rule, "body": "b", "rule": rule] }
        let r = try #require(ReviewDesk.harvest(at: d, output: Data(ReviewsTests.answer([f("missing-test"), f("general"), f("tenant-filter"), f("made-up")]).utf8)))
        #expect(r.review.findings.map(\.title) == ["general", "made-up", "missing-test"] && r.review.findings.map(\.rule) == [nil, nil, "missing-test"])
        #expect(r.review.findings[2].severity == "should" && r.dropped.count == 1)
        let item = ReviewItem(repo: "acme/shop", number: 7, title: "t", head: a, state: .ready, at: Date(), rounds: 1, reviewedHead: a, findings: r.review.findings)
        #expect(String(decoding: try #require(ReviewDesk.payload(item)), as: UTF8.self).contains("Rule: `missing-test`"))
    }

    /// A shipped rule's weight is where a finding starts: a case that loses data may weigh more. Yours stands.
    @Test func aFindingMayWeighMoreThanAShippedRuleButNotMoreThanYours() throws {
        let d = try folder(); try ReviewsTests.diff.write(to: d.appendingPathComponent("diff.patch"), atomically: true, encoding: .utf8)
        func weight(_ rule: ReviewRule, says: String, weighed: [String]) throws -> String? {
            try JSONEncoder().encode(ReviewDesk.Job(repo: "acme/shop", number: 7, head: a, round: 1, rules: [rule], weighed: weighed)).write(to: d.appendingPathComponent("job.json"))
            let f: [String: Any] = ["file": "src/cart.js", "line": 12, "severity": says, "title": "t", "body": "b", "rule": rule.id]
            return ReviewDesk.harvest(at: d, output: Data(ReviewsTests.answer([f]).utf8))?.review.findings.first?.severity
        }
        #expect(try weight(Self.tests, says: "must", weighed: []) == "must" && weight(Self.tests, says: "should", weighed: []) == "should")
        #expect(try weight(Self.tests, says: "must", weighed: ["missing-test"]) == "should")
        #expect(try weight(Self.lookup, says: "should", weighed: []) == "must")

        // which ones are yours: a changed weight, for every repo or for this one, and each rule you wrote
        let shipped = [Self.lookup, Self.tests]
        var b = ReviewRuleBook(), lighter = Self.lookup, off = Self.tests; lighter.severity = .should; off.enabled = false
        b.set(off, in: .everywhere, builtIn: shipped); b.set(lighter, in: .repo("Acme/Shop"), builtIn: shipped); b.set(Self.tenant, in: .everywhere, builtIn: shipped)
        #expect(b.weighed(repo: "acme/shop") == ["tenant-filter", "unchecked-lookup"] && b.weighed(repo: "acme/other") == ["tenant-filter"])
    }

    @Test func aLedgerFromBeforeTheRulesIsKept() throws {
        let d = try folder()
        try #"{"seen":{},"started":[],"items":[{"repo":"acme/shop","number":7,"title":"t","author":"","url":"","head":"h","state":"posted","at":"2026-12-01T10:00:00Z","asked":false,"rounds":1,"closed":false,"findings":[{"file":"a","line":1,"severity":"must","title":"T","body":"B"}]}]}"#
            .write(to: d.appendingPathComponent("ledger.json"), atomically: true, encoding: .utf8)
        #expect(ReviewLedger.load(d).items.first?.findings.first?.title == "T")
    }
}
