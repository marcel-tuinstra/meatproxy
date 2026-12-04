import AppKit
import FactoryCore
import ImageIO
import UniformTypeIdentifiers

/// The made-up screenshots of the demo factory (`--fixture`): drawings of a pretend puzzle app, Pebble Puzzles, for its
/// workstream "Offline streak sync" (W-002), made at start in the fixture's temporary folder. They show what a real
/// workstream's screenshots look like, and every one carries a DEMO mark: they are not screenshots of anything real.
enum FixtureScreenshots {
    /// Draws the images the fixture's W-002 lists, under `factory/` in `root`.
    static func write(into root: URL) {
        let screens: [(w: Int, h: Int, draw: (Canvas) -> Void)] = [(1280, 800, board), (390, 844, phone), (1280, 800, synced)]
        for (path, screen) in zip(Fixture.screenshotPaths, screens) {
            let url = root.appendingPathComponent("factory").appendingPathComponent(path)
            try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            guard let image = render(width: screen.w, height: screen.h, screen.draw),
                  let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { continue }
            CGImageDestinationAddImage(dest, image, nil)
            CGImageDestinationFinalize(dest)
        }
    }

    // MARK: the three screens

    /// The desktop app: the puzzle board, the streak in the top bar, synced.
    private static func board(_ c: Canvas) {
        c.page(0xF4F1EA)
        topBar(c, width: 1280, status: "Synced", statusColor: 0x2F8A5E)
        // the board: 6 × 6 pebbles on a tray
        c.box(x: 80, y: 120, w: 620, h: 620, r: 24, fill: 0xE4DDCF)
        let hues: [UInt32] = [0x6EA8FE, 0xFF9F43, 0x4CC38A, 0xC77DFF, 0xFF6B6B]
        for row in 0..<6 { for col in 0..<6 {
            let k = (row * 7 + col * 3) % 6
            if k == 5 { c.box(x: 110 + Double(col) * 96, y: 150 + Double(row) * 96, w: 80, h: 80, r: 40, fill: 0xD6CDBB) }
            else { c.box(x: 110 + Double(col) * 96, y: 150 + Double(row) * 96, w: 80, h: 80, r: 40, fill: hues[k]) }
        } }
        // beside it: today's puzzle and the streak
        c.text("Today's puzzle", x: 760, y: 128, size: 32, weight: .bold, color: 0x1E1E1E)
        c.text("Match three of a colour. 14 moves left.", x: 760, y: 176, size: 20, color: 0x5B5B5B)
        c.box(x: 760, y: 232, w: 440, h: 150, r: 18, fill: 0xFFFFFF)
        c.text("Streak", x: 788, y: 256, size: 18, weight: .semibold, color: 0x5B5B5B)
        c.text("12 days", x: 788, y: 284, size: 48, weight: .heavy, color: 0x1E1E1E)
        c.text("Kept on this Mac and your phone", x: 788, y: 346, size: 16, color: 0x2F8A5E)
        c.box(x: 760, y: 660, w: 220, h: 64, r: 16, fill: 0x1E1E1E)
        c.text("Play", x: 840, y: 678, size: 24, weight: .bold, color: 0xFFFFFF)
        demo(c, width: 1280, height: 800)
    }

    /// The phone in airplane mode: the streak is kept and will sync.
    private static func phone(_ c: Canvas) {
        c.page(0xF4F1EA)
        c.text("9:41", x: 28, y: 18, size: 17, weight: .semibold, color: 0x1E1E1E)
        c.text("✈︎", x: 330, y: 16, size: 18, color: 0x1E1E1E)
        c.box(x: 20, y: 64, w: 350, h: 88, r: 18, fill: 0xFFE9C7)
        c.text("You're offline", x: 40, y: 80, size: 19, weight: .bold, color: 0x7A4A00)
        c.text("Your streak is saved and syncs later.", x: 40, y: 110, size: 15, color: 0x7A4A00)
        c.text("Streak", x: 24, y: 184, size: 17, weight: .semibold, color: 0x5B5B5B)
        c.text("12 days", x: 24, y: 208, size: 44, weight: .heavy, color: 0x1E1E1E)
        let hues: [UInt32] = [0x6EA8FE, 0xFF9F43, 0x4CC38A, 0xC77DFF, 0xFF6B6B, 0xD6CDBB]
        for row in 0..<5 { for col in 0..<5 {
            c.box(x: 24 + Double(col) * 70, y: 290 + Double(row) * 70, w: 58, h: 58, r: 29, fill: hues[(row * 4 + col * 5) % 6])
        } }
        c.box(x: 24, y: 680, w: 342, h: 60, r: 16, fill: 0x1E1E1E)
        c.text("Play offline", x: 128, y: 696, size: 21, weight: .bold, color: 0xFFFFFF)
        c.box(x: 130, y: 818, w: 130, h: 5, r: 2.5, fill: 0x1E1E1E)
        demo(c, width: 390, height: 844)
    }

