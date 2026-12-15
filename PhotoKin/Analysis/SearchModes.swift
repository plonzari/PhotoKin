import Foundation
import CoreLocation
import UIKit
import Vision

enum SearchMode: String, CaseIterable, Identifiable {
    case visual = "Visual"
    case moment = "Moment"
    case subject = "Subject"
    case appearance = "Appearance"

    var id: String { rawValue }
}

enum SearchFeature: Codable, Sendable {
    case visual(FeaturePrintObservation)
    case moment(FeaturePrintObservation, [String: Double])
    case subject([String: Double])
    case appearance([Double])
}

enum SearchModes {
    static func proposalKeys(for feature: SearchFeature) -> [String] {
        switch feature {
        case let .visual(print):
            return projectionKeys(for: print, prefix: "visual")
        case let .moment(print, labels):
            return projectionKeys(for: print, prefix: "moment") + labelKeys(labels, prefix: "moment")
        case let .subject(labels):
            return labelKeys(labels, prefix: "subject")
        case let .appearance(values):
            guard values.count >= 12, values.allSatisfy(\.isFinite) else { return [] }
            let color = (0..<3).map { channel in
                let mean = stride(from: channel, to: 12, by: 3).reduce(0.0) { $0 + values[$1] } / 4
                return min(7, max(0, Int(mean * 8)))
            }
            return projectionKeys(values, prefix: "appearance") +
                ["color:\(color[0]):\(color[1]):\(color[2])"]
        }
    }

    private static func labelKeys(_ labels: [String: Double], prefix: String) -> [String] {
        labels.filter { $0.value.isFinite && $0.value >= 0.1 }
            .sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
            .prefix(8)
            .map { "\(prefix):label:\($0.key)" }
    }

    private static func projectionKeys(for print: FeaturePrintObservation, prefix: String) -> [String] {
        let count = print.elementCount
        let bytes = print.data
        let values: [Double]
        switch print.elementType {
        case .float:
            guard count > 0, bytes.count == count * MemoryLayout<Float>.size else { return [] }
            values = bytes.withUnsafeBytes { buffer in
                (0..<count).map { Double(buffer.loadUnaligned(fromByteOffset: $0 * 4, as: Float.self)) }
            }
        case .double:
            guard count > 0, bytes.count == count * MemoryLayout<Double>.size else { return [] }
            values = bytes.withUnsafeBytes { buffer in
                (0..<count).map { buffer.loadUnaligned(fromByteOffset: $0 * 8, as: Double.self) }
            }
        @unknown default:
            return []
        }
        return projectionKeys(values, prefix: prefix)
    }

    private static func projectionKeys(_ values: [Double], prefix: String) -> [String] {
        guard values.count >= 12, values.allSatisfy(\.isFinite) else { return [] }
        let mean = values.reduce(0, +) / Double(values.count)
        return (0..<16).map { band in
            var bits = 0
            for bit in 0..<12 {
                let index = (band * 37 + bit * 17) % values.count
                if values[index] >= mean { bits |= 1 << bit }
            }
            return "\(prefix):\(band):\(bits)"
        }
    }

    @MainActor
    static func feature(for image: UIImage, mode: SearchMode) async throws -> SearchFeature? {
        switch mode {
        case .visual:
            guard let feature = try await VisualSimilarity.feature(for: image) else { return nil }
            return .visual(feature)
        case .moment:
            guard let feature = try await VisualSimilarity.feature(for: image),
                  let labels = try await classifications(for: image) else { return nil }
            return .moment(feature, labels)
        case .subject:
            guard let labels = try await classifications(for: image) else { return nil }
            return .subject(labels)
        case .appearance:
            guard let pixels = appearance(for: image) else { return nil }
            return .appearance(pixels)
        }
    }

