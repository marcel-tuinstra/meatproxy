import Foundation
import Testing
@testable import FactoryCollector
@testable import FactoryCore

/// Pinning a stack's image (engine room v4): a fix the DevOps agent may run once after your yes, with a rollback copy
/// and validation before the file is swapped. Fictional data only.
struct PinImageTests {
    private let fm = FileManager.default
    private let digest = "sha256:" + String(repeating: "ab12", count: 16)
    private var ref: String { "ghcr.io/example/shop-web@" + digest }

    private func temp() throws -> URL {
        let u = fm.temporaryDirectory.appendingPathComponent("sf-pin-\(UUID().uuidString)")
        try fm.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }

    @Test func pinImageIsAFixWithStrictArguments() {
        if case .refused(let why) = OpsTool.plan(action: "pin-image", args: ["shop", ref], autonomy: .observe) {
            #expect(why.contains("file a decision"))
        } else { Issue.record("observe pinned without a yes") }
        guard case .run(let cmd) = OpsTool.plan(action: "pin-image", args: ["shop", ref], autonomy: .safeFixes) else {
            Issue.record("safe fixes refused a valid pin"); return
        }
        #expect(cmd.contains("d='/var/www/shop'") && cmd.contains(ref) && cmd.contains("config --quiet") && cmd.contains(".before-"))
        for bad in [["shop;rm", ref], ["shop", "ghcr.io/example/shop-web:latest"], ["shop", "ghcr.io/example/shop-web@sha256:abc"],
                    ["shop", ref + "; reboot"], ["Shop", ref], ["shop"], ["shop", ref, "x"], ["../etc", ref]] {
            if case .refused = OpsTool.plan(action: "pin-image", args: bad, autonomy: .safeFixes) {} else { Issue.record("let through \(bad)") }
        }
        if case .run(let back) = OpsTool.plan(action: "pin-rollback", args: ["shop"], autonomy: .safeFixes) {
            #expect(back.contains("/var/www/shop") && back.contains("config --quiet"))
        } else { Issue.record("rollback refused") }
        // the one-argument actions still take one, and nothing else
        #expect(OpsTool.plan(action: "restart", arg: "nginx", autonomy: .safeFixes) == .run("sudo -n systemctl restart nginx && systemctl is-active nginx"))
    }

