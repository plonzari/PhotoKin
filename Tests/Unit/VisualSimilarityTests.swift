import Testing
@testable import PhotoKin

@Test func smallerDistancesYieldHigherSimilarity() throws {
    #expect(VisualSimilarity.score(forDistance: 0) == 1)
    #expect(VisualSimilarity.score(forDistance: 0.0007) == 1)
    let near = try #require(VisualSimilarity.score(forDistance: 0.2))
    let far = try #require(VisualSimilarity.score(forDistance: 1.4))
    #expect(near > far)
    #expect(VisualSimilarity.score(forDistance: .nan) == nil)
    #expect(VisualSimilarity.score(forDistance: -1) == nil)
}

@Test func changingThresholdFiltersAndRanksExistingScores() {
    let matches = [
        PhotoMatch(photo: samplePhoto("c"), score: 0.5),
        PhotoMatch(photo: samplePhoto("b"), score: 0.9),
        PhotoMatch(photo: samplePhoto("a"), score: 0.9)
    ]

    #expect(VisualSimilarity.ranked(matches, threshold: 0.5).map(\.id) == ["a", "b", "c"])
    #expect(VisualSimilarity.ranked(matches, threshold: 0.9).map(\.id) == ["a", "b"])
    #expect(VisualSimilarity.ranked(matches, threshold: 1).isEmpty)
}

@Test func displayedScoreDoesNotRoundUpToExcludedThreshold() {
    #expect(VisualSimilarity.displayedScore(0.9998) == 0.999)
    #expect(VisualSimilarity.displayedScore(1) == 1)
    #expect(VisualSimilarity.displayedScore(0.4499) == 0.449)
}

private func samplePhoto(_ id: String) -> LibraryPhoto {
    LibraryPhoto(id: id, index: 0, date: nil, isFavorite: false)
}
