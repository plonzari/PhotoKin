import Testing
import UIKit
@testable import PhotoKin

@MainActor
struct PhotoGroupsTests {
    @Test
    func denseWeakLabelsKeepPostingAndGroupLimits() async throws {
        let feature = SearchFeature.subject(["common": 0.08])
        let keys = SearchModes.proposalKeys(for: feature)
        #expect(keys.count == 1)
        #expect(SearchModes.proposalKeys(for: .subject([:])).isEmpty)
        let store = try GroupFeatureStore()
        for index in 0..<65 {
            let item = LibraryPhoto(id: String(index), index: index, date: nil, isFavorite: false)
            try await store.insert(StoredGroupFeature(photo: item, feature: feature), index: index, keys: keys)
        }
        let candidates = try await store.candidates(keys: keys, before: 65)
        #expect(candidates.count == 64)
        let library = PhotoLibrary(reader: SearchReader(count: 25))
        library.reload()
        let finder = PhotoGroups()
        await finder.scan(library: library, mode: .subject, scope: library.scope) { _, _ in feature }
        await finder.regroup(library: library, mode: .subject, scope: library.scope, threshold: 1)
        #expect(finder.groups.map { $0.photos.count } == [24])
    }

    @Test
    func groupsRequireEveryPairToMeetThreshold() async {
        let reader = SearchReader(count: 3)
        let library = PhotoLibrary(reader: reader)
        library.reload()
        let finder = PhotoGroups()
        await finder.scan(library: library, mode: .appearance, scope: library.scope) { image, _ in
            .appearance(Array(repeating: 0.1, count: 12) + Array(repeating: (Double(image.size.width) - 1) * 0.21, count: 28))
        }
        await finder.regroup(library: library, mode: .appearance, scope: library.scope, threshold: 0.8)
        #expect(finder.groups.map { $0.photos.map(\.id) } == [["photo-0", "photo-1"]])
        await finder.regroup(library: library, mode: .appearance, scope: library.scope, threshold: 0.95)
        #expect(finder.groups.isEmpty)
        #expect(!finder.failed)
        #expect(reader.requested.count == 3)
    }
}
