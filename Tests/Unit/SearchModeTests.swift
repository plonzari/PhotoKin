import Foundation
import Testing
@testable import PhotoKin

struct SearchModeTests {
    @Test
    func subjectScoresUseSharedClassificationConfidence() throws {
        let first = SearchFeature.subject(["dog": 0.8, "outdoors": 0.2])
        let same = SearchFeature.subject(["dog": 0.8, "outdoors": 0.2])
        let different = SearchFeature.subject(["car": 0.8])
        #expect(try #require(SearchModes.similarity(first, same)) > 0.999)
        #expect(SearchModes.similarity(first, different) == 0)
        #expect(SearchModes.similarity(first, .subject([:])) == nil)
    }

    @Test
    func appearanceScoresMeasureRegionalColorDifferences() {
        let black = SearchFeature.appearance([0, 0, 0, 0])
        let white = SearchFeature.appearance([1, 1, 1, 1])
        #expect(SearchModes.similarity(black, black) == 1)
        #expect(SearchModes.similarity(black, white) == 0)
        #expect(SearchModes.similarity(black, .appearance([0])) == nil)
        #expect(SearchModes.similarity(black, .subject(["cat": 1])) == nil)
    }

    @Test
    func momentMetadataDoesNotCreateMissingEvidence() {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let seed = LibraryPhoto(id: "a", index: 0, date: date, isFavorite: false)
        let near = LibraryPhoto(id: "b", index: 1, date: date, isFavorite: false)
        let far = LibraryPhoto(id: "c", index: 2, date: date.addingTimeInterval(3600), isFavorite: false)
        let unknown = LibraryPhoto(id: "d", index: 3, date: nil, isFavorite: false)
        let closeScore = SearchModes.adjusted(0.7, mode: .moment, first: seed, second: near)
        let farScore = SearchModes.adjusted(0.7, mode: .moment, first: seed, second: far)
        let unknownScore = SearchModes.adjusted(0.7, mode: .moment, first: seed, second: unknown)
        #expect(closeScore > farScore)
        #expect(abs(unknownScore - 0.7) < 0.000001)
        #expect(SearchModes.adjusted(0.7, mode: .subject, first: seed, second: far) == 0.7)
    }
}
