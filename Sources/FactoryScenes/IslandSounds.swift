import AVFoundation
import CoreGraphics

/// The island's sounds (5 Dec): what answers when you click something on it, a honk, a quack, the balloon's burner.
/// Made here from tones and noise (Synth), no recordings. Quiet by design, panned to where the thing is on screen, and
/// off with one switch (Settings › This Mac › Sounds). The audio engine runs only while something sounds: it pauses a
/// few seconds after the last one, so an idle Meatproxy keeps no audio device awake.
public final class IslandSounds {
    public static let shared = IslandSounds()
    /// Settings › Sounds
    public var on = true
    public var volume: Float = 0.6

    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var turn = 0
    private var buffers: [String: AVAudioPCMBuffer] = [:]
    private let format = AVAudioFormat(standardFormatWithSampleRate: Synth.rate, channels: 1)!
    private var rest: DispatchWorkItem?
    private var quietAt = DispatchTime.now()

    /// `pan` -1 (left) … 1 (right); `pitch` and `seed` make one duck or one person sound a little their own.
    public func play(_ s: Synth.Sound, pan: CGFloat = 0, pitch: Double = 1, seed: UInt64 = 1, gain: Float = 1) {
        guard on, volume > 0 else { return }
        let key = "\(s.rawValue)@\(Int(pitch * 100))#\(seed)"
        let buffer: AVAudioPCMBuffer
        if let b = buffers[key] { buffer = b } else {
            let samples = Synth.make(s, pitch: pitch, seed: seed)
            guard let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)) else { return }
            b.frameLength = AVAudioFrameCount(samples.count)
            samples.withUnsafeBufferPointer { src in b.floatChannelData![0].update(from: src.baseAddress!, count: samples.count) }
            if buffers.count > 64 { buffers.removeAll() }
            buffers[key] = b; buffer = b
        }
        if players.isEmpty {
            for _ in 0..<8 {
                let p = AVAudioPlayerNode()
                engine.attach(p); engine.connect(p, to: engine.mainMixerNode, format: format)
                players.append(p)
            }
        }
        if !engine.isRunning { do { try engine.start() } catch { return } }
        let p = players[turn % players.count]; turn += 1
        p.stop()
        p.pan = Float(max(-1, min(1, pan))) * 0.8
        p.volume = volume * gain
        p.scheduleBuffer(buffer, at: nil, options: [])
        p.play()
        // the engine rests once everything has sounded
        let now = DispatchTime.now()
        let end = now + Double(buffer.frameLength) / Synth.rate
        if end > quietAt { quietAt = end }
        rest?.cancel()
        let w = DispatchWorkItem { [weak self] in self?.players.forEach { $0.stop() }; self?.engine.pause() }
        rest = w
        DispatchQueue.main.asyncAfter(deadline: quietAt + 2, execute: w)
    }
}

/// The island's sounds as samples (mono, 44.1 kHz, -1…1): pure functions, so a test can listen without a speaker.
/// Every sound fades in and out (no click at either end) and stays under full scale.
public enum Synth {
    public static let rate = 44_100.0

    public enum Sound: String, CaseIterable, Sendable {
        /// a van's horn, two short blasts; the balloon's burner; a duck; a perched bird or one in the sky; a pigeon's
        /// coo; a squirrel's chatter; rain (and a far rumble) from a cloud; an islet's plop; someone saying hi
        case honk, burner, quack, chirp, coo, chatter, rain, plop, hello
    }

    public static func make(_ s: Sound, pitch: Double = 1, seed: UInt64 = 1) -> [Float] {
        var out: [Float]
        switch s {
        case .honk: out = honk(pitch)
        case .burner: out = burner(seed)
        case .quack: out = quack(pitch, seed)
        case .chirp: out = chirp(pitch, seed)
        case .coo: out = coo(pitch)
        case .chatter: out = chatter(pitch, seed)
        case .rain: out = rain(seed)
        case .plop: out = plop(pitch)
        case .hello: out = hello(pitch, seed)
        }
        return finish(out, peak: peaks[s] ?? 0.5)
    }

    static let peaks: [Sound: Float] = [.honk: 0.5, .burner: 0.55, .quack: 0.6, .chirp: 0.35, .coo: 0.45, .chatter: 0.4,
                                        .rain: 0.35, .plop: 0.45, .hello: 0.45]

    // MARK: the sounds

    static func honk(_ p: Double) -> [Float] {
        // two blasts of a two-note horn (a third apart), a little rough, as a small van's
        var out: [Float] = []
        for blast in 0..<2 {
            let len = blast == 0 ? 0.15 : 0.22
            var x = tone(len) { t in
                let a = sin(2 * .pi * 370 * p * t), b = sin(2 * .pi * 466 * p * t)
                return tanh(2.2 * a) * 0.5 + tanh(2.2 * b) * 0.5
            }
            x = lowpass(x, 2400)
            out += envelope(x, attack: 0.008, release: 0.03)
            if blast == 0 { out += silence(0.07) }
        }
        return out
    }

