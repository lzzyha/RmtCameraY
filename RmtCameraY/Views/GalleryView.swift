import SwiftUI

struct GalleryView: View {

    @EnvironmentObject private var store: SessionStore

    @State private var items: [MediaEntry] = []
    @State private var total = 0
    @State private var isLoading = false
    @State private var errorText: String?
    @State private var selected: MediaEntry?

    private let pageSize = 60
    private let columns = [GridItem(.adaptive(minimum: 104), spacing: 4)]

    var body: some View {
        NavigationStack {
            Group {
                if items.isEmpty && isLoading {
                    ProgressView("读取相册…")
                } else if items.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "photo.on.rectangle.angled")
                            .font(.largeTitle)
                            .foregroundStyle(.secondary)
                        Text("相册为空").font(.headline)
                        Text(errorText ?? "在取景页拍一张试试")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                    }
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 4) {
                            ForEach(items) { entry in
                                Button {
                                    selected = entry
                                } label: {
                                    MediaTile(
                                        entry: entry,
                                        token: store.token,
                                        thumbURL: store.client?.thumbnailURL(entry)
                                    )
                                    .clipShape(RoundedRectangle(cornerRadius: 6))
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button(role: .destructive) {
                                        Task { await remove(entry) }
                                    } label: {
                                        Label("删除", systemImage: "trash")
                                    }
                                }
                            }
                        }
                        .padding(4)

                        if items.count < total {
                            Button {
                                Task { await loadMore() }
                            } label: {
                                Text("加载更多（\(items.count)/\(total)）")
                            }
                            .padding(.vertical, 12)
                        }
                    }
                    .refreshable { await load(refresh: true) }
                }
            }
            .navigationTitle("相册（\(total)）")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await load(refresh: true) }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
            }
            .task { await load(refresh: true) }
            .sheet(item: $selected) { entry in
                MediaDetailView(entry: entry) {
                    await load(refresh: true)
                }
            }
        }
    }

    private func load(refresh: Bool) async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let page = try await store.media(offset: 0, limit: pageSize)
            total = page.total
            items = page.items
            errorText = nil
        } catch {
            errorText = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    private func loadMore() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let page = try await store.media(offset: items.count, limit: pageSize)
            total = page.total
            let known = Set(items.map(\.id))
            items.append(contentsOf: page.items.filter { !known.contains($0.id) })
        } catch {
            errorText = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    private func remove(_ entry: MediaEntry) async {
        if await store.delete(entry) {
            items.removeAll { $0.id == entry.id }
            total = max(0, total - 1)
        }
    }
}