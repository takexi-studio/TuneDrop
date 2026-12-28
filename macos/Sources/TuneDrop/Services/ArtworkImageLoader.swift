import Foundation
import SwiftUI
import AppKit
import AVFoundation

/// Resilient studio artwork loader that:
/// 1. Extracts local embedded cover art directly from downloaded MP3/M4A/FLAC/MP4 files (instant, offline, never blocked!)
/// 2. Upgrades plain http:// image URLs (like Bilibili's http://i2.hdslb.com/...) to https:// so macOS ATS never blocks them
/// 3. Adds appropriate Referer & User-Agent headers for Bilibili / YouTube CDNs
/// 4. Caches decoded NSImages in memory for instant zero-flicker rendering across turntable, sleeve & player
actor ArtworkImageStore {
    static let shared = ArtworkImageStore()

    private let cache = NSCache<NSString, NSImage>()
    private let session: URLSession

    init() {
        cache.countLimit = 140
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 12
        config.timeoutIntervalForResource = 20
        self.session = URLSession(configuration: config)
    }

    func loadEmbeddedArtwork(fromFilePath filePath: String) async -> NSImage? {
        guard !filePath.isEmpty, FileManager.default.fileExists(atPath: filePath) else { return nil }
        let key = ("file://" + filePath) as NSString
        if let hit = cache.object(forKey: key) {
            return hit
        }

        let asset = AVURLAsset(url: URL(fileURLWithPath: filePath))
        if let metadata = try? await asset.load(.commonMetadata) {
            for item in metadata where item.commonKey == .commonKeyArtwork {
                if let data = try? await item.load(.dataValue),
                   let image = NSImage(data: data) {
                    cache.setObject(image, forKey: key)
                    return image
                }
            }
        }
        return nil
    }

    static func normalizedURL(from raw: String) -> URL? {
        var trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.hasPrefix("//") {
            trimmed = "https:" + trimmed
        } else if trimmed.lowercased().hasPrefix("http://") {
            trimmed = "https://" + trimmed.dropFirst("http://".count)
        }
        return URL(string: trimmed)
    }

    func loadImage(from rawURL: String) async -> NSImage? {
        guard let url = Self.normalizedURL(from: rawURL) else { return nil }
        let key = url.absoluteString as NSString
        if let hit = cache.object(forKey: key) {
            return hit
        }

        var req = URLRequest(url: url)
        req.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36", forHTTPHeaderField: "User-Agent")
        let host = (url.host ?? "").lowercased()
        if host.contains("hdslb.com") || host.contains("bilibili.com") {
            req.setValue("https://www.bilibili.com/", forHTTPHeaderField: "Referer")
        }

        guard let (data, resp) = try? await session.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200,
              let image = NSImage(data: data) else {
            return nil
        }

        cache.setObject(image, forKey: key)
        return image
    }
}

/// Drop-in replacement for AsyncImage that supports embedded NSImage + local file embedded cover + HTTPS/Referer remote cover
struct StudioArtworkImage<Placeholder: View>: View {
    let urlString: String?
    var embeddedImage: NSImage? = nil
    var localFilePath: String? = nil
    let placeholder: () -> Placeholder

    @State private var loadedImage: NSImage? = nil

    init(
        urlString: String?,
        embeddedImage: NSImage? = nil,
        localFilePath: String? = nil,
        @ViewBuilder placeholder: @escaping () -> Placeholder
    ) {
        self.urlString = urlString
        self.embeddedImage = embeddedImage
        self.localFilePath = localFilePath
        self.placeholder = placeholder
    }

    private var taskKey: String {
        "\(localFilePath ?? "")|\(urlString ?? "")"
    }

    var body: some View {
        Group {
            if let img = embeddedImage ?? loadedImage {
                Image(nsImage: img)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                placeholder()
            }
        }
        .task(id: taskKey) {
            if embeddedImage != nil {
                return
            }
            if let path = localFilePath, !path.isEmpty {
                if let localImg = await ArtworkImageStore.shared.loadEmbeddedArtwork(fromFilePath: path) {
                    if !Task.isCancelled {
                        loadedImage = localImg
                    }
                    return
                }
            }
            if let raw = urlString, !raw.isEmpty {
                let remoteImg = await ArtworkImageStore.shared.loadImage(from: raw)
                if !Task.isCancelled {
                    loadedImage = remoteImg
                }
            } else if !Task.isCancelled {
                loadedImage = nil
            }
        }
    }
}
