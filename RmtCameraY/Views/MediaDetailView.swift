import SwiftUI
import AVKit
import UIKit

/// Full screen viewer with "save to Photos" and delete, streaming from the node.
struct MediaDetailView: View {

    let entry: MediaEntry
    var onDeleted: () async -> Void

    @EnvironmentObject private var store: SessionStore
    @Environment(\.dismiss) private var dismiss
    @StateObject private var downloader = DownloadManager()

    @State private var image: UIImage?
    @State private var player: AVPlayer?
    @State private var localFile: URL?
    @State private var statusText = ""
    @State private var isSaving = false
    @State private var confirmDelete = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                ZStack {
                    Color.black
                    if let image {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                    } else if let player {
                        VideoPlayer(player: player)
                    } else {
                        ProgressView().tint(.white)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.black)

                if downloader.isActive {
                    ProgressView(value: downloader.progress) {
                        Text("下载中 \(Int(downloader.progress * 100))%")
                            .font(.caption)
                    }
                    .padding(.horizontal)
                }

                HStack(spacing: 12) {
                    Button {
                        Task { await save() }
                    } label: {
                        Label("保存到相册", systemImage: "square.and.arrow.down")
                    }
                    if let localFile {
                        ShareLink(item: localFile) {
                            Label("分享", systemImage: "square.and.arrow.up")
                        }
                    }
                    Spacer()
                }
                .buttonStyle(.bordered)
                .padding(.horizontal)
                .disabled(isSaving)

                Text(statusText)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 6)
            }
            .navigationTitle(entry.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .destructive) {
                        confirmDelete = true
                    } label: {
                        Image(systemName: "trash")
                    }
                }
            }
            .alert("删除这个文件？", isPresented: $confirmDelete) {
                Button("删除", role: .destructive) {
                    Task { await remove() }
                }
                Button("取消", role: .cancel) {}
            }
            .task { await prepare() }
            .onDisappear { player?.pause() }
        }
    }

    // MARK: - Loading

    private func prepare() async {
        guard let client = store.client else { return }
        if entry.isVideo {
            guard let url = client.fileURL(entry), let token = store.token else { return }
            statusText = "正在缓存视频…"
            downloader.download(url: url, token: token, filename: entry.name) { result in
                switch result {
                case .success(let file):
                    localFile = file
                    player = AVPlayer(url: file)
                    statusText = ""
                case .failure(let error):
                    statusText = error.localizedDescription
                }
            }
        } else {
            do {
                let data = try await client.data(entry.fileUrl)
                image = UIImage(data: data)
            } catch {
                statusText = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            }
        }
    }

    // MARK: - Saving

    private func save() async {
        isSaving = true
        defer { isSaving = false }
        do {
            if entry.isVideo {
                let file = try await ensureLocalVideo()
                try await PhotoSaver.saveVideo(fileURL: file)
            } else {
                let data = try await ensureImageData()
                try await PhotoSaver.saveImage(data: data)
            }
            statusText = "已保存到相册"
        } catch {
            statusText = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    private func ensureLocalVideo() async throws -> URL {
        if let localFile { return localFile }
        guard let client = store.client, let url = client.fileURL(entry), let token = store.token else {
            throw RCError.badURL
        }
        return try await withCheckedThrowingContinuation { continuation in
            downloader.download(url: url, token: token, filename: entry.name) { result in
                switch result {
                case .success(let file):
                    localFile = file
                    continuation.resume(returning: file)
                case .failure(let error):
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private func ensureImageData() async throws -> Data {
        if let image, let data = image.jpegData(compressionQuality: 0.95) { return data }
        guard let client = store.client else { throw RCError.badURL }
        return try await client.data(entry.fileUrl)
    }

    private func remove() async {
        if await store.delete(entry) {
            await onDeleted()
            dismiss()
        }
    }
}