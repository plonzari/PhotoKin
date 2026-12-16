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
    static func ready(_ photos: [LibraryPhoto], selected: Set<String>, seen: Set<String>, protectFavorites: Bool) -> Bool {
        guard !selected.isEmpty, selected.isSubset(of: seen) else { return false }
        let included = photos.filter { selected.contains($0.id) }
        return included.count == selected.count && Set(included.map(\.id)) == selected &&
            included.allSatisfy { $0.modificationDate != nil && (!protectFavorites || !$0.isFavorite) }
    }

    static func validateBatch(_ photos: [LibraryPhoto], facts: [PhotoDeletionFacts], protectFavorites: Bool) throws {
        let expected = Dictionary(grouping: photos, by: \.id)
        guard !photos.isEmpty, expected.count == photos.count, facts.count == photos.count,
              Set(facts.map(\.id)) == Set(expected.keys) else { throw PhotoDeletionError.assetChanged }
        for item in facts {
            guard let photo = expected[item.id]?.first else { throw PhotoDeletionError.unavailable }
            try validate(photo, current: item, protectFavorites: protectFavorites)
        }
    }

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
    let current: @MainActor () -> Bool

    nonisolated static func callback<T: Sendable>(_ operation: @escaping @Sendable () -> T) -> @Sendable () -> T {
        { operation() }
    }

    nonisolated static func changes(_ assets: [PHAsset]) -> @Sendable () -> Void {
        callback { PHAssetChangeRequest.deleteAssets(assets as NSArray) }
    }

    func delete(_ photos: [LibraryPhoto], protectFavorites: Bool) async throws {
        let access = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        guard access == .authorized || access == .limited else { throw PhotoDeletionError.accessChanged }
        let options = PHFetchOptions()
        options.includeAllBurstAssets = true
        let result = PHAsset.fetchAssets(withLocalIdentifiers: photos.map(\.id), options: options)
        let assets = (0..<result.count).map { result.object(at: $0) }
        let facts = assets.map { asset in
            PhotoDeletionFacts(id: asset.localIdentifier, modificationDate: asset.modificationDate,
                               isFavorite: asset.isFavorite, canDelete: asset.canPerform(.delete))
        }
        try PhotoDeletionValidation.validateBatch(photos, facts: facts, protectFavorites: protectFavorites)
        try Task.checkCancellation()
        guard current(), PHPhotoLibrary.authorizationStatus(for: .readWrite) == access else { throw PhotoDeletionError.accessChanged }
        try await PHPhotoLibrary.shared().performChanges(Self.changes(assets))
        guard PHPhotoLibrary.authorizationStatus(for: .readWrite) == access else {
            throw PhotoDeletionError.accessChanged
        }
        let remaining = PHAsset.fetchAssets(withLocalIdentifiers: photos.map(\.id), options: options)
        guard remaining.count == 0 else { throw PhotoDeletionError.unavailable }
    }
}

@MainActor
@Observable
final class PhotoDeletion {
    enum State: Equatable {
        case ready, submitting, deleted, failed
    }

    private(set) var state: State = .ready
    private let writer: (any PhotoWriting)?

    init(writer: (any PhotoWriting)? = nil) {
        if ProcessInfo.processInfo.arguments.contains("--sample-library") {
            self.writer = SampleWriter()
        } else {
            self.writer = writer
        }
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
        guard !library.submitting, state == .ready else { return }
        guard library.isCurrent(scope), !Task.isCancelled,
              !photos.isEmpty, Set(photos.map(\.id)).count == photos.count,
              photos.allSatisfy({ $0.modificationDate != nil && (!protectFavorites || !$0.isFavorite) }) else {
            state = .failed
            return
        }
        let generation = library.reviewGeneration
        let writer = self.writer ?? SystemPhotoWriter {
            library.reviewGeneration == generation && library.isCurrent(scope)
        }
        library.submitting = true
        library.removalStatus = "Waiting for Photos…"
        defer {
            library.submitting = false
            library.reload()
        }
        state = .submitting
        do {
            try await writer.delete(photos, protectFavorites: protectFavorites)
            state = .deleted
            library.removalStatus = "Photos confirmed removal of \(photos.count) items. Check the refreshed library."
        } catch let error as PhotoDeletionError {
            library.removalStatus = error == .favoriteProtected || error == .assetChanged
                ? "Selection changed or protected. No request sent."
                : "Removal unconfirmed. Verify access and check Photos before retrying."
            state = .failed
        } catch {
            library.removalStatus = "Removal unconfirmed. Check Photos before trying again."
            state = .failed
        }
    }
}

@MainActor
private final class SampleWriter: PhotoWriting {
    private(set) var submissions = 0

    func delete(_ photos: [LibraryPhoto], protectFavorites: Bool) async throws {
        submissions += 1
        throw PhotoDeletionError.unavailable
    }
}
