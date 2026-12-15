import Foundation
import CoreLocation
import Observation
import Photos
import UIKit
import os

struct LibraryPhoto: Identifiable, Hashable, Sendable, Codable {
    let id: String
    let index: Int
    let date: Date?
    let isFavorite: Bool
    var title: String? = nil
    var modificationDate: Date? = nil
    var latitude: Double? = nil
    var longitude: Double? = nil
}

struct PhotoReadScope: Hashable, Sendable {
    let revision: Int
    let policyRevision: Int
    let allowsDownloads: Bool
}

struct PhotoDateRange: Equatable {
    let start: Date
    let end: Date

    init?(from: Date, through: Date, calendar: Calendar = .current) {
        let first = calendar.startOfDay(for: from)
        let last = calendar.startOfDay(for: through)
        guard first <= last, let nextDay = calendar.date(byAdding: .day, value: 1, to: last) else { return nil }
        start = first
        end = nextDay
    }

    func includes(_ date: Date?) -> Bool {
        guard let date else { return false }
        return date >= start && date < end
    }
}

struct LibraryAlbum: Identifiable, Hashable {
    let id: String
    let title: String
}

enum PhotoImageResult: Sendable {
    case image(UIImage)
    case cloudUnavailable
    case unavailable
    case invalidated
    case cancelled
}

@MainActor
protocol PhotoLibraryReading: AnyObject {
    var authorization: PHAuthorizationStatus { get }
    var hasPendingChange: Bool { get }
    var onChange: (@MainActor () -> Void)? { get set }
    func requestAuthorization() async
    func albums() -> [LibraryAlbum]
    func reload(dateRange: PhotoDateRange?, albumID: String?) -> Int
    func photos(in range: Range<Int>) -> [LibraryPhoto]
    func image(for photo: LibraryPhoto, size: CGFloat, fit: Bool, download: Bool) async -> PhotoImageResult
}

extension PhotoLibraryReading {
    var hasPendingChange: Bool { false }
    func albums() -> [LibraryAlbum] { [] }
}

@MainActor
@Observable
final class PhotoLibrary {
    static let pageSize = 120
    static let searchLimit = 200

    private let reader: any PhotoLibraryReading
    private let defaults: UserDefaults
    private static let downloadKey = "downloadCloudPhotos"
    @ObservationIgnored private var imageTasks: [UUID: Task<PhotoImageResult, Never>] = [:]
    private var policyRevision = 0
    private(set) var allowsDownloads: Bool
    private(set) var access: PHAuthorizationStatus
    private(set) var photos: [LibraryPhoto] = []
    private(set) var count = 0
    private(set) var revision = 0
    private(set) var dateRange: PhotoDateRange?
    private(set) var albums: [LibraryAlbum] = []
    private(set) var albumID: String?

    init(reader: any PhotoLibraryReading, defaults: UserDefaults = .standard) {
        self.reader = reader
        self.defaults = defaults
        access = reader.authorization
        allowsDownloads = defaults.bool(forKey: Self.downloadKey)
        reader.onChange = { [weak self] in self?.reload() }
    }

    var scope: PhotoReadScope {
        PhotoReadScope(revision: revision, policyRevision: policyRevision, allowsDownloads: allowsDownloads)
    }

    func setDownloadsAllowed(_ allowed: Bool) {
        guard allowed != allowsDownloads else { return }
        policyRevision += 1
        allowsDownloads = allowed
        cancelImageTasks()
        defaults.set(allowed, forKey: Self.downloadKey)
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

    func setFilters(dateRange range: PhotoDateRange?, albumID: String?) {
        guard dateRange != range || self.albumID != albumID else { return }
        dateRange = range
        self.albumID = albumID
        reload()
    }

    func revalidateOnForeground() {
        let currentAccess = reader.authorization
        if currentAccess == .limited || currentAccess != access || reader.hasPendingChange {
            reload()
        }
    }

    func reload() {
        revision += 1
        cancelImageTasks()
        let visibleCount = max(photos.count, Self.pageSize)
        access = reader.authorization
        albums = access == .authorized ? reader.albums() : []
        if access != .authorized { albumID = nil }
        let accessibleCount = reader.reload(dateRange: dateRange, albumID: albumID)
        count = access == .authorized || access == .limited ? accessibleCount : 0
        photos = reader.photos(in: 0..<min(visibleCount, count))
    }

    func showOlderPhotos() {
        let start = photos.count
        photos += reader.photos(in: start..<min(start + Self.pageSize, count))
    }

    func containsCurrentSeed(_ photo: LibraryPhoto) -> Bool {
        guard photo.index >= 0, photo.index < count else { return false }
        return reader.photos(in: photo.index..<(photo.index + 1)).first?.id == photo.id
    }

    func candidates(for photo: LibraryPhoto) -> [LibraryPhoto] {
        guard containsCurrentSeed(photo) else { return [] }
        let length = min(count, Self.searchLimit + 1)
        let start = min(max(photo.index - length / 2, 0), count - length)
        return reader.photos(in: start..<(start + length)).filter { $0.id != photo.id }
    }

    func photoPage(start: Int) -> [LibraryPhoto] {
        guard start >= 0, start < count else { return [] }
        return reader.photos(in: start..<min(start + Self.pageSize, count))
    }

    func searchPage(start: Int, excluding photoID: String) -> [LibraryPhoto] {
        photoPage(start: start).filter { $0.id != photoID }
    }

    func isCurrent(_ expected: PhotoReadScope) -> Bool {
        if reader.hasPendingChange || reader.authorization != access { reload() }
        return scope == expected && (access == .authorized || access == .limited)
    }

    func image(
        for photo: LibraryPhoto, size: CGFloat, fit: Bool = false, in expected: PhotoReadScope, localOnly: Bool = false
    ) async -> PhotoImageResult {
        guard isCurrent(expected) else { return .invalidated }
        guard !Task.isCancelled else { return .cancelled }
        let id = UUID()
        let task = Task {
            guard self.isCurrent(expected) else { return PhotoImageResult.invalidated }
            guard !Task.isCancelled else { return PhotoImageResult.cancelled }
            return await reader.image(for: photo, size: size, fit: fit, download: expected.allowsDownloads && !localOnly)
        }
        imageTasks[id] = task
        defer { imageTasks.removeValue(forKey: id) }

        let result = await withTaskCancellationHandler {
            await task.value
        } onCancel: {
            task.cancel()
        }
        guard isCurrent(expected) else { return .invalidated }
        guard !Task.isCancelled else { return .cancelled }
        if case .invalidated = result { reload() }
        return result
    }

    private func cancelImageTasks() {
        for task in imageTasks.values { task.cancel() }
        imageTasks.removeAll()
    }
}

@MainActor
private final class SystemPhotoReader: NSObject, PhotoLibraryReading, PHPhotoLibraryChangeObserver {
    var onChange: (@MainActor () -> Void)?
    private let manager = PHCachingImageManager()
    // PhotoKit signals on an arbitrary queue. Mark the read scope before hopping to the main actor.
    private nonisolated let pendingChange = OSAllocatedUnfairLock(initialState: false)
    private var assets: PHFetchResult<PHAsset>?
    private var observesChanges = false

    // PhotoKit has no separate read-only level for browsing. This adapter only fetches assets and images.
    var authorization: PHAuthorizationStatus { PHPhotoLibrary.authorizationStatus(for: .readWrite) }
    var hasPendingChange: Bool { pendingChange.withLock { $0 } }

    func requestAuthorization() async {
        _ = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
    }

    func albums() -> [LibraryAlbum] {
        guard authorization == .authorized else { return [] }
        let collections = PHAssetCollection.fetchAssetCollections(with: .album, subtype: .any, options: nil)
        var albums: [LibraryAlbum] = []
        collections.enumerateObjects { collection, _, _ in
            albums.append(LibraryAlbum(id: collection.localIdentifier, title: collection.localizedTitle ?? "Untitled album"))
        }
        return albums.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }

