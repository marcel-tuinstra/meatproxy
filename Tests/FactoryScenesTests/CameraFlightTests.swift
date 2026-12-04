import Foundation
import SpriteKit
import Testing
@testable import FactoryScenes

@MainActor @Suite struct CameraFlightTests {
    @Test func interruptedFlightStillFinishesItsNavigation() async throws {
        let scene = WorldScene(size: CGSize(width: 800, height: 600))
        var finished = false
        scene.fly(center: CGPoint(x: 10, y: 10), scale: 1, duration: 0.01) { finished = true }
        scene.cam.removeAllActions()
        try await Task.sleep(for: .milliseconds(500))
        #expect(finished)
    }

    @Test func aNewFlightCancelsTheOldCompletion() async throws {
        let scene = WorldScene(size: CGSize(width: 800, height: 600))
        var oldFinished = false
        scene.fly(center: .zero, scale: 1, duration: 0.01) { oldFinished = true }
        scene.animationsEnabled = false
        var newFinished = false
        scene.fly(center: CGPoint(x: 20, y: 20), scale: 1) { newFinished = true }
        try await Task.sleep(for: .milliseconds(500))
        #expect(newFinished)
        #expect(!oldFinished)
    }
}