    /// The script itself, run here against a made-up stack with stand-ins for sudo, docker and chown.
    @Test func theScriptPinsKeepsARollbackCopyAndRollsBack() throws {
        let dir = try temp(); defer { try? fm.removeItem(at: dir) }
        let bin = dir.appendingPathComponent("bin"), www = dir.appendingPathComponent("www/shop")
        try fm.createDirectory(at: bin, withIntermediateDirectories: true)
        try fm.createDirectory(at: www, withIntermediateDirectories: true)
        let shims = [
            "sudo": "#!/bin/sh\n[ \"$1\" = -n ] && shift\nexec \"$@\"\n",
            "chown": "#!/bin/sh\nexit 0\n",
            // docker compose … --file F config [--quiet|--images]: the images are the image lines of F
            "docker": "#!/bin/sh\nf=''\nwhile [ $# -gt 0 ]; do case $1 in --file) f=$2; shift;; --images) sed -nE 's/^[[:space:]]*image:[[:space:]]*//p' \"$f\"; exit 0;; esac; shift; done\nexit 0\n",
        ]
        for (n, t) in shims {
            try t.write(to: bin.appendingPathComponent(n), atomically: true, encoding: .utf8)
            try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: bin.appendingPathComponent(n).path)
        }
        let old = "ghcr.io/example/shop-web@sha256:" + String(repeating: "0", count: 64)
        let compose = "name: shop\nservices:\n  web:\n    image: \(old)\n    restart: unless-stopped\n"
        let file = www.appendingPathComponent("compose.yml")
        try compose.write(to: file, atomically: true, encoding: .utf8)
        func run(_ script: String) throws -> (Int32, String) {
            let p = Process(); p.executableURL = URL(fileURLWithPath: "/bin/sh"); p.arguments = ["-c", script]
            p.environment = ["PATH": bin.path + ":/usr/bin:/bin"]
            let out = Pipe(); p.standardOutput = out; p.standardError = out
            try p.run(); p.waitUntilExit()
            return (p.terminationStatus, String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self))
        }
        let base = dir.appendingPathComponent("www").path
        let (code, out) = try run(OpsTool.pinScript(stack: "shop", ref: ref, base: base))
        #expect(code == 0, "\(out)")
        let now = try String(contentsOf: file, encoding: .utf8)
        #expect(now == compose.replacingOccurrences(of: old, with: ref))
        let copies = try fm.contentsOfDirectory(atPath: www.path).filter { $0.hasPrefix("compose.yml.before-") }
        #expect(copies.count == 1)
        #expect(try String(contentsOf: www.appendingPathComponent(copies[0]), encoding: .utf8) == compose)
        #expect(out.contains("rollback copy"))
        // no temporary file is left behind
        #expect(try fm.contentsOfDirectory(atPath: www.path).filter { $0.hasPrefix(".compose") }.isEmpty)

        // the same pin again changes nothing
        let (again, said) = try run(OpsTool.pinScript(stack: "shop", ref: ref, base: base))
        #expect(again == 0 && said.contains("already pinned"))
        #expect(try fm.contentsOfDirectory(atPath: www.path).filter { $0.hasPrefix("compose.yml.before-") }.count == 1)

        // the rollback brings the old file back
        let (back, backOut) = try run(OpsTool.rollbackScript(stack: "shop", base: base))
        #expect(back == 0, "\(backOut)")
        #expect(try String(contentsOf: file, encoding: .utf8) == compose)
    }

    @Test func aFileWithoutExactlyOnePinnedImageIsLeftAlone() throws {
        let dir = try temp(); defer { try? fm.removeItem(at: dir) }
        let www = dir.appendingPathComponent("shop")
        try fm.createDirectory(at: www, withIntermediateDirectories: true)
        let compose = "services:\n  web:\n    image: ghcr.io/example/shop-web:latest\n"
        try compose.write(to: www.appendingPathComponent("compose.yml"), atomically: true, encoding: .utf8)
        let p = Process(); p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = ["-c", OpsTool.pinScript(stack: "shop", ref: ref, base: dir.path).replacingOccurrences(of: "sudo -n ", with: "")]
        let out = Pipe(); p.standardOutput = out; p.standardError = out
        try p.run(); p.waitUntilExit()
        #expect(p.terminationStatus == 3)
        #expect(try String(contentsOf: www.appendingPathComponent("compose.yml"), encoding: .utf8) == compose)
    }

    // MARK: your yes, once

    @Test func aYesGrantsThatExactActionOnce() throws {
        let dir = try temp(); defer { try? fm.removeItem(at: dir) }
        let store = OpsGrants(url: dir.appendingPathComponent("ops-grants.json"))
        let now = Date()
        let d = try #require(FactoryText.decision("""
        ---
        id: D-0008
        title: Pin the new shop image on web-02?
        kind: fix
        action: web-02 pin-image shop \(ref)
        status: open
        ---
        """, file: "decisions/D-0008-pin.md"))
        #expect(d.opsAction == "web-02 pin-image shop \(ref)")
        #expect(try store.grant(d, now: now))
        // a different action, server or argument is not granted
        #expect(store.consume(server: "web-02", action: "pin-image", args: ["shop", "ghcr.io/example/shop-web@sha256:" + String(repeating: "1", count: 64)], now: now) == nil)
        #expect(store.consume(server: "web-01", action: "pin-image", args: ["shop", ref], now: now) == nil)
        #expect(store.consume(server: "web-02", action: "pin-image", args: ["shop", ref], now: now) == "D-0008")
        // once
        #expect(store.consume(server: "web-02", action: "pin-image", args: ["shop", ref], now: now) == nil)
        // and only for a day
        #expect(try store.grant(d, now: now))
        #expect(store.consume(server: "web-02", action: "pin-image", args: ["shop", ref], now: now.addingTimeInterval(25 * 3600)) == nil)
    }

    @Test func aYesOnAnUnknownOrReadActionGrantsNothing() throws {
        let dir = try temp(); defer { try? fm.removeItem(at: dir) }
        let store = OpsGrants(url: dir.appendingPathComponent("ops-grants.json"))
        for action in ["web-02 reboot", "web-02 disk", "web-02 pin-image shop;rm \(ref)", ""] {
            var d = FactoryDecision(id: "D-0009", title: "x", kind: "fix"); d.opsAction = action
            #expect(try store.grant(d) == false)
        }
    }

    @Test func theToolRunsAGrantedFixOnceOnADiagnoseOnlyServer() throws {
        let dir = try temp(); defer { try? fm.removeItem(at: dir) }
        let log = dir.appendingPathComponent("journal/actions.log")
        let store = OpsGrants(url: dir.appendingPathComponent("ops-grants.json"))
        var d = FactoryDecision(id: "D-0008", title: "Pin", kind: "fix"); d.opsAction = "web-02 pin-image shop \(ref)"
        _ = try store.grant(d)
        nonisolated(unsafe) var calls = 0
        let ssh: ServerProbe.Runner = { _, _ in calls += 1; return .init(status: 0, stdout: "pinned", stderr: "") }
        let s = ServerConfig(name: "web-02", host: "deploy@web-02.example.com", autonomy: .observe)
        let (ok, _) = OpsTool.run(server: s, action: "pin-image", args: ["shop", ref], log: log, grants: store, ssh: ssh)
        #expect(ok == 0 && calls == 1)
        let (no, why) = OpsTool.run(server: s, action: "pin-image", args: ["shop", ref], log: log, grants: store, ssh: ssh)
        #expect(no == 2 && why.hasPrefix("refused") && calls == 1)
        let lines = try String(contentsOf: log, encoding: .utf8).split(separator: "\n")
        #expect(lines[0].contains("pin-image shop") && lines[0].hasSuffix("→ exit 0 (yes on D-0008)"))
        // a server left alone stays alone, whatever was granted
        _ = try store.grant(d)
        let off = ServerConfig(name: "web-02", host: "deploy@web-02.example.com", autonomy: .off)
        let (offCode, _) = OpsTool.run(server: off, action: "pin-image", args: ["shop", ref], log: log, grants: store, ssh: ssh)
        #expect(offCode == 2 && calls == 1)
    }

    @Test func theAgentCannotWriteItsOwnGrants() throws {
        let dir = try temp(); defer { try? fm.removeItem(at: dir) }
        try EngineRoom.prepare(at: dir, servers: [], checks: [], sites: [:], opsTool: "/x/Meatproxy")
        let settings = try String(contentsOf: dir.appendingPathComponent(".claude/settings.json"), encoding: .utf8)
        #expect(settings.contains("Edit(/" + OpsGrants.defaultURL.path) && settings.contains("Write(/" + OpsGrants.defaultURL.path))
        #expect(!OpsGrants.defaultURL.path.hasPrefix(EngineRoom.folder.path))
        #expect(EngineRoom.readme.contains("action:") && EngineRoom.readme.contains("pin-image"))
        // a to-do the tool can do now goes back from the user to the agent
        let ops = HeartbeatRunner.opsPrompt(root: dir.path, reason: .runNow)
        #expect(ops.contains("action:") && ops.contains("look at your open to-dos again"))
    }
}
