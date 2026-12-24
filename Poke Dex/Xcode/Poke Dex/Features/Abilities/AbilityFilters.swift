//
//  AbilityFilters.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import DexAppKit
import Foundation

/// Filter groups and search predicate for the Abilities list (`Form_Dex_AB`).
@MainActor
final class AbilityFilters {
    let generationGroup = FilterGroup(
        title: String(localized: "Generation", table: "Dex"),
        kind: .checkboxes,
        options: (3...7).map { gen in
            FilterGroup.Option(
                value: gen,
                title: Bundle.main.localizedString(forKey: "Gen\(gen)", value: nil, table: "Dex")
            )
        },
        sortsByName: false
    )

    let triggerGroup = FilterGroup(
        title: String(localized: "Trigger", table: "Dex"),
        kind: .popUp,
        options: [],
        sortsByName: false
    )

    let targetGroup = FilterGroup(
        title: String(localized: "Target", table: "Dex"),
        kind: .popUp,
        options: [],
        sortsByName: false
    )

    let effectOnGroup = FilterGroup(
        title: String(localized: "EffectOn", table: "Dex"),
        kind: .popUp,
        options: [],
        sortsByName: false
    )

    var allGroups: [FilterGroup] {
        [generationGroup, triggerGroup, targetGroup, effectOnGroup]
    }

    /// Rebuilds localized filter option titles after loading abilities in the current `GameLanguage`.
    func updateOptions(from abilities: [Ability]) {
        var triggers: [Int : String] = [:]
        var targets: [Int : String] = [:]
        var effectOns: [Int : String] = [:]

        for ability in abilities {
            if ability.triggerID > 0, triggers[ability.triggerID] == nil {
                triggers[ability.triggerID] = ability.triggerName
            }
            if ability.targetID > 0, targets[ability.targetID] == nil {
                targets[ability.targetID] = ability.targetName
            }
            if ability.effectOnID > 0, effectOns[ability.effectOnID] == nil {
                effectOns[ability.effectOnID] = ability.effectOnName
            }
        }

        triggerGroup.options = triggers.keys.sorted().map { id in
            FilterGroup.Option(value: id, title: triggers[id] ?? "")
        }
        targetGroup.options = targets.keys.sorted().map { id in
            FilterGroup.Option(value: id, title: targets[id] ?? "")
        }
        effectOnGroup.options = effectOns.keys.sorted().map { id in
            FilterGroup.Option(value: id, title: effectOns[id] ?? "")
        }
    }

    /// Returns whether `ability` matches all active filters and search text in `state`.
    func matches(_ ability: Ability, state: ListState) -> Bool {
        if !state.searchText.isEmpty {
            let idText = "\(ability.id)"
            let paddedID = String(format: "%03d", ability.id)
            let matchesText = state.matchesSearch(ability.name)
                || state.matchesSearch(ability.description)
                || state.matchesSearch(ability.triggerName)
                || state.matchesSearch(ability.targetName)
                || state.matchesSearch(ability.effectOnName)
                || state.matchesSearch(idText)
                || state.matchesSearch("#\(idText)")
                || state.matchesSearch(paddedID)
            guard matchesText else { return false }
        }

        return generationGroup.matches(ability.generation)
            && triggerGroup.matches(ability.triggerID)
            && targetGroup.matches(ability.targetID)
            && effectOnGroup.matches(ability.effectOnID)
    }
}
