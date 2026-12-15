import Testing
@testable import PhotoKin

struct PhotoGroupsTests {
    @Test
    @MainActor
    func groupsRequireEveryPairToMeetThreshold() {
        let photos = ["a", "b", "c"].enumerated().map {
            LibraryPhoto(id: $0.element, index: $0.offset, date: nil, isFavorite: false)
        }
        let scores: [[Double?]] = [
            [nil, 0.9, 0.2],
            [0.9, nil, 0.9],
            [0.2, 0.9, nil]
        ]
        let groups = PhotoGroups.groups(photos: photos, scores: scores, threshold: 0.8)
        #expect(groups.count == 1)
        #expect(groups[0].photos.map(\.id) == ["a", "b"])
        #expect(PhotoGroups.groups(photos: photos, scores: scores, threshold: 0.95).isEmpty)
    }
}
