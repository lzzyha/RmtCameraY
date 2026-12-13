import Foundation
import UIKit

/// Consumes the node's `multipart/x-mixed-replace` preview and turns it into UIImages.
final class MJPEGStream: NSObject, URLSessionDataDelegate {

    var onFrame: ((UIImage) -> Void)?
    var onError: ((String) -> Void)?
    var onOpen: (() -> Void)?

    private var session: URLSession?
    private var task: URLSessionDataTask?
    private var buffer = Data()

    private let boundary = Data("--rcamframe".utf8)
    private let headerSeparator = Data("\r\n\r\n".utf8)

    func start(url: URL, token: String) {
        stop()
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 24 * 60 * 60
        configuration.waitsForConnectivity = false
        let session = URLSession(configuration: configuration, delegate: self, delegateQueue: nil)
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("multipart/x-mixed-replace", forHTTPHeaderField: "Accept")
        self.session = session
        let task = session.dataTask(with: request)
        self.task = task
        task.resume()
    }

    func stop() {
        task?.cancel()
        task = nil
        session?.invalidateAndCancel()
        session = nil
        buffer.removeAll(keepingCapacity: false)
    }

    func urlSession(
        _ session: URLSession,
        dataTask: URLSessionDataTask,
        didReceive response: URLResponse,
        completionHandler: @escaping (URLSession.ResponseDisposition) -> Void
    ) {
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            onError?("预览连接失败（HTTP \(http.statusCode)）")
            completionHandler(.cancel)
            return
        }
        onOpen?()
        completionHandler(.allow)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        buffer.append(data)
        drain()
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let error else { return }
        let code = (error as NSError).code
        if code == NSURLErrorCancelled { return }
        onError?(error.localizedDescription)
    }

    private func drain() {
        while true {
            guard let markerRange = buffer.range(of: boundary) else {
                if buffer.count > 2_000_000 { buffer.removeAll(keepingCapacity: true) }
                return
            }
            if markerRange.lowerBound > buffer.startIndex {
                buffer.removeSubrange(buffer.startIndex..<markerRange.lowerBound)
            }
            guard let headerEnd = buffer.range(of: headerSeparator) else { return }
            let headerData = buffer[buffer.startIndex..<headerEnd.lowerBound]
            let headerText = String(decoding: headerData, as: UTF8.self)
            guard let length = contentLength(from: headerText), length > 0 else {
                buffer.removeSubrange(buffer.startIndex..<headerEnd.upperBound)
                continue
            }
            let bodyStart = headerEnd.upperBound
            guard buffer.count - (bodyStart - buffer.startIndex) >= length else { return }
            let bodyEnd = buffer.index(bodyStart, offsetBy: length)
            let jpeg = buffer[bodyStart..<bodyEnd]
            if let image = UIImage(data: jpeg) {
                onFrame?(image)
            }
            buffer.removeSubrange(buffer.startIndex..<bodyEnd)
        }
    }

    private func contentLength(from header: String) -> Int? {
        for line in header.split(separator: "\r\n") {
            let parts = line.split(separator: ":", maxSplits: 1)
            guard parts.count == 2 else { continue }
            if parts[0].trimmingCharacters(in: .whitespaces).lowercased() == "content-length" {
                return Int(parts[1].trimmingCharacters(in: .whitespaces))
            }
        }
        return nil
    }
}

@MainActor
final class PreviewStreamModel: ObservableObject {
    @Published private(set) var image: UIImage?
    @Published private(set) var isLive = false
    @Published var errorText: String?

    private let stream = MJPEGStream()

    func start(baseURL: URL, token: String, fps: Int) {
        guard let url = URL(string: "/api/v1/preview.mjpg?fps=\(max(1, min(fps, 30)))", relativeTo: baseURL) else {
            errorText = "预览地址无效"
            return
        }
        errorText = nil
        stream.onOpen = { [weak self] in
            Task { @MainActor in self?.isLive = true }
        }
        stream.onFrame = { [weak self] image in
            Task { @MainActor in
                self?.image = image
                self?.isLive = true
            }
        }
        stream.onError = { [weak self] message in
            Task { @MainActor in
                self?.errorText = message
                self?.isLive = false
            }
        }
        stream.start(url: url, token: token)
    }

    func stop() {
        stream.stop()
        isLive = false
    }
}