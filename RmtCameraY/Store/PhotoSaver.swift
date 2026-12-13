import Foundation
import Photos

enum PhotoSaver {

    static func requestPermission() async -> Bool {
        await withCheckedContinuation { continuation in
            PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
                continuation.resume(returning: status == .authorized || status == .limited)
            }
        }
    }

    static func saveImage(data: Data) async throws {
        guard await requestPermission() else { throw SaveError.permissionDenied }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges {
                let request = PHAssetCreationRequest.forAsset()
                request.addResource(with: .photo, data: data, options: nil)
            } completionHandler: { success, error in
                if success {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: error ?? SaveError.failed)
                }
            }
        }
    }

    static func saveVideo(fileURL: URL) async throws {
        guard await requestPermission() else { throw SaveError.permissionDenied }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges {
                let request = PHAssetCreationRequest.forAsset()
                let options = PHAssetResourceCreationOptions()
                options.shouldMoveFile = false
                request.addResource(with: .video, fileURL: fileURL, options: options)
            } completionHandler: { success, error in
                if success {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: error ?? SaveError.failed)
                }
            }
        }
    }

    enum SaveError: LocalizedError {
        case permissionDenied
        case failed

        var errorDescription: String? {
            switch self {
            case .permissionDenied:
                return "没有相册写入权限，请在 设置-隐私-照片 中允许"
            case .failed:
                return "保存到相册失败"
            }
        }
    }
}