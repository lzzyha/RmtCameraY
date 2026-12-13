import SwiftUI
import UIKit

// MARK: - Remote image loading with the node's bearer token

final class ImageCache {
    static let shared = ImageCache()
    private let cache = NSCache<NSURL, UIImage>()

    private init() {
        cache.countLimit = 240
    }

    func image(for url: URL) -> UIImage? {
        cache.object(forKey: url as NSURL)
    }

    func store(_ image: UIImage, for url: URL) {
        cache.setObject(image, forKey: url as NSURL)
    }
}

@MainActor
final class ImageLoader: ObservableObject {
    @Published private(set) var image: UIImage?
    @Published private(set) var isLoading = false
    private var currentURL: URL?

    func load(url: URL?, token: String?) async {
        guard let url else { return }
        if currentURL == url, image != nil { return }
        currentURL = url
        if let cached = ImageCache.shared.image(for: url) {
            image = cached
            return
        }
        isLoading = true
        defer { isLoading = false }
        var request = URLRequest(url: url)
        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                  let decoded = UIImage(data: data) else { return }
            ImageCache.shared.store(decoded, for: url)
            image = decoded
        } catch {
            // Keep the placeholder; the caller shows its own error UI.
        }
    }
}

struct RemoteImage: View {
    let url: URL?
    let token: String?
    var contentMode: ContentMode = .fill

    @StateObject private var loader = ImageLoader()

    var body: some View {
        ZStack {
            Color.black.opacity(0.06)
            if let image = loader.image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else if loader.isLoading {
                ProgressView()
            } else {
                Image(systemName: "photo")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
        }
        .clipped()
        .task(id: url) {
            await loader.load(url: url, token: token)
        }
    }
}

// MARK: - Small UI pieces

struct StatusPill: View {
    let icon: String
    let text: String
    var tint: Color = .white

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: icon).font(.caption2)
            Text(text).font(.caption2.monospacedDigit())
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(.black.opacity(0.45), in: Capsule())
    }
}

struct MediaTile: View {
    let entry: MediaEntry
    let token: String?
    let thumbURL: URL?

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            RemoteImage(url: thumbURL, token: token)
                .aspectRatio(1, contentMode: .fill)

            if let duration = entry.durationText {
                Text(duration)
                    .font(.caption2.monospacedDigit())
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(.black.opacity(0.6), in: Capsule())
                    .foregroundStyle(.white)
                    .padding(4)
            } else if entry.isVideo {
                Image(systemName: "video.fill")
                    .font(.caption2)
                    .padding(5)
                    .background(.black.opacity(0.55), in: Circle())
                    .foregroundStyle(.white)
                    .padding(4)
            }
        }
        .contentShape(Rectangle())
    }
}

extension Int64 {
    var bytesText: String {
        ByteCountFormatter.string(fromByteCount: self, countStyle: .file)
    }
}

extension Date {
    var shortText: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MM-dd HH:mm"
        return formatter.string(from: self)
    }
}