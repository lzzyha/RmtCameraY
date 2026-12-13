import SwiftUI

/// Live preview with shutter and recording controls.
struct LiveView: View {

    @EnvironmentObject private var store: SessionStore
    @StateObject private var preview = PreviewStreamModel()

    @State private var flashOpacity: Double = 0
    @State private var detailEntry: MediaEntry?

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                statusBar
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                previewArea
                controls
                    .padding(.vertical, 18)
            }
            .background(Color.black.ignoresSafeArea())
            .navigationTitle(store.info?.deviceName ?? "取景")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.black, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
        }
        .task {
            startStream()
            await pollStatus()
        }
        .onDisappear {
            preview.stop()
        }
        .onChange(of: store.settings?.previewFps) { _ in
            startStream()
        }
        .sheet(item: $detailEntry) { entry in
            MediaDetailView(entry: entry) { }
        }
        .overlay(alignment: .bottom) {
            if let toast = store.toast {
                Text(toast)
                    .font(.footnote)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial, in: Capsule())
                    .padding(.bottom, 96)
                    .task(id: toast) {
                        try? await Task.sleep(nanoseconds: 2_000_000_000)
                        if store.toast == toast { store.toast = nil }
                    }
            }
        }
    }

    // MARK: - Sections

    private var statusBar: some View {
        HStack(spacing: 8) {
            StatusPill(
                icon: "dot.radiowaves.left.and.right",
                text: preview.isLive ? "LIVE" : "连接中",
                tint: preview.isLive ? .green : .orange
            )
            if let status = store.status {
                StatusPill(icon: "battery.75", text: "\(status.battery)%")
                StatusPill(icon: "internaldrive", text: status.storageFreeBytes.bytesText)
            }
            Spacer()
            if let info = store.info {
                StatusPill(icon: "wifi", text: "\(info.ip):\(info.port)")
            }
        }
    }

    private var previewArea: some View {
        ZStack {
            Color.black
            if let image = preview.image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            } else {
                VStack(spacing: 10) {
                    ProgressView().tint(.white)
                    Text(preview.errorText ?? "正在获取画面…")
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.7))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                }
            }
            Color.white.opacity(flashOpacity).allowsHitTesting(false)
            if let status = store.status, status.isRecording {
                VStack {
                    HStack {
                        recordingBadge(status)
                        Spacer()
                    }
                    Spacer()
                }
                .padding(10)
            }
        }
        .aspectRatio(4.0 / 3.0, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .background(Color.black)
    }

    private func recordingBadge(_ status: NodeStatus) -> some View {
        HStack(spacing: 6) {
            Circle().fill(.red).frame(width: 8, height: 8)
            Text(secondsText(status.recordingMs))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(.black.opacity(0.5), in: Capsule())
    }

    private var controls: some View {
        HStack(alignment: .center, spacing: 44) {
            Button {
                detailEntry = store.lastPhoto
            } label: {
                ZStack {
                    RoundedRectangle(cornerRadius: 9)
                        .fill(Color.white.opacity(0.12))
                        .frame(width: 52, height: 52)
                    if let entry = store.lastPhoto {
                        RemoteImage(
                            url: store.client?.thumbnailURL(entry),
                            token: store.token
                        )
                        .frame(width: 48, height: 48)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    } else {
                        Image(systemName: "photo.on.rectangle")
                            .foregroundStyle(.white.opacity(0.8))
                    }
                }
            }
            .buttonStyle(.plain)
            .disabled(store.lastPhoto == nil)

            Button {
                shutter()
            } label: {
                ZStack {
                    Circle().stroke(.white, lineWidth: 4).frame(width: 76, height: 76)
                    Circle().fill(.white).frame(width: 62, height: 62)
                }
            }
            .buttonStyle(.plain)
            .disabled(store.status?.isRecording == true)

            Button {
                Task { await store.toggleRecording() }
            } label: {
                ZStack {
                    Circle().stroke(.white, lineWidth: 4).frame(width: 76, height: 76)
                    if store.status?.isRecording == true {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(.red)
                            .frame(width: 26, height: 26)
                    } else {
                        Circle().fill(.red).frame(width: 58, height: 58)
                    }
                }
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Behaviour

    private func shutter() {
        Task {
            withAnimation(.easeOut(duration: 0.08)) { flashOpacity = 0.85 }
            _ = await store.capturePhoto()
            withAnimation(.easeIn(duration: 0.25)) { flashOpacity = 0 }
        }
    }

    private func startStream() {
        guard let device = store.device, let base = device.baseURL, let token = store.token else { return }
        preview.stop()
        preview.start(baseURL: base, token: token, fps: store.settings?.previewFps ?? 10)
    }

    private func pollStatus() async {
        while !Task.isCancelled {
            await store.refreshStatus()
            try? await Task.sleep(nanoseconds: 1_000_000_000)
        }
    }

    private func secondsText(_ milliseconds: Int64) -> String {
        let total = Int(milliseconds / 1000)
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}