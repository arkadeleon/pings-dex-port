//
//  ItemFilters.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import DexAppKit
import Foundation

/// Filter groups, numeric price range, and search predicate for the Items list (`Form_Dex_IT`).
@MainActor
final class ItemFilters {
    let bagGroup = FilterGroup(
        title: String(localized: "Bag", table: "Dex"),
        kind: .checkboxes,
        options: ItemBagPocket.allCases.map { pocket in
            FilterGroup.Option(
                value: pocket.rawValue,
                title: pocket.title,
                iconName: pocket.iconName
            )
        },
        sortsByName: false
    )

    let generationGroup = FilterGroup(
        title: String(localized: "Generation", table: "Dex"),
        kind: .allOf,
        options: (1...7).map { gen in
            FilterGroup.Option(
                value: gen,
                title: Bundle.main.localizedString(forKey: "Gen\(gen)", value: nil, table: "Dex")
            )
        },
        sortsByName: false
    )

    let inBattleGroup = FilterGroup(
        title: String(localized: "IsInBattle", table: "Dex"),
        kind: .toggle,
        options: [FilterGroup.Option(value: 1, title: String(localized: "IsInBattle", table: "Dex"))],
        sortsByName: false
    )

    let outBattleGroup = FilterGroup(
        title: String(localized: "Usable Out of Battle"),
        kind: .toggle,
        options: [FilterGroup.Option(value: 1, title: String(localized: "Usable Out of Battle"))],
        sortsByName: false
    )

    let oneTimeGroup = FilterGroup(
        title: String(localized: "IsOneTime", table: "Dex"),
        kind: .toggle,
        options: [FilterGroup.Option(value: 1, title: String(localized: "IsOneTime", table: "Dex"))],
        sortsByName: false
    )

    let heldEffectGroup = FilterGroup(
        title: String(localized: "IsHeldEffect", table: "Dex"),
        kind: .toggle,
        options: [FilterGroup.Option(value: 1, title: String(localized: "IsHeldEffect", table: "Dex"))],
        sortsByName: false
    )

    let evolveRelatedGroup = FilterGroup(
        title: String(localized: "IsEvolveRelated", table: "Dex"),
        kind: .toggle,
        options: [FilterGroup.Option(value: 1, title: String(localized: "IsEvolveRelated", table: "Dex"))],
        sortsByName: false
    )

    let priceRange = RangeFilter(
        title: String(localized: "Price"),
        bounds: 0...60000
    )

    var allGroups: [FilterGroup] {
        [
            bagGroup,
            generationGroup,
            inBattleGroup,
            outBattleGroup,
            oneTimeGroup,
            heldEffectGroup,
            evolveRelatedGroup,
        ]
    }

    var allRangeFilters: [RangeFilter] {
        [priceRange]
    }

    /// Returns whether `item` matches all active filters, price bounds, and search text in `state`.
    func matches(_ item: Item, state: ListState) -> Bool {
        if !state.searchText.isEmpty {
            let idText = "\(item.id)"
            let paddedID = String(format: "%03d", item.id)
            let matchesText = state.matchesSearch(item.name)
                || state.matchesSearch(item.description)
                || state.matchesSearch(item.bagPocket.title)
                || state.matchesSearch(idText)
                || state.matchesSearch("#\(idText)")
                || state.matchesSearch(paddedID)
            guard matchesText else { return false }
        }

        guard bagGroup.matches(item.bagPocket.rawValue),
              generationGroup.matchesAll(item.generations),
              inBattleGroup.matches(item.isInBattle ? 1 : 0),
              outBattleGroup.matches(item.isOutBattle ? 1 : 0),
              oneTimeGroup.matches(item.isOneTime ? 1 : 0),
              heldEffectGroup.matches(item.isHeldEffect ? 1 : 0),
              evolveRelatedGroup.matches(item.isEvolveRelated ? 1 : 0) else {
            return false
        }

        if priceRange.isActive {
            guard priceRange.matches(item.price) else { return false }
        }

        return true
    }
}