    static func burner(_ seed: UInt64) -> [Float] {
        // a roar of gas: low noise with a flutter, a deep rumble under it, a quick "fwoom" in and a tail out
        var r = SeededRandom(mix(seed, 77))
        let n = noise(1.9, &r)
        let roar = lowpass(n, 900), rumble = bandpass(n, 160, q: 0.9)
        var x = [Float](repeating: 0, count: n.count)
        for i in x.indices {
            let t = Double(i) / rate
            let flutter = 1 + 0.25 * sin(2 * .pi * 13 * t) + 0.1 * sin(2 * .pi * 31 * t)
            x[i] = Float(flutter) * (roar[i] * 0.8 + rumble[i] * 1.6)
        }
        return envelope(x, attack: 0.09, release: 0.5)
    }

    static func quack(_ p: Double, _ seed: UInt64) -> [Float] {
        // a buzzy nasal voice that drops in pitch, through two "duck" formants: qua-ack
        var r = SeededRandom(mix(seed, 5))
        let len = 0.27, f0 = 520 * p * Double(r.range(0.94, 1.06))
        var phase = 0.0
        let src = tone(len) { t in
            let f = f0 * (1 - 0.32 * min(1, t / len))
            phase += f / rate
            let saw = 2 * (phase - floor(phase)) - 1
            return saw + 0.15 * Double(r.range(-1, 1))
        }
        let a = bandpass(src, 950, q: 3), b = bandpass(src, 1750, q: 4)
        var x = zip(a, b).map { $0 * 1.0 + $1 * 0.7 }
        // the "qua" and the "ack": a dip between
        for i in x.indices { let t = Double(i) / rate; x[i] *= Float(t < 0.07 ? 1 : (t < 0.1 ? 0.55 : 1)) }
        return envelope(x, attack: 0.012, release: 0.06)
    }

    static func chirp(_ p: Double, _ seed: UInt64) -> [Float] {
        // three quick rising whistles
        var r = SeededRandom(mix(seed, 9))
        var out: [Float] = []
        for k in 0..<3 {
            let len = 0.06 + Double(r.range(0, 0.02)), lo = 3100 * p * Double(r.range(0.95, 1.05)), hi = lo * 1.38
            var phase = 0.0
            let x = tone(len) { t in phase += (lo + (hi - lo) * t / len) / rate; return sin(2 * .pi * phase) }
            out += envelope(x, attack: 0.008, release: 0.025)
            if k < 2 { out += silence(0.035 + Double(r.range(0, 0.02))) }
        }
        return out
    }

    static func coo(_ p: Double) -> [Float] {
        // a pigeon's "roo-coo": two soft hollow notes, the second lower and longer
        var out: [Float] = []
        for (len, f, gap) in [(0.2, 330.0, 0.09), (0.32, 290.0, 0.0)] {
            var phase = 0.0
            let x = tone(len) { t in
                let ff = f * p * (1 - 0.08 * t / len) * (1 + 0.012 * sin(2 * .pi * 16 * t))
                phase += ff / rate
                return sin(2 * .pi * phase) + 0.3 * sin(4 * .pi * phase)
            }
            out += envelope(lowpass(x, 1200), attack: 0.04, release: 0.08)
            out += silence(gap)
        }
        return out
    }

    static func chatter(_ p: Double, _ seed: UInt64) -> [Float] {
        // a squirrel scolding: a fast run of little clicks and chips
        var r = SeededRandom(mix(seed, 13))
        var out: [Float] = []
        for k in 0..<9 {
            let len = 0.028, f = 2300 * p * Double(r.range(0.9, 1.15))
            let n = noise(len, &r)
            let x = tone(len) { t in sin(2 * .pi * f * t) * exp(-t * 90) }
            let chip = zip(x, bandpass(n, 3200, q: 2)).map { $0 * 0.8 + $1 * 0.6 }
            out += envelope(chip, attack: 0.006, release: 0.01)
            if k < 8 { out += silence(0.03 + Double(r.range(0, 0.02))) }
        }
        return out
    }

    static func rain(_ seed: UInt64) -> [Float] {
        // a soft shower: hiss, drops, and a far roll of thunder under it at the start
        var r = SeededRandom(mix(seed, 21))
        let len = 3.6
        let n = noise(len, &r)
        var x = highpass(n, 1400).map { $0 * 0.5 }
        let rumble = lowpass(lowpass(noise(len, &r), 120), 120)
        let count = x.count
        for i in 0..<count {
            let t = Double(i) / rate
            x[i] += rumble[i] * Float(6 * max(0, 1 - t / 2.2) * min(1, t / 0.4))
        }
        // drops: short high blips at random
        for _ in 0..<Int(len * 28) {
            let at = Int(r.range(0, CGFloat(count - 2000))), f = Double(r.range(1600, 3400)), g = Float(r.range(0.15, 0.5))
            for k in 0..<1500 { let t = Double(k) / rate; x[at + k] += g * Float(sin(2 * .pi * f * t * (1 - t * 6)) * exp(-t * 140)) }
        }
        return envelope(x, attack: 0.4, release: 1.1)
    }

