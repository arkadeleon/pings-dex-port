//
//  PokeModule.swift
//  Poke Dex
//
//  Created by Leon Li on 2026/12/11.
//

import DexAppKit
import Foundation

/// One of the 11 modules of Ping's PokéDex.
/// Raw values are the exe's module codes, which also name the `Module_*` icons in `GameImages.xcassets`.
enum PokeModule: String, CaseIterable, Codable, Sendable {
    case pokemon = "DexPM"
    case move = "DexMV"
    case ability = "DexAB"
    case item = "DexIT"
    case typeEffectiveness = "OtherVSE"
    case natureEffectiveness = "OtherNTE"
    case moveEffectiveness = "AppMEC"
    case speedCalculator = "AppTSC"
    case ivCalculator = "AppIVC"
    case catchRate = "AppCRC"
    case breedingChain = "AppBCC"

    var moduleID: DexModuleID {
        DexModuleID(rawValue: rawValue)
    }

    init?(moduleID: DexModuleID) {
        self.init(rawValue: moduleID.rawValue)
    }

    /// Localized title from the `Dex` string table.
    var title: String {
        switch self {
        case .pokemon: String(localized: "Pokemon", table: "Dex")
        case .move: String(localized: "Move", table: "Dex")
        case .ability: String(localized: "Ability", table: "Dex")
        case .item: String(localized: "Item", table: "Dex")
        case .typeEffectiveness: String(localized: "TypeEff", table: "Dex")
        case .natureEffectiveness: String(localized: "NatureEff", table: "Dex")
        case .moveEffectiveness: String(localized: "AppMEC", table: "Dex")
        case .speedCalculator: String(localized: "AppTSC", table: "Dex")
        case .ivCalculator: String(localized: "AppIVC", table: "Dex")
        case .catchRate: String(localized: "AppCRC", table: "Dex")
        case .breedingChain: String(localized: "AppBCC", table: "Dex")
        }
    }

    /// Module icon in `GameImages.xcassets` (`Modules/Module_<rawValue>`).
    var iconName: String {
        "Module_\(rawValue)"
    }

    var descriptor: DexModuleDescriptor {
        DexModuleDescriptor(id: moduleID, title: title, iconName: iconName)
    }
}

extension PokeModule {
    /// A titled group of modules in the sidebar.
    enum Section: CaseIterable, Sendable {
        case pokedex
        case reference
        case calculators

        var title: String {
            switch self {
            case .pokedex: String(localized: "Pokédex")
            case .reference: String(localized: "Reference", table: "Dex")
            case .calculators: String(localized: "Calculators")
            }
        }

        var modules: [PokeModule] {
            switch self {
            case .pokedex: [.pokemon, .move, .ability, .item]
            case .reference: [.typeEffectiveness, .natureEffectiveness]
            case .calculators: [.moveEffectiveness, .speedCalculator, .ivCalculator, .catchRate, .breedingChain]
            }
        }
    }
}

// MARK: - DexAppKit Bridges

extension DexDestination {
    init(module: PokeModule, entryID: Int? = nil, itemFilter: String? = nil) {
        self.init(moduleID: module.moduleID, entryID: entryID, itemFilter: itemFilter)
    }

    var pokeModule: PokeModule {
        PokeModule(moduleID: moduleID) ?? .pokemon
    }
}

extension DexNavigator {
    func show(_ module: PokeModule) {
        show(module.moduleID)
    }
}

extension EntryListViewController.Configuration {
    @MainActor
    init(
        module: PokeModule,
        table: ListTable<Row>,
        load: @escaping (Database, GameLanguage) async throws(DatabaseError) -> [Row],
        matches: @escaping (Row, ListState) -> Bool,
        loadErrorTitle: String,
        noMatchesTitle: String
    ) {
        self.init(
            moduleID: module.moduleID,
            accessibilityLabel: module.title,
            table: table,
            load: load,
            matches: matches,
            loadErrorTitle: loadErrorTitle,
            noMatchesTitle: noMatchesTitle
        )
    }
}

extension EntryDetailViewController {
    @MainActor
    convenience init(
        module: PokeModule,
        sections: [DetailSectionSpec],
        navigator: DexNavigator,
        errorTitle: String,
        settings: DexSettings? = nil,
        reloadTrigger: (@MainActor () -> String)? = nil,
        load: @escaping Load
    ) {
        self.init(
            moduleID: module.moduleID,
            sections: sections,
            navigator: navigator,
            errorTitle: errorTitle,
            settings: settings ?? .shared,
            database: PokeDatabase.shared,
            reloadTrigger: reloadTrigger,
            load: load
        )
    }
}
