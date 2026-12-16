import Foundation
import Testing
import UIKit
@testable import PhotoKin

struct ScaleTests {
    @Test(arguments: [1000, 10000, 100000])
    func pageRankingMatchesExactOrder(_ count: Int) {
        let input: [PhotoMatch] = (0..<count).map { index in
            let photo = LibraryPhoto(id: "synthetic-\(index)", index: index, date: nil, isFavorite: false)
            return PhotoMatch(photo: photo, score: Double((index * 101) % 997) / 997)
        }
        let start = ContinuousClock.now
        var best: [PhotoMatch] = []
        for offset in stride(from: 0, to: count, by: 120) {
            best = PhotoSearch.merge(best, Array(input[offset..<min(offset + 120, count)]))
        }
        let duration = start.duration(to: .now)
        let exact = input.sorted { a, b in
            if a.score != b.score { return a.score > b.score }
            return a.id < b.id
        }.prefix(500)
        #expect(best.map(\.id) == exact.map(\.id))
        print("Synthetic top 500 of \(count) in \(duration)")
    }

    @Test
    @MainActor
    func compareResizedAndRecompressedArtwork() async throws {
        func sample(size: CGFloat, shift: CGFloat) -> UIImage {
            let frame = CGRect(x: 0, y: 0, width: size, height: size)
            return UIGraphicsImageRenderer(size: frame.size).image { context in
                UIColor.white.setFill()
                context.fill(frame)
                UIColor.black.setFill()
                context.fill(CGRect(x: size * shift, y: size * 0.125, width: size * 0.25, height: size * 0.75))
                UIColor.blue.setFill()
                context.fill(CGRect(x: size * 0.25, y: size * 0.5, width: size * 0.5, height: size * 0.125))
            }
        }
        let original = sample(size: 128, shift: 0.125)
        let encoded = try #require(sample(size: 80, shift: 0.125).jpegData(compressionQuality: 0.65))
        let copy = try #require(UIImage(data: encoded))
        let changed = sample(size: 128, shift: 0.625)
        let start = ContinuousClock.now
        let first = try await SearchModes.feature(for: original, mode: .visual)
        let second = try await SearchModes.feature(for: copy, mode: .visual)
        let third = try await SearchModes.feature(for: changed, mode: .visual)
        print("Synthetic Vision subset 3 extractions in \(start.duration(to: .now))")
        guard let first, let second, let third,
              case let .visual(_, a) = first, case let .visual(_, b) = second,
              case let .visual(_, c) = third else { Issue.record("Missing Vision feature"); return }
        if case let .visual(print, _) = first {
            let item = LibraryPhoto(id: "fixture", index: 0, date: nil, isFavorite: false,
                                    modificationDate: Date(timeIntervalSinceReferenceDate: 1))
            let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            defer { try? FileManager.default.removeItem(at: url) }
            let originalStore = FeatureInventory(path: url.path)
            try await originalStore.begin(1, authorized: true)
            try await originalStore.stage([item], generation: 1)
            try await originalStore.finish(1, completeLibrary: true)
            let fixtures: [(SearchMode, SearchFeature)] = [
                (.visual, first), (.moment, .moment(print, ["shape": 0.8], nil)),
                (.subject, .subject(["shape": 0.8])), (.appearance, .appearance(Array(repeating: 0.5, count: 40)))
            ]
            for (mode, feature) in fixtures {
                try await originalStore.save(feature, photo: item, mode: mode, generation: 1)
            }
            let reopened = FeatureInventory(path: url.path)
            try await reopened.begin(2, authorized: true)
            try await reopened.stage([item], generation: 2)
            try await reopened.finish(2, completeLibrary: false)
            for (mode, feature) in fixtures {
                let hit = await reopened.read(item, mode: mode, generation: 2)
                let restored = try #require(hit)
                #expect(SearchModes.similarity(feature, restored) == SearchModes.similarity(feature, feature))
            }
        }
        #expect(a.agrees(with: b))
        #expect(!a.agrees(with: c))
        let score = try #require(SearchModes.similarity(first, second))
        #expect(score > 0.45)
        let candidates = Set(SearchModes.proposalKeys(for: first))
        #expect(!candidates.isDisjoint(with: SearchModes.proposalKeys(for: second)))
    }

    @Test
    func onDiskColdAndWarmCache() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let inventory = FeatureInventory(path: url.path)
        let photos = (0..<1000).map {
            LibraryPhoto(id: "test-\($0)", index: $0, date: nil, isFavorite: false, modificationDate: .distantPast)
        }
        try await inventory.begin(1, authorized: true)
        try await inventory.stage(photos, generation: 1)
        try await inventory.finish(1, completeLibrary: true)
        for photo in photos {
            try await inventory.save(.appearance([Double](repeating: 0.4, count: 40)),
                                     photo: photo, mode: .appearance, generation: 1)
        }
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        let bytes = try #require(attributes[.size] as? NSNumber)
        print("Synthetic appearance database bytes per asset \(bytes.intValue / photos.count)")
        let reopened = FeatureInventory(path: url.path)
        try await reopened.begin(1, authorized: true)
        try await reopened.stage(photos, generation: 1)
        try await reopened.finish(1, completeLibrary: true)
        for pass in 1...2 {
            let start = ContinuousClock.now
            var hits = 0
            for photo in photos {
                if await reopened.read(photo, mode: .appearance, generation: 1) != nil { hits += 1 }
            }
            #expect(hits == photos.count)
            print("Synthetic cache 1000 reads pass \(pass) in \(start.duration(to: .now))")
        }
    }
}
