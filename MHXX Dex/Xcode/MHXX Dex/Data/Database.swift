//
//  Database.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/10.
//

import Foundation
import SQLite3

nonisolated enum DatabaseError: Error, Equatable {
    case notFound(String)
    case open(String)
    case prepare(message: String, sql: String)
    case bind(message: String, sql: String)
    case step(message: String, sql: String)
    case missingColumn(String)
    case typeMismatch(column: String, expected: String, actual: SQLValue)
}

/// Read-only access to the bundled game database (`mhxx.sqlite`).
///
/// All SQLite calls run on this actor, so one connection is never used from two threads.
/// Prepared statements are cached by SQL text and reused across queries.
actor Database {
    private let handle: SQLiteHandle

    private var connection: OpaquePointer {
        handle.connection
    }

    /// Opens the database at `url` read-only.
    ///
    /// The file is opened as immutable: SQLite skips locking and change detection, which is
    /// correct for a file inside the app bundle that never changes.
    init(url: URL) throws(DatabaseError) {
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        components?.queryItems = [URLQueryItem(name: "immutable", value: "1")]
        guard let uri = components?.url?.absoluteString else {
            throw .open("Invalid database URL: \(url)")
        }

        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_READONLY | SQLITE_OPEN_URI | SQLITE_OPEN_NOMUTEX
        let status = sqlite3_open_v2(uri, &handle, flags, nil)
        guard status == SQLITE_OK, let handle else {
            let message = handle.map { String(cString: sqlite3_errmsg($0)) } ?? String(cString: sqlite3_errstr(status))
            sqlite3_close_v2(handle)
            throw .open(message)
        }
        self.handle = SQLiteHandle(connection: handle)
    }

    /// Opens `mhxx.sqlite` from `bundle`.
    init(bundle: Bundle = .main) throws(DatabaseError) {
        guard let url = bundle.url(forResource: "mhxx", withExtension: "sqlite") else {
            throw .notFound("mhxx.sqlite in \(bundle.bundlePath)")
        }
        try self.init(url: url)
    }

    /// Runs `sql` with `arguments` bound to its `?` parameters and returns every row.
    func rows(_ sql: String, _ arguments: [SQLValue] = []) throws(DatabaseError) -> [Row] {
        let statement = try prepare(sql)
        defer {
            sqlite3_reset(statement)
            sqlite3_clear_bindings(statement)
        }
        try bind(arguments, to: statement, sql: sql)

        let count = sqlite3_column_count(statement)
        let columns = ColumnIndex(names: (0..<count).map { String(cString: sqlite3_column_name(statement, $0)) })

        var rows: [Row] = []
        while true {
            switch sqlite3_step(statement) {
            case SQLITE_ROW:
                rows.append(Row(columns: columns, values: (0..<count).map { value(at: $0, of: statement) }))
            case SQLITE_DONE:
                return rows
            default:
                throw .step(message: errorMessage, sql: sql)
            }
        }
    }

    /// Runs `sql` and decodes every row as `T`.
    func query<T: RowDecodable>(_ sql: String, _ arguments: [SQLValue] = [], as type: T.Type = T.self) throws(DatabaseError) -> [T] {
        var result: [T] = []
        for row in try rows(sql, arguments) {
            result.append(try T(row: row))
        }
        return result
    }

    /// Runs `sql` and decodes the first row as `T`, or returns `nil` when there are no rows.
    func queryFirst<T: RowDecodable>(_ sql: String, _ arguments: [SQLValue] = [], as type: T.Type = T.self) throws(DatabaseError) -> T? {
        try rows(sql, arguments).first.map { row throws(DatabaseError) in try T(row: row) }
    }

    // MARK: - Private

    private var errorMessage: String {
        String(cString: sqlite3_errmsg(connection))
    }

    private func prepare(_ sql: String) throws(DatabaseError) -> OpaquePointer {
        if let cached = handle.statements[sql] {
            return cached
        }
        var statement: OpaquePointer?
        guard sqlite3_prepare_v3(connection, sql, -1, UInt32(SQLITE_PREPARE_PERSISTENT), &statement, nil) == SQLITE_OK,
              let statement else {
            throw .prepare(message: errorMessage, sql: sql)
        }
        handle.statements[sql] = statement
        return statement
    }

    private func bind(_ arguments: [SQLValue], to statement: OpaquePointer, sql: String) throws(DatabaseError) {
        let expected = Int(sqlite3_bind_parameter_count(statement))
        guard arguments.count == expected else {
            throw .bind(message: "Expected \(expected) arguments, got \(arguments.count)", sql: sql)
        }
        for (offset, argument) in arguments.enumerated() {
            let index = Int32(offset + 1)
            let status: Int32
            switch argument {
            case .null:
                status = sqlite3_bind_null(statement, index)
            case .integer(let n):
                status = sqlite3_bind_int64(statement, index, n)
            case .real(let x):
                status = sqlite3_bind_double(statement, index, x)
            case .text(let s):
                status = sqlite3_bind_text(statement, index, s, -1, sqliteTransient)
            case .blob(let data):
                status = data.withUnsafeBytes { bytes in
                    sqlite3_bind_blob(statement, index, bytes.baseAddress, Int32(bytes.count), sqliteTransient)
                }
            }
            guard status == SQLITE_OK else {
                throw .bind(message: errorMessage, sql: sql)
            }
        }
    }

    private func value(at index: Int32, of statement: OpaquePointer) -> SQLValue {
        switch sqlite3_column_type(statement, index) {
        case SQLITE_INTEGER:
            return .integer(sqlite3_column_int64(statement, index))
        case SQLITE_FLOAT:
            return .real(sqlite3_column_double(statement, index))
        case SQLITE_TEXT:
            return .text(String(cString: sqlite3_column_text(statement, index)))
        case SQLITE_BLOB:
            let count = Int(sqlite3_column_bytes(statement, index))
            guard count > 0, let bytes = sqlite3_column_blob(statement, index) else {
                return .blob(Data())
            }
            return .blob(Data(bytes: bytes, count: count))
        default:
            return .null
        }
    }
}

/// Owns the connection and its cached statements, and releases them when the database goes away.
///
/// `@unchecked Sendable` is sound because only the owning `Database` actor touches it.
private nonisolated final class SQLiteHandle: @unchecked Sendable {
    let connection: OpaquePointer
    var statements: [String: OpaquePointer] = [:]

    init(connection: OpaquePointer) {
        self.connection = connection
    }

    deinit {
        for statement in statements.values {
            sqlite3_finalize(statement)
        }
        sqlite3_close_v2(connection)
    }
}

/// Tells SQLite to copy bound text and blobs before `sqlite3_bind_*` returns.
private nonisolated let sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
