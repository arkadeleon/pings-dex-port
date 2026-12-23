//
//  SQLValue.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/10/16.
//

import Foundation

/// A value stored in an SQLite column or bound to a `?` parameter.
public enum SQLValue: Sendable, Hashable {
    case null
    case integer(Int64)
    case real(Double)
    case text(String)
    case blob(Data)
}

extension SQLValue: ExpressibleByIntegerLiteral, ExpressibleByFloatLiteral, ExpressibleByStringLiteral, ExpressibleByNilLiteral {
    public init(integerLiteral value: Int64) {
        self = .integer(value)
    }

    public init(floatLiteral value: Double) {
        self = .real(value)
    }

    public init(stringLiteral value: String) {
        self = .text(value)
    }

    public init(nilLiteral: ()) {
        self = .null
    }
}

extension SQLValue {
    public init(_ value: Int) {
        self = .integer(Int64(value))
    }

    public init(_ value: Double) {
        self = .real(value)
    }

    public init(_ value: String) {
        self = .text(value)
    }
}
