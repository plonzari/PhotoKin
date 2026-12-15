import Foundation
import Observation
@preconcurrency import Photos

enum PhotoDeletionError: Error, Equatable {
    case accessChanged
    case favoriteProtected
    case assetChanged
    case unavailable
}

struct PhotoDeletionFacts {
    let id: String
    let modificationDate: Date?
    let isFavorite: Bool
    let canDelete: Bool
}

enum PhotoDeletionValidation {
    static func validate(_ photo: LibraryPhoto, current: PhotoDeletionFacts, protectFavorites: Bool) throws {
        guard current.id == photo.id,
              let modified = photo.modificationDate, current.modificationDate == modified,
              current.isFavorite == photo.isFavorite else { throw PhotoDeletionError.assetChanged }
        guard !protectFavorites || !current.isFavorite else { throw PhotoDeletionError.favoriteProtected }
        guard current.canDelete else { throw PhotoDeletionError.unavailable }
    }
}

@MainActor
protocol PhotoWriting {
    func delete(_ photos: [LibraryPhoto], protectFavorites: Bool) async throws
}

@MainActor
struct SystemPhotoWriter: PhotoWriting {
    func delete(_ photos: [LibraryPhoto], protectFavorites: Bool) async throws {
        let access = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        guard access == .authorized || access == .limited else { throw PhotoDeletionError.accessChanged }
        let options = PHFetchOptions()
        options.includeAllBurstAssets = true
        let assets = try photos.map { photo -> PHAsset in
            guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [photo.id], options: options).firstObject else {
                throw PhotoDeletionError.unavailable
            }
            try PhotoDeletionValidation.validate(
                photo,
                current: PhotoDeletionFacts(
                    id: asset.localIdentifier, modificationDate: asset.modificationDate,
                    isFavorite: asset.isFavorite, canDelete: asset.canPerform(.delete)
                ),
                protectFavorites: protectFavorites
            )
            return asset
        }
        try Task.checkCancellation()
        guard PHPhotoLibrary.authorizationStatus(for: .readWrite) == access else { throw PhotoDeletionError.accessChanged }
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.deleteAssets(assets as NSArray)
        }
    }
}

@MainActor
@Observable
final class PhotoDeletion {
    enum State: Equatable {
        case ready, submitting, deleted, failed
    }

    private(set) var state: State = .ready
    private let writer: any PhotoWriting

    init(writer: any PhotoWriting = SystemPhotoWriter()) {
        self.writer = writer
    }

    func confirm(
        _ photo: LibraryPhoto, scope: PhotoReadScope,
        library: PhotoLibrary, protectFavorites: Bool
    ) async {
        await confirm([photo], scope: scope, library: library, protectFavorites: protectFavorites)
    }

    func confirm(
        _ photos: [LibraryPhoto], scope: PhotoReadScope,
        library: PhotoLibrary, protectFavorites: Bool
    ) async {
        guard state == .ready else { return }
        guard library.isCurrent(scope), !Task.isCancelled,
              !photos.isEmpty, Set(photos.map(\.id)).count == photos.count,
              photos.allSatisfy({ $0.modificationDate != nil && (!protectFavorites || !$0.isFavorite) }) else {
            state = .failed
            return
        }
        state = .submitting
        do {
            try await writer.delete(photos, protectFavorites: protectFavorites)
            state = .deleted
            library.reload()
        } catch {
            state = .failed
        }
    }
}
