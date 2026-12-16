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
    case visual(FeaturePrintObservation, CopySignature)
    case moment(FeaturePrintObservation, [String: Double], [Double]?)
    case subject([String: Double])
    case appearance([Double])
}

enum SearchModes {
    static func valid(_ feature: SearchFeature, for mode: SearchMode) -> Bool {
        func validLabels(_ labels: [String: Double]) -> Bool {
            !labels.isEmpty && labels.count <= 4096 &&
                labels.allSatisfy { !$0.key.isEmpty && (0.05...1).contains($0.value) }
        }
        switch (mode, feature) {
        case let (.visual, .visual(print, signature)):
            return signature.tiles.count == 19 && signature.tiles.allSatisfy { $0.count == 64 } &&
                signature.color.count == 3 && signature.color.allSatisfy { (0...255).contains($0) } &&
                !projectionKeys(for: print, prefix: "visual").isEmpty
        case let (.subject, .subject(labels)):
            return validLabels(labels)
        case let (.moment, .moment(print, labels, pose)):
            if let pose, pose.count != 12 || !pose.allSatisfy({ abs($0) <= 64 }) { return false }
            return validLabels(labels) && !projectionKeys(for: print, prefix: "moment").isEmpty
        case let (.appearance, .appearance(values)):
            return values.count == 40 && values.allSatisfy { (0...1.000001).contains($0) }
        default:
            return false
        }
    }

    static func proposalKeys(for feature: SearchFeature) -> [String] {
        switch feature {
        case let .visual(print, signature):
            return projectionKeys(for: print, prefix: "visual") + signature.keys
        case let .moment(print, labels, _):
            return projectionKeys(for: print, prefix: "moment") + labelKeys(labels, prefix: "moment")
        case let .subject(labels):
            return labelKeys(labels, prefix: "subject")
        case let .appearance(values):
            guard values.count >= 12, values.allSatisfy(\.isFinite) else { return [] }
            let color = (0..<3).map { channel in
                let mean = stride(from: channel, to: 12, by: 3).reduce(0.0) { $0 + values[$1] } / 4
                return min(7, max(0, Int(min(1, max(0, mean)) * 8)))
            }
            return projectionKeys(values, prefix: "appearance") +
                ["color:\(color[0]):\(color[1]):\(color[2])"]
        }
    }

    private static func labelKeys(_ labels: [String: Double], prefix: String) -> [String] {
        labels.filter { $0.value.isFinite && $0.value >= 0.05 }
            .sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
            .prefix(8)
            .map { "\(prefix):label:\($0.key)" }
    }

    private static func projectionKeys(for print: FeaturePrintObservation, prefix: String) -> [String] {
        let count = print.elementCount
        guard (12...65536).contains(count) else { return [] }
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
        guard values.allSatisfy({ abs($0) < 1e10 }) else { return [] }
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
            guard let pixels = raster(image) else { return nil }
            return .visual(feature, CopySignature(rgba: pixels))
        case .moment:
            guard let feature = try await VisualSimilarity.feature(for: image),
                  let labels = try await classifications(for: image) else { return nil }
            return .moment(feature, labels, await pose(image))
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
        case let (.visual(a, _), .visual(b, _)):
            guard let distance = try? a.distance(to: b) else { return nil }
            return VisualSimilarity.score(forDistance: distance)
        case let (.moment(a, labelsA, poseA), .moment(b, labelsB, poseB)):
            guard let distance = try? a.distance(to: b),
                  let visual = VisualSimilarity.score(forDistance: distance),
                  let subject = similarity(.subject(labelsA), .subject(labelsB)),
                  subject > 0 else { return nil }
            let combined = 0.7 * visual + 0.3 * subject
            guard let poseA, let poseB, poseA.count == poseB.count, !poseA.isEmpty else { return combined }
            let delta = zip(poseA, poseB).reduce(0.0) { $0 + abs($1.0 - $1.1) }
            return 0.85 * combined + 0.15 * exp(-delta / Double(poseA.count))
        case let (.subject(a), .subject(b)):
            let dot = a.reduce(0.0) { $0 + $1.value * (b[$1.key] ?? 0) }
            let firstNorm = sqrt(a.values.reduce(0.0) { $0 + $1 * $1 })
            let secondNorm = sqrt(b.values.reduce(0.0) { $0 + $1 * $1 })
            guard firstNorm.isFinite, secondNorm.isFinite, dot.isFinite, firstNorm > 0, secondNorm > 0 else { return nil }
            if a == b { return 1 }
            return min(1, max(0, dot / (firstNorm * secondNorm)))
        case let (.appearance(a), .appearance(b)):
            guard !a.isEmpty, a.count == b.count else { return nil }
            let difference = zip(a, b).reduce(0.0) { $0 + abs($1.0 - $1.1) }
            guard difference.isFinite else { return nil }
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
    private static func pose(_ image: UIImage) async -> [Double]? {
        guard let pixels = image.cgImage,
              let people = try? await DetectHumanBodyPoseRequest().perform(
                  on: pixels, orientation: VisualSimilarity.orientation(of: image)
              ), people.count == 1, let person = people.first else { return nil }
        let names: [HumanBodyPoseObservation.JointName] = [
            .leftShoulder, .rightShoulder, .leftElbow, .rightElbow, .leftWrist, .rightWrist
        ]
        let joints = names.compactMap { person.joint(for: $0) }.filter { $0.confidence > 0.5 }
        guard joints.count == names.count else { return nil }
        let scale = joints[0].distance(to: joints[1])
        guard scale > 0.03 else { return nil }
        let origin = joints[0].location
        return joints.flatMap { joint in
            [Double((joint.location.x - origin.x) / scale), Double((joint.location.y - origin.y) / scale)]
        }
    }

    @MainActor
    static func raster(_ image: UIImage) -> [UInt8]? {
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
        return rendered ? pixels : nil
    }

    @MainActor
    private static func appearance(for image: UIImage) -> [Double]? {
        guard let pixels = raster(image) else { return nil }
        let size = 24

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
