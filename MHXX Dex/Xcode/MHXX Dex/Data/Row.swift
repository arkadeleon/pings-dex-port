//
//  Row.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/10.
//

import Foundation

/// One result row, with typed accessors by column name.
///
/// The game database declares most text columns as `CHAR(n)` and numbers as `INTEGER`, but a
/// few numeric columns hold reals or text. The accessors therefore convert between storage
/// classes where the conversion is lossless, and throw otherwise.
nonisolated struct Row: Sendable {
    let columns: ColumnIndex
    let values: [SQLValue]

    subscript(column: String) -> SQLValue? {
        columns[column].map { values[$0] }
    }

    func value(_ column: String) throws(DatabaseError) -> SQLValue {
        guard let value = self[column] else {
            throw .missingColumn(column)
        }
        return value
    }

    func int(_ column: String) throws(DatabaseError) -> Int {
        guard let value = try optionalInt(column) else {
            throw .typeMismatch(column: column, expected: "Int", actual: .null)
        }
        return value
    }

    func optionalInt(_ column: String) throws(DatabaseError) -> Int? {
        switch try value(column) {
        case .null:
            return nil
        case .integer(let n):
            return Int(n)
        case .real(let x) where x.rounded() == x:
            return Int(x)
        case .text(let s) where Int(s) != nil:
            return Int(s)
        case let other:
            throw .typeMismatch(column: column, expected: "Int", actual: other)
        }
    }

    func double(_ column: String) throws(DatabaseError) -> Double {
        guard let value = try optionalDouble(column) else {
            throw .typeMismatch(column: column, expected: "Double", actual: .null)
        }
        return value
    }

    func optionalDouble(_ column: String) throws(DatabaseError) -> Double? {
        switch try value(column) {
        case .null:
            return nil
        case .integer(let n):
            return Double(n)
        case .real(let x):
            return x
        case .text(let s) where Double(s) != nil:
            return Double(s)
        case let other:
            throw .typeMismatch(column: column, expected: "Double", actual: other)
        }
    }

    func string(_ column: String) throws(DatabaseError) -> String {
        guard let value = try optionalString(column) else {
            throw .typeMismatch(column: column, expected: "String", actual: .null)
        }
        return value
    }

    func optionalString(_ column: String) throws(DatabaseError) -> String? {
        switch try value(column) {
        case .null:
            return nil
        case .text(let s):
            return s
        case .integer(let n):
            return String(n)
        case .real(let x):
            return String(x)
        case let other:
            throw .typeMismatch(column: column, expected: "String", actual: other)
        }
    }
}

/// Column name → index lookup, shared by every row of one result set.
nonisolated final class ColumnIndex: Sendable {
    let names: [String]
    private let indices: [String: Int]

    init(names: [String]) {
        self.names = names
        // Later duplicates (e.g. `SELECT *` over a join) never shadow the first occurrence.
        self.indices = Dictionary(names.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
    }

    subscript(name: String) -> Int? {
        indices[name]
    }
}

/// A type that can be built from one result row.
nonisolated protocol RowDecodable: Sendable {
    init(row: Row) throws(DatabaseError)
}
