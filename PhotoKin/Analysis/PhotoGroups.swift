import Foundation
import Observation
import UIKit

struct PhotoGroup: Identifiable {
    let photos: [LibraryPhoto]
    var id: String { photos.map(\.id).joined(separator: "|") }
}

@MainActor
@Observable
final class PhotoGroups {
    private(set) var scope: PhotoReadScope?
    private(set) var progress = 0
    private(set) var total = 0
    private(set) var unavailable = 0
    private(set) var isRunning = false
    private(set) var completed = false
    private(set) var isGrouping = false
    private(set) var groupingProgress = 0
    private(set) var groups: [PhotoGroup] = []
    private(set) var failed = false
    private(set) var groupedThreshold: Double?
    private(set) var cloudCount = 0
    private(set) var reused = 0
    private var scanID: UUID?
    private var groupingID: UUID?
    @ObservationIgnored private var store: GroupFeatureStore?
    private var indexedCount = 0

    func invalidate() {
        groupedThreshold = nil
        cloudCount = 0
        reused = 0
        scanID = nil
        groupingID = nil
        scope = nil
        store = nil
        groups = []
        progress = 0
        total = 0
        unavailable = 0
        indexedCount = 0
        isRunning = false
        isGrouping = false
        completed = false
        failed = false
    }

    func scan(library: PhotoLibrary, mode: SearchMode, scope: PhotoReadScope,
              extract: @MainActor (UIImage, SearchMode) async throws -> SearchFeature? = {
                  try await SearchModes.feature(for: $0, mode: $1)
              }) async {
        guard library.isCurrent(scope), !Task.isCancelled else { return }
        invalidate()
        let id = UUID()
        scanID = id
        self.scope = scope
        total = library.count
        isRunning = true
        defer { if scanID == id { isRunning = false } }

        do {
            let session = try GroupFeatureStore()
            var storedCount = 0
            for start in stride(from: 0, to: total, by: PhotoLibrary.pageSize) {
                guard !Task.isCancelled, scanID == id, library.isCurrent(scope) else { return }
                for photo in library.photoPage(start: start) {
                    guard !Task.isCancelled, scanID == id, library.isCurrent(scope) else { return }
                    var feature = await library.cached(photo, mode: mode, scope: scope)
                    guard !Task.isCancelled, scanID == id, library.isCurrent(scope) else { return }
                    if feature != nil { reused += 1 }
                    if feature == nil {
                        let result = await library.image(for: photo, size: 384, fit: true, in: scope)
                        guard !Task.isCancelled, scanID == id, library.isCurrent(scope) else { return }
                        if case .cloudUnavailable = result { cloudCount += 1 }
                        if case let .image(image) = result {
                            feature = try? await extract(image, mode)
                            if let feature { await library.cache(feature, photo: photo, mode: mode, scope: scope) }
                        }
                    }
                    guard !Task.isCancelled, scanID == id, library.isCurrent(scope) else { return }
                    if let feature, !SearchModes.proposalKeys(for: feature).isEmpty {
                        try await session.insert(StoredGroupFeature(photo: photo, feature: feature),
                                                 index: storedCount, keys: SearchModes.proposalKeys(for: feature))
                        guard !Task.isCancelled, scanID == id, library.isCurrent(scope) else { return }
                        storedCount += 1
                    } else {
                        unavailable += 1
                    }
                    progress += 1
                }
            }
            guard !Task.isCancelled, scanID == id, library.isCurrent(scope) else { return }
            store = session
            indexedCount = storedCount
            completed = true
        } catch {
            if !Task.isCancelled, scanID == id { failed = true }
        }
    }

    func regroup(library: PhotoLibrary, mode: SearchMode, scope: PhotoReadScope, threshold: Double) async {
        guard completed, self.scope == scope, let store, library.isCurrent(scope), !Task.isCancelled else { return }
        let id = UUID()
        guard groupedThreshold != threshold else { return }
        groupedThreshold = nil
        failed = false
        groupingID = id
        groups = []
        groupingProgress = 0
        isGrouping = true
        defer { if groupingID == id { isGrouping = false } }

        do {
            var assignments: [Int] = []
            var groupedIndices: [[Int]] = []
            for index in 0..<indexedCount {
                guard !Task.isCancelled, groupingID == id, library.isCurrent(scope) else { return }
                let item = try await store.record(at: index)
                guard !Task.isCancelled, groupingID == id, library.isCurrent(scope) else { return }
                let keys = SearchModes.proposalKeys(for: item.feature)
                let candidates = keys.isEmpty
                    ? [Int]()
                    : try await store.candidates(keys: keys, before: index)
                guard !Task.isCancelled, groupingID == id, library.isCurrent(scope) else { return }
                guard candidates.allSatisfy({ assignments.indices.contains($0) }) else { throw GroupFeatureStoreError.invalidRecord }
                let choices = Set(candidates.map { assignments[$0] }).sorted()
                var matchingGroup: Int?
                for group in choices where groupedIndices[group].count < 24 {
                    var memberScores: [Double?] = []
                    for member in groupedIndices[group] {
                        let other = try await store.record(at: member)
                        guard !Task.isCancelled, groupingID == id, library.isCurrent(scope) else { return }
                        if case let .visual(_, first) = item.feature,
                           case let .visual(_, second) = other.feature,
                           !first.agrees(with: second) { break }
                        let value = SearchModes.similarity(item.feature, other.feature).map {
                            SearchModes.adjusted($0, mode: mode, first: item.photo, second: other.photo)
                        }
                        memberScores.append(value)
                        if value == nil || value! < threshold { break }
                    }
                    if Self.accepts(scores: memberScores, expectedCount: groupedIndices[group].count, threshold: threshold) {
                        matchingGroup = group
                        break
                    }
                }
                let group = matchingGroup ?? groupedIndices.count
                if matchingGroup == nil { groupedIndices.append([]) }
                groupedIndices[group].append(index)
                assignments.append(group)
                groupingProgress = index + 1
            }

            var result: [PhotoGroup] = []
            for group in groupedIndices where group.count > 1 {
                var photos: [LibraryPhoto] = []
                for index in group {
                    let item = try await store.record(at: index)
                    guard !Task.isCancelled, groupingID == id, library.isCurrent(scope) else { return }
                    photos.append(item.photo)
                }
                result.append(PhotoGroup(photos: photos))
            }
            guard !Task.isCancelled, groupingID == id, library.isCurrent(scope) else { return }
            groupedThreshold = threshold
            groups = result
        } catch {
            if !Task.isCancelled, groupingID == id { failed = true }
        }
    }

    static func accepts(scores: [Double?], expectedCount: Int, threshold: Double) -> Bool {
        scores.count == expectedCount && scores.allSatisfy { ($0 ?? -1) >= threshold }
    }
}
