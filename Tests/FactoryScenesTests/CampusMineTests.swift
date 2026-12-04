import Foundation
import Testing
@testable import FactoryScenes
import FactoryCore

/// The mine on the campus: what the art engine says about it, and how its people move.
@MainActor @Suite struct CampusMineTests {
    /// As blocky-campus.js exports it (made-up numbers): the clerk, the miners, the cart's run, and the portal's hit box
    /// with its base far below the ground.
    static let art: [String: Any] = [
        "view": [0, 0, 100, 100],
        "hits": ["building:mine": [[58, 6, 60, 8, 112], [60.9, 9.6, 62.4, 16, -18, -64]]],
        "mine": ["clerk": ["i": 52.5, "j": 9.4, "z": 7.6, "view": "SW", "pose": "typeB", "name": "clerk"],
                 "spots": [["i": 61.3, "j": 12.3, "z": -58, "view": "SE", "pose": "crouchPull", "name": "minerA"],
                           ["i": 61.75, "j": 13.9, "z": -58, "view": "SW", "pose": "crouch", "name": "minerB"]],
                 "cartRun": [[61.2, 14.8, -58], [61.2, 10, -58]]],
    ]

    @Test func theArtSaysWhereTheMinesPeopleAre() throws {
        let a = CampusArt(Self.art)
        let m = try #require(a.mine)
        #expect(m.clerk?.name == "clerk" && m.clerk?.pose == "typeB")
        #expect(m.spots.map(\.name) == ["minerA", "minerB"])
        #expect(m.cartRun.count == 2 && m.cartRun[1].j == 10)
        // the headframe stands on the ground; the portal's box hangs in the cliff
        let hits = try #require(a.hits["building:mine"])
        #expect(hits.map(\.base) == [0, -64])
    }

    @Test func noMineInTheArtIsNoMine() {
        #expect(CampusArt(["view": [0, 0, 1, 1]]).mine == nil)
    }

    /// Every pose the mine asks of its people is among the frames they get, from the side they show.
    @Test func theirPosesAreAmongTheirFrames() {
        let everyone = Set(Figure.specs.map { "\($0.pose)-\($0.view)" })
        for (pose, _, _) in CampusScene.clerkLoop { #expect(everyone.contains("\(pose)-SW"), "the clerk's \(pose)") }
        let miners = Set(Figure.minerSpecs.map { "\($0.pose)-\($0.view)" })
        for t in stride(from: 0.0, to: 1.4, by: 0.05) { #expect(miners.contains("\(CampusScene.minerRummage(t))-SE")) }
        for pose in ["walkA", "walkB", "crouchPull", "crouchToss", "idle", "crouch"] {
            #expect(miners.contains("\(pose)-NE") || miners.contains("\(pose)-SW"), "the cart miner's \(pose)")
        }
    }

    @Test func theHeadframeGoesWithItsOffice() {
        #expect(CampusScene.group("mine") == "office")
        #expect(CampusScene.group("office") == "office")
        #expect(CampusScene.group("engine") == "engine")
    }
}
