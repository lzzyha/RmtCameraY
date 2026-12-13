import SwiftUI

/// First screen: discover or manually enter the camera node and pair with it.
struct ConnectView: View {

    @EnvironmentObject private var store: SessionStore
    @StateObject private var discovery = DiscoveryService()

    @State private var host = ""
    @State private var port = "8765"
    @State private var pin = ""
    @State private var showScanner = false
    @State private var statusText = ""
    @State private var showManual = true

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    savedSection
                    discoverySection
                    manualSection
                }
                .padding(20)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("RmtCameraY")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showScanner = true
                    } label: {
                        Image(systemName: "qrcode.viewfinder")
                    }
                }
            }
            .sheet(isPresented: $showScanner) {
                NavigationStack {
                    QRScannerView { code in
                        showScanner = false
                        handleScanned(code)
                    }
                    .ignoresSafeArea()
                    .navigationTitle("扫描相机屏幕上的二维码")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("关闭") { showScanner = false }
                        }
                    }
                }
            }
            .onAppear { discovery.start() }
            .onDisappear { discovery.stop() }
            .overlay {
                if store.phase == .pairing || store.busy {
                    ZStack {
                        Color.black.opacity(0.25).ignoresSafeArea()
                        ProgressView(statusText.isEmpty ? "正在连接…" : statusText)
                            .padding(20)
                            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
                    }
                }
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("远程相机遥控器")
                .font(.title2.bold())
            Text("先让 iPhone 连上与相机相同的 Wi-Fi（或相机热点），再扫码或手动配对。")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var savedSection: some View {
        if let saved = store.device {
            VStack(alignment: .leading, spacing: 10) {
                Text("上次连接的设备").font(.subheadline.bold())
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(saved.name).font(.body)
                        Text("\(saved.host):\(saved.port)")
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("连接") {
                        Task { await store.reconnect(with: saved) }
                    }
                    .buttonStyle(.borderedProminent)
                }
                Button("忘记这台设备", role: .destructive) {
                    store.disconnect()
                }
                .font(.footnote)
            }
            .padding(14)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
        }
    }

    private var discoverySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("附近的相机").font(.subheadline.bold())
                Spacer()
                Text(discovery.statusText).font(.caption).foregroundStyle(.secondary)
            }
            ForEach(discovery.devices) { device in
                Button {
                    host = device.host
                    port = String(device.port)
                    showManual = true
                } label: {
                    HStack {
                        Image(systemName: "camera.metering.center.weighted")
                        VStack(alignment: .leading, spacing: 2) {
                            Text(device.name).foregroundStyle(.primary)
                            Text("\(device.host):\(device.port)")
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                    }
                    .padding(12)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
            }
            Button {
                if discovery.isSearching { discovery.stop() } else { discovery.start() }
            } label: {
                Label(discovery.isSearching ? "停止搜索" : "重新搜索", systemImage: "dot.radiowaves.left.and.right")
                    .font(.footnote)
            }
        }
    }

    private var manualSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("手动配对").font(.subheadline.bold())

            HStack(spacing: 10) {
                TextField("相机 IP，例如 192.168.43.1", text: $host)
                    .textFieldStyle(.roundedBorder)
                    .keyboardType(.numbersAndPunctuation)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                TextField("端口", text: $port)
                    .textFieldStyle(.roundedBorder)
                    .keyboardType(.numberPad)
                    .frame(width: 72)
            }

            HStack(spacing: 10) {
                TextField("6 位配对码", text: $pin)
                    .textFieldStyle(.roundedBorder)
                    .keyboardType(.numberPad)
                    .font(.body.monospaced())
                Button {
                    connect()
                } label: {
                    Text("连接").frame(width: 64)
                }
                .buttonStyle(.borderedProminent)
                .disabled(host.isEmpty || pin.count < 4)
            }

            if !statusText.isEmpty {
                Text(statusText).font(.caption).foregroundStyle(.secondary)
            }

            Text("提示：相机端启动服务后，屏幕会显示 Wi-Fi 名称、密码、IP 与配对码。iOS 无法自动打开 Wi-Fi 列表时，请到 设置-Wi-Fi 手动连接相机热点。")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
    }

    private func connect() {
        Task {
            let value = Int(port) ?? 8765
            statusText = "正在配对…"
            let ok = await store.pair(host: host, port: value, pin: pin)
            statusText = ok ? "" : (store.errorText ?? "配对失败")
        }
    }

    private func handleScanned(_ code: String) {
        guard let payload = PairPayload.parse(code) else {
            statusText = "二维码不是 RCam 配对码"
            return
        }
        host = payload.host
        port = String(payload.port)
        pin = payload.pin
        Task {
            if let ssid = payload.ssid, let passphrase = payload.passphrase,
               !ssid.isEmpty, !passphrase.isEmpty {
                statusText = "正在加入相机热点 \(ssid)…"
                do {
                    try await HotspotJoiner.join(ssid: ssid, passphrase: passphrase)
                    try? await Task.sleep(nanoseconds: 1_500_000_000)
                } catch {
                    statusText = "自动加入热点失败，请到系统 Wi-Fi 设置手动连接 \(ssid)"
                }
            }
            await store.pair(
                host: payload.host,
                port: payload.port,
                pin: payload.pin,
                ssid: payload.ssid
            )
            if store.phase == .connected { statusText = "" }
        }
    }
}