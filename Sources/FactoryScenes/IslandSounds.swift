import AVFoundation
import CoreGraphics

/// The world's sounds (5–6 Dec): what answers when you click something on the island (a van's horn, a duck, the
/// balloon's burner) and the workfloor at work (keyboards, a mouse, a desk phone, the murmur of a busy floor). Real
/// recordings (CC0, Sounds/SOURCES.md), quiet by design, panned to where the thing is on screen, and off with one switch
/// (Settings › This Mac › Sounds). The audio engine runs only while something sounds: it pauses a few seconds after the
/// last one, so an idle Meatproxy keeps no audio device awake.
public final class IslandSounds {
    public static let shared = IslandSounds()
    /// Settings › Sounds
    public var on = true { didSet { if !on { hum(0); stopAll() } } }
    public var volume: Float = 0.6

    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private let murmur = AVAudioPlayerNode()
    private var turn = 0
    private var buffers: [String: AVAudioPCMBuffer] = [:]
    private let format = AVAudioFormat(standardFormatWithSampleRate: SoundClips.rate, channels: 1)!
    private var rest: DispatchWorkItem?
    private var quietAt = DispatchTime.now()
    // the murmur: its level now, the level it moves to, and when the floor last asked for it
    private var humNow: Float = 0, humGoal: Float = 0, humAsked = Date.distantPast
    private var humTimer: Timer?

    /// `pan` -1 (left) … 1 (right); `seed` picks one of the recordings of it (a duck, a van, a person keeps theirs);
    /// `variant` names one (1-based) instead; `pitch` makes one sound a little its own; `length` cuts it short with a
    /// fade (a burst of typing).
    public func play(_ s: SoundClips.Sound, pan: CGFloat = 0, pitch: Double = 1, seed: UInt64 = 1, variant: Int? = nil,
                     gain: Float = 1, length: Double? = nil) {
        guard on, volume > 0, let buffer = buffer(s, variant: variant ?? SoundClips.variant(s, seed: seed), pitch: pitch, length: length) else { return }
        guard start() else { return }
        let p = players[turn % players.count]; turn += 1
        p.stop()
        p.pan = Float(max(-1, min(1, pan))) * 0.8
        p.volume = volume * gain * SoundClips.mix[s, default: 0.5]
        p.scheduleBuffer(buffer, at: nil, options: [])
        p.play()
        let end = DispatchTime.now() + Double(buffer.frameLength) / SoundClips.rate
        if end > quietAt { quietAt = end }
        restLater()
    }

    /// The workfloor's murmur, 0 (silent) … 1 (a full, busy floor). The floor asks every frame while it shows; when
    /// it stops asking (you left the floor, the window hid) the murmur fades out by itself.
    public func hum(_ level: Float) {
        humGoal = on ? max(0, min(1, level)) : 0
        humAsked = Date()
        guard humGoal > 0, humTimer == nil, start(), let b = buffer(.murmur, variant: 1, pitch: 1, length: nil) else { return }
        if !murmur.isPlaying {
            murmur.volume = 0
            murmur.scheduleBuffer(b, at: nil, options: [.loops])
            murmur.play()
        }
        let t = Timer(timeInterval: 1 / 30, repeats: true) { [weak self] _ in self?.fadeHum() }
        RunLoop.main.add(t, forMode: .common)
        humTimer = t
    }

    private func fadeHum() {
        if Date().timeIntervalSince(humAsked) > 0.6 { humGoal = 0 }
        // a second or so to swell or settle
        humNow += (humGoal - humNow) * 0.06
        if abs(humGoal - humNow) < 0.002 { humNow = humGoal }
        murmur.volume = volume * humNow * SoundClips.mix[.murmur, default: 0.3]
        if humNow == 0 && humGoal == 0 {
            murmur.stop(); humTimer?.invalidate(); humTimer = nil
            restLater()
        }
    }

    private func start() -> Bool {
        if players.isEmpty {
            for _ in 0..<10 {
                let p = AVAudioPlayerNode()
                engine.attach(p); engine.connect(p, to: engine.mainMixerNode, format: format)
                players.append(p)
            }
            engine.attach(murmur); engine.connect(murmur, to: engine.mainMixerNode, format: format)
        }
        if !engine.isRunning { do { try engine.start() } catch { return false } }
        return true
    }

    /// The engine rests once everything has sounded and the murmur is still.
    private func restLater() {
        rest?.cancel()
        let w = DispatchWorkItem { [weak self] in
            guard let self, self.humTimer == nil else { return }
            self.players.forEach { $0.stop() }; self.engine.pause()
        }
        rest = w
        DispatchQueue.main.asyncAfter(deadline: max(quietAt, .now()) + 2, execute: w)
    }

    private func stopAll() { players.forEach { $0.stop() } }

    private func buffer(_ s: SoundClips.Sound, variant k: Int, pitch: Double, length: Double?) -> AVAudioPCMBuffer? {
        let key = "\(s.rawValue)\(k)@\(Int(pitch * 100))/\(length.map { Int($0 * 100) } ?? 0)"
        if let b = buffers[key] { return b }
        let samples = SoundClips.make(s, variant: k, pitch: pitch, length: length)
        guard !samples.isEmpty, let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)) else { return nil }
        b.frameLength = AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer { src in b.floatChannelData![0].update(from: src.baseAddress!, count: samples.count) }
        if buffers.count > 96 { buffers.removeAll() }
        buffers[key] = b
        return b
    }
}

