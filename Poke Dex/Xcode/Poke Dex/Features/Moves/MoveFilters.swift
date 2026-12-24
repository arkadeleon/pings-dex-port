//
//  MoveFilters.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import DexAppKit
import Foundation

/// Filter groups and numeric range filters for the Moves list.
@MainActor
final class MoveFilters {
    let typeGroup = FilterGroup(
        title: String(localized: "TypeLabel", table: "Dex"),
        kind: .popUp,
        options: [],
        sortsByName: true
    )
    let categoryGroup = FilterGroup(
        title: String(localized: "Category", table: "Dex"),
        kind: .checkboxes,
        options: MoveCategory.allCases.map { category in
            FilterGroup.Option(
                value: category.rawValue,
                title: "\(category.rawValue)",
                iconName: category.iconName
            )
        },
        sortsByName: false
    )
    let generationGroup = FilterGroup(
        title: String(localized: "Generation", table: "Dex"),
        kind: .checkboxes,
        options: (1...7).map { gen in
            FilterGroup.Option(
                value: gen,
                title: Bundle.main.localizedString(forKey: "Gen\(gen)", value: nil, table: "Dex")
            )
        },
        sortsByName: false
    )
    let rangeGroup = FilterGroup(
        title: String(localized: "Range", table: "Dex"),
        kind: .popUp,
        options: (1...9).map { id in
            FilterGroup.Option(
                value: id,
                title: "\(String(localized: "Range", table: "Dex")) \(id)",
                iconName: "MV_Range_\(id)"
            )
        },
        sortsByName: false
    )
    let tmhmGroup = FilterGroup(
        title: String(localized: "TMHM", table: "Dex"),
        kind: .popUp,
        options: MoveTMHMKind.allCases.map { kind in
            FilterGroup.Option(value: kind.rawValue, title: kind.title)
        },
        sortsByName: false
    )

    let powerRange = RangeFilter(title: String(localized: "Power", table: "Dex"), bounds: 0...250)
    let accuracyRange = RangeFilter(title: String(localized: "Accuracy", table: "Dex"), bounds: 0...100)
    let ppRange = RangeFilter(title: String(localized: "PP", table: "Dex"), bounds: 1...40)
    let priorityRange = RangeFilter(title: String(localized: "Priority", table: "Dex"), bounds: -7...5)

    var allGroups: [FilterGroup] {
        [typeGroup, categoryGroup, generationGroup, rangeGroup, tmhmGroup]
    }

    var allRangeFilters: [RangeFilter] {
        [powerRange, accuracyRange, ppRange, priorityRange]
    }

    /// Refreshes localized option labels from the loaded moves while preserving selections.
    func updateOptions(from moves: [Move]) {
        var typeNames: [Int : String] = [:]
        var categoryNames: [Int : String] = [:]
        for move in moves {
            typeNames[move.type.rawValue] = move.typeName
            categoryNames[move.category.rawValue] = move.categoryName
        }

        typeGroup.options = PokeType.allCases.map { type in
            FilterGroup.Option(value: type.rawValue, title: typeNames[type.rawValue] ?? type.englishName)
        }
        categoryGroup.options = MoveCategory.allCases.map { category in
            FilterGroup.Option(
                value: category.rawValue,
                title: categoryNames[category.rawValue] ?? "\(category.rawValue)",
                iconName: category.iconName
            )
        }
    }

    func matches(_ move: Move, state: ListState) -> Bool {
        if !state.searchText.isEmpty {
            let idText = "\(move.id)"
            let paddedID = String(format: "%03d", move.id)
            let matchesText = state.matchesSearch(move.name)
                || state.matchesSearch(idText)
                || state.matchesSearch(paddedID)
                || state.matchesSearch(move.tmhmSummary)
                || state.matchesSearch(move.description)
            guard matchesText else { return false }
        }

        guard typeGroup.matches(move.type.rawValue),
              categoryGroup.matches(move.category.rawValue),
              generationGroup.matches(move.generation),
              rangeGroup.matches(move.rangeID) else {
            return false
        }

        if let selectedTMHM = tmhmGroup.selection.first, let kind = MoveTMHMKind(rawValue: selectedTMHM) {
            switch kind {
            case .tm: guard move.isTM else { return false }
            case .hm: guard move.isHM else { return false }
            case .none: guard move.hasNoTMHM else { return false }
            }
        }

        if powerRange.isActive {
            guard move.power > 0, powerRange.matches(move.power) else { return false }
        }
        if accuracyRange.isActive {
            guard move.accuracy > 0, accuracyRange.matches(move.accuracy) else { return false }
        }
        guard ppRange.matches(move.pp),
              priorityRange.matches(move.priority) else {
            return false
        }

        return true
    }
}
