import AppKit
import FactoryCore
import ImageIO
import UniformTypeIdentifiers

/// The made-up screenshots of the demo factory (`--fixture`): blocky drawings of a pretend puzzle board, made at start in
/// the fixture's temporary folder. They are not screenshots of anything real.
enum FixtureScreenshots {
    /// Draws the images the fixture's W-002 lists, under `factory/` in `root`.
    static func write(into root: URL) {
        let sizes: [(w: Int, h: Int, hue: Double)] = [(1280, 800, 0.58), (390, 844, 0.08), (1280, 800, 0.33)]
        for (path, spec) in zip(Fixture.screenshotPaths, sizes) {
            let url = root.appendingPathComponent("factory").appendingPathComponent(path)
            try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            guard let image = draw(width: spec.w, height: spec.h, hue: spec.hue),
                  let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { continue }
            CGImageDestinationAddImage(dest, image, nil)
            CGImageDestinationFinalize(dest)
        }
    }

    /// A dark page with a grid of square "pebbles" in one colour family.
    private static func draw(width: Int, height: Int, hue: Double) -> CGImage? {
        guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.setFillColor(NSColor(white: 0.1, alpha: 1).cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let cell = CGFloat(min(width, height)) / 8
        let cols = Int(CGFloat(width) / cell), rows = Int(CGFloat(height) / cell)
        for r in 0..<rows { for c in 0..<cols {
            let shade = 0.45 + 0.4 * Double((r * 3 + c * 5) % 4) / 3
            ctx.setFillColor(NSColor(hue: hue, saturation: 0.55, brightness: shade, alpha: 1).cgColor)
            ctx.fill(CGRect(x: CGFloat(c) * cell + 6, y: CGFloat(r) * cell + 6, width: cell - 12, height: cell - 12))
        } }
        return ctx.makeImage()
    }
}