    static func similarity(_ first: SearchFeature, _ second: SearchFeature) -> Double? {
        switch (first, second) {
        case let (.visual(a), .visual(b)):
            guard let distance = try? a.distance(to: b) else { return nil }
            return VisualSimilarity.score(forDistance: distance)
        case let (.moment(a, labelsA), .moment(b, labelsB)):
            guard let distance = try? a.distance(to: b),
                  let visual = VisualSimilarity.score(forDistance: distance),
                  let subject = similarity(.subject(labelsA), .subject(labelsB)),
                  subject > 0 else { return nil }
            return 0.7 * visual + 0.3 * subject
        case let (.subject(a), .subject(b)):
            let dot = a.reduce(0.0) { $0 + $1.value * (b[$1.key] ?? 0) }
            let firstNorm = sqrt(a.values.reduce(0.0) { $0 + $1 * $1 })
            let secondNorm = sqrt(b.values.reduce(0.0) { $0 + $1 * $1 })
            guard firstNorm > 0, secondNorm > 0 else { return nil }
            return min(1, max(0, dot / (firstNorm * secondNorm)))
        case let (.appearance(a), .appearance(b)):
            guard !a.isEmpty, a.count == b.count else { return nil }
            let difference = zip(a, b).reduce(0.0) { $0 + abs($1.0 - $1.1) }
            return min(1, max(0, 1 - difference / Double(a.count)))
        default:
            return nil
        }
    }

    static func adjusted(_ score: Double, mode: SearchMode, first: LibraryPhoto, second: LibraryPhoto) -> Double {
        guard mode == .moment else { return score }
        var weighted = 0.8 * score
        var weight = 0.8
        if let firstDate = first.date, let secondDate = second.date {
            weighted += 0.15 * exp(-abs(firstDate.timeIntervalSince(secondDate)) / 120)
            weight += 0.15
        }
        if let aLat = first.latitude, let aLon = first.longitude,
           let bLat = second.latitude, let bLon = second.longitude,
           CLLocationCoordinate2DIsValid(CLLocationCoordinate2D(latitude: aLat, longitude: aLon)),
           CLLocationCoordinate2DIsValid(CLLocationCoordinate2D(latitude: bLat, longitude: bLon)) {
            let firstLocation = CLLocation(latitude: aLat, longitude: aLon)
            let secondLocation = CLLocation(latitude: bLat, longitude: bLon)
            weighted += 0.05 * exp(-firstLocation.distance(from: secondLocation) / 100)
            weight += 0.05
        }
        return weighted / weight
    }

    @MainActor
    private static func classifications(for image: UIImage) async throws -> [String: Double]? {
        guard let pixels = image.cgImage else { return nil }
        let observations = try await ClassifyImageRequest().perform(
            on: pixels, orientation: VisualSimilarity.orientation(of: image)
        )
        let labels = observations.filter { $0.confidence >= 0.05 }
        guard !labels.isEmpty else { return nil }
        return Dictionary(labels.map { ($0.identifier, Double($0.confidence)) }, uniquingKeysWith: max)
    }

    @MainActor
    private static func appearance(for image: UIImage) -> [Double]? {
        let size = 24
        var pixels = [UInt8](repeating: 0, count: size * size * 4)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let rendered = pixels.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress, width: size, height: size, bitsPerComponent: 8,
                bytesPerRow: size * 4, space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            UIGraphicsPushContext(context)
            image.draw(in: CGRect(x: 0, y: 0, width: size, height: size))
            UIGraphicsPopContext()
            return true
        }
        guard rendered else { return nil }

        var features = [Double](repeating: 0, count: 4 * 3 + 3 * 8 + 4)
        for y in 0..<size {
            for x in 0..<size {
                let region = (y / 12) * 2 + x / 12
                let offset = (y * size + x) * 4
                for channel in 0..<3 {
                    features[region * 3 + channel] += Double(pixels[offset + channel]) / (255 * 144)
                    let bucket = Int(pixels[offset + channel]) / 32
                    features[12 + channel * 8 + bucket] += 1 / Double(size * size)
                }
                if x > 0 {
                    let previous = offset - 4
                    let luminance = (Double(pixels[offset]) * 0.2126 + Double(pixels[offset + 1]) * 0.7152 +
                                     Double(pixels[offset + 2]) * 0.0722) / 255
                    let previousLuminance = (Double(pixels[previous]) * 0.2126 +
                                             Double(pixels[previous + 1]) * 0.7152 +
                                             Double(pixels[previous + 2]) * 0.0722) / 255
                    features[36 + region] += abs(luminance - previousLuminance) / 144
                }
            }
        }
        return features
    }
}
