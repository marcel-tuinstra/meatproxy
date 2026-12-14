import Foundation
import FactoryCore

/// An alert worth telling you about: a server or site that went down or warns, a certificate about to expire, or one
/// that is fine again.
public struct AlertEvent: Equatable, Sendable {
    public enum Kind: String, Sendable { case down, warn, recovered }
    /// the server id or the site's address
    public var key: String
    public var name: String
    public var kind: Kind
    public var text: String
    public var at: Date
    public var title: String {
        switch kind {
        case .down: "\(name) is down"
        case .warn: "\(name) needs a look"
        case .recovered: "\(name) is fine again"
        }
    }
}

/// Turns checks into alerts without crying wolf: a bad state must be seen twice in a row before it alerts, it alerts
/// again only when it gets worse (a warning that goes down), and a recovery is told only after an alert.
public final class AlertTracker: @unchecked Sendable {
    private struct Track { var state: ServerState = .ok; var bad = 0; var alerted: ServerState? }
    private var tracks: [String: Track] = [:]
    private let lock = NSLock()
    public static let confirmations = 2
    public init() {}

    public func observe(_ key: String, name: String, state: ServerState, detail: String?, now: Date = Date()) -> AlertEvent? {
        lock.lock(); defer { lock.unlock() }
        var t = tracks[key] ?? Track()
        defer { tracks[key] = t }
        if state == .ok {
            t.bad = 0; t.state = .ok
            guard t.alerted != nil else { return nil }
            t.alerted = nil
            return AlertEvent(key: key, name: name, kind: .recovered, text: detail ?? "All checks pass.", at: now)
        }
        t.bad = t.state == state || t.state != .ok ? t.bad + 1 : 1
        t.state = state
        guard t.bad >= Self.confirmations else { return nil }
        // already told: only a step down (a warning that went down) is news
        if let a = t.alerted, !(a == .warn && state == .down) { return nil }
        t.alerted = state
        return AlertEvent(key: key, name: name, kind: state == .down ? .down : .warn, text: detail ?? "", at: now)
    }

    /// Something that is no longer checked is forgotten (a removed server or site).
    public func forget(except keys: Set<String>) {
        lock.lock(); defer { lock.unlock() }
        tracks = tracks.filter { keys.contains($0.key) }
    }
}

/// What the DevOps agent wakes for. You hear about a server at once; the agent's run costs money and one of its few
/// runs a day, so something that is down wakes it only when it stays down for a while. One that is back sooner never
/// reaches it. Neither does an outage of everything at once: that is this Mac's connection, and the agent has no
/// other way to the servers.
public struct DownPatience: Sendable {
    public static let wait: TimeInterval = 5 * 60
    private var held: [String: AlertEvent] = [:]
    public init() {}

    /// An alert just raised: the event to hand to the agent now, or nil while it waits (or came and went).
    public mutating func take(_ e: AlertEvent) -> AlertEvent? {
        switch e.kind {
        case .down: held[e.key] = e; return nil
        case .recovered: return held.removeValue(forKey: e.key) == nil ? e : nil
        case .warn: return e
        }
    }

    /// What has been down long enough by now. Call it after every round of checks.
    public mutating func due(now: Date = Date(), everythingDown: Bool = false) -> [AlertEvent] {
        guard !everythingDown else { return [] }
        let out = held.values.filter { now.timeIntervalSince($0.at) >= Self.wait }.sorted { ($0.at, $0.key) < ($1.at, $1.key) }
        for e in out { held[e.key] = nil }
        return out
    }

    /// Something that is no longer checked is forgotten.
    public mutating func forget(except keys: Set<String>) { held = held.filter { keys.contains($0.key) } }
}

/// One look at a public address: does it answer, and how long its TLS certificate is still valid.
public struct SiteCheck: Equatable, Sendable {
    public var url: String
    public var status: Int?
    public var certDaysLeft: Int?
    public var error: String?
    public var checkedAt: Date
    public static let certWarnDays = 14

    public var state: ServerState {
        if error != nil { return .down }
        if let s = status, !(200..<400).contains(s) { return .down }
        if let d = certDaysLeft, d < Self.certWarnDays { return .warn }
        return .ok
    }
    public var detail: String {
        if let error { return error }
        var parts = [status.map { "HTTP \($0)" } ?? "no answer"]
        if let d = certDaysLeft { parts.append(d < Self.certWarnDays ? "certificate expires in \(d) days" : "certificate \(d) days") }
        return parts.joined(separator: " · ")
    }
}

/// Checks a public address: one GET (redirects followed, 15 s), and the leaf certificate's expiry from the TLS handshake.
public enum SiteProbe {
    public static func check(_ url: String, now: Date = Date()) async -> SiteCheck {
        guard let u = URL(string: url) else { return SiteCheck(url: url, error: "not an address", checkedAt: now) }
        let catcher = CertCatcher()
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 15
        let session = URLSession(configuration: config, delegate: catcher, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        var req = URLRequest(url: u); req.httpMethod = "GET"; req.setValue("Meatproxy uptime check", forHTTPHeaderField: "User-Agent")
        do {
            let (_, resp) = try await session.data(for: req)
            let days = catcher.notAfter.map { Int(floor($0.timeIntervalSince(now) / 86400)) }
            return SiteCheck(url: url, status: (resp as? HTTPURLResponse)?.statusCode, certDaysLeft: days, checkedAt: now)
        } catch {
            return SiteCheck(url: url, error: (error as NSError).localizedDescription, checkedAt: now)
        }
    }

    private final class CertCatcher: NSObject, URLSessionDelegate, @unchecked Sendable {
        var notAfter: Date?
        func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge,
                        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
            guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
                  let trust = challenge.protectionSpace.serverTrust else { return completionHandler(.performDefaultHandling, nil) }
            if let chain = SecTrustCopyCertificateChain(trust) as? [SecCertificate], let leaf = chain.first,
               let values = SecCertificateCopyValues(leaf, [kSecOIDX509V1ValidityNotAfter] as CFArray, nil) as? [CFString: Any],
               let entry = values[kSecOIDX509V1ValidityNotAfter] as? [CFString: Any], let n = entry[kSecPropertyKeyValue] as? NSNumber {
                notAfter = Date(timeIntervalSinceReferenceDate: n.doubleValue)
            }
            // the system still judges the certificate: an invalid one fails the request as it should
            completionHandler(.performDefaultHandling, nil)
        }
    }
}
