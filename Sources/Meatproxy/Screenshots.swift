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

/// The screenshots open in the viewer: which ones, which of them, and the workstream they belong to.
struct ShownScreenshot: Equatable {
    var urls: [URL]
    var index: Int
    /// "W-002 · Offline streak sync"
    var title: String
    var url: URL { urls[min(max(index, 0), urls.count - 1)] }

    /// "board-offline.png" → "Board offline"
    static func name(_ url: URL) -> String {
        let words = url.deletingPathExtension().lastPathComponent.replacingOccurrences(of: "_", with: " ").replacingOccurrences(of: "-", with: " ")
        return words.prefix(1).uppercased() + words.dropFirst()
    }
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
            Eyebrow(ScreenshotCountTag.words(urls.count))
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 84, maximum: 96), spacing: 8)], alignment: .leading, spacing: 8) {
                ForEach(Array(urls.enumerated()), id: \.element) { n, url in
                    ScreenshotThumb(shown: ShownScreenshot(urls: urls, index: n, title: "\(workstream.id) · \(workstream.title)"))
                }
            }
        }
    }
}

/// One thumbnail: a small rounded well, the selection's rim under the pointer; a click opens the viewer on it.
struct ScreenshotThumb: View {
    @EnvironmentObject private var model: AppModel
    let shown: ShownScreenshot
    @State private var image: NSImage?
    @State private var hover = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 6)
        Button { model.screenshotShown = shown } label: {
            Color.well
                .aspectRatio(1, contentMode: .fit)
                .overlay { if let image { Image(nsImage: image).resizable().scaledToFill() } }
                .clipShape(shape)
                .overlay(shape.strokeBorder(hover ? Color.selection : Color.divider, lineWidth: 2))
                .background(shape.fill(Color.plinth).offset(y: 2))
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
        .help(ShownScreenshot.name(shown.url))
        .accessibilityLabel("Screenshot \(shown.index + 1) of \(shown.urls.count), \(ShownScreenshot.name(shown.url))")
        .task(id: shown.url) { image = await ScreenshotLoader.load(shown.url, maxPixel: 240) }
    }
}

/// The viewer: a sheet over the dimmed world with the screenshot as large as fits, which one of how many, and the
/// arrows (← →) to the others. Escape, the cross or a click beside it closes it.
struct ScreenshotOverlay: View {
    @EnvironmentObject private var model: AppModel
    let shown: ShownScreenshot
    @State private var image: NSImage?

    var body: some View {
        ZStack {
            Color.ink.opacity(0.82).ignoresSafeArea().contentShape(Rectangle()).onTapGesture { close() }
            sheet.padding(.horizontal, 64).padding(.vertical, 48)
        }
        .accessibilityAddTraits(.isModal)
        .task(id: shown.url) { image = await ScreenshotLoader.load(shown.url, maxPixel: 2400) }
    }

    private var sheet: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Eyebrow("\(shown.title) · \(shown.index + 1) of \(shown.urls.count)")
                    Text(ShownScreenshot.name(shown.url)).font(.s19).foregroundStyle(Color.inkText).lineLimit(1)
                        .accessibilityAddTraits(.isHeader)
                }
                Spacer(minLength: 0)
                CloseButton(action: close)
            }
            picture.frame(maxWidth: .infinity, maxHeight: .infinity)
            if shown.urls.count > 1 {
                HStack(spacing: 8) {
                    Button { step(-1) } label: { SpelLabel("Previous", icon: "back", key: "←") }
                        .buttonStyle(SpelButtonStyle(kind: .secondary, size: .s))
                        .keyboardShortcut(.leftArrow, modifiers: [])
                        .disabled(shown.index == 0)
                    Spacer(minLength: 0)
                    Text(shown.url.lastPathComponent).font(.mono12).foregroundStyle(Color.muted).lineLimit(1).truncationMode(.middle)
                    Spacer(minLength: 0)
                    Button { step(1) } label: {
                        HStack(spacing: 8) { Text("Next"); PixelIcon("chev", color: .muted); KeyCap("→") }
                    }
                        .buttonStyle(SpelButtonStyle(kind: .secondary, size: .s))
                        .keyboardShortcut(.rightArrow, modifiers: [])
                        .disabled(shown.index == shown.urls.count - 1)
                }
            }
            Button("Close", action: close).keyboardShortcut(.cancelAction).opacity(0).frame(width: 0, height: 0).accessibilityHidden(true)
        }
        .spelPanel()
        .onTapGesture { }   // a click on the sheet itself keeps it open
    }

    @ViewBuilder private var picture: some View {
        let shape = RoundedRectangle(cornerRadius: 10)
        ZStack {
            shape.fill(Color.well)
            if let image {
                Image(nsImage: image).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius: 6)).padding(10)
                    .accessibilityLabel("Screenshot \(ShownScreenshot.name(shown.url))")
            }
        }
        .overlay(shape.strokeBorder(Color.divider, lineWidth: 2))
    }

    private func step(_ by: Int) {
        let next = shown.index + by
        guard shown.urls.indices.contains(next) else { return }
        model.screenshotShown?.index = next
    }

    private func close() { model.screenshotShown = nil }
}