    static func plop(_ p: Double) -> [Float] {
        // a pebble into still water: a bright drop that falls fast
        var phase = 0.0
        let x = tone(0.2) { t in phase += 900 * p * exp(-t * 9) / rate + 160 / rate; return sin(2 * .pi * phase) * exp(-t * 14) }
        return envelope(x, attack: 0.003, release: 0.04)
    }

    static func hello(_ p: Double, _ seed: UInt64) -> [Float] {
        // a little babble in someone's own voice, two to four syllables, up at the end: "hi there!"
        var r = SeededRandom(mix(seed, 3))
        let syllables = 2 + Int(r.next() * 3)
        var out: [Float] = []
        for k in 0..<syllables {
            let len = 0.07 + Double(r.range(0, 0.04)), f = 250 * p * Double(r.range(0.85, 1.2)) * (k == syllables - 1 ? 1.25 : 1)
            let vowel = Double(r.range(700, 1100))
            var phase = 0.0
            let src = tone(len) { t in
                phase += f * (1 + (k == syllables - 1 ? 0.25 * t / len : -0.05 * t / len)) / rate
                return tanh(2 * sin(2 * .pi * phase))
            }
            let a = bandpass(src, vowel, q: 2.5), b = bandpass(src, vowel * 2.1, q: 3)
            out += envelope(zip(a, b).map { $0 + $1 * 0.5 }, attack: 0.01, release: 0.025)
            if k < syllables - 1 { out += silence(0.03 + Double(r.range(0, 0.02))) }
        }
        return out
    }

    // MARK: the parts

    /// a seed of its own for each sound (SeededRandom keeps only odd seeds: 4 and 5 would be one)
    static func mix(_ seed: UInt64, _ k: UInt64) -> UInt64 { (seed &+ k) &* 0x9E37_79B9_7F4A_7C15 ^ (k << 17) }

    static func tone(_ seconds: Double, _ f: (Double) -> Double) -> [Float] {
        let n = Int(seconds * rate)
        return (0..<n).map { Float(f(Double($0) / rate)) }
    }
    static func silence(_ seconds: Double) -> [Float] { [Float](repeating: 0, count: Int(seconds * rate)) }
    static func noise(_ seconds: Double, _ r: inout SeededRandom) -> [Float] { (0..<Int(seconds * rate)).map { _ in Float(r.range(-1, 1)) } }

    /// A linear fade in and a smooth fade out.
    static func envelope(_ x: [Float], attack: Double, release: Double) -> [Float] {
        let a = max(1, Int(attack * rate)), r = max(1, Int(release * rate)), n = x.count
        return x.enumerated().map { i, v in
            var g: Float = 1
            if i < a { g = Float(i) / Float(a) }
            if i >= n - r { g *= Float(0.5 - 0.5 * cos(.pi * Double(n - 1 - i) / Double(r))) }
            return v * g
        }
    }

    /// Scaled so its loudest sample is `peak`; the ends set to zero.
    static func finish(_ x: [Float], peak: Float) -> [Float] {
        let m = x.map(abs).max() ?? 0
        guard m > 0 else { return x }
        var y = x.map { $0 / m * peak }
        if !y.isEmpty { y[0] = 0; y[y.count - 1] = 0 }
        return y
    }

    // RBJ biquads
    static func biquad(_ x: [Float], _ b0: Double, _ b1: Double, _ b2: Double, _ a0: Double, _ a1: Double, _ a2: Double) -> [Float] {
        var y = [Float](repeating: 0, count: x.count)
        var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0
        for i in x.indices {
            let v = Double(x[i])
            let o = (b0 * v + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2) / a0
            x2 = x1; x1 = v; y2 = y1; y1 = o
            y[i] = Float(o)
        }
        return y
    }
    static func lowpass(_ x: [Float], _ f: Double, q: Double = 0.707) -> [Float] {
        let w = 2 * .pi * f / rate, al = sin(w) / (2 * q), c = cos(w)
        return biquad(x, (1 - c) / 2, 1 - c, (1 - c) / 2, 1 + al, -2 * c, 1 - al)
    }
    static func highpass(_ x: [Float], _ f: Double, q: Double = 0.707) -> [Float] {
        let w = 2 * .pi * f / rate, al = sin(w) / (2 * q), c = cos(w)
        return biquad(x, (1 + c) / 2, -(1 + c), (1 + c) / 2, 1 + al, -2 * c, 1 - al)
    }
    static func bandpass(_ x: [Float], _ f: Double, q: Double) -> [Float] {
        let w = 2 * .pi * f / rate, al = sin(w) / (2 * q), c = cos(w)
        return biquad(x, al, 0, -al, 1 + al, -2 * c, 1 - al)
    }
}
