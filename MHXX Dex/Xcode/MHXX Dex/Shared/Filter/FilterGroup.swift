//
//  FilterGroup.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/16.
//

import Foundation
import Observation

/// One group of a list's filter, like a group box of checkboxes or a combo box in the exe.
@Observable
final class FilterGroup {
    nonisolated struct Option: Sendable {
        /// The value matched against rows, such as a rarity or a database ID.
        let value: Int
        let title: String
        var iconName: String?
        /// Shows only the icon, such as a horn note; the title still names it for VoiceOver
        /// and in its tooltip.
        var isTitleHidden = false
    }

    enum Kind {
        /// Any number of options; all are on by default, and a row must match one that's on.
        case checkboxes
        /// One option or "All" (the default), like the exe's checkbox + combo box pairs.
        case popUp
        /// A single checkbox, off by default, such as the exe's Fully Upgraded. While it's on,
        /// a row must match its one option.
        case toggle
        /// Checkboxes, all off by default; a row must have every option that's on, as the exe's
        /// horn note boxes each add `AND (HHNote1_ID = n OR …)`. Match with `matchesAll(_:)`.
        case allOf
    }

    let title: String
    let kind: Kind
    /// The options, renamed in place when the game data language changes.
    var options: [Option]
    /// Whether "Sort Filter Lists Alphabetically" applies. It doesn't to numbers such as rarities.
    let sortsByName: Bool

    /// The values that are on. For `.popUp`, empty means "All".
    var selection: Set<Int>

    init(title: String, kind: Kind, options: [Option], sortsByName: Bool) {
        self.title = title
        self.kind = kind
        self.options = options
        self.sortsByName = sortsByName
        selection = kind == .checkboxes ? Set(options.map(\.value)) : []
    }

    /// Whether this group hides any rows.
    var isActive: Bool {
        switch kind {
        case .checkboxes: selection.count != options.count
        case .popUp, .toggle, .allOf: !selection.isEmpty
        }
    }

    func matches(_ value: Int) -> Bool {
        switch kind {
        case .checkboxes: selection.contains(value)
        case .popUp, .toggle: selection.isEmpty || selection.contains(value)
        case .allOf: selection.isEmpty || selection == [value]
        }
    }

    /// Whether a row with `values` has every option that's on.
    func matchesAll(_ values: Set<Int>) -> Bool {
        selection.isSubset(of: values)
    }

    func reset() {
        selection = kind == .checkboxes ? Set(options.map(\.value)) : []
    }
}