    func reload(dateRange: PhotoDateRange?, albumID: String?) -> Int {
        pendingChange.withLock { $0 = false }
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
        options.includeAllBurstAssets = true
        var predicates = [NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue)]
        if let dateRange {
            predicates.append(NSPredicate(format: "creationDate >= %@ AND creationDate < %@",
                                          dateRange.start as NSDate, dateRange.end as NSDate))
        }
        options.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: predicates)
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        if let albumID {
            guard access == .authorized,
                  let album = PHAssetCollection.fetchAssetCollections(withLocalIdentifiers: [albumID], options: nil).firstObject else {
                assets = nil
                return 0
            }
            assets = PHAsset.fetchAssets(in: album, options: options)
        } else {
            assets = PHAsset.fetchAssets(with: .image, options: options)
        }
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
                isFavorite: asset.isFavorite,
                modificationDate: asset.modificationDate,
                latitude: asset.location?.coordinate.latitude,
                longitude: asset.location?.coordinate.longitude
            )
        }
    }

    func image(for photo: LibraryPhoto, size: CGFloat, fit: Bool, download: Bool) async -> PhotoImageResult {
        let access = authorization
        guard !Task.isCancelled else { return .cancelled }
        let fetchOptions = PHFetchOptions()
        fetchOptions.includeAllBurstAssets = true
        guard access == .authorized || access == .limited,
              let asset = PHAsset.fetchAssets(withLocalIdentifiers: [photo.id], options: fetchOptions).firstObject else {
            return .invalidated
        }
        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.resizeMode = fit ? .exact : .fast
        options.isNetworkAccessAllowed = download
        return await PhotoImageRequest(cancel: manager.cancelImageRequest).image(download: download) { handler in
            manager.requestImage(
                for: asset,
                targetSize: CGSize(width: size, height: size),
                contentMode: fit ? .aspectFit : .aspectFill,
                options: options,
                resultHandler: handler
            )
        }
    }

    nonisolated func photoLibraryDidChange(_ changeInstance: PHChange) {
        pendingChange.withLock { $0 = true }
        Task { @MainActor [weak self] in
            guard let self, hasPendingChange else { return }
            onChange?()
        }
    }
}

@MainActor
final class PhotoImageRequest {
    typealias Handler = @Sendable (UIImage?, [AnyHashable: Any]?) -> Void

    private let cancel: (PHImageRequestID) -> Void
    private var requestID = PHInvalidImageRequestID
    private var continuation: CheckedContinuation<PhotoImageResult, Never>?

    init(cancel: @escaping (PHImageRequestID) -> Void) {
        self.cancel = cancel
    }

    func image(download: Bool, start: (@escaping Handler) -> PHImageRequestID) async -> PhotoImageResult {
        await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                guard !Task.isCancelled else {
                    continuation.resume(returning: .cancelled)
                    return
                }
                self.continuation = continuation
                requestID = start { [weak self] image, info in
                    let degraded = info?[PHImageResultIsDegradedKey] as? Bool == true
                    let cloudOnly = !download && info?[PHImageResultIsInCloudKey] as? Bool == true
                    let result: PhotoImageResult
                    if info?[PHImageCancelledKey] as? Bool == true {
                        result = .cancelled
                    } else if cloudOnly && (degraded || image == nil) {
                        result = .cloudUnavailable
                    } else if info?[PHImageErrorKey] != nil {
                        result = .unavailable
                    } else if degraded {
                        return
                    } else if let image {
                        result = .image(image)
                    } else {
                        result = .unavailable
                    }
                    Task { @MainActor in self?.finish(result) }
                }
            }
        } onCancel: { [self] in
            Task { @MainActor in
                let pendingID = requestID
                finish(.cancelled)
                if pendingID != PHInvalidImageRequestID {
                    cancel(pendingID)
                }
            }
        }
    }

    private func finish(_ result: PhotoImageResult) {
        let pending = continuation
        continuation = nil
        requestID = PHInvalidImageRequestID
        pending?.resume(returning: result)
    }
}

@MainActor
private final class SamplePhotoReader: PhotoLibraryReading {
    var authorization: PHAuthorizationStatus { .authorized }
    var onChange: (@MainActor () -> Void)?

    func requestAuthorization() async {}

    func reload(dateRange: PhotoDateRange?, albumID: String?) -> Int {
        dateRange == nil && albumID == nil ? SampleLibrary.items.count : 0
    }

    func photos(in range: Range<Int>) -> [LibraryPhoto] {
        range.map { index in
            let sample = SampleLibrary.items[index]
            return LibraryPhoto(id: sample.id, index: index, date: nil, isFavorite: false, title: sample.title)
        }
    }

    func image(for photo: LibraryPhoto, size: CGFloat, fit: Bool, download: Bool) async -> PhotoImageResult {
        guard let sample = SampleLibrary.items.first(where: { $0.id == photo.id }) else { return .unavailable }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size), format: format)
        return .image(renderer.image { context in
            UIColor.systemIndigo.setFill()
            context.fill(CGRect(x: 0, y: 0, width: size, height: size))
            UIImage(systemName: sample.symbol)?.withTintColor(.white, renderingMode: .alwaysOriginal)
                .draw(in: CGRect(x: size / 4, y: size / 4, width: size / 2, height: size / 2))
        })
    }
}
