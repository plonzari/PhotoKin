import Foundation
import SQLite3

// Only full access permits a durable cache. Display always uses fresh PhotoKit metadata.
actor FeatureInventory {
    private let path: String
    private var db: GroupDatabase?
    private var revision = -1
    private var enabled = false
    private let version: String

    init(path: String = URL.cachesDirectory.appendingPathComponent("PhotoKin.sqlite").path,
         version: String = "384-v2-" + ProcessInfo.processInfo.operatingSystemVersionString) {
        self.path = path
        self.version = version
    }

    private func execute(_ sql: String) throws {
        guard let db, sqlite3_exec(db.handle, sql, nil, nil, nil) == SQLITE_OK else {
            throw GroupFeatureStoreError.database
        }
    }

    private func transaction(_ work: () throws -> Void) throws {
        try execute("BEGIN IMMEDIATE")
        do {
            try work()
            try execute("COMMIT")
        } catch {
            try? execute("ROLLBACK")
            throw error
        }
    }

    private func literal(_ text: String) -> String {
        "'" + text.replacingOccurrences(of: "'", with: "''") + "'"
    }

    func begin(_ generation: Int, authorized: Bool, clear: Bool = false, resetDamaged: Bool = false) throws {
        guard generation > revision else { return }
        revision = generation
        enabled = false
        do {
            try prepare(authorized: authorized, clear: clear)
        } catch {
            let code = db.map { sqlite3_errcode($0.handle) }
            db = nil
            let knownPath = URL.cachesDirectory.appendingPathComponent("PhotoKin.sqlite").path
            guard clear, resetDamaged, path == knownPath, code == SQLITE_CORRUPT || code == SQLITE_NOTADB else { throw error }
            for suffix in ["-wal", "-shm", "-journal", ""] {
                let file = path + suffix
                if FileManager.default.fileExists(atPath: file) {
                    try FileManager.default.removeItem(atPath: file)
                }
            }
            try prepare(authorized: authorized, clear: true)
        }
    }

    private func prepare(authorized: Bool, clear: Bool) throws {
        if db == nil { db = try GroupDatabase(path: path) }
        guard let db else { return }
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db.handle, "PRAGMA user_version", -1, &statement, nil) == SQLITE_OK else {
            throw GroupFeatureStoreError.database
        }
        let schema = sqlite3_step(statement) == SQLITE_ROW ? sqlite3_column_int(statement, 0) : -1
        sqlite3_finalize(statement)
        guard (0...2).contains(schema) else { throw GroupFeatureStoreError.database }
        try execute("PRAGMA secure_delete=ON")
        try transaction {
            if schema == 0 {
                try execute("CREATE TABLE inventory(id TEXT PRIMARY KEY, stamp REAL NOT NULL); PRAGMA user_version=1")
            }
            if schema < 2 {
                try execute("""
                    CREATE TABLE cache(id TEXT, mode TEXT, version TEXT, payload BLOB NOT NULL,
                                       PRIMARY KEY(id,mode));
                    PRAGMA user_version=2
                    """)
            }
            try execute("DROP TABLE IF EXISTS temp.incoming")
            if !authorized || clear {
                try execute("DELETE FROM cache; DELETE FROM inventory")
            }
            try execute("DELETE FROM cache WHERE version != \(literal(version))")
            try execute("CREATE TEMP TABLE incoming(id TEXT PRIMARY KEY, stamp REAL NOT NULL)")
        }
    }

    func stage(_ photos: [LibraryPhoto], generation: Int) throws {
        guard generation == revision else { return }
        let rows = photos.compactMap { photo -> String? in
            guard let stamp = photo.modificationDate?.timeIntervalSinceReferenceDate, stamp.isFinite else { return nil }
            return "(\(literal(photo.id)),\(stamp))"
        }
        if !rows.isEmpty {
            try execute("INSERT OR REPLACE INTO incoming VALUES " + rows.joined(separator: ","))
        }
    }

    func finish(_ generation: Int, completeLibrary: Bool) throws {
        guard generation == revision else { return }
        try transaction {
            if completeLibrary {
                try execute("DELETE FROM inventory WHERE id NOT IN (SELECT id FROM incoming)")
            }
            try execute("""
                DELETE FROM cache WHERE id NOT IN (SELECT id FROM inventory)
                  OR id IN (SELECT i.id FROM inventory i JOIN incoming n ON n.id=i.id WHERE n.stamp != i.stamp);
                INSERT OR REPLACE INTO inventory SELECT * FROM incoming;
                """)
        }
        enabled = true
    }

    private func eligible(_ photo: LibraryPhoto, _ generation: Int) -> String? {
        guard enabled, generation == revision, let stamp = photo.modificationDate?.timeIntervalSinceReferenceDate,
              stamp.isFinite else { return nil }
        return "SELECT id FROM incoming WHERE id=\(literal(photo.id)) AND stamp=\(stamp)"
    }

    func read(_ photo: LibraryPhoto, mode: SearchMode, generation: Int) -> SearchFeature? {
        guard let db, let ids = eligible(photo, generation) else { return nil }
        let sql = "SELECT payload FROM cache WHERE length(payload) BETWEEN 1 AND 1048576 AND id IN (\(ids)) AND mode=\(literal(mode.rawValue))"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db.handle, sql, -1, &stmt, nil) == SQLITE_OK else { return nil }
        defer { sqlite3_finalize(stmt) }
        guard sqlite3_step(stmt) == SQLITE_ROW, let bytes = sqlite3_column_blob(stmt, 0) else { return nil }
        let data = Data(bytes: bytes, count: Int(sqlite3_column_bytes(stmt, 0)))
        guard let value = try? JSONDecoder().decode(SearchFeature.self, from: data),
              SearchModes.valid(value, for: mode) else { return nil }
        return value
    }

    func save(_ feature: SearchFeature, photo: LibraryPhoto, mode: SearchMode, generation: Int) throws {
        guard let db, let ids = eligible(photo, generation) else { return }
        guard SearchModes.valid(feature, for: mode) else { return }
        let sql = "INSERT OR REPLACE INTO cache SELECT id,\(literal(mode.rawValue)),\(literal(version)),?2 FROM (\(ids))"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db.handle, sql, -1, &stmt, nil) == SQLITE_OK else { throw GroupFeatureStoreError.database }
        defer { sqlite3_finalize(stmt) }
        guard bindPayload(try JSONEncoder().encode(feature), to: stmt) == SQLITE_OK,
              sqlite3_step(stmt) == SQLITE_DONE else { throw GroupFeatureStoreError.database }
    }
}
