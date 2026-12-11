//
//  FilterGroup.swift
//  DexAppKit
//
//  Created by Leon Li on 2026/10/16.
//

import Foundation
import Observation

/// One group of a list's filter, like a group box of checkboxes or a combo box.
@MainActor
@Observable
public final class FilterGroup {
    public nonisolated struct Option: Sendable {
        /// The value matched against rows, such as a rarity or a database ID.
        public let value: Int
        public let title: String
        public var iconName: String?
        /// Shows only the icon; the title still names it for VoiceOver and in its tooltip.
        public var isTitleHidden: Bool

        public init(value: Int, title: String, iconName: String? = nil, isTitleHidden: Bool = false) {
            self.value = value
            self.title = title
            self.iconName = iconName
            self.isTitleHidden = isTitleHidden
        }
    }

    public enum Kind {
        /// Any number of options; all are on by default, and a row must match one that's on.
        case checkboxes
        /// One option or "All" (the default).
        case popUp
        /// A single checkbox, off by default. While it's on, a row must match its one option.
        case toggle
        /// Checkboxes, all off by default; a row must have every option that's on. Match with `matchesAll(_:)`.
        case allOf
    }

    public let title: String
    public let kind: Kind
    /// The options, renamed in place when the game data language changes.
    public var options: [Option]
    /// Whether "Sort Filter Lists Alphabetically" applies. It doesn't to numbers such as rarities.
    public let sortsByName: Bool

    /// The values that are on. For `.popUp`, empty means "All".
    public var selection: Set<Int>

    public init(title: String, kind: Kind, options: [Option], sortsByName: Bool) {
        self.title = title
        self.kind = kind
        self.options = options
        self.sortsByName = sortsByName
        selection = kind == .checkboxes ? Set(options.map(\.value)) : []
    }

    /// Whether this group hides any rows.
    public var isActive: Bool {
        switch kind {
        case .checkboxes: selection.count != options.count
        case .popUp, .toggle, .allOf: !selection.isEmpty
        }
    }

    public func matches(_ value: Int) -> Bool {
        switch kind {
        case .checkboxes: selection.contains(value)
        case .popUp, .toggle: selection.isEmpty || selection.contains(value)
        case .allOf: selection.isEmpty || selection == [value]
        }
    }

    /// Whether a row with `values` has every option that's on.
    public func matchesAll(_ values: Set<Int>) -> Bool {
        selection.isSubset(of: values)
    }

    public func reset() {
        selection = kind == .checkboxes ? Set(options.map(\.value)) : []
    }
}
