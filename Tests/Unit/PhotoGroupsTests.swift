import Testing
import UIKit
@testable import PhotoKin

@MainActor
struct PhotoGroupsTests {
    @Test
    func groupsRequireEveryPairToMeetThreshold() async {
        let reader = SearchReader(count: 3)
        let library = PhotoLibrary(reader: reader)
        library.reload()
        let finder = PhotoGroups()
        await finder.scan(library: library, mode: .appearance, scope: library.scope) { image, _ in
            .appearance([(Double(image.size.width) - 1) * 0.15])
        }
        await finder.regroup(library: library, mode: .appearance, scope: library.scope, threshold: 0.8)
        #expect(finder.groups.map { $0.photos.map(\.id) } == [["photo-0", "photo-1"]])
        await finder.regroup(library: library, mode: .appearance, scope: library.scope, threshold: 0.95)
        #expect(finder.groups.isEmpty)
        #expect(!finder.failed)
        #expect(reader.requested.count == 3)
    }
}
