import Foundation
import Testing
import UIKit
@testable import PhotoKin

@MainActor
private final class FakeLocalModel: LocalPairModel {
    var available = false
    var calls = 0
    func compare(_ first: UIImage, _ second: UIImage, mode: SearchMode) async throws -> String {
        calls += 1
        if calls == 3 { throw CancellationError() }
        return calls == 1 ? "YES" : "uncertain"
    }
}

struct ReviewTests {
    @MainActor
    @Test
    func boundedReviewUsesOnlySupportedPairs() async {
        let fake = FakeLocalModel()
        let review = MatchReview(model: fake)
        let image = UIImage()
        await review.compare(id: "offline", first: image, second: image, mode: .subject)
        fake.available = true
        await review.compare(id: "other", first: image, second: image, mode: .appearance)
        let cancelled = Task {
            await review.compare(id: "cancelled", first: image, second: image, mode: .moment)
        }
        cancelled.cancel()
        await cancelled.value
        #expect(fake.calls == 0)
        for id in ["a", "a", "b", "c", "d"] {
            await review.compare(id: id, first: image, second: image, mode: .subject)
        }
        #expect(fake.calls == 3)
        #expect(review.answers == ["a": true])
        let a = LibraryPhoto(id: "a", index: 0, date: nil, isFavorite: false)
        let b = LibraryPhoto(id: "b", index: 1, date: nil, isFavorite: false)
        let input = [PhotoMatch(photo: b, score: 0.9), PhotoMatch(photo: a, score: 0.8)]
        #expect(review.ordered(input, byQuality: false).map(\.score) == [0.8, 0.9])
        let more = (0..<4).map { index in
            PhotoMatch(photo: LibraryPhoto(id: "extra-\(index)", index: index, date: nil, isFavorite: false), score: 1)
        } + input
        #expect(review.ordered(more, byQuality: false).map(\.id) == more.map(\.id))
        #expect(review.ordered(input, byQuality: true).map(\.score) == [0.9, 0.8])
    }

    @Test
    func alignedCopiesRejectDistinctAndFlatEdits() {
        func sample(_ pixel: (Int, Int) -> Int) -> CopySignature {
            var bytes = [UInt8]()
            for y in 0..<24 {
                for x in 0..<24 {
                    let v = UInt8(pixel(x, y))
                    bytes.append(contentsOf: [v, v, v, 255])
                }
            }
            return CopySignature(rgba: bytes)
        }
        let source = sample { x, y in (x < 12 ? 40 : 180) + y }
        let edit = sample { x, y in (x < 12 ? 44 : 184) + y }
        let crop = sample { x, y in (x < 12 ? 40 : 180) + 4 + y * 2 / 3 }
        let different = sample { x, y in (y < 12 ? 40 : 180) + x }
        #expect(source.agrees(with: source))
        #expect(source.agrees(with: crop))
        #expect(source.agrees(with: edit))
        #expect(!source.agrees(with: different))
        #expect(!sample { _, _ in 55 }.agrees(with: sample { _, _ in 60 }))
    }

    @Test(arguments: [1000, 10000, 100000])
    func pageInventory(_ size: Int) async throws {
        let db = FeatureInventory(path: ":memory:")
        try await db.begin(1, authorized: true)
        let start = ContinuousClock.now
        for offset in stride(from: 0, to: size, by: 120) {
            let page = (offset..<min(offset + 120, size)).map {
                LibraryPhoto(id: "fixture-\($0)", index: $0, date: nil, isFavorite: false,
                             modificationDate: Date(timeIntervalSinceReferenceDate: 1))
            }
            try await db.stage(page, generation: 1)
        }
        try await db.finish(1, completeLibrary: true)
        print("Synthetic inventory \(size) rows in \(start.duration(to: .now))")
        let tail = LibraryPhoto(id: "fixture-\(size-1)", index: size-1, date: nil, isFavorite: false,
                                modificationDate: Date(timeIntervalSinceReferenceDate: 1))
        try await db.save(.subject(["sample": 1]), photo: tail, mode: .subject, generation: 1)
        let value = await db.read(tail, mode: .subject, generation: 1)
        #expect(value != nil)
    }
}
