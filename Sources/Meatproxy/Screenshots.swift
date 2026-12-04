import AppKit
import FactoryCore
import ImageIO
import SwiftUI

// MARK: screenshots on a workstream (contract v7, W-002)
// Meatproxy only reads them: the CEO lists files under factory/ in a workstream's `screenshots:`, FactoryCore resolves
// which of them count, and these views show them. Boxes only (D32); decoding happens off the main thread.

/// Decodes an image file at a limited size, so a large screenshot never sits in memory whole.
enum ScreenshotLoader {
    static func image(at url: URL, maxPixel: Int) -> NSImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                                        kCGImageSourceThumbnailMaxPixelSize: maxPixel]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
    }

    static func load(_ url: URL, maxPixel: Int) async -> NSImage? {
        await Task.detached(priority: .utility) { image(at: url, maxPixel: maxPixel) }.value
    }
}

/// The readable screenshots of a workstream, resolved off the main thread. Empty for a factory below v7.
struct ScreenshotList<Content: View>: View {
    let factory: Factory?
    let workstream: Workstream
    @ViewBuilder let content: ([URL]) -> Content
    @State private var urls: [URL] = []

    var body: some View {
        ZStack {
            content(urls)
            Color.clear.frame(width: 0, height: 0).accessibilityHidden(true)
        }.task(id: key) { await resolve() }
    }

    private var key: String { "\(factory?.root ?? "")|\(factory?.contractVersion ?? 0)|\(workstream.screenshots.joined(separator: ","))" }

    private func resolve() async {
        guard let factory, !workstream.screenshots.isEmpty else { urls = []; return }
        let w = workstream
        let found = await Task.detached(priority: .utility) { factory.screenshots(of: w) }.value
        guard !Task.isCancelled else { return }
        urls = found
    }
}

/// "3 screenshots" on a Work tab row; nothing when none can be read.
struct ScreenshotCountTag: View {
    let factory: Factory?
    let workstream: Workstream

    var body: some View {
        ScreenshotList(factory: factory, workstream: workstream) { urls in
            if !urls.isEmpty { Tag(Self.words(urls.count), icon: "file") }
        }
    }

    static func words(_ n: Int) -> String { n == 1 ? "1 screenshot" : "\(n) screenshots" }
}

/// The strip of square thumbnails under the road in an opened workstream; hidden when none can be read.
struct ScreenshotStrip: View {
    let factory: Factory?
    let workstream: Workstream

    var body: some View {
        ScreenshotList(factory: factory, workstream: workstream) { urls in
            if !urls.isEmpty { strip(urls) }
        }
    }

    private func strip(_ urls: [URL]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Eyebrow(ScreenshotCountTag.words(urls.count).capitalized)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 84, maximum: 96), spacing: 8)], alignment: .leading, spacing: 8) {
                ForEach(urls, id: \.self) { ScreenshotThumb(url: $0) }
            }
        }
    }
}

/// One thumbnail: a square box, a lit edge under the pointer; a click opens it larger.
struct ScreenshotThumb: View {
    @EnvironmentObject private var model: AppModel
    let url: URL
    @State private var image: NSImage?
    @State private var hover = false

    var body: some View {
        Button { model.screenshotShown = url } label: { box }
            .buttonStyle(.plain)
            .onHover { hover = $0 }
            .help(url.lastPathComponent)
            .accessibilityLabel("Screenshot \(url.lastPathComponent)")
            .task(id: url) { image = await ScreenshotLoader.load(url, maxPixel: 240) }
    }

    private var box: some View {
        Color.well
            .aspectRatio(1, contentMode: .fit)
            .overlay { picture }
            .clipped()
            .overlay(Rectangle().strokeBorder(hover ? Color.selection : Color.border, lineWidth: 2))
            .contentShape(Rectangle())
    }

    @ViewBuilder private var picture: some View {
        if let image { Image(nsImage: image).resizable().scaledToFill() }
    }
}

/// A screenshot enlarged over the window: Escape or a click outside closes it.
struct ScreenshotOverlay: View {
    @EnvironmentObject private var model: AppModel
    let url: URL
    @State private var image: NSImage?

    var body: some View {
        ZStack {
            Color.ink.opacity(0.82).ignoresSafeArea().contentShape(Rectangle()).onTapGesture { close() }
            picture.padding(40)
            Button("Close", action: close).keyboardShortcut(.cancelAction).opacity(0).frame(width: 0, height: 0).accessibilityHidden(true)
        }
        .accessibilityAddTraits(.isModal)
        .task(id: url) { image = await ScreenshotLoader.load(url, maxPixel: 2400) }
    }

    @ViewBuilder private var picture: some View {
        if let image {
            Image(nsImage: image).resizable().scaledToFit()
                .overlay(Rectangle().strokeBorder(Color.border, lineWidth: 2))
                .onTapGesture { }
                .accessibilityLabel("Screenshot \(url.lastPathComponent)")
        }
    }

    private func close() { model.screenshotShown = nil }
}
