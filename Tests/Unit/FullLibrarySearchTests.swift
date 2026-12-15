import Foundation
import Photos
import Testing
import UIKit
@testable import PhotoKin

@MainActor
struct FullLibrarySearchTests {
    @Test
    func searchVisitsPhotosBeyondFirstPageAndKeepsBestResults() async throws {
        let reader = SearchReader(count: 602)
        let library = PhotoLibrary(reader: reader)
        library.reload()
        let seed = try #require(library.photos.first)
        let search = PhotoSearch()
        let request = PhotoSearchRequest(scope: library.scope)
        await search.run(request, seed: seed, library: library, feature: { image in
            Int(image.size.width)
        }, score: { _, candidate in
            Double(candidate) / 1_000
        })
        #expect(search.phase == .finished)
        #expect(search.candidateCount == 601)
        #expect(search.completedCount == 601)
        #expect(reader.requested.count == 602)
        #expect(search.matches.count == PhotoSearch.resultLimit)
        #expect(search.matches.contains { $0.id == "photo-601" })
        #expect(!search.matches.contains { $0.id == "photo-1" })
        #expect(!search.matches.contains { $0.id == seed.id })
    }
}

@MainActor
private final class SearchReader: PhotoLibraryReading {
    let count: Int
    var authorization: PHAuthorizationStatus = .authorized
    var onChange: (@MainActor () -> Void)?
    private(set) var requested: [String] = []

    init(count: Int) { self.count = count }
    func requestAuthorization() async {}
    func reload(dateRange: PhotoDateRange?, albumID: String?) -> Int { count }

    func photos(in range: Range<Int>) -> [LibraryPhoto] {
        range.map { LibraryPhoto(id: "photo-\($0)", index: $0, date: nil, isFavorite: false) }
    }

    func image(for photo: LibraryPhoto, size: CGFloat, fit: Bool, download: Bool) async -> PhotoImageResult {
        requested.append(photo.id)
        return .image(UIGraphicsImageRenderer(size: CGSize(width: photo.index + 1, height: 1)).image { _ in })
    }
}
