//
//  Row.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import Foundation

/// One result row, read by column name.
///
/// The game database declares most numbers as `INTEGER` and text as `CHAR(n)`, but some
/// columns disagree with their data: `DB_Wpn.Affinity` holds reals such as `0.15`, and
/// `DB_ItmtoCbo.Qty` holds text such as `"2 ~ 4"`. The accessors convert between storage
/// classes when no information is lost, and throw otherwise.
nonisolated struct Row: Sendable {
    let columns: Columns
    let values: [SQLValue]

    subscript(column: String) -> SQLValue? {
        columns.index(of: column).map { values[$0] }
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
            nil
        case .integer(let n):
            Int(n)
        case .real(let x) where x.rounded() == x:
            Int(x)
        case .text(let s) where Int(s) != nil:
            Int(s)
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
            nil
        case .integer(let n):
            Double(n)
        case .real(let x):
            x
        case .text(let s) where Double(s) != nil:
            Double(s)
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
            nil
        case .text(let s):
            s
        case .integer(let n):
            String(n)
        case .real(let x):
            String(x)
        case let other:
            throw .typeMismatch(column: column, expected: "String", actual: other)
        }
    }
}

extension Row {
    /// The column names of one result set, shared by all of its rows.
    nonisolated final class Columns: Sendable {
        let names: [String]
        private let indices: [String: Int]

        init(names: [String]) {
            self.names = names
            // With duplicate names (a `SELECT *` over a join), the first column wins.
            indices = Dictionary(names.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        }

        func index(of name: String) -> Int? {
            indices[name]
        }
    }
}

/// A type built from one result row.
nonisolated protocol RowDecodable: Sendable {
    init(row: Row) throws(DatabaseError)
}
