//
//  SQLValue.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/10/16.
//

import Foundation

/// A value stored in an SQLite column or bound to a `?` parameter.
public nonisolated enum SQLValue: Sendable, Hashable {
    case null
    case integer(Int64)
    case real(Double)
    case text(String)
    case blob(Data)
}

extension SQLValue: ExpressibleByIntegerLiteral, ExpressibleByFloatLiteral, ExpressibleByStringLiteral, ExpressibleByNilLiteral {
    public nonisolated init(integerLiteral value: Int64) {
        self = .integer(value)
    }

    public nonisolated init(floatLiteral value: Double) {
        self = .real(value)
    }

    public nonisolated init(stringLiteral value: String) {
        self = .text(value)
    }

    public nonisolated init(nilLiteral: ()) {
        self = .null
    }
}

extension SQLValue {
    public nonisolated init(_ value: Int) {
        self = .integer(Int64(value))
    }
}
