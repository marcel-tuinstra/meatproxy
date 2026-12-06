import CoreGraphics
import Testing
@testable import FactoryScenes

/// Playing with the island (5 Dec): birds that really fly, what a click makes things do, and the sounds they make.
struct CampusPlayTests {
    @Test func aFlockFliesARoundOverTheWholeIslandAndFacesTheWayItGoes() {
        for n in 0..<3 {
            var xs: [CGFloat] = [], ys: [CGFloat] = []
            var last = CampusPlay.flock(0, n).p
            for k in 1...900 {
                let t = Double(k) * 0.1, f = CampusPlay.flock(t, n)
                xs.append(f.p.x); ys.append(f.p.y)
                // it faces the way it moves across the screen
                if abs(f.p.x - last.x) > 0.05 { #expect(f.right == (f.p.x > last.x), "flock \(n) at \(t)") }
                // and it flies, never jumps: under about four tiles a second
                #expect(hypot(f.p.x - last.x, f.p.y - last.y) < 7)
                last = f.p
            }
            // far across the island (it is about 1600 art units wide) and up and down over it
            #expect(xs.max()! - xs.min()! > 600)
            #expect(ys.max()! - ys.min()! > 150)
        }
        // the flocks are not in step
        #expect(CampusPlay.flock(10, 0).p != CampusPlay.flock(10, 1).p)
    }

    @Test func aPerchedBirdTakesOffLoopsRoundAndLandsWhereItSat() {
        for way: CGFloat in [1, -1] {
            #expect(CampusPlay.flight(0, way: way).p == .zero)
            let end = CampusPlay.flight(1, way: way).p
            #expect(abs(end.x) < 0.001 && abs(end.y) < 0.001)
            var far: CGFloat = 0
            for k in 1..<100 {
                let f = CampusPlay.flight(Double(k) / 100, way: way)
                #expect(f.p.y > 0, "never below its perch")
                far = max(far, f.p.x * way)
            }
            #expect(far > 120)
            // it leaves and lands gently
            #expect(hypot(CampusPlay.flight(0.01, way: way).p.x, CampusPlay.flight(0.01, way: way).p.y) < 2)
        }
    }

    @Test func wingsBeatThenGlide() {
        let beats = stride(from: 0.0, to: 3.4, by: 0.02).map { CampusPlay.wings($0) }
        #expect(beats.contains { $0 < 0.7 })
        #expect(beats.suffix(50).allSatisfy { $0 == 1 })
        #expect(stride(from: 2.0, to: 3.0, by: 0.05).contains { CampusPlay.wings($0, beating: true) < 1 })
    }

    @Test func theBalloonRisesOnItsBurnerAndSinksBackToWhereItWas() {
        #expect(CampusPlay.balloonLift(0) == 0)
        #expect(CampusPlay.flame(0.5) > 0.5 && CampusPlay.flame(2) == 0)
        // up while the burner roars, held at the top, back down to nothing
        let ups = stride(from: 0.0, to: 4, by: 0.1).map(CampusPlay.balloonLift)
        #expect(zip(ups, ups.dropFirst()).allSatisfy { $0 <= $1 })
        #expect(CampusPlay.balloonLift(5) == CampusPlay.top)
        #expect(CampusPlay.balloonLift(11) > 0 && CampusPlay.balloonLift(11) < CampusPlay.top)
        #expect(CampusPlay.balloonLift(16) == 0)
        // fired again halfway down, it climbs on from where it is, no jump
        let now = CampusPlay.balloonLift(10), again = CampusPlay.refire(lift: now)
        #expect(abs(CampusPlay.balloonLift(again) - now) < 0.1)
        #expect(CampusPlay.balloonLift(again + 0.5) > now)
    }

    @Test func aHopAndABobComeBackToRest() {
        #expect(CampusPlay.hop(0.175, height: 5) > 4.9)
        #expect(CampusPlay.hop(1, height: 5) == 0 && CampusPlay.hop(-1, height: 5) == 0)
        #expect(CampusPlay.bob(0.1, depth: 7) < 0)
        #expect(CampusPlay.bob(1.3, depth: 7) == 0)
    }

    @Test func everyThingToPlayWithSaysWhatItIsAndWhatAClickDoes() {
        for kind in ["car", "duck", "balloon", "bird", "flyer", "pigeon", "squirrel:SW", "climber", "cloud", "islet", "local"] {
            let w = CampusScene.words(kind, name: "x", role: "dev")
            #expect(!w.0.isEmpty && w.1.hasPrefix("Click"), "\(kind)")
        }
        #expect(CampusScene.words("car", name: "car:0").0 == "Post van")
        #expect(CampusScene.words("local", name: "local:3", role: "designer").0 == "Designer")
        #expect(!CampusScene.greeting("local:3", 12).isEmpty)
    }

    @Test(arguments: SoundClips.Sound.allCases) func everyRecordingIsThereCleanAndNotTooLong(sound: SoundClips.Sound) {
        let n = SoundClips.variants[sound] ?? 0
        #expect(n >= 1)
        for k in 1...max(1, n) {
            let x = SoundClips.make(sound, variant: k)
            let seconds = Double(x.count) / SoundClips.rate
            // in the bundle, and short; only the murmur is a long loop
            #expect(seconds > 0.15 && seconds < (sound == .murmur ? 30 : 6.5), "\(sound)\(k) lasts \(seconds) s")
            #expect(x.allSatisfy { $0.isFinite })
            let peak = x.map(abs).max() ?? 0
            #expect(peak <= 1 && peak > 0.3, "\(sound)\(k) peaks at \(peak)")
            // no click at either end: it starts and stops quietly
            #expect(x.prefix(8).allSatisfy { abs($0) < 0.05 } && x.suffix(8).allSatisfy { abs($0) < 0.05 }, "\(sound)\(k) clicks")
            let rms = (x.map { $0 * $0 }.reduce(0, +) / Float(x.count)).squareRoot()
            #expect(rms > 0.01, "\(sound)\(k) is almost silent")
        }
    }

    @Test func aRecordingPitchedOrCutShortStaysClean() {
        let quack = SoundClips.make(.quack, variant: 1), higher = SoundClips.make(.quack, variant: 1, pitch: 1.1)
        #expect(abs(Double(higher.count) - Double(quack.count) / 1.1) < 3)
        let burst = SoundClips.make(.type, variant: 2, length: 1.2)
        #expect(abs(Double(burst.count) / SoundClips.rate - 1.2) < 0.01)
        #expect(burst.suffix(30).allSatisfy { abs($0) < 0.05 })
    }

    @Test func aDuckAndAVanKeepTheirOwnSoundButMoreThanOneIsHeard() {
        // the same seed, the same recording
        #expect(SoundClips.variant(.quack, seed: 3) == SoundClips.variant(.quack, seed: 3))
        // and seeds spread over all of them
        let picked = Set((0..<60).map { SoundClips.variant(.quack, seed: UInt64($0)) })
        #expect(picked == Set(1...5))
        #expect(Set((0..<60).map { SoundClips.variant(.honk, seed: UInt64($0)) }).count == 4)
    }
}

/// The sky's draw order (6 Dec): a bird is sorted by the tile under it at its height, so a tower in front hides it.
struct SkyDepthTests {
    @Test func theTileUnderAPointInTheSkyIsWhereItProjectsFrom() {
        for (i, j, z) in [(28.0, 22.0, 150.0), (3.0, 40.0, 90.0), (-5.0, 12.5, 0.0)] as [(CGFloat, CGFloat, CGFloat)] {
            let p = CGPoint(x: (i - j) * 16, y: (i + j) * 8 - z * 1.08)
            let u = CampusPlay.underSky(p, z: z)
            #expect(abs(u.i - i) < 0.001 && abs(u.j - j) < 0.001)
        }
    }
}
