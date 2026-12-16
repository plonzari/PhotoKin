import Foundation

// A fixed 24x24 rendition supplies overlapping luminance tiles. Compare the full
// frame to translated crops in both directions. Never accept a hash hit alone.
struct CopySignature: Codable, Sendable {
    let tiles: [[UInt8]]
    let color: [Double]

    init(rgba: [UInt8]) {
        precondition(rgba.count == 24 * 24 * 4)
        var gray: [Int] = []
        var sums = [0, 0, 0]
        for i in stride(from: 0, to: rgba.count, by: 4) {
            for c in 0..<3 { sums[c] += Int(rgba[i + c]) }
            gray.append((Int(rgba[i]) * 3 + Int(rgba[i + 1]) * 6 + Int(rgba[i + 2])) / 10)
        }
        color = sums.map { Double($0) / 576 }
        var result: [[UInt8]] = []
        for width in [24, 20, 16] {
            let origins = width == 24 ? [0] : [0, (24 - width) / 2, 24 - width]
            for y in origins {
                for x in origins {
                    var tile: [UInt8] = []
                    for row in 0..<8 {
                        for col in 0..<8 {
                            var sum = 0
                            var count = 0
                            for j in (row * width / 8)..<((row + 1) * width / 8) {
                                for i in (col * width / 8)..<((col + 1) * width / 8) {
                                    sum += gray[(j + y) * 24 + i + x]
                                    count += 1
                                }
                            }
                            tile.append(UInt8(sum / count))
                        }
                    }
                    result.append(tile)
                }
            }
        }
        tiles = result
    }

    var keys: [String] {
        tiles.map { tile in
            let mean = tile.reduce(0) { $0 + Int($1) } / 64
            let hash = tile.reduce(UInt64(0)) { ($0 << 1) | (Int($1) > mean ? 1 : 0) }
            return "tile:\(hash)"
        }
    }

    func agrees(with other: Self) -> Bool {
        guard let a = tiles.first, let b = other.tiles.first,
              zip(color, other.color).allSatisfy({ abs($0 - $1) <= 45 }) else { return false }
        if a == b && color == other.color { return true }
        func aligned(_ lhs: [UInt8], _ rhs: [UInt8]) -> Bool {
            guard lhs.count == 64, rhs.count == 64,
                  Int(lhs.max() ?? 0) - Int(lhs.min() ?? 0) >= 24 else { return false }
            var sum = 0
            var large = 0
            for (p, q) in zip(lhs, rhs) {
                let difference = abs(Int(p) - Int(q))
                sum += difference
                if difference > 30 { large += 1 }
                if sum > 64 * 12 || large > 3 { return false }
            }
            return true
        }
        return other.tiles.contains { aligned(a, $0) } || tiles.contains { aligned(b, $0) }
    }
}
