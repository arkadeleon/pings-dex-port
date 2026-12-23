//
//  Module.swift
//  MH4G Dex
//
//  Created by Leon Li on 2026/12/22.
//

import DexAppKit
import Foundation

typealias AppSettings = DexSettings
typealias Destination = DexDestination
typealias Navigator = DexNavigator
typealias ModuleController = DexModuleController
typealias RGBColor = DexColor

/// One of the 21 sections of MH4G Dex, matching the Windows launcher's buttons.
/// Raw values are the exe's module codes, which also name the `Module_*` icons.
enum Module: String, CaseIterable, Codable, Sendable {
    case monster = "Mon"
    case quest = "Qst"
    case guildQuest = "Gid"
    case arenaQuest = "Ara"
    case huntersForHire = "Hfh"
    case location = "Loc"
    case award = "Awd"
    case weapon = "Wpn"
    case armor = "Amr"
    case skill = "Skl"
    case decoration = "Jew"
    case hornMelody = "HHSong"
    case item = "Itm"
    case combination = "Cbo"
    case wyporium = "Wwt"
    case veggieElder = "Vet"
    case palicoWeapon = "FelyWpn"
    case palicoArmor = "FelyAmr"
    case meownsterHunters = "FelyTeam"
    case armorSetBuilder = "Asb"
    case armorSetFinder = "Asf"

    var moduleID: DexModuleID {
        DexModuleID(rawValue: rawValue)
    }

    /// The name on the exe's button, from the `Dex` string table.
    var title: String {
        switch self {
        case .monster: String(localized: "Monster", table: "Dex")
        case .quest: String(localized: "Quest", table: "Dex")
        case .guildQuest: String(localized: "GuildQuest", table: "Dex")
        case .arenaQuest: String(localized: "ArenaQuest", table: "Dex")
        case .huntersForHire: String(localized: "HuntersForHire", table: "Dex")
        case .location: String(localized: "Location", table: "Dex")
        case .award: String(localized: "Award", table: "Dex")
        case .weapon: String(localized: "Weapon", table: "Dex")
        case .armor: String(localized: "Armor", table: "Dex")
        case .skill: String(localized: "Skill", table: "Dex")
        case .decoration: String(localized: "Jewel", table: "Dex")
        case .hornMelody: String(localized: "HornSong", table: "Dex")
        case .item: String(localized: "Item", table: "Dex")
        case .combination: String(localized: "Combo", table: "Dex")
        case .wyporium: String(localized: "WyverianWholesaler", table: "Dex")
        case .veggieElder: String(localized: "VeggieElder", table: "Dex")
        case .palicoWeapon: String(localized: "FelyneWeapon", table: "Dex")
        case .palicoArmor: String(localized: "FelyneArmor", table: "Dex")
        case .meownsterHunters: String(localized: "FelyneTeam", table: "Dex")
        case .armorSetBuilder: String(localized: "ArmorSetBuilder", table: "Dex")
        case .armorSetFinder: String(localized: "ArmorSetFinder", table: "Dex")
        }
    }

    /// The exe's 16 px button icon in `GameImages.xcassets`.
    var iconName: String {
        "Module_\(rawValue)"
    }

    var descriptor: DexModuleDescriptor {
        DexModuleDescriptor(id: moduleID, title: title, iconName: iconName)
    }

    init?(moduleID: DexModuleID) {
        self.init(rawValue: moduleID.rawValue)
    }
}

extension Module {
    /// A titled group of modules in the sidebar.
    enum Section: CaseIterable, Sendable {
        case hunting
        case equipment
        case items
        case palico
        case setTools

        var title: String {
            switch self {
            case .hunting: String(localized: "Hunting")
            case .equipment: String(localized: "Equipment")
            case .items: String(localized: "Items")
            case .palico: String(localized: "Palico")
            case .setTools: String(localized: "Set Tools")
            }
        }

        var modules: [Module] {
            switch self {
            case .hunting: [.monster, .quest, .guildQuest, .arenaQuest, .huntersForHire, .location, .award]
            case .equipment: [.weapon, .armor, .skill, .decoration, .hornMelody]
            case .items: [.item, .combination, .wyporium, .veggieElder]
            case .palico: [.palicoWeapon, .palicoArmor, .meownsterHunters]
            case .setTools: [.armorSetBuilder, .armorSetFinder]
            }
        }
    }
}

// MARK: - DexAppKit Bridges

extension DexDestination {
    var module: Module {
        Module(moduleID: moduleID) ?? .monster
    }

    init(module: Module, entryID: Int? = nil, itemFilter: String? = nil) {
        self.init(moduleID: module.moduleID, entryID: entryID, itemFilter: itemFilter)
    }
}

extension DexNavigator {
    func linkNavigationCount(for module: Module) -> Int {
        linkNavigationCount(for: module.moduleID)
    }

    func show(_ module: Module) {
        show(module.moduleID)
    }
}

extension EntryListViewController.Configuration {
    init(
        module: Module,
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

extension EntryTreeListViewController.Configuration {
    init(
        module: Module,
        table: OutlineTable<Row>,
        load: @escaping (Database, GameLanguage) async throws(DatabaseError) -> [Row],
        children: @escaping (Row) -> [Int],
        id: @escaping (Row) -> Int,
        expandsAll: Bool = false,
        matches: @escaping (Row, ListState) -> Bool,
        loadErrorTitle: String,
        noMatchesTitle: String
    ) {
        self.init(
            moduleID: module.moduleID,
            accessibilityLabel: module.title,
            table: table,
            load: load,
            children: children,
            id: id,
            expandsAll: expandsAll,
            matches: matches,
            loadErrorTitle: loadErrorTitle,
            noMatchesTitle: noMatchesTitle
        )
    }
}

extension EntryDetailViewController {
    convenience init(
        module: Module,
        sections: [DetailSectionSpec],
        context: DexWindowContext,
        errorTitle: String,
        load: @escaping Load
    ) {
        self.init(
            moduleID: module.moduleID,
            sections: sections,
            context: context,
            errorTitle: errorTitle,
            load: load
        )
    }
}
