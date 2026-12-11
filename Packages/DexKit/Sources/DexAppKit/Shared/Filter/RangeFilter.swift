//
//  RangeFilter.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/12/11.
//

import Foundation
import Observation

/// A numeric range filter with optional inclusive lower and upper bounds,
/// such as Base Stat totals or Move Power / Accuracy / PP.
@MainActor
@Observable
public final class RangeFilter {
    public let title: String
    /// Optional suggested domain shown as placeholder hints (e.g., `0...255`).
    public let bounds: ClosedRange<Int>?

    public var minValue: Int?
    public var maxValue: Int?

    public init(title: String, bounds: ClosedRange<Int>? = nil) {
        self.title = title
        self.bounds = bounds
    }

    public var isActive: Bool {
        minValue != nil || maxValue != nil
    }

    public func matches(_ value: Int) -> Bool {
        if let minValue, value < minValue { return false }
        if let maxValue, value > maxValue { return false }
        return true
    }

    public func reset() {
        minValue = nil
        maxValue = nil
    }

    /// Equatable snapshot for observation tracking.
    public nonisolated struct Snapshot: Equatable, Sendable {
        public let minValue: Int?
        public let maxValue: Int?

        public init(minValue: Int?, maxValue: Int?) {
            self.minValue = minValue
            self.maxValue = maxValue
        }
    }

    public var snapshot: Snapshot {
        Snapshot(minValue: minValue, maxValue: maxValue)
    }
}
