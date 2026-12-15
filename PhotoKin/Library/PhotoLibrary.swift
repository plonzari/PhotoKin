import Foundation
import Observation
import Photos
import UIKit

struct LibraryPhoto: Identifiable, Hashable, Sendable {
    let id: String
    let index: Int
    let date: Date?
    let isFavorite: Bool
    var title: String? = nil
}

@MainActor
protocol PhotoLibraryReading: AnyObject {
    var authorization: PHAuthorizationStatus { get }
    var onChange: (@MainActor () -> Void)? { get set }
    func requestAuthorization() async
    func reload() -> Int
    func photos(in range: Range<Int>) -> [LibraryPhoto]
    func image(for photo: LibraryPhoto, size: CGFloat, fit: Bool, download: Bool) async -> UIImage?
}

@MainActor
@Observable
final class PhotoLibrary {
    static let pageSize = 120
    static let searchLimit = 200

    private let reader: any PhotoLibraryReading
    private(set) var access: PHAuthorizationStatus
    private(set) var photos: [LibraryPhoto] = []
    private(set) var count = 0
    private(set) var revision = 0

    init(reader: any PhotoLibraryReading) {
        self.reader = reader
        access = reader.authorization
        reader.onChange = { [weak self] in self?.reload() }
    }

    static func forApp() -> PhotoLibrary {
        if ProcessInfo.processInfo.arguments.contains("--sample-library") {
            return PhotoLibrary(reader: SamplePhotoReader())
        }
        return PhotoLibrary(reader: SystemPhotoReader())
    }

    func requestAccess() async {
        await reader.requestAuthorization()
        reload()
    }

    func reload() {
        let visibleCount = max(photos.count, Self.pageSize)
        access = reader.authorization
        count = reader.reload()
        photos = reader.photos(in: 0..<min(visibleCount, count))
        revision += 1
    }

    func showOlderPhotos() {
        let start = photos.count
        photos += reader.photos(in: start..<min(start + Self.pageSize, count))
    }

    func candidates(for photo: LibraryPhoto) -> [LibraryPhoto] {
        guard photo.index >= 0, photo.index < count else { return [] }
        let length = min(count, Self.searchLimit + 1)
        let start = min(max(photo.index - length / 2, 0), count - length)
        return reader.photos(in: start..<(start + length)).filter { $0.id != photo.id }
    }

    func image(for photo: LibraryPhoto, size: CGFloat, fit: Bool = false, download: Bool) async -> UIImage? {
        await reader.image(for: photo, size: size, fit: fit, download: download)
    }
}

@MainActor
private final class SystemPhotoReader: NSObject, PhotoLibraryReading, PHPhotoLibraryChangeObserver {
    var onChange: (@MainActor () -> Void)?
    private let manager = PHCachingImageManager()
    private var assets: PHFetchResult<PHAsset>?
    private var observesChanges = false

    // PhotoKit has no separate read-only level for browsing. This adapter only fetches assets and images.
    var authorization: PHAuthorizationStatus { PHPhotoLibrary.authorizationStatus(for: .readWrite) }

    func requestAuthorization() async {
        _ = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
    }

    func reload() -> Int {
        let access = authorization
        guard access == .authorized || access == .limited else {
            assets = nil
            if observesChanges {
                PHPhotoLibrary.shared().unregisterChangeObserver(self)
                observesChanges = false
            }
            return 0
        }

        if !observesChanges {
            PHPhotoLibrary.shared().register(self)
            observesChanges = true
        }
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        assets = PHAsset.fetchAssets(with: .image, options: options)
        return assets?.count ?? 0
    }

    func photos(in range: Range<Int>) -> [LibraryPhoto] {
        guard let assets else { return [] }
        return range.map { index in
            let asset = assets.object(at: index)
            return LibraryPhoto(
                id: asset.localIdentifier,
                index: index,
                date: asset.creationDate,
                isFavorite: asset.isFavorite
            )
        }
    }

    func image(for photo: LibraryPhoto, size: CGFloat, fit: Bool, download: Bool) async -> UIImage? {
        let access = authorization
        guard access == .authorized || access == .limited, !Task.isCancelled,
              let asset = PHAsset.fetchAssets(withLocalIdentifiers: [photo.id], options: nil).firstObject else {
            return nil
        }
        return await PhotoImageRequest(manager: manager).image(for: asset, size: size, fit: fit, download: download)
    }

    nonisolated func photoLibraryDidChange(_ changeInstance: PHChange) {
        Task { @MainActor [weak self] in self?.onChange?() }
    }
}

@MainActor
private final class PhotoImageRequest {
    private let manager: PHImageManager
    private var requestID = PHInvalidImageRequestID
    private var continuation: CheckedContinuation<UIImage?, Never>?

    init(manager: PHImageManager) {
        self.manager = manager
    }

    func image(for asset: PHAsset, size: CGFloat, fit: Bool, download: Bool) async -> UIImage? {
        await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                guard !Task.isCancelled else {
                    continuation.resume(returning: nil)
                    return
                }
                self.continuation = continuation
                let options = PHImageRequestOptions()
                options.deliveryMode = .highQualityFormat
                options.resizeMode = fit ? .exact : .fast
                options.isNetworkAccessAllowed = download
                let handler: @Sendable (UIImage?, [AnyHashable: Any]?) -> Void = { [weak self] image, info in
                    let stopped = info?[PHImageCancelledKey] as? Bool == true || info?[PHImageErrorKey] != nil
                    let degraded = info?[PHImageResultIsDegradedKey] as? Bool == true
                    let cloudOnly = !download && info?[PHImageResultIsInCloudKey] as? Bool == true
                    guard stopped || !degraded || cloudOnly else { return }
                    Task { @MainActor in self?.finish(stopped || degraded ? nil : image) }
                }
                requestID = manager.requestImage(
                    for: asset,
                    targetSize: CGSize(width: size, height: size),
                    contentMode: fit ? .aspectFit : .aspectFill,
                    options: options,
                    resultHandler: handler
                )
            }
        } onCancel: { [self] in
            Task { @MainActor in
                finish(nil)
                if requestID != PHInvalidImageRequestID {
                    manager.cancelImageRequest(requestID)
                }
            }
        }
    }

    private func finish(_ image: UIImage?) {
        let pending = continuation
        continuation = nil
        pending?.resume(returning: image)
    }
}

@MainActor
private final class SamplePhotoReader: PhotoLibraryReading {
    var authorization: PHAuthorizationStatus { .authorized }
    var onChange: (@MainActor () -> Void)?

    func requestAuthorization() async {}

    func reload() -> Int { SampleLibrary.items.count }

    func photos(in range: Range<Int>) -> [LibraryPhoto] {
        range.map { index in
            let sample = SampleLibrary.items[index]
            return LibraryPhoto(id: sample.id, index: index, date: nil, isFavorite: false, title: sample.title)
        }
    }

    func image(for photo: LibraryPhoto, size: CGFloat, fit: Bool, download: Bool) async -> UIImage? {
        guard let sample = SampleLibrary.items.first(where: { $0.id == photo.id }) else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size), format: format)
        return renderer.image { context in
            UIColor.systemIndigo.setFill()
            context.fill(CGRect(x: 0, y: 0, width: size, height: size))
            UIImage(systemName: sample.symbol)?.withTintColor(.white, renderingMode: .alwaysOriginal)
                .draw(in: CGRect(x: size / 4, y: size / 4, width: size / 2, height: size / 2))
        }
    }
}
