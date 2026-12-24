//
//  PokemonFilters.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import DexAppKit
import Foundation

/// Filter groups and base-stat range filters for the Pokémon list.
@MainActor
final class PokemonFilters {
    let typeGroup = FilterGroup(
        title: String(localized: "TypeLabel", table: "Dex"),
        kind: .popUp,
        options: [],
        sortsByName: true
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
    let formeGroup = FilterGroup(
        title: String(localized: "Forme", table: "Dex"),
        kind: .checkboxes,
        options: PokemonFormeCategory.allCases.map { category in
            FilterGroup.Option(value: category.rawValue, title: category.title)
        },
        sortsByName: false
    )
    let eggGroupGroup = FilterGroup(
        title: String(localized: "EggGroup", table: "Dex"),
        kind: .popUp,
        options: [],
        sortsByName: true
    )
    let colorGroup = FilterGroup(
        title: String(localized: "Color", table: "Dex"),
        kind: .popUp,
        options: [],
        sortsByName: true
    )
    let genderGroup = FilterGroup(
        title: String(localized: "GenderRatio", table: "Dex"),
        kind: .popUp,
        options: [],
        sortsByName: false
    )
    let evoStageGroup = FilterGroup(
        title: String(localized: "EvoStage", table: "Dex"),
        kind: .popUp,
        options: [],
        sortsByName: false
    )

    let totalStatRange = RangeFilter(title: String(localized: "TTL", table: "Dex"), bounds: 0...780)
    let hpRange = RangeFilter(title: String(localized: "HP", table: "Dex"), bounds: 0...255)
    let atkRange = RangeFilter(title: String(localized: "ATK", table: "Dex"), bounds: 0...255)
    let defRange = RangeFilter(title: String(localized: "DEF", table: "Dex"), bounds: 0...255)
    let spAtkRange = RangeFilter(title: String(localized: "SPATK", table: "Dex"), bounds: 0...255)
    let spDefRange = RangeFilter(title: String(localized: "SPDEF", table: "Dex"), bounds: 0...255)
    let spdRange = RangeFilter(title: String(localized: "SPD", table: "Dex"), bounds: 0...255)

    var allGroups: [FilterGroup] {
        [typeGroup, generationGroup, formeGroup, eggGroupGroup, colorGroup, genderGroup, evoStageGroup]
    }

    var allRangeFilters: [RangeFilter] {
        [totalStatRange, hpRange, atkRange, defRange, spAtkRange, spDefRange, spdRange]
    }

    /// Refreshes localized filter option labels from the loaded Pokémon rows while preserving selections.
    func updateOptions(from pokemonList: [Pokemon]) {
        var typeNames: [Int : String] = [:]
        var eggGroups: [Int : String] = [:]
        var colors: [Int : String] = [:]
        var genders: [Int : String] = [:]
        var evoStages: [Int : String] = [:]

        for pm in pokemonList {
            typeNames[pm.type1.rawValue] = pm.type1Name
            if let t2 = pm.type2, let t2Name = pm.type2Name {
                typeNames[t2.rawValue] = t2Name
            }
            if pm.eggGroup1ID > 0 { eggGroups[pm.eggGroup1ID] = pm.eggGroup1 }
            if let eg2 = pm.eggGroup2ID, let eg2Name = pm.eggGroup2 { eggGroups[eg2] = eg2Name }
            if pm.colorID > 0 { colors[pm.colorID] = pm.color }
            if pm.genderRatioID > 0 { genders[pm.genderRatioID] = pm.genderRatio }
            evoStages[pm.evoStageID] = pm.evoStage
        }

        typeGroup.options = PokeType.allCases.map { type in
            FilterGroup.Option(value: type.rawValue, title: typeNames[type.rawValue] ?? type.englishName)
        }
        eggGroupGroup.options = eggGroups.sorted { $0.key < $1.key }.map {
            FilterGroup.Option(value: $0.key, title: $0.value)
        }
        colorGroup.options = colors.sorted { $0.key < $1.key }.map {
            FilterGroup.Option(value: $0.key, title: $0.value)
        }
        genderGroup.options = genders.sorted { $0.key < $1.key }.map {
            FilterGroup.Option(value: $0.key, title: $0.value)
        }
        evoStageGroup.options = evoStages.sorted { $0.key < $1.key }.map {
            FilterGroup.Option(value: $0.key, title: $0.value)
        }
    }

    func matches(_ pokemon: Pokemon, state: ListState) -> Bool {
        if !state.searchText.isEmpty {
            let dexNumberText = "\(pokemon.nationalDexNumber)"
            let paddedDexNumber = String(format: "%03d", pokemon.nationalDexNumber)
            let matchesText = state.matchesSearch(pokemon.displayName)
                || state.matchesSearch(dexNumberText)
                || state.matchesSearch(paddedDexNumber)
                || state.matchesSearch(pokemon.species)
                || state.matchesSearch(pokemon.abilitiesSummary)
            guard matchesText else { return false }
        }

        if !typeGroup.selection.isEmpty {
            let matchesType = typeGroup.selection.contains(pokemon.type1.rawValue)
                || (pokemon.type2.map { typeGroup.selection.contains($0.rawValue) } ?? false)
            guard matchesType else { return false }
        }

        if !generationGroup.matches(pokemon.generation) {
            return false
        }

        if !formeGroup.matches(pokemon.formeCategory.rawValue) {
            return false
        }

        if !eggGroupGroup.selection.isEmpty {
            let matchesEggGroup = eggGroupGroup.selection.contains(pokemon.eggGroup1ID)
                || (pokemon.eggGroup2ID.map { eggGroupGroup.selection.contains($0) } ?? false)
            guard matchesEggGroup else { return false }
        }

        if !colorGroup.matches(pokemon.colorID) {
            return false
        }

        if !genderGroup.matches(pokemon.genderRatioID) {
            return false
        }

        if !evoStageGroup.matches(pokemon.evoStageID) {
            return false
        }

        let stats = pokemon.baseStats
        guard totalStatRange.matches(stats.total),
              hpRange.matches(stats.hp),
              atkRange.matches(stats.attack),
              defRange.matches(stats.defense),
              spAtkRange.matches(stats.spAttack),
              spDefRange.matches(stats.spDefense),
              spdRange.matches(stats.speed) else {
            return false
        }

        return true
    }
}
