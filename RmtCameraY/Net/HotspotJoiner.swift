import Foundation
import NetworkExtension

/// Joins the camera's softap directly from inside the app.
///
/// Requires the `Hotspot Configuration` capability (entitlement is already declared
/// in RmtCameraY.entitlements). If the profile used for signing does not include it the
/// call fails and the UI falls back to manual instructions.
enum HotspotJoiner {

    static func join(ssid: String, passphrase: String) async throws {
        guard !ssid.isEmpty else { throw JoinError.invalidSsid }
        let configuration = NEHotspotConfiguration(ssid: ssid, passphrase: passphrase, isWEP: false)
        configuration.joinOnce = false
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            NEHotspotConfigurationManager.shared.apply(configuration) { error in
                guard let error = error as NSError? else {
                    continuation.resume()
                    return
                }
                if error.domain == "NEHotspotConfigurationErrorDomain",
                   error.code == NEHotspotConfigurationError.alreadyAssociated.rawValue {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    static func forget(ssid: String) {
        NEHotspotConfigurationManager.shared.removeConfiguration(forSSID: ssid)
    }

    enum JoinError: LocalizedError {
        case invalidSsid

        var errorDescription: String? {
            switch self {
            case .invalidSsid:
                return "热点名称无效"
            }
        }
    }
}