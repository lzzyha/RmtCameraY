import Foundation
import Security

enum KeychainStore {

    private static let service = "com.lzzyha.rmtcameray"

    static func set(_ value: String, account: String) {
        guard let data = value.data(using: .utf8) else { return }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
        var attributes = query
        attributes[kSecValueData as String] = data
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(attributes as CFDictionary, nil)
    }

    static func get(account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func remove(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
    }
}

enum DeviceStore {

    private static let key = "rcam.saved.device"
    private static let tokenAccount = "device.token"

    static func load() -> SavedDevice? {
        guard let data = UserDefaults.standard.data(forKey: key),
              var device = try? JSONDecoder().decode(SavedDevice.self, from: data) else { return nil }
        device.token = KeychainStore.get(account: tokenAccount) ?? ""
        guard !device.token.isEmpty else { return nil }
        return device
    }

    static func save(_ device: SavedDevice) {
        KeychainStore.set(device.token, account: tokenAccount)
        var stored = device
        stored.token = ""
        if let data = try? JSONEncoder().encode(stored) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: key)
        KeychainStore.remove(account: tokenAccount)
    }
}