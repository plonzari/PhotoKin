import Foundation
import Photos
import Testing
import UIKit
@testable import PhotoKin

@MainActor
struct PhotoFilterTests {
    @Test
    func radiusIntersectsDateAndAlbumBeforeChoosingSeed() async throws {
        let reader = FilterReader()
        let library = PhotoLibrary(reader: reader)
        library.reload()
        let day = try #require(PhotoDateRange(from: reader.day, through: reader.day))
        library.setFilters(dateRange: day, albumID: "album",
                           radius: PhotoRadius(latitude: 0, longitude: 0, kilometers: 1))
        await library.waitForFiltering()
        #expect(!library.filtering)
        #expect(library.photos.map(\.id) == ["b"])
        let seed = try #require(library.photos.first)
        #expect(library.containsCurrentSeed(seed))
        #expect(library.searchPage(start: 0, excluding: seed.id).isEmpty)
    }

    @Test
    func onlyManualCentersSurviveUncertainAccess() async throws {
        let reader = FilterReader()
        reader.authorization = .limited
        let library = PhotoLibrary(reader: reader)
        library.reload()
        let center = PhotoRadius(latitude: 0, longitude: 0, kilometers: 1)
        let source = try #require(library.photos.first)
        library.setFilters(dateRange: nil, albumID: nil, radius: center, source: source)
        await library.waitForFiltering()
        #expect(library.radius == center)
        library.revalidateOnForeground()
        #expect(library.radius == nil)
        library.setFilters(dateRange: nil, albumID: nil, radius: center)
        reader.authorization = .denied
        library.reload()
        #expect(library.radius == center)
        #expect(library.photos.isEmpty)
    }

    @Test
    func filtersApplyBeforePagingAndSearch() throws {
        let reader = FilterReader()
        let defaults = UserDefaults(suiteName: "PhotoKinTests-\(UUID())")!
        let library = PhotoLibrary(reader: reader, defaults: defaults)
        library.reload()
        #expect(library.count == 3)

        let range = try #require(PhotoDateRange(from: reader.day, through: reader.day))
        library.setFilters(dateRange: range, albumID: "album")
        #expect(library.photos.map(\.id) == ["a", "b"])
        let seed = try #require(library.photos.first)
        #expect(library.candidates(for: seed).map(\.id) == ["b"])

        reader.authorization = .limited
        library.reload()
        #expect(library.albumID == nil)
        #expect(library.photos.map(\.id) == ["a", "b", "c"])
    }
}

@MainActor
private final class FilterReader: PhotoLibraryReading {
    var authorization: PHAuthorizationStatus = .authorized
    var onChange: (@MainActor () -> Void)?
    let day = Date(timeIntervalSince1970: 1_700_000_000)
    private var visible: [LibraryPhoto] = []

    func requestAuthorization() async {}

    func albums() -> [LibraryAlbum] {
        [LibraryAlbum(id: "album", title: "Test album")]
    }

    func reload(dateRange: PhotoDateRange?, albumID: String?) -> Int {
        let records = [
            ("a", day, true),
            ("b", day, true),
            ("c", day, false)
        ]
        let selected = records.filter { item in
            (dateRange?.includes(item.1) ?? true) && (albumID == nil || item.2)
        }
        visible = selected.enumerated().map { index, item in
            LibraryPhoto(id: item.0, index: index, date: item.1, isFavorite: false,
                         latitude: item.0 == "a" ? nil : 0, longitude: 0)
        }
        return visible.count
    }

    func photos(in range: Range<Int>) -> [LibraryPhoto] {
        Array(visible[range])
    }

    func image(for photo: LibraryPhoto, size: CGFloat, fit: Bool, download: Bool) async -> PhotoImageResult {
        .unavailable
    }
}

@Test
func radiusHandlesUnknownAndDateline() {
    let area = PhotoRadius(latitude: 0, longitude: 179.999, kilometers: 1)
    var photo = LibraryPhoto(id: "fixture", index: 0, date: nil, isFavorite: false)
    #expect(!area.includes(photo))
    photo.latitude = 0
    photo.longitude = -179.999
    #expect(area.includes(photo))
    photo.latitude = 1
    #expect(!area.includes(photo))
    #expect(!PhotoRadius(latitude: 91, longitude: 0, kilometers: 1).valid)
}
