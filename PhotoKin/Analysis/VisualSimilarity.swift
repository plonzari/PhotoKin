import Foundation
import ImageIO
import UIKit
import Vision

struct PhotoMatch: Identifiable {
    let photo: LibraryPhoto
    let score: Double
    var id: String { photo.id }
}

enum VisualSimilarity {
    static func displayedScore(_ score: Double) -> Double {
        (score * 1_000).rounded(.down) / 1_000
    }

    static func score(forDistance distance: Double) -> Double? {
        guard distance.isFinite, distance >= 0 else { return nil }
        // Distances this small round to 100% and can arise from numerical variation.
        if distance <= 0.001 { return 1 }
        return 1 / (1 + distance)
    }

    static func ranked(_ matches: [PhotoMatch], threshold: Double) -> [PhotoMatch] {
        matches.filter { $0.score >= threshold }.sorted {
            $0.score == $1.score ? $0.id < $1.id : $0.score > $1.score
        }
    }

    @MainActor
    static func feature(for image: UIImage) async throws -> FeaturePrintObservation? {
        guard let pixels = image.cgImage else { return nil }
        return try await GenerateImageFeaturePrintRequest().perform(on: pixels, orientation: orientation(of: image))
    }

    static func orientation(of image: UIImage) -> CGImagePropertyOrientation {
        switch image.imageOrientation {
        case .up: .up
        case .down: .down
        case .left: .left
        case .right: .right
        case .upMirrored: .upMirrored
        case .downMirrored: .downMirrored
        case .leftMirrored: .leftMirrored
        case .rightMirrored: .rightMirrored
        @unknown default: .up
        }
    }
}
