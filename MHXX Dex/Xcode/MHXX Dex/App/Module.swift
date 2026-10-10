//
//  Module.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/10.
//

import Foundation

/// One of the 21 sections of the Dex, matching the buttons of the Windows app's main window.
enum Module: String, CaseIterable, Identifiable, Hashable {
    case monster = "Mon"
    case location = "Loc"
    case award = "Awd"
    case weapon = "Wpn"
    case armor = "Amr"
    case decoration = "Jew"
    case huntingHornMelody = "HHSong"
    case kinsect = "ISKinsect"
    case bowgunAmmo = "BGAmmo"
    case palicoWeapon = "PeliWpn"
    case palicoArmor = "PeliAmr"
    case meownsterHunters = "PeliTeam"
    case quest = "Qst"
    case arenaQuest = "Ara"
    case huntersForHire = "Hfh"
    case item = "Itm"
    case combination = "Cbo"
    case veggieElder = "Vet"
    case skill = "Skl"
    case armorSetFinder = "Asf"
    case armorSetBuilder = "Asb"

    var id: String { rawValue }

    /// The main window's 3 × 7 button grid, one group per row.
    static let groups: [[Module]] = [
        [.monster, .location, .award],
        [.weapon, .armor, .decoration],
        [.huntingHornMelody, .kinsect, .bowgunAmmo],
        [.palicoWeapon, .palicoArmor, .meownsterHunters],
        [.quest, .arenaQuest, .huntersForHire],
        [.item, .combination, .veggieElder],
        [.skill, .armorSetFinder, .armorSetBuilder],
    ]

    /// The button label, from the `Dex` string table.
    var title: LocalizedStringResource {
        switch self {
        case .monster: LocalizedStringResource("Monster", table: "Dex")
        case .location: LocalizedStringResource("Location", table: "Dex")
        case .award: LocalizedStringResource("Award", table: "Dex")
        case .weapon: LocalizedStringResource("Weapon", table: "Dex")
        case .armor: LocalizedStringResource("Armor", table: "Dex")
        case .decoration: LocalizedStringResource("Jewel", table: "Dex")
        case .huntingHornMelody: LocalizedStringResource("HornSong", table: "Dex")
        case .kinsect: LocalizedStringResource("Kinsect", table: "Dex")
        case .bowgunAmmo: LocalizedStringResource("BowgunAmmo", table: "Dex")
        case .palicoWeapon: LocalizedStringResource("FelyneWeapon", table: "Dex")
        case .palicoArmor: LocalizedStringResource("FelyneArmor", table: "Dex")
        case .meownsterHunters: LocalizedStringResource("FelyneTeam", table: "Dex")
        case .quest: LocalizedStringResource("Quest", table: "Dex")
        case .arenaQuest: LocalizedStringResource("ArenaQuest", table: "Dex")
        case .huntersForHire: LocalizedStringResource("HuntersForHire", table: "Dex")
        case .item: LocalizedStringResource("Item", table: "Dex")
        case .combination: LocalizedStringResource("Combo", table: "Dex")
        case .veggieElder: LocalizedStringResource("VeggieElder", table: "Dex")
        case .skill: LocalizedStringResource("Skill", table: "Dex")
        case .armorSetFinder: LocalizedStringResource("ArmorSetFinder", table: "Dex")
        case .armorSetBuilder: LocalizedStringResource("ArmorSetBuilder", table: "Dex")
        }
    }

    /// The button icon in `GameImages.xcassets`.
    var iconName: String {
        "Module_\(rawValue)"
    }
}
