import CoreGraphics
import FactoryCore
import Testing
@testable import FactoryScenes

/// The workfloor out loud (6 Dec): what people do decides what you hear, and the murmur follows how busy it is.
struct WorkfloorSoundsTests {
    typealias P = WorkfloorSounds.Person

    func typist(_ id: String, step: Int, pose: String = "type") -> P {
        P(id: id, pose: pose, step: step, state: .working, room: "development", seated: true, burst: 2.4)
    }

    @Test func someoneWhoStartsTypingIsHeardTypingForAsLongAsTheyType() {
        var w = WorkfloorSounds()
        #expect(w.step([typist("a", step: 12)], dt: 0.1).cues.isEmpty)
        let out = w.step([typist("a", step: 0)], dt: 0.1)
        #expect(out.cues.map(\.sound) == [.type])
        #expect(out.cues.first?.length == 2.4)
        // the strokes that follow make no new burst
        #expect(w.step([typist("a", step: 1, pose: "typeB")], dt: 0.2).cues.isEmpty)
    }

    @Test func aFloorYouOpenDoesNotGoOffAllAtOnce() {
        var w = WorkfloorSounds()
        let all = (0..<8).map { typist("p\($0)", step: 0) } + [P(id: "w", pose: "ask", step: 0, state: .waiting, room: "needsYou")]
        #expect(w.step(all, dt: 0.1).cues.isEmpty)
    }

    @Test func noMoreThanFourKeyboardsAtOnce() {
        var w = WorkfloorSounds()
        _ = w.step((0..<8).map { typist("p\($0)", step: 12) }, dt: 0.1)
        let out = w.step((0..<8).map { typist("p\($0)", step: 0) }, dt: 0.1)
        #expect(out.cues.filter { $0.sound == .type }.count == WorkfloorSounds.keyboards)
        // once those have finished, others are heard again
        _ = w.step((0..<8).map { typist("p\($0)", step: 1) }, dt: 2.5)
        #expect(!w.step((0..<8).map { typist("p\($0)", step: 0) }, dt: 0.1).cues.isEmpty)
    }

    @Test func aPhoneRingsWhenSomeoneStartsWaitingButNotOverAndOver() {
        var w = WorkfloorSounds()
        func at(_ s: SessionState, _ id: String = "a") -> P { P(id: id, pose: "idle", step: 0, state: s, room: "development") }
        _ = w.step([at(.working), at(.working, "b")], dt: 0.1)
        #expect(w.step([at(.waiting), at(.working, "b")], dt: 0.1).cues.map(\.sound) == [.phone])
        // a second one a moment later stays quiet: one ringing phone is enough
        #expect(w.step([at(.waiting), at(.waiting, "b")], dt: 1).cues.isEmpty)
        // done: the printer or the stapler
        let done = w.step([at(.done), at(.waiting, "b")], dt: 0.1).cues.map(\.sound)
        #expect(done == [.printer] || done == [.stapler])
    }

    @Test func aChairWhenSomeoneGetsUpAndTheCoffeeMachineInTheLounge() {
        var w = WorkfloorSounds()
        let sitting = P(id: "a", pose: "sit", step: 0, state: .working, room: "development", seated: true)
        var walking = sitting; walking.walking = true; walking.seated = false
        _ = w.step([sitting], dt: 0.1)
        #expect(w.step([walking], dt: 0.1).cues.map(\.sound) == [.chair])
        var arrived = walking; arrived.walking = false; arrived.room = FloorRoom.lounge.rawValue; arrived.pose = "mug"
        #expect(w.step([arrived], dt: 0.1).cues.map(\.sound).contains(.coffee))
    }

    @Test func theMurmurFollowsHowBusyTheFloorIs() {
        #expect(WorkfloorSounds.hum([]) == 0)
        let few = (0..<2).map { typist("p\($0)", step: 0) }, many = (0..<12).map { typist("p\($0)", step: 0) }
        #expect(WorkfloorSounds.hum(few) > 0 && WorkfloorSounds.hum(few) < WorkfloorSounds.hum(many))
        #expect(WorkfloorSounds.hum(many) <= 1)
        // a floor of people who are done is quieter than one at work
        let resting = (0..<6).map { P(id: "d\($0)", pose: "mug", step: 0, state: .done, room: "lounge") }
        #expect(WorkfloorSounds.hum(resting) < WorkfloorSounds.hum((0..<6).map { typist("p\($0)", step: 0) }))
    }

    @Test func someoneOutOfViewIsHeardSofter() {
        var w = WorkfloorSounds()
        var far = typist("a", step: 12); far.visible = false
        _ = w.step([far], dt: 0.1)
        far.step = 0
        #expect((w.step([far], dt: 0.1).cues.first?.gain ?? 1) < 0.4)
    }

    @Test func aLoopSaysWhichStepIsOnAndHowLongItsTypingLasts() {
        let loop = IdleMotion.loop(state: .working, room: "development", spotPose: "type", seated: true, helper: false)
        #expect(IdleMotion.step(loop, t: 0.05) == 0)
        #expect(IdleMotion.step(loop, t: 0.25) == 1)
        #expect(abs(IdleMotion.burst(loop) - 2.4) < 0.001)
        #expect(IdleMotion.burst([("read", "calm", 3)]) == 0)
    }
}
