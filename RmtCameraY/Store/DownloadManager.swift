import Foundation

/// Downloads media files with an Authorization header and reports progress.
final class DownloadManager: NSObject, ObservableObject, URLSessionDownloadDelegate {

    @Published private(set) var progress: Double = 0
    @Published private(set) var isActive = false
    @Published private(set) var filename: String = ""

    private var session: URLSession!
    private var task: URLSessionDownloadTask?
    private var destination: URL?
    private var completion: ((Result<URL, Error>) -> Void)?

    override init() {
        super.init()
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 60
        configuration.timeoutIntervalForResource = 30 * 60
        session = URLSession(configuration: configuration, delegate: self, delegateQueue: nil)
    }

    func download(url: URL, token: String, filename: String, completion: @escaping (Result<URL, Error>) -> Void) {
        cancel()
        self.filename = filename
        self.completion = completion
        self.progress = 0
        self.isActive = true

        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("rcam-downloads", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        destination = directory.appendingPathComponent(filename)

        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let task = session.downloadTask(with: request)
        self.task = task
        task.resume()
    }

    func cancel() {
        task?.cancel()
        task = nil
        completion = nil
        isActive = false
        progress = 0
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        guard totalBytesExpectedToWrite > 0 else { return }
        let value = Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)
        DispatchQueue.main.async { self.progress = value }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        guard let destination else { return }
        do {
            if FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }
            try FileManager.default.moveItem(at: location, to: destination)
            finish(.success(destination))
        } catch {
            finish(.failure(error))
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let error else { return }
        let code = (error as NSError).code
        if code == NSURLErrorCancelled { return }
        finish(.failure(error))
    }

    private func finish(_ result: Result<URL, Error>) {
        guard let callback = completion else { return }
        completion = nil
        DispatchQueue.main.async {
            self.isActive = false
            callback(result)
        }
    }
}