//
//  Database.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/10/16.
//

import Foundation
import SQLite3

public enum DatabaseError: Error, Equatable {
    case notFound(String)
    case open(String)
    case prepare(message: String, sql: String)
    case bind(message: String, sql: String)
    case step(message: String, sql: String)
    case missingColumn(String)
    case typeMismatch(column: String, expected: String, actual: SQLValue)
}

extension DatabaseError: LocalizedError {
    public var errorDescription: String? {
        String(localized: "The game data couldn’t be read.", bundle: .module)
    }

    public var failureReason: String? {
        switch self {
        case .notFound(let path):
            "Not found: \(path)"
        case .open(let message):
            "Open failed: \(message)"
        case .prepare(let message, let sql), .bind(let message, let sql), .step(let message, let sql):
            "\(message) (\(sql))"
        case .missingColumn(let column):
            "Missing column \(column)"
        case .typeMismatch(let column, let expected, let actual):
            "Column \(column) holds \(actual), expected \(expected)"
        }
    }
}

/// Read-only access to an SQLite game database.
///
/// Every SQLite call runs on this actor, so queries stay off the main thread and a connection
/// is never used by two threads at once. Prepared statements are cached by their SQL text.
public actor Database {
    private let connection: Connection

    /// Opens the database at `url` read-only.
    ///
    /// The file is opened as immutable, so SQLite skips locking and change detection. That's
    /// right for a file inside the app bundle, which never changes.
    public init(url: URL) throws(DatabaseError) {
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        components?.queryItems = [URLQueryItem(name: "immutable", value: "1")]
        guard let uri = components?.url?.absoluteString else {
            throw .open("Invalid database URL: \(url)")
        }

        var handle: OpaquePointer?
        let status = sqlite3_open_v2(uri, &handle, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI | SQLITE_OPEN_NOMUTEX, nil)
        guard status == SQLITE_OK, let handle else {
            let message = handle.map { String(cString: sqlite3_errmsg($0)) } ?? String(cString: sqlite3_errstr(status))
            sqlite3_close_v2(handle)
            throw .open(message)
        }
        connection = Connection(handle: handle)
    }

    /// Runs `sql` with `arguments` bound to its `?` parameters and returns every row.
    public func rows(_ sql: String, _ arguments: [SQLValue] = []) throws(DatabaseError) -> [Row] {
        let statement = try statement(for: sql)
        defer {
            sqlite3_reset(statement)
            sqlite3_clear_bindings(statement)
        }
        try bind(arguments, to: statement, sql: sql)

        let count = sqlite3_column_count(statement)
        let columns = Row.Columns(names: (0..<count).map { String(cString: sqlite3_column_name(statement, $0)) })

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
    public func fetch<T: RowDecodable>(_ type: T.Type, _ sql: String, _ arguments: [SQLValue] = []) throws(DatabaseError) -> [T] {
        var result: [T] = []
        for row in try rows(sql, arguments) {
            result.append(try T(row: row))
        }
        return result
    }

    /// Runs `sql` and returns its first row, or `nil` when there are no rows.
    public func firstRow(_ sql: String, _ arguments: [SQLValue] = []) throws(DatabaseError) -> Row? {
        try rows(sql, arguments).first
    }

    /// Runs `sql` and returns the first column of its first row as `Int`, or `nil` when empty or `NULL`.
    public func scalarInt(_ sql: String, _ arguments: [SQLValue] = []) throws(DatabaseError) -> Int? {
        guard let row = try firstRow(sql, arguments), let column = row.columns.names.first else {
            return nil
        }
        return try row.optionalInt(column)
    }

    /// Runs `sql` and returns the first column of its first row as `String`, or `nil` when empty or `NULL`.
    public func scalarString(_ sql: String, _ arguments: [SQLValue] = []) throws(DatabaseError) -> String? {
        guard let row = try firstRow(sql, arguments), let column = row.columns.names.first else {
            return nil
        }
        return try row.optionalString(column)
    }

    /// Runs `sql` and decodes its first row as `T`, or returns `nil` when there are no rows.
    public func fetchFirst<T: RowDecodable>(_ type: T.Type, _ sql: String, _ arguments: [SQLValue] = []) throws(DatabaseError) -> T? {
        guard let row = try firstRow(sql, arguments) else {
            return nil
        }
        return try T(row: row)
    }

    // MARK: Private

    private var errorMessage: String {
        String(cString: sqlite3_errmsg(connection.handle))
    }

    private func statement(for sql: String) throws(DatabaseError) -> OpaquePointer {
        if let cached = connection.statements[sql] {
            return cached
        }
        var statement: OpaquePointer?
        guard sqlite3_prepare_v3(connection.handle, sql, -1, UInt32(SQLITE_PREPARE_PERSISTENT), &statement, nil) == SQLITE_OK,
              let statement else {
            throw .prepare(message: errorMessage, sql: sql)
        }
        connection.statements[sql] = statement
        return statement
    }

    private func bind(_ arguments: [SQLValue], to statement: OpaquePointer, sql: String) throws(DatabaseError) {
        let expected = Int(sqlite3_bind_parameter_count(statement))
        guard arguments.count == expected else {
            throw .bind(message: "Expected \(expected) arguments, got \(arguments.count)", sql: sql)
        }
        for (offset, argument) in arguments.enumerated() {
            let index = Int32(offset + 1)
            let status = switch argument {
            case .null:
                sqlite3_bind_null(statement, index)
            case .integer(let n):
                sqlite3_bind_int64(statement, index, n)
            case .real(let x):
                sqlite3_bind_double(statement, index, x)
            case .text(let s):
                sqlite3_bind_text(statement, index, s, -1, sqliteTransient)
            case .blob(let data):
                data.withUnsafeBytes { bytes in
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

extension Database {
    /// Opens a bundled SQLite database by resource name.
    public static func open(resourceName: String, bundle: Bundle = .main) -> Result<Database, DatabaseError> {
        Result { () throws(DatabaseError) in
            guard let url = bundle.url(forResource: resourceName, withExtension: "sqlite") else {
                throw .notFound("\(resourceName).sqlite")
            }
            return try Database(url: url)
        }
    }
}

/// Owns an SQLite connection and its cached statements, and closes them when released.
///
/// `@unchecked Sendable` is sound because only the owning `Database` actor touches it.
private final class Connection: @unchecked Sendable {
    let handle: OpaquePointer
    var statements: [String : OpaquePointer] = [:]

    init(handle: OpaquePointer) {
        self.handle = handle
    }

    deinit {
        for statement in statements.values {
            sqlite3_finalize(statement)
        }
        sqlite3_close_v2(handle)
    }
}

/// Tells SQLite to copy bound text and blobs before `sqlite3_bind_*` returns.
private let sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
