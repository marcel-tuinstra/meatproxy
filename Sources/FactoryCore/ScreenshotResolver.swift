import Foundation
#if canImport(ImageIO)
import ImageIO
#endif

/// Which of a workstream's `screenshots:` Meatproxy shows (contract v7). Pure: paths and a folder in, readable image
/// files out. Only files inside `factory/` count, so a CEO's list can never make Meatproxy read something elsewhere.
public enum ScreenshotResolver {
    public static let maxCount = 6
    public static let extensions: Set<String> = ["png", "jpg", "jpeg", "webp"]

    /// The existing image files the paths name, in the order given, at most `maxCount`. Dropped: an absolute path, a path
    /// that leaves the folder (through `..` or a symlink), another extension, a file that is not there.
    public static func resolve(_ paths: [String], factoryFolder: URL) -> [URL] {
        let base = factoryFolder.resolvingSymlinksInPath().standardizedFileURL.path
        let prefix = base.hasSuffix("/") ? base : base + "/"
        var urls: [URL] = []
        for raw in paths {
            let path = raw.trimmingCharacters(in: .whitespaces)
            guard !path.isEmpty, !path.hasPrefix("/"), !path.hasPrefix("~"),
                  extensions.contains((path as NSString).pathExtension.lowercased()) else { continue }
            let url = factoryFolder.appendingPathComponent(path).resolvingSymlinksInPath().standardizedFileURL
            var isDir: ObjCBool = false
            guard url.path.hasPrefix(prefix), FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), !isDir.boolValue,
                  FileManager.default.isReadableFile(atPath: url.path) else { continue }
            #if canImport(ImageIO)
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                  CGImageSourceCreateThumbnailAtIndex(source, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                                                  kCGImageSourceThumbnailMaxPixelSize: 1] as CFDictionary) != nil else { continue }
            #endif
            urls.append(url)
            if urls.count == maxCount { break }
        }
        return urls
    }
}
