import Foundation
import Photos
import Testing
import UIKit
@testable import PhotoKin

@MainActor
struct PhotoDeletionTests {
    @Test
    func freshAssetChecksRejectChangesAndUnsupportedDeletion() throws {
        let date = Date(timeIntervalSince1970: 1)
        let photo = LibraryPhoto(id: "a", index: 0, date: nil, isFavorite: false, modificationDate: date)
        let good = PhotoDeletionFacts(id: "a", modificationDate: date, isFavorite: false, canDelete: true)
        try PhotoDeletionValidation.validate(photo, current: good, protectFavorites: true)
        #expect(throws: PhotoDeletionError.assetChanged) {
            try PhotoDeletionValidation.validate(photo, current: .init(id: "b", modificationDate: date, isFavorite: false, canDelete: true), protectFavorites: true)
        }
        #expect(throws: PhotoDeletionError.assetChanged) {
            try PhotoDeletionValidation.validate(photo, current: .init(id: "a", modificationDate: date.addingTimeInterval(1), isFavorite: false, canDelete: true), protectFavorites: true)
        }
        #expect(throws: PhotoDeletionError.assetChanged) {
            try PhotoDeletionValidation.validate(photo, current: .init(id: "a", modificationDate: date, isFavorite: true, canDelete: true), protectFavorites: true)
        }
        #expect(throws: PhotoDeletionError.unavailable) {
            try PhotoDeletionValidation.validate(photo, current: .init(id: "a", modificationDate: date, isFavorite: false, canDelete: false), protectFavorites: true)
        }
        let favorite = LibraryPhoto(id: "f", index: 0, date: nil, isFavorite: true, modificationDate: date)
        #expect(throws: PhotoDeletionError.favoriteProtected) {
            try PhotoDeletionValidation.validate(favorite, current: .init(id: "f", modificationDate: date, isFavorite: true, canDelete: true), protectFavorites: true)
        }
    }

    @Test
    func protectedFavoriteAndChangedScopeNeverSubmit() async throws {
        let reader = DeletionReader()
        let library = PhotoLibrary(reader: reader)
        library.reload()
        let writer = DeletionSpy()
        let favorite = LibraryPhoto(
            id: "favorite", index: 0, date: nil, isFavorite: true,
            modificationDate: Date(timeIntervalSince1970: 1)
        )
        let protected = PhotoDeletion(writer: writer)
        await protected.confirm(favorite, scope: library.scope, library: library, protectFavorites: true)
        #expect(protected.state == .failed)
        #expect(writer.ids.isEmpty)

        let changed = PhotoDeletion(writer: writer)
        let scope = library.scope
        reader.authorization = .denied
        await changed.confirm(favorite, scope: scope, library: library, protectFavorites: false)
        #expect(changed.state == .failed)
        #expect(writer.ids.isEmpty)
    }

    @Test
    func confirmedSelectionSubmitsOnceAndDoesNotRetryFailures() async {
        let reader = DeletionReader()
        let library = PhotoLibrary(reader: reader)
        library.reload()
        let writer = DeletionSpy()
        writer.shouldFail = true
        let photo = LibraryPhoto(
            id: "selected", index: 0, date: nil, isFavorite: false,
            modificationDate: Date(timeIntervalSince1970: 1)
        )
        let deletion = PhotoDeletion(writer: writer)
        let scope = library.scope
        await deletion.confirm(photo, scope: scope, library: library, protectFavorites: true)
        await deletion.confirm(photo, scope: scope, library: library, protectFavorites: true)
        #expect(deletion.state == .failed)
        #expect(writer.ids == ["selected"])
    }

    @Test
    func doubleConfirmationSubmitsOnlyOnce() async {
        let reader = DeletionReader()
        let library = PhotoLibrary(reader: reader)
        library.reload()
        let writer = DeletionSpy()
        writer.waitForCompletion = true
        let photo = LibraryPhoto(
            id: "selected", index: 0, date: nil, isFavorite: false,
            modificationDate: Date(timeIntervalSince1970: 1)
        )
        let deletion = PhotoDeletion(writer: writer)
        let scope = library.scope
        let first = Task {
            await deletion.confirm(photo, scope: scope, library: library, protectFavorites: true)
        }
        await writer.waitUntilSubmitted()
        await deletion.confirm(photo, scope: scope, library: library, protectFavorites: true)
        #expect(writer.ids == ["selected"])
        writer.finish()
        await first.value
        #expect(deletion.state == .deleted)
    }
}

@MainActor
private final class DeletionSpy: PhotoWriting {
    var ids: [String] = []
    var shouldFail = false
    var waitForCompletion = false
    private var completion: CheckedContinuation<Void, Never>?
    private var submitted: CheckedContinuation<Void, Never>?

    func delete(_ photo: LibraryPhoto, protectFavorites: Bool) async throws {
        ids.append(photo.id)
        submitted?.resume()
        submitted = nil
        if shouldFail { throw PhotoDeletionError.unavailable }
        if waitForCompletion {
            await withCheckedContinuation { completion = $0 }
        }
    }

    func waitUntilSubmitted() async {
        if ids.isEmpty {
            await withCheckedContinuation { submitted = $0 }
        }
    }

    func finish() {
        completion?.resume()
        completion = nil
    }
}

@MainActor
private final class DeletionReader: PhotoLibraryReading {
    var authorization: PHAuthorizationStatus = .authorized
    var onChange: (@MainActor () -> Void)?

    func requestAuthorization() async {}
    func reload(dateRange: PhotoDateRange?, albumID: String?) -> Int { 0 }
    func photos(in range: Range<Int>) -> [LibraryPhoto] { [] }
    func image(for photo: LibraryPhoto, size: CGFloat, fit: Bool, download: Bool) async -> PhotoImageResult {
        .unavailable
    }
}
