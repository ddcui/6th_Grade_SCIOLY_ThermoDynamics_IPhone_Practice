import Foundation
import SQLite3

public enum StorageError: Error {
    case missingSchema, incompatibleVersion(Int32), invalidStore, sqlite(String)
}

public actor Database {
    private let handle: OpaquePointer

    public static func open() throws -> Database {
        let base = try FileManager.default.url(for: .applicationSupportDirectory,
            in: .userDomainMask, appropriateFor: nil, create: true)
        let folder = base.appendingPathComponent("HeatLab", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        #if os(iOS)
        try FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete],
                                              ofItemAtPath: folder.path)
        #endif
        return try Database(path: folder.appendingPathComponent("study.sqlite").path)
    }

    #if SWIFT_PACKAGE
    package static func testing(_ path: String) throws -> Database { try Database(path: path) }
    package func execute(_ sql: String) throws { try Self.execute(handle, sql) }
    #endif
    init(path: String) throws {
        var db: OpaquePointer?
        guard sqlite3_open(path, &db) == SQLITE_OK, let db else {
            let reason = db.map { String(cString: sqlite3_errmsg($0)) } ?? "Cannot open database"
            sqlite3_close(db)
            throw StorageError.sqlite(reason)
        }
        do {
            sqlite3_busy_timeout(db, 3000)
            try Self.execute(db, "PRAGMA foreign_keys = ON")
            guard try Self.integer(db, "PRAGMA foreign_keys") == 1 else {
                throw StorageError.invalidStore
            }
            switch try Self.integer(db, "PRAGMA user_version") {
            case 0:
                #if SWIFT_PACKAGE
                let bundle = Bundle.module
                #else
                let bundle = Bundle.main
                #endif
                guard let file = bundle.url(forResource: "schema", withExtension: "sql")
                else { throw StorageError.missingSchema }
                try Self.execute(db, String(contentsOf: file, encoding: .utf8))
            case 1: break
            case let version: throw StorageError.incompatibleVersion(version)
            }
            _ = try Self.integer(db, "SELECT COUNT(*) FROM notebook")
            handle = db
        } catch {
            sqlite3_close(db)
            throw error
        }
    }

    deinit { sqlite3_close(handle) }

    public func conceptCount() throws -> Int {
        Int(try Self.integer(handle, "SELECT COUNT(*) FROM concept WHERE active=1"))
    }


    private static func execute(_ db: OpaquePointer, _ sql: String) throws {
        guard sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else {
            throw StorageError.sqlite(String(cString: sqlite3_errmsg(db)))
        }
    }

    private static func integer(_ db: OpaquePointer, _ sql: String) throws -> Int32 {
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK,
              sqlite3_step(statement) == SQLITE_ROW else {
            throw StorageError.sqlite(String(cString: sqlite3_errmsg(db)))
        }
        return sqlite3_column_int(statement, 0)
    }
}
