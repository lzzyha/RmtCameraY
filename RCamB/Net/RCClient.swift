import Foundation

enum RCError: LocalizedError, Equatable {
    case badURL
    case unauthorized
    case server(code: String, message: String)
    case http(Int)
    case transport(String)
    case decoding(String)

    var errorDescription: String? {
        switch self {
        case .badURL:
            return "地址无效"
        case .unauthorized:
            return "配对已失效，请重新配对"
        case .server(_, let message):
            return message
        case .http(let code):
            return "服务器返回 \(code)"
        case .transport(let message):
            return message
        case .decoding(let message):
            return "数据解析失败：\(message)"
        }
    }
}

/// Thin async wrapper over the camera node REST API.
struct RCClient {
    let baseURL: URL
    let token: String?
    private let session: URLSession

    init(baseURL: URL, token: String?) {
        self.baseURL = baseURL
        self.token = token
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 20
        configuration.timeoutIntervalForResource = 60
        configuration.waitsForConnectivity = false
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        self.session = URLSession(configuration: configuration)
    }

    func url(path: String, query: [String: String] = [:]) -> URL? {
        guard var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else { return nil }
        components.path = path.hasPrefix("/") ? path : "/" + path
        if !query.isEmpty {
            components.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        return components.url
    }

    func makeRequest(
        _ method: String,
        _ path: String,
        query: [String: String] = [:],
        json: [String: Any]? = nil
    ) throws -> URLRequest {
        guard let url = url(path: path, query: query) else { throw RCError.badURL }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let json {
            request.httpBody = try JSONSerialization.data(withJSONObject: json, options: [])
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        return request
    }

    private func execute(_ request: URLRequest) async throws -> Data {
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else { throw RCError.http(-1) }
            if http.statusCode == 401 { throw RCError.unauthorized }
            if http.statusCode >= 400 {
                if let envelope = try? JSONDecoder().decode(ErrorEnvelope.self, from: data) {
                    throw RCError.server(code: envelope.error.code, message: envelope.error.message)
                }
                throw RCError.http(http.statusCode)
            }
            return data
        } catch let error as RCError {
            throw error
        } catch {
            throw RCError.transport(error.localizedDescription)
        }
    }

    func get<T: Decodable>(_ path: String, query: [String: String] = [:]) async throws -> T {
        let request = try makeRequest("GET", path, query: query)
        let data = try await execute(request)
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw RCError.decoding(String(describing: error))
        }
    }

    func post<T: Decodable>(_ path: String, json: [String: Any]? = nil) async throws -> T {
        let request = try makeRequest("POST", path, json: json)
        let data = try await execute(request)
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw RCError.decoding(String(describing: error))
        }
    }

    func put<T: Decodable>(_ path: String, json: [String: Any]) async throws -> T {
        let request = try makeRequest("PUT", path, json: json)
        let data = try await execute(request)
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw RCError.decoding(String(describing: error))
        }
    }

    func delete(_ path: String) async throws {
        let request = try makeRequest("DELETE", path)
        _ = try await execute(request)
    }

    func data(_ path: String) async throws -> Data {
        let request = try makeRequest("GET", path)
        return try await execute(request)
    }

    func thumbnailURL(_ entry: MediaEntry) -> URL? { url(path: entry.thumbUrl) }

    func fileURL(_ entry: MediaEntry) -> URL? { url(path: entry.fileUrl) }

    func previewURL(fps: Int) -> URL? {
        url(path: "/api/v1/preview.mjpg", query: ["fps": String(fps)])
    }
}