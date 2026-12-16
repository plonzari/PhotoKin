import Foundation
import SQLite3

struct StoredGroupFeature: Codable, Sendable {
    let photo: LibraryPhoto
    let feature: SearchFeature
}

enum GroupFeatureStoreError: Error {
    case database
    case invalidRecord
}

final class GroupDatabase: @unchecked Sendable {
    let handle: OpaquePointer

    init(path: String = "") throws {
        var db: OpaquePointer?
        guard sqlite3_open(path, &db) == SQLITE_OK, let db else {
            if let db { sqlite3_close(db) }
            throw GroupFeatureStoreError.database
        }
        if !path.isEmpty {
            handle = db
            return
        }
        guard sqlite3_exec(db, """
            PRAGMA journal_mode=MEMORY;
            CREATE TABLE features (id INTEGER PRIMARY KEY, payload BLOB NOT NULL);
            CREATE TABLE buckets (key TEXT NOT NULL, item INTEGER NOT NULL);
            CREATE INDEX bucket_lookup ON buckets(key, item);
            """, nil, nil, nil) == SQLITE_OK else {
            sqlite3_close(db)
            throw GroupFeatureStoreError.database
        }
        handle = db
    }

    deinit { sqlite3_close(handle) }
}

actor GroupFeatureStore {
    private let database: GroupDatabase
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()


    init() throws {
        database = try GroupDatabase()
    }

    func insert(_ record: StoredGroupFeature, index: Int, keys: [String]) throws {
        let payload = try encoder.encode(record)
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(database.handle, "INSERT INTO features(id, payload) VALUES(?, ?)", -1, &statement, nil) == SQLITE_OK else {
            throw GroupFeatureStoreError.database
        }
        defer { sqlite3_finalize(statement) }
        sqlite3_bind_int64(statement, 1, sqlite3_int64(index))
        let bound = bindPayload(payload, to: statement)
        guard bound == SQLITE_OK, sqlite3_step(statement) == SQLITE_DONE else {
            throw GroupFeatureStoreError.database
        }

        var bucket: OpaquePointer?
        guard sqlite3_prepare_v2(database.handle, "INSERT INTO buckets(key, item) VALUES(?, ?)", -1, &bucket, nil) == SQLITE_OK else {
            throw GroupFeatureStoreError.database
        }
        defer { sqlite3_finalize(bucket) }
        for key in Set(keys) {
            try Task.checkCancellation()
            sqlite3_reset(bucket)
            sqlite3_clear_bindings(bucket)
            let result = bindKey(key, to: bucket)
            sqlite3_bind_int64(bucket, 2, sqlite3_int64(index))
            guard result == SQLITE_OK, sqlite3_step(bucket) == SQLITE_DONE else {
                throw GroupFeatureStoreError.database
            }
        }
    }

    func record(at index: Int) throws -> StoredGroupFeature {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(database.handle, "SELECT payload FROM features WHERE id = ?", -1, &statement, nil) == SQLITE_OK else {
            throw GroupFeatureStoreError.database
        }
        defer { sqlite3_finalize(statement) }
        sqlite3_bind_int64(statement, 1, sqlite3_int64(index))
        guard sqlite3_step(statement) == SQLITE_ROW,
              let bytes = sqlite3_column_blob(statement, 0) else { throw GroupFeatureStoreError.invalidRecord }
        let length = Int(sqlite3_column_bytes(statement, 0))
        guard length > 0, length <= 1_048_576 else { throw GroupFeatureStoreError.invalidRecord }
        return try decoder.decode(StoredGroupFeature.self, from: Data(bytes: bytes, count: length))
    }

    func candidates(keys: [String], before index: Int) throws -> [Int] {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(database.handle,
            "SELECT item FROM buckets WHERE key = ? AND item < ? ORDER BY item DESC LIMIT 64",
            -1, &statement, nil) == SQLITE_OK else { throw GroupFeatureStoreError.database }
        defer { sqlite3_finalize(statement) }
        var candidates = Set<Int>()
        for key in Set(keys) {
            try Task.checkCancellation()
            sqlite3_reset(statement)
            sqlite3_clear_bindings(statement)
            let result = bindKey(key, to: statement)
            sqlite3_bind_int64(statement, 2, sqlite3_int64(index))
            guard result == SQLITE_OK else { throw GroupFeatureStoreError.database }
            var status = sqlite3_step(statement)
            while status == SQLITE_ROW {
                candidates.insert(Int(sqlite3_column_int64(statement, 0)))
                status = sqlite3_step(statement)
            }
            guard status == SQLITE_DONE else { throw GroupFeatureStoreError.database }
        }
        return candidates.sorted()
    }
}

// SQLite copies the buffer before each synchronous binding returns.
func bindPayload(_ data: Data, to statement: OpaquePointer?) -> Int32 {
    data.withUnsafeBytes { bytes in
        sqlite3_bind_blob(statement, 2, bytes.baseAddress, Int32(bytes.count),
                          unsafeBitCast(-1, to: sqlite3_destructor_type.self))
    }
}

private func bindKey(_ key: String, to statement: OpaquePointer?) -> Int32 {
    key.withCString {
        sqlite3_bind_text(statement, 1, $0, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
    }
}
