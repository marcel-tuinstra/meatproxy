import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import FactoryCore

/// A workstream's screenshots (contract v7): the field is read, and only files inside factory/ count.
/// Synthetic data only: tiny generated PNGs in a temporary folder.
@Suite struct ScreenshotTests {
    private let fm = FileManager.default

    /// A temp project folder with an empty factory/ in it; the caller's PNGs go under factory/.
    private func project() throws -> (root: URL, factory: URL) {
        let root = fm.temporaryDirectory.appendingPathComponent("mp-shots-\(UUID().uuidString)")
        let factory = root.appendingPathComponent("factory")
        try fm.createDirectory(at: factory, withIntermediateDirectories: true)
        return (root, factory)
    }

    /// Writes a 2x2 PNG (or, for another extension, the same bytes) at `rel` under `base`.
    @discardableResult
    private func png(_ rel: String, under base: URL) throws -> URL {
        let url = base.appendingPathComponent(rel)
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let ctx = try #require(CGContext(data: nil, width: 2, height: 2, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                         bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.setFillColor(CGColor(red: 0.2, green: 0.6, blue: 0.4, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: 2, height: 2))
        let dest = try #require(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(dest, try #require(ctx.makeImage()), nil)
        #expect(CGImageDestinationFinalize(dest))
        return url
    }

    private func names(_ urls: [URL]) -> [String] { urls.map(\.lastPathComponent) }

    // MARK: parsing

    private func workstream(_ extra: String) -> Workstream? {
        FactoryText.workstream("---\nid: W-001\ntitle: Look\nphase: build\n\(extra)---\n\n## Log\n")
    }

    @Test func theListIsParsedFromTheFrontMatter() throws {
        let w = try #require(workstream("screenshots: [screenshots/a.png, \"screenshots/b.jpg\"]   # v7\n"))
        #expect(w.screenshots == ["screenshots/a.png", "screenshots/b.jpg"])
    }

    @Test func aWorkstreamWithoutTheFieldParsesAsBefore() throws {
        let w = try #require(workstream(""))
        #expect(w.screenshots.isEmpty && w.id == "W-001" && w.phase == .build)
        #expect(try #require(workstream("screenshots: null\n")).screenshots.isEmpty)
    }

    // MARK: resolving

    @Test func keepsTheOrderGiven() throws {
        let p = try project()
        for n in ["a.png", "b.png", "c.png"] { try png("shots/\(n)", under: p.factory) }
        let urls = ScreenshotResolver.resolve(["shots/c.png", "shots/a.png", "shots/b.png"], factoryFolder: p.factory)
        #expect(names(urls) == ["c.png", "a.png", "b.png"])
    }

    @Test func dropsAPathThatLeavesFactory() throws {
        let p = try project()
        try png("outside.png", under: p.root)
        try png("inside.png", under: p.factory)
        let urls = ScreenshotResolver.resolve(["../outside.png", "shots/../../outside.png", "inside.png"], factoryFolder: p.factory)
        #expect(names(urls) == ["inside.png"])
    }

    @Test func dropsASiblingFolderThatSharesThePrefix() throws {
        let p = try project()
        try png("x.png", under: p.root.appendingPathComponent("factory-private"))
        #expect(ScreenshotResolver.resolve(["../factory-private/x.png"], factoryFolder: p.factory).isEmpty)
    }

    @Test func dropsAnAbsolutePath() throws {
        let p = try project()
        let inside = try png("inside.png", under: p.factory)
        #expect(ScreenshotResolver.resolve([inside.path], factoryFolder: p.factory).isEmpty)
    }

    @Test func dropsASymlinkThatPointsOut() throws {
        let p = try project()
        let target = try png("secret.png", under: p.root.appendingPathComponent("elsewhere"))
        try fm.createSymbolicLink(at: p.factory.appendingPathComponent("link.png"), withDestinationURL: target)
        try fm.createSymbolicLink(at: p.factory.appendingPathComponent("linked"), withDestinationURL: target.deletingLastPathComponent())
        #expect(ScreenshotResolver.resolve(["link.png", "linked/secret.png"], factoryFolder: p.factory).isEmpty)
    }

    @Test func keepsASymlinkThatStaysInside() throws {
        let p = try project()
        let real = try png("real/board.png", under: p.factory)
        try fm.createSymbolicLink(at: p.factory.appendingPathComponent("alias.png"), withDestinationURL: real)
        #expect(ScreenshotResolver.resolve(["alias.png"], factoryFolder: p.factory).count == 1)
    }

    @Test func dropsOtherExtensionsAndAcceptsAnyCase() throws {
        let p = try project()
        for n in ["a.gif", "b.pdf", "c.txt", "d.PNG", "e.JpG", "f.jpeg", "g.webp", "noext"] { try png(n, under: p.factory) }
        let urls = ScreenshotResolver.resolve(["a.gif", "b.pdf", "c.txt", "d.PNG", "e.JpG", "f.jpeg", "g.webp", "noext"], factoryFolder: p.factory)
        #expect(names(urls) == ["d.PNG", "e.JpG", "f.jpeg", "g.webp"])
    }

    @Test func dropsAMissingFileAndAFolder() throws {
        let p = try project()
        try png("here.png", under: p.factory)
        try fm.createDirectory(at: p.factory.appendingPathComponent("folder.png"), withIntermediateDirectories: true)
        let urls = ScreenshotResolver.resolve(["gone.png", "folder.png", "here.png"], factoryFolder: p.factory)
        #expect(names(urls) == ["here.png"])
    }

    @Test func dropsAnImageFileThatCannotBeDecoded() throws {
        let p = try project()
        try Data("not an image".utf8).write(to: p.factory.appendingPathComponent("broken.png"))
        try png("valid.png", under: p.factory)
        #expect(names(ScreenshotResolver.resolve(["broken.png", "valid.png"], factoryFolder: p.factory)) == ["valid.png"])
    }

    @Test func showsAtMostSix() throws {
        let p = try project()
        let all = (1...9).map { "s\($0).png" }
        for n in all { try png(n, under: p.factory) }
        let urls = ScreenshotResolver.resolve(all, factoryFolder: p.factory)
        #expect(names(urls) == Array(all.prefix(6)))
    }

    // MARK: the contract version

    @Test func aFactoryBelowV7IgnoresTheList() throws {
        let p = try project()
        try png("a.png", under: p.factory)
        let w = Workstream(id: "W-001", title: "Look", phase: .build, screenshots: ["a.png"])
        var f = Factory(root: p.root.path)
        f.contract = 6
        #expect(f.screenshots(of: w).isEmpty)
        f.contract = FactoryContract.screenshots
        #expect(names(f.screenshots(of: w)) == ["a.png"])
        #expect(FactoryContract.current >= FactoryContract.screenshots)
    }
}
