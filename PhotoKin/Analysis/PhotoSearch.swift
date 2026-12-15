import Foundation
import Observation
import UIKit

struct PhotoSearchRequest: Equatable {
    let scope: PhotoReadScope
    let id = UUID()
}

@MainActor
@Observable
final class PhotoSearch {
    enum Phase: Equatable {
        case searching, finished, stopped, empty, seedUnavailable, seedInCloud
    }

    private(set) var request: PhotoSearchRequest?
    private(set) var phase: Phase = .searching
    private(set) var matches: [PhotoMatch] = []
    private(set) var candidateCount = 0
    private(set) var completedCount = 0
    private(set) var cloudCount = 0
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
        let candidates = library.candidates(for: seed)
        candidateCount = candidates.count

        func isCurrent() -> Bool {
            self.request == request && phase == .searching && !Task.isCancelled && library.isCurrent(scope)
        }

        defer {
            if self.request == request && phase == .searching && library.isCurrent(scope) {
                phase = .stopped
            }
        }

        guard !candidates.isEmpty else {
            phase = .empty
            return
        }
        let seedResult = await library.image(for: seed, size: 384, fit: true, in: scope)
        guard isCurrent() else { return }
        let seedImage: UIImage
        switch seedResult {
        case let .image(image): seedImage = image
        case .cloudUnavailable:
            phase = .seedInCloud
            return
        case .unavailable:
            phase = .seedUnavailable
            return
        case .invalidated, .cancelled: return
        }
        let reference = await feature(seedImage)
        guard isCurrent() else { return }
        guard let reference else {
            phase = .seedUnavailable
            return
        }

        for photo in candidates {
            guard isCurrent() else { return }
            let result = await library.image(for: photo, size: 384, fit: true, in: scope)
            guard isCurrent() else { return }
            switch result {
            case let .image(image):
                let comparison = await feature(image)
                guard isCurrent() else { return }
                if let comparison, let similarity = score(reference, comparison) {
                    matches.append(PhotoMatch(photo: photo, score: similarity))
                } else {
                    unavailableCount += 1
                }
            case .unavailable: unavailableCount += 1
            case .cloudUnavailable: cloudCount += 1
            case .invalidated, .cancelled: return
            }
            completedCount += 1
        }
        phase = .finished
    }
}
