import Foundation

// MARK: - Wire models (mirror of docs/PROTOCOL.md)

struct DeviceInfo: Codable, Equatable {
    let deviceId: String
    let deviceName: String
    let model: String
    let androidVersion: String
    let appVersion: String
    let port: Int
    let ip: String
    let wifiMode: String
    let ssid: String

    var baseURL: URL? {
        URL(string: "http://\(ip):\(port)")
    }
}

struct NodeStatus: Codable, Equatable {
    let state: String
    let recordingMs: Int64
    let battery: Int
    let storageFreeBytes: Int64
    let previewFrames: Int64
    let lastError: String

    var isRecording: Bool { state == "recording" }
}

struct MediaEntry: Codable, Identifiable, Equatable, Hashable {
    let id: String
    let name: String
    let type: String
    let mime: String
    let size: Int
    let createdAt: Int64
    let width: Int
    let height: Int
    let durationMs: Int64
    let thumbUrl: String
    let fileUrl: String

    var isVideo: Bool { type == "video" }

    var createdAtDate: Date {
        Date(timeIntervalSince1970: TimeInterval(createdAt) / 1000.0)
    }

    var sizeText: String {
        ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file)
    }

    var durationText: String? {
        guard isVideo, durationMs > 0 else { return nil }
        let seconds = Int((Double(durationMs) / 1000.0).rounded())
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}

struct MediaList: Codable {
    let total: Int
    let offset: Int
    let limit: Int
    let items: [MediaEntry]
}

struct MediaEnvelope: Codable {
    let media: MediaEntry
}

struct RecordStopEnvelope: Codable {
    let media: MediaEntry
    let durationMs: Int64
}

struct SimpleState: Codable {
    let state: String
}

struct NodeSettings: Codable, Equatable {
    var photoQuality: Int
    var videoQuality: String
    var previewFps: Int
    var previewWidth: Int
    var recordAudio: Bool
}

struct PairResponse: Codable {
    let token: String
    let deviceId: String
    let deviceName: String
    let appVersion: String
}

struct PairingInfo: Codable {
    let pin: String
    let qr: String
    let hotspot: HotspotInfo
    let ip: String
    let port: Int
}

struct HotspotInfo: Codable {
    let enabled: Bool
    let ssid: String
    let password: String
    let ip: String
    let message: String
}

struct ErrorEnvelope: Codable {
    struct Detail: Codable {
        let code: String
        let message: String
    }

    let error: Detail
}

// MARK: - Pairing payload (QR code on the camera screen)

struct PairPayload {
    let host: String
    let port: Int
    let pin: String
    let deviceId: String?
    let name: String?
    let ssid: String?
    let passphrase: String?

    /// `rcam://pair?h=192.168.43.1&p=8765&c=123456&n=Pixel&s=RmtCameraX&k=secret`
    static func parse(_ raw: String) -> PairPayload? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let components = URLComponents(string: trimmed),
              components.scheme?.lowercased() == "rcam" else { return nil }
        var values: [String: String] = [:]
        for item in components.queryItems ?? [] {
            values[item.name] = item.value ?? ""
        }
        guard let host = values["h"], !host.isEmpty,
              let pin = values["c"], !pin.isEmpty else { return nil }
        let port = Int(values["p"] ?? "") ?? 8765
        return PairPayload(
            host: host,
            port: port,
            pin: pin,
            deviceId: values["d"],
            name: values["n"],
            ssid: values["s"],
            passphrase: values["k"]
        )
    }
}

// MARK: - Persisted device

struct SavedDevice: Codable, Equatable {
    var host: String
    var port: Int
    var token: String
    var deviceId: String
    var name: String
    var ssid: String?

    var baseURL: URL? { URL(string: "http://\(host):\(port)") }
}

struct DiscoveredDevice: Identifiable, Equatable {
    let id: String
    let name: String
    let host: String
    let port: Int
}