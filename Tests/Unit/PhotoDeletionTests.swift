import Foundation
import Photos
import Testing
import UIKit
@testable import PhotoKin

@MainActor
struct PhotoDeletionTests {
    @Test
    func reviewNeedsPixelsForEachDistinctPick() {
        let photos = (0..<40).map {
            LibraryPhoto(id: String($0), index: $0, date: nil, isFavorite: false,
                         modificationDate: Date(timeIntervalSince1970: 1))
        }
        let all = Set(photos.map(\.id))
        let visible = all.subtracting(["39"])
        #expect(!PhotoDeletionValidation.ready(photos, selected: [], seen: all, protectFavorites: true))
        #expect(!PhotoDeletionValidation.ready(photos, selected: all, seen: visible, protectFavorites: true))
        #expect(PhotoDeletionValidation.ready(photos, selected: visible, seen: visible, protectFavorites: true))
        #expect(PhotoDeletionValidation.ready(photos, selected: all, seen: all, protectFavorites: true))
    }

    @Test
    func exactBatchOrNothing() async {
        let library = PhotoLibrary(reader: DeletionReader())
        library.reload()
        let writer = DeletionSpy()
        let a = LibraryPhoto(id: "a", index: 0, date: nil, isFavorite: false, modificationDate: .distantPast)
        let b = LibraryPhoto(id: "b", index: 1, date: nil, isFavorite: true, modificationDate: .distantPast)
        for selection in [[], [a, a], [a, b]] {
            let action = PhotoDeletion(writer: writer)
            await action.confirm(selection, scope: library.scope, library: library, protectFavorites: true)
            #expect(action.state == .failed)
        }
        #expect(writer.ids.isEmpty)
        let action = PhotoDeletion(writer: writer)
        await action.confirm([a, b], scope: library.scope, library: library, protectFavorites: false)
        #expect(writer.ids == ["a", "b"])
    }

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
    func reviewNeedsPixelsForEachDistinctPick() {
        let photos = (0..<40).map {
            LibraryPhoto(id: String($0), index: $0, date: nil, isFavorite: false,
                         modificationDate: Date(timeIntervalSince1970: 1))
        }
        let all = Set(photos.map(\.id))
        let visible = all.subtracting(["39"])
        #expect(!PhotoDeletionValidation.ready(photos, selected: [], seen: all, protectFavorites: true))
        #expect(!PhotoDeletionValidation.ready(photos, selected: all, seen: visible, protectFavorites: true))
        #expect(PhotoDeletionValidation.ready(photos, selected: visible, seen: visible, protectFavorites: true))
        #expect(PhotoDeletionValidation.ready(photos, selected: all, seen: all, protectFavorites: true))
    }

    @Test
    func exactBatchAndOffMainCallback() async throws {
        let stamp = Date(timeIntervalSince1970: 1)
        let photo = LibraryPhoto(id: "a", index: 0, date: nil, isFavorite: false, modificationDate: stamp)
        let facts = PhotoDeletionFacts(id: "a", modificationDate: stamp, isFavorite: false, canDelete: true)
        try PhotoDeletionValidation.validateBatch([photo], facts: [facts], protectFavorites: true)
        for missing in [[], [facts, facts]] {
            #expect(throws: PhotoDeletionError.assetChanged) {
                try PhotoDeletionValidation.validateBatch([photo], facts: missing, protectFavorites: true)
            }
        }
        let callback = SystemPhotoWriter.callback { 42 }
        let value = await Task.detached { callback() }.value
        #expect(value == 42)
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
        let competing = PhotoDeletion(writer: writer)
        await competing.confirm(photo, scope: scope, library: library, protectFavorites: true)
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

    func delete(_ photos: [LibraryPhoto], protectFavorites: Bool) async throws {
        ids.append(contentsOf: photos.map(\.id))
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
