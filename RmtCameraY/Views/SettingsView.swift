import SwiftUI

struct SettingsView: View {

    @EnvironmentObject private var store: SessionStore

    @State private var photoQuality: Double = 92
    @State private var previewFps: Double = 10
    @State private var videoQuality = "FHD"
    @State private var recordAudio = false
    @State private var confirmForget = false

    var body: some View {
        NavigationStack {
            Form {
                Section("设备") {
                    row("名称", store.info?.deviceName ?? "-")
                    row("型号", store.info?.model ?? "-")
                    row("Android", store.info?.androidVersion ?? "-")
                    row("App 版本", store.info?.appVersion ?? "-")
                    row("地址", "\(store.info?.ip ?? "-"):\(store.info?.port ?? 0)")
                    row("网络", store.info?.wifiMode == "hotspot" ? "相机热点" : "同一 Wi-Fi")
                    if let ssid = store.info?.ssid, !ssid.isEmpty {
                        row("热点", ssid)
                    }
                    if let status = store.status {
                        row("电量", "\(status.battery)%")
                        row("剩余空间", status.storageFreeBytes.bytesText)
                    }
                }

                Section("拍摄设置") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("照片质量 \(Int(photoQuality))").font(.subheadline)
                        Slider(value: $photoQuality, in: 50...100, step: 1)
                    }
                    Picker("视频分辨率", selection: $videoQuality) {
                        Text("HD").tag("HD")
                        Text("FHD").tag("FHD")
                        Text("UHD").tag("UHD")
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("预览帧率 \(Int(previewFps))").font(.subheadline)
                        Slider(value: $previewFps, in: 1...30, step: 1)
                    }
                    Toggle("录像同时录音", isOn: $recordAudio)
                    Button("应用设置") {
                        apply()
                    }
                }

                Section("连接") {
                    Button("重新连接") {
                        if let device = store.device {
                            Task { await store.reconnect(with: device) }
                        }
                    }
                    Button("解除配对", role: .destructive) {
                        confirmForget = true
                    }
                }

                Section {
                    Text("RCam 协议 v1 · 相机端 RmtCameraX · 遥控端 RmtCameraY")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("设置")
            .task { await sync() }
            .alert("解除配对？", isPresented: $confirmForget) {
                Button("解除", role: .destructive) { store.disconnect() }
                Button("取消", role: .cancel) {}
            }
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
        }
    }

    private func apply() {
        let current = store.settings
        let updated = NodeSettings(
            photoQuality: Int(photoQuality),
            videoQuality: videoQuality,
            previewFps: Int(previewFps),
            previewWidth: current?.previewWidth ?? 960,
            recordAudio: recordAudio
        )
        Task { await store.apply(updated) }
    }

    private func sync() async {
        await store.refreshInfo()
        await store.loadSettings()
        guard let settings = store.settings else { return }
        photoQuality = Double(settings.photoQuality)
        previewFps = Double(settings.previewFps)
        videoQuality = settings.videoQuality
        recordAudio = settings.recordAudio
    }
}