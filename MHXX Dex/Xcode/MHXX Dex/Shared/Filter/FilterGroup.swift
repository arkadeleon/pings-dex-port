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
    struct Option {
        /// The value matched against rows, such as a rarity or a database ID.
        let value: Int
        let title: String
        var iconName: String?
    }

    enum Kind {
        /// Any number of options; all are on by default, and a row must match one that's on.
        case checkboxes
        /// One option or "All" (the default), like the exe's checkbox + combo box pairs.
        case popUp
    }

    let title: String
    let kind: Kind
    let options: [Option]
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
        case .popUp: !selection.isEmpty
        }
    }

    func matches(_ value: Int) -> Bool {
        switch kind {
        case .checkboxes: selection.contains(value)
        case .popUp: selection.isEmpty || selection.contains(value)
        }
    }

    func reset() {
        selection = kind == .checkboxes ? Set(options.map(\.value)) : []
    }
}