    /// Back online: the days played offline merged into the streak, no day lost.
    private static func synced(_ c: Canvas) {
        c.page(0xF4F1EA)
        topBar(c, width: 1280, status: "Synced just now", statusColor: 0x2F8A5E)
        c.text("Welcome back", x: 80, y: 128, size: 36, weight: .bold, color: 0x1E1E1E)
        c.text("3 days played offline were added to your streak.", x: 80, y: 180, size: 20, color: 0x5B5B5B)
        // the streak calendar: two weeks, the offline days marked
        let days = ["M", "T", "W", "T", "F", "S", "S"]
        for (n, d) in days.enumerated() { c.text(d, x: 104 + Double(n) * 92, y: 250, size: 16, weight: .semibold, color: 0x8A8A8A) }
        for k in 0..<14 {
            let x = 80 + Double(k % 7) * 92, y = 286 + Double(k / 7) * 92
            let played = k < 12, offline = (9...11).contains(k)
            c.box(x: x, y: y, w: 72, h: 72, r: 16, fill: offline ? 0xFFE9C7 : played ? 0xCDEFD9 : 0xE4DDCF)
            if played { c.text(offline ? "✈︎" : "✓", x: x + 26, y: y + 20, size: 26, weight: .bold, color: offline ? 0x7A4A00 : 0x2F8A5E) }
        }
        c.box(x: 820, y: 250, w: 380, h: 220, r: 18, fill: 0xFFFFFF)
        c.text("Streak", x: 848, y: 274, size: 18, weight: .semibold, color: 0x5B5B5B)
        c.text("12 days", x: 848, y: 302, size: 52, weight: .heavy, color: 0x1E1E1E)
        c.text("No day lost", x: 848, y: 372, size: 18, weight: .semibold, color: 0x2F8A5E)
        c.text("Merged from iPhone at 08:12", x: 848, y: 404, size: 16, color: 0x8A8A8A)
        demo(c, width: 1280, height: 800)
    }

    private static func topBar(_ c: Canvas, width: Double, status: String, statusColor: UInt32) {
        c.box(x: 0, y: 0, w: width, h: 72, r: 0, fill: 0xFFFFFF)
        c.box(x: 24, y: 20, w: 32, h: 32, r: 16, fill: 0x6EA8FE)
        c.text("Pebble Puzzles", x: 72, y: 22, size: 22, weight: .bold, color: 0x1E1E1E)
        c.box(x: width - 230, y: 20, w: 200, h: 32, r: 16, fill: 0xE8F6EE)
        c.box(x: width - 216, y: 32, w: 8, h: 8, r: 4, fill: statusColor)
        c.text(status, x: width - 198, y: 26, size: 16, weight: .semibold, color: statusColor)
    }

    /// A DEMO mark in a corner: made-up, not a real screenshot.
    private static func demo(_ c: Canvas, width: Double, height: Double) {
        c.box(x: width - 92, y: height - 44, w: 76, h: 28, r: 6, fill: 0x1E1E1E)
        c.text("DEMO", x: width - 79, y: height - 40, size: 15, weight: .heavy, color: 0xFFD83D)
    }

    // MARK: drawing

    /// A top-left drawing surface over a bitmap.
    final class Canvas {
        let ctx: CGContext
        init(_ ctx: CGContext) { self.ctx = ctx }
        func page(_ hex: UInt32) { ctx.setFillColor(color(hex).cgColor); ctx.fill(CGRect(x: 0, y: 0, width: ctx.width, height: ctx.height)) }
        func box(x: Double, y: Double, w: Double, h: Double, r: Double, fill: UInt32) {
            let path = CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: r, cornerHeight: r, transform: nil)
            ctx.addPath(path); ctx.setFillColor(color(fill).cgColor); ctx.fillPath()
        }
        func text(_ s: String, x: Double, y: Double, size: Double, weight: NSFont.Weight = .regular, color hex: UInt32) {
            let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color(hex)]
            NSAttributedString(string: s, attributes: attrs).draw(at: NSPoint(x: x, y: y))
        }
        private func color(_ hex: UInt32) -> NSColor {
            NSColor(srgbRed: Double((hex >> 16) & 255) / 255, green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255, alpha: 1)
        }
    }

    private static func render(width: Int, height: Int, _ draw: (Canvas) -> Void) -> CGImage? {
        guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        // flip, so y runs down like a screen and text stands upright
        ctx.translateBy(x: 0, y: CGFloat(height)); ctx.scaleBy(x: 1, y: -1)
        let previous = NSGraphicsContext.current
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
        draw(Canvas(ctx))
        NSGraphicsContext.current = previous
        return ctx.makeImage()
    }
}
