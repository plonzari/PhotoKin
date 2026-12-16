import Foundation
import Observation
import UIKit

struct PhotoSearchRequest: Equatable {
    let scope: PhotoReadScope
    let mode: SearchMode
    let id = UUID()

    init(scope: PhotoReadScope, mode: SearchMode = .visual) {
        self.scope = scope
        self.mode = mode
    }
}

@MainActor
@Observable
final class PhotoSearch {
    nonisolated static let resultLimit = 500
    enum Phase: Equatable {
        case searching, finished, stopped, empty, seedUnavailable, seedInCloud
    }

    private(set) var request: PhotoSearchRequest?
    private(set) var phase: Phase = .searching
    private(set) var matches: [PhotoMatch] = []
    private(set) var candidateCount = 0
    private(set) var completedCount = 0
    private(set) var cloudCount = 0
    private(set) var incompatibleCount = 0
    private(set) var unavailableCount = 0

    func stop() {
        phase = .stopped
    }

    func run<Feature>(
        _ request: PhotoSearchRequest,
        seed: LibraryPhoto,
        library: PhotoLibrary,
        feature: (UIImage) async -> Feature?,
        score: (Feature, Feature) -> Double?
    ) async {
        let scope = request.scope
        guard self.request != request, !Task.isCancelled, library.isCurrent(scope) else { return }
        self.request = request
        phase = .searching
        matches = []
        completedCount = 0
        cloudCount = 0
        unavailableCount = 0
        incompatibleCount = 0
        guard library.containsCurrentSeed(seed) else {
            phase = .seedUnavailable
            return
        }
        let inventoryCount = library.count
        candidateCount = max(0, inventoryCount - 1)

        func isCurrent() -> Bool {
            self.request == request && phase == .searching && !Task.isCancelled && library.isCurrent(scope)
        }

        defer {
            if self.request == request && phase == .searching && library.isCurrent(scope) {
                phase = .stopped
            }
        }

        guard candidateCount > 0 else {
            phase = .empty
            return
        }
        func load(_ photo: LibraryPhoto, isSeed: Bool) async -> Feature? {
            if let cached = await library.cached(photo, mode: request.mode, scope: scope) as? Feature {
                return cached
            }
            guard isCurrent() else { return nil }
            let result = await library.image(for: photo, size: 384, fit: true, in: scope)
            guard isCurrent() else { return nil }
            switch result {
            case let .image(image):
                let value = await feature(image)
                if isCurrent(), let stored = value as? SearchFeature {
                    await library.cache(stored, photo: photo, mode: request.mode, scope: scope)
                }
                if value == nil && !isSeed && isCurrent() { unavailableCount += 1 }
                return value
            case .cloudUnavailable:
                if isSeed { phase = .seedInCloud } else { cloudCount += 1 }
            case .unavailable:
                if !isSeed { unavailableCount += 1 }
            case .invalidated, .cancelled: phase = .stopped
            }
            return nil
        }

        let reference = await load(seed, isSeed: true)
        guard isCurrent() else { return }
        guard let reference else {
            phase = .seedUnavailable
            return
        }

        for start in stride(from: 0, to: inventoryCount, by: PhotoLibrary.pageSize) {
            guard isCurrent() else { return }
            let candidates = library.searchPage(start: start, excluding: seed.id)
            var page: [PhotoMatch] = []
            defer {
                if self.request == request && library.isCurrent(scope) {
                    matches = Self.merge(matches, page)
                }
            }
            for photo in candidates {
                guard isCurrent() else { return }
                let comparison = await load(photo, isSeed: false)
                guard isCurrent() else { return }
                if let comparison {
                    if let similarity = score(reference, comparison) {
                        let adjusted = SearchModes.adjusted(similarity, mode: request.mode, first: seed, second: photo)
                        page.append(PhotoMatch(photo: photo, score: adjusted))
                    } else if request.mode == .moment {
                        incompatibleCount += 1
                    } else {
                        unavailableCount += 1
                    }
                }
                completedCount += 1
            }
        }
        phase = .finished
    }

    nonisolated static func merge(_ retained: [PhotoMatch], _ page: [PhotoMatch]) -> [PhotoMatch] {
        Array(VisualSimilarity.ranked(retained + page, threshold: 0).prefix(resultLimit))
    }
}