/// The recordings, as samples (mono, 44.1 kHz, -1…1): read from the bundle once, then pitched and cut here, so a test
/// can listen without a speaker. Every clip fades in and out (no click at either end).
public enum SoundClips {
    public static let rate = 44_100.0

    public enum Sound: String, CaseIterable, Sendable {
        // the island: a van's horn, a duck, the balloon's burner, a robin, wings taking off (a flock, one pigeon), a
        // dove's coo, a squirrel scolding, a shower from a cloud, a pebble in the pond, someone whistling hello
        case honk, quack, burner, chirp, takeoff, coo, chatter, rain, plop, whistle
        // the workfloor: typing, a mouse click, a desk phone, a spoon in a mug, the coffee machine, the printer, a chair,
        // a stapler, and the murmur of the floor
        case type, click, phone, spoon, coffee, printer, chair, stapler, murmur
    }

    /// How many recordings each sound has (honk1 … honk4 in Sounds/).
    public static let variants: [Sound: Int] = [
        .honk: 4, .quack: 5, .burner: 1, .chirp: 3, .takeoff: 2, .coo: 3, .chatter: 3, .rain: 1, .plop: 1, .whistle: 6,
        .type: 6, .click: 3, .phone: 1, .spoon: 2, .coffee: 1, .printer: 1, .chair: 4, .stapler: 1, .murmur: 1,
    ]

    /// How loud each sits in the mix (every clip is cut to the same peak): the island's answers in front, the
    /// workfloor's work in the background.
    static let mix: [Sound: Float] = [
        .honk: 0.45, .quack: 0.75, .burner: 0.7, .chirp: 0.5, .takeoff: 0.45, .coo: 0.7, .chatter: 0.5, .rain: 0.55,
        .plop: 0.6, .whistle: 0.45,
        .type: 0.16, .click: 0.14, .phone: 0.22, .spoon: 0.2, .coffee: 0.22, .printer: 0.18, .chair: 0.18, .stapler: 0.22,
        .murmur: 0.3,
    ]

    /// Which recording `seed` picks (1-based).
    public static func variant(_ s: Sound, seed: UInt64) -> Int {
        let n = UInt64(max(1, variants[s] ?? 1))
        // splitmix64: neighbouring seeds land on different recordings
        var z = seed &+ 0x9E37_79B9_7F4A_7C15
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return Int((z ^ (z >> 31)) % n) + 1
    }

    /// One recording, pitched (1.1: a little higher and that much shorter) and cut to `length` seconds.
    public static func make(_ s: Sound, variant k: Int, pitch: Double = 1, length: Double? = nil) -> [Float] {
        var x = clip("\(s.rawValue)\(k)")
        guard !x.isEmpty else { return [] }
        if abs(pitch - 1) > 0.005 { x = resample(x, by: pitch) }
        if let length, Double(x.count) / rate > length {
            x = fade(Array(x.prefix(max(2, Int(length * rate)))), out: 0.06)
        }
        return fade(x, out: 0.005)
    }

    // MARK: the parts

    private static let lock = NSLock()
    nonisolated(unsafe) private static var clips: [String: [Float]] = [:]

    /// The recording `name` from Sounds/, decoded once.
    static func clip(_ name: String) -> [Float] {
        lock.lock(); defer { lock.unlock() }
        if let c = clips[name] { return c }
        var out: [Float] = []
        if let url = Bundle.module.url(forResource: name, withExtension: "caf", subdirectory: "Sounds"),
           let f = try? AVAudioFile(forReading: url),
           let b = AVAudioPCMBuffer(pcmFormat: f.processingFormat, frameCapacity: AVAudioFrameCount(f.length)),
           (try? f.read(into: b)) != nil, let ch = b.floatChannelData, b.frameLength > 1 {
            out = Array(UnsafeBufferPointer(start: ch[0], count: Int(b.frameLength)))
            let r = f.processingFormat.sampleRate
            if abs(r - rate) > 1 { out = resample(out, by: r / rate) }
            out = fade(out, out: 0.005, in: 0.003)
        }
        clips[name] = out
        return out
    }

    /// Played `by` times as fast: higher and shorter (linear, fine for the small shifts used here).
    static func resample(_ x: [Float], by f: Double) -> [Float] {
        let n = Int(Double(x.count) / f)
        guard n > 1, x.count > 1 else { return x }
        return (0..<n).map { i in
            let p = Double(i) * f, k = Int(p), t = Float(p - Double(k))
            return k + 1 < x.count ? x[k] * (1 - t) + x[k + 1] * t : x[x.count - 1]
        }
    }

    /// A smooth fade out over the last `out` seconds (and a fade in), the very ends set to zero.
    static func fade(_ x: [Float], out: Double, in a: Double = 0) -> [Float] {
        var y = x
        let n = y.count, r = min(n, max(1, Int(out * rate))), s = min(n, Int(a * rate))
        for i in 0..<s { y[i] *= Float(i) / Float(s) }
        for i in 0..<r { y[n - 1 - i] *= Float(0.5 - 0.5 * cos(.pi * Double(i) / Double(r))) }
        if n > 0 { y[0] = 0; y[n - 1] = 0 }
        return y
    }
}
