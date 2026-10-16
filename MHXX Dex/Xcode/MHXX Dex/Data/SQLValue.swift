//
//  SQLValue.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import Foundation

/// A value stored in an SQLite column or bound to a `?` parameter.
nonisolated enum SQLValue: Sendable, Hashable {
    case null
    case integer(Int64)
    case real(Double)
    case text(String)
    case blob(Data)
}

extension SQLValue: ExpressibleByIntegerLiteral, ExpressibleByFloatLiteral, ExpressibleByStringLiteral, ExpressibleByNilLiteral {
    nonisolated init(integerLiteral value: Int64) {
        self = .integer(value)
    }

    nonisolated init(floatLiteral value: Double) {
        self = .real(value)
    }

    nonisolated init(stringLiteral value: String) {
        self = .text(value)
    }

    nonisolated init(nilLiteral: ()) {
        self = .null
    }
}

extension SQLValue {
    nonisolated init(_ value: Int) {
        self = .integer(Int64(value))
    }
}
