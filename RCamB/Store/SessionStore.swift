import Foundation
import UIKit

/// Owns pairing, the REST client and all state shared by the screens.
@MainActor
final class SessionStore: ObservableObject {

    enum Phase: Equatable {
        case disconnected
        case pairing
        case connected
    }

    @Published private(set) var phase: Phase = .disconnected
    @Published private(set) var device: SavedDevice?
    @Published private(set) var info: DeviceInfo?
    @Published private(set) var status: NodeStatus?
    @Published private(set) var settings: NodeSettings?
    @Published private(set) var lastPhoto: MediaEntry?
    @Published private(set) var busy = false
    @Published var errorText: String?
    @Published var toast: String?

    private(set) var client: RCClient?

    var isConnected: Bool { phase == .connected }

    var token: String? { device?.token }

    // MARK: - Lifecycle

    func restore() async {
        guard let saved = DeviceStore.load() else { return }
        device = saved
        await reconnect(with: saved)
    }

    func reconnect(with saved: SavedDevice) async {
        guard let url = saved.baseURL else {
            phase = .disconnected
            errorText = "保存的设备地址无效，请重新配对"
            return
        }
        phase = .pairing
        let candidate = RCClient(baseURL: url, token: saved.token)
        do {
            info = try await candidate.get("/api/v1/info")
            client = candidate
            device = saved
            phase = .connected
            await refreshStatus()
            await loadSettings()
        } catch {
            client = nil
            phase = .disconnected
            report(error)
        }
    }

    // MARK: - Pairing

    @discardableResult
    func pair(host: String, port: Int, pin: String, name: String? = nil, ssid: String? = nil) async -> Bool {
        let trimmedHost = host.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedPin = pin.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedHost.isEmpty, trimmedPin.count >= 4,
              let url = URL(string: "http://\(trimmedHost):\(port)") else {
            errorText = "请填写正确的地址和配对码"
            return false
        }
        busy = true
        defer { busy = false }
        do {
            let anonymous = RCClient(baseURL: url, token: nil)
            let response: PairResponse = try await anonymous.post(
                "/api/v1/pair",
                json: ["pin": trimmedPin, "client": name ?? UIDevice.current.name]
            )
            let saved = SavedDevice(
                host: trimmedHost,
                port: port,
                token: response.token,
                deviceId: response.deviceId,
                name: response.deviceName,
                ssid: ssid
            )
            DeviceStore.save(saved)
            device = saved
            let authenticated = RCClient(baseURL: url, token: response.token)
            client = authenticated
            info = try? await authenticated.get("/api/v1/info")
            phase = .connected
            await refreshStatus()
            await loadSettings()
            toast = "已连接 \(response.deviceName)"
            return true
        } catch {
            report(error)
            return false
        }
    }

    func disconnect() {
        DeviceStore.clear()
        client = nil
        device = nil
        info = nil
        status = nil
        settings = nil
        lastPhoto = nil
        phase = .disconnected
    }

    // MARK: - Status and settings

    func refreshStatus() async {
        guard let client else { return }
        do {
            status = try await client.get("/api/v1/status")
        } catch {
            handle(error)
        }
    }

    func refreshInfo() async {
        guard let client else { return }
        do {
            info = try await client.get("/api/v1/info")
        } catch {
            handle(error)
        }
    }

    func loadSettings() async {
        guard let client else { return }
        settings = try? await client.get("/api/v1/settings")
    }

    func apply(_ new: NodeSettings) async {
        guard let client else { return }
        do {
            let updated: NodeSettings = try await client.put("/api/v1/settings", json: [
                "photoQuality": new.photoQuality,
                "videoQuality": new.videoQuality,
                "previewFps": new.previewFps,
                "previewWidth": new.previewWidth,
                "recordAudio": new.recordAudio,
            ])
            settings = updated
            toast = "设置已应用"
        } catch {
            report(error)
        }
    }

    // MARK: - Camera control

    @discardableResult
    func capturePhoto() async -> Bool {
        guard let client else { return false }
        busy = true
        defer { busy = false }
        do {
            let envelope: MediaEnvelope = try await client.post("/api/v1/photo")
            lastPhoto = envelope.media
            toast = "已拍照"
            await refreshStatus()
            return true
        } catch {
            report(error)
            return false
        }
    }

    @discardableResult
    func startRecording() async -> Bool {
        guard let client else { return false }
        do {
            let _: SimpleState = try await client.post("/api/v1/record/start")
            toast = "开始录像"
            await refreshStatus()
            return true
        } catch {
            report(error)
            return false
        }
    }

    @discardableResult
    func stopRecording() async -> Bool {
        guard let client else { return false }
        do {
            let envelope: RecordStopEnvelope = try await client.post("/api/v1/record/stop")
            toast = "已保存 \(envelope.media.name)"
            await refreshStatus()
            return true
        } catch {
            report(error)
            return false
        }
    }

    func toggleRecording() async {
        if status?.isRecording == true {
            await stopRecording()
        } else {
            await startRecording()
        }
    }

    // MARK: - Gallery

    func media(offset: Int, limit: Int) async throws -> (total: Int, items: [MediaEntry]) {
        guard let client else { throw RCError.badURL }
        let list: MediaList = try await client.get(
            "/api/v1/media",
            query: ["offset": String(offset), "limit": String(limit)]
        )
        return (list.total, list.items)
    }

    @discardableResult
    func delete(_ entry: MediaEntry) async -> Bool {
        guard let client else { return false }
        do {
            try await client.delete("/api/v1/media/\(entry.id)")
            toast = "已删除"
            return true
        } catch {
            report(error)
            return false
        }
    }

    func downloadURL(for entry: MediaEntry) -> URL? {
        client?.fileURL(entry)
    }

    // MARK: - Errors

    private func handle(_ error: Error) {
        if let rcError = error as? RCError, rcError == .unauthorized {
            disconnect()
            errorText = "配对已失效，请重新配对"
            return
        }
        report(error)
    }

    private func report(_ error: Error) {
        if let localized = error as? LocalizedError, let description = localized.errorDescription {
            errorText = description
        } else {
            errorText = error.localizedDescription
        }
    }
}