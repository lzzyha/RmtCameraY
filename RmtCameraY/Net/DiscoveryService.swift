import Foundation

/// Bonjour discovery of camera nodes advertising `_rcam._tcp`.
@MainActor
final class DiscoveryService: NSObject, ObservableObject {

    @Published private(set) var devices: [DiscoveredDevice] = []
    @Published private(set) var isSearching = false
    @Published private(set) var statusText = "未搜索"

    private let browser = NetServiceBrowser()
    private var resolving: [NetService] = []
    private var found: [String: DiscoveredDevice] = [:]

    override init() {
        super.init()
        browser.delegate = self
    }

    func start() {
        guard !isSearching else { return }
        found.removeAll()
        devices = []
        isSearching = true
        statusText = "正在搜索…"
        browser.searchForServices(ofType: "_rcam._tcp.", inDomain: "local.")
    }

    func stop() {
        browser.stop()
        resolving.forEach { $0.stop() }
        resolving.removeAll()
        isSearching = false
        statusText = devices.isEmpty ? "未发现设备" : "已发现 \(devices.count) 台"
    }

    fileprivate func beginResolve(_ service: NetService) {
        service.delegate = self
        resolving.append(service)
        service.resolve(withTimeout: 5)
    }

    fileprivate func register(_ device: DiscoveredDevice) {
        found[device.id] = device
        devices = found.values.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        statusText = "已发现 \(devices.count) 台"
    }
}

extension DiscoveryService: NetServiceBrowserDelegate {

    nonisolated func netServiceBrowserWillSearch(_ browser: NetServiceBrowser) {
        Task { @MainActor in
            self.statusText = "正在搜索…"
        }
    }

    nonisolated func netServiceBrowser(_ browser: NetServiceBrowser, didNotSearch errorDict: [String: NSNumber]) {
        Task { @MainActor in
            self.isSearching = false
            self.statusText = "搜索失败（可在系统设置中允许本地网络）"
        }
    }

    nonisolated func netServiceBrowser(_ browser: NetServiceBrowser, didFind service: NetService, moreComing: Bool) {
        Task { @MainActor in
            self.beginResolve(service)
        }
    }

    nonisolated func netServiceBrowser(_ browser: NetServiceBrowser, didRemove service: NetService, moreComing: Bool) {
        Task { @MainActor in
            self.resolving.removeAll { $0 == service }
            self.found.removeValue(forKey: service.name)
            self.devices = self.found.values.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            self.statusText = self.devices.isEmpty ? "未发现设备" : "已发现 \(self.devices.count) 台"
        }
    }
}

extension DiscoveryService: NetServiceDelegate {

    nonisolated func netServiceDidResolveAddress(_ sender: NetService) {
        guard let host = sender.hostName, sender.port > 0 else { return }
        let hostName = host.hasSuffix(".") ? String(host.dropLast()) : host
        let device = DiscoveredDevice(
            id: "\(sender.name)@\(hostName):\(sender.port)",
            name: sender.name,
            host: hostName,
            port: sender.port
        )
        Task { @MainActor in
            self.register(device)
            self.resolving.removeAll { $0 == sender }
        }
    }

    nonisolated func netService(_ sender: NetService, didNotResolve errorDict: [String: NSNumber]) {
        Task { @MainActor in
            self.resolving.removeAll { $0 == sender }
            if self.devices.isEmpty {
                self.statusText = "搜索到服务但解析失败，可手动输入 IP"
            }
        }
    }
}