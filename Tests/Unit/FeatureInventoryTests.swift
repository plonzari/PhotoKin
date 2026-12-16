import Foundation
import SQLite3
import Testing
@testable import PhotoKin

struct FeatureInventoryTests {
    private let photo = LibraryPhoto(id: "a'b", index: 0, date: nil, isFavorite: false,
                                     modificationDate: Date(timeIntervalSinceReferenceDate: 123.25))

    @Test
    func malformedDescriptorsAreMisses() {
        #expect(!SearchModes.valid(.subject(["x": 1]), for: .appearance))
        #expect(!SearchModes.valid(.appearance([1]), for: .appearance))
        #expect(!SearchModes.valid(.appearance(Array(repeating: .greatestFiniteMagnitude, count: 40)), for: .appearance))
        #expect(!SearchModes.valid(.subject(["x": .nan]), for: .subject))
        let labels = SearchFeature.subject(["a": 0.08, "b": 0.5])
        #expect(SearchModes.similarity(labels, labels) == 1)
    }

    @Test
    func futureSchemaIsNeverReset() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let db = try GroupDatabase(path: url.path)
        let setup = sqlite3_exec(db.handle, "PRAGMA user_version=99", nil, nil, nil)
        #expect(setup == SQLITE_OK)
        let store = FeatureInventory(path: url.path)
        do {
            try await store.begin(1, authorized: true, clear: true, resetDamaged: true)
            Issue.record("Future schema accepted")
        } catch {
            #expect(FileManager.default.fileExists(atPath: url.path))
        }
    }

    @Test
    func migrationResumeAndInvalidation() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        do {
            let db = try GroupDatabase(path: url.path)
            let sql = """
                CREATE TABLE inventory(id TEXT PRIMARY KEY, stamp REAL NOT NULL);
                INSERT INTO inventory VALUES('old',1);
                PRAGMA user_version=1;
                """
            let result = sqlite3_exec(db.handle, sql, nil, nil, nil)
            #expect(result == SQLITE_OK)
        }
        let cache = FeatureInventory(path: url.path, version: "first")
        try await cache.begin(1, authorized: true)
        try await cache.stage([photo], generation: 1)
        try await cache.finish(1, completeLibrary: false)
        try await cache.save(.appearance(Array(repeating: 0.25, count: 40)), photo: photo, mode: .appearance, generation: 1)
        try await cache.begin(2, authorized: true)
        // Simulate interruption before the next snapshot commits.
        let resumed = FeatureInventory(path: url.path, version: "first")
        try await resumed.begin(1, authorized: true)
        try await resumed.stage([photo], generation: 1)
        try await resumed.finish(1, completeLibrary: true)
        let hit = await resumed.read(photo, mode: .appearance, generation: 1)
        guard case .appearance(let values) = hit else { Issue.record("Lost checkpoint"); return }
        #expect(values == Array(repeating: 0.25, count: 40))
        var edited = photo
        edited.modificationDate = Date(timeIntervalSinceReferenceDate: 124)
        try await resumed.begin(2, authorized: true)
        try await resumed.stage([edited], generation: 2)
        try await resumed.finish(2, completeLibrary: true)
        let miss = await resumed.read(edited, mode: .appearance, generation: 2)
        #expect(miss == nil)
        try await resumed.save(.appearance(Array(repeating: 1, count: 40)), photo: edited, mode: .appearance, generation: 2)
        let upgrade = FeatureInventory(path: url.path, version: "second")
        try await upgrade.begin(1, authorized: true)
        try await upgrade.stage([edited], generation: 1)
        try await upgrade.finish(1, completeLibrary: true)
        let stale = await upgrade.read(edited, mode: .appearance, generation: 1)
        #expect(stale == nil)
        try await upgrade.save(.appearance(Array(repeating: 1, count: 40)), photo: edited, mode: .appearance, generation: 1)
        try await upgrade.begin(2, authorized: false)
        try await upgrade.save(.appearance(Array(repeating: 1, count: 40)), photo: edited, mode: .appearance, generation: 1)
        try await upgrade.begin(3, authorized: true)
        try await upgrade.stage([edited], generation: 3)
        try await upgrade.finish(3, completeLibrary: true)
        let revoked = await upgrade.read(edited, mode: .appearance, generation: 3)
        #expect(revoked == nil)
    }
}
