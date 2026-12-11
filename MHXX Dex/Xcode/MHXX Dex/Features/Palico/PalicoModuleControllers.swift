//
//  PalicoModuleControllers.swift
//  MHXX Dex
//
//  Created by Leon Li on 2026/10/18.
//

import AppKit
import DexAppKit
import MHDexKit

/// The Palico Weapons module in one window.
final class PalicoWeaponModuleController: ModuleController {
    let listState: ListState?
    /// Form `g`'s part boxes: an unchecked one adds `AND Part <> n`.
    private let part = FilterGroup(
        title: String(localized: "Part", table: "Dex"),
        kind: .checkboxes,
        options: PalicoWeaponPart.allCases.map { FilterGroup.Option(value: $0.rawValue, title: $0.title, iconName: $0.iconName, isTitleHidden: true) },
        sortsByName: false
    )
    private let navigator: Navigator

    /// Form `g`'s grid: number, icon and name, rarity, type, sharpness, then melee and ranged
    /// attack, affinity and Sp.Atk, defense and price.
    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .palicoWeapon,
            table: ListTable<PalicoWeapon>(autosaveName: "PalicoWeaponList", columns: Self.columns, id: \.id),
            load: { database, language throws(DatabaseError) in try await PalicoWeapon.all(in: database, language: language) },
            matches: { [part] weapon, state in part.matches(weapon.part.rawValue) && state.matchesSearch(weapon.name) },
            loadErrorTitle: String(localized: "Can’t Load Palico Weapons"),
            noMatchesTitle: String(localized: "No Matching Palico Weapons")
        ),
        navigator: navigator,
        state: listState!
    )
    var layout: DexModuleLayout { .masterDetail(list: listViewController, detail: detailViewController) }
    private(set) lazy var detailViewController: NSViewController = EntryDetailViewController(
        module: .palicoWeapon, sections: PalicoWeapon.sections, navigator: navigator, errorTitle: String(localized: "Can’t Load Palico Weapon")
    ) { database, language, id throws(DatabaseError) in
        try await PalicoWeapon.detail(id, in: database, language: language)
    }

    init(navigator: Navigator) {
        self.navigator = navigator
        listState = ListState(filterGroups: [part])
    }

    private static var columns: [TableColumnSpec<PalicoWeapon>] {
        var columns: [TableColumnSpec<PalicoWeapon>] = [
            .identifier("Number", width: 44, \.id),
            .text("Name", title: String(localized: "FelyneWeapon", table: "Dex"), width: 180, isHideable: false, icon: \.iconName, \.name),
            .number("Rare", title: String(localized: "Rare", table: "Dex"), width: 44, \.rarity),
            .text("Type", title: String(localized: "TypeLabel", table: "Dex"), width: 100, \.type),
            // One color, sorted by `Sharp_ID` as the exe sorts it.
            TableColumnSpec(
                id: "Sharpness", title: String(localized: "Sharpness", table: "Dex"), width: 48,
                cell: { .sharpness($0.sharpness, maximumLength: Sharpness.levelLength) },
                areInIncreasingOrder: { $0.sharpnessLevel < $1.sharpnessLevel }
            ),
        ]
        for (kind, title, attack) in [("Melee", String(localized: "DirectAtk", table: "Dex"), \PalicoWeapon.melee), ("Ranged", String(localized: "IndirectAtk", table: "Dex"), \PalicoWeapon.ranged)] {
            columns += [
                .number("\(kind)Atk", title: title, width: 60) { $0[keyPath: attack].attack },
                .formattedNumber("\(kind)Affinity", title: String(localized: "Affinity", table: "Dex"), width: 60,
                                 value: { $0[keyPath: attack].affinity }, text: { NumberText.percentOrDash($0[keyPath: attack].affinity) }),
                TableColumnSpec(
                    id: "\(kind)SpAtk", title: String(localized: "SpAtk", table: "Dex"), width: 100,
                    cell: { weapon in
                        let text = weapon.specialAttackText(weapon[keyPath: attack])
                        return weapon.specialAttackIconName.map { .icon($0, text: text) } ?? .text(text)
                    },
                    areInIncreasingOrder: { $0.specialAttackText($0[keyPath: attack]).localizedStandardCompare($1.specialAttackText($1[keyPath: attack])) == .orderedAscending }
                ),
            ]
        }
        columns += [
            .formattedNumber("Def", title: String(localized: "Defense", table: "Dex"), width: 44, value: { Double($0.defense) }, text: { NumberText.signedOrDash($0.defense) }),
            // The exe's price format is `#,##0`, which shows 0 as "0".
            .formattedNumber("Price", title: String(localized: "ProducePx", table: "Dex"), width: 70, value: { Double($0.price) }, text: { $0.price.formatted() }),
        ]
        return columns
    }
}

/// The Palico Armor module in one window.
final class PalicoArmorModuleController: ModuleController {
    let listState: ListState?
    /// Form `u`'s part boxes: an unchecked one adds `AND Part <> n`.
    private let part = FilterGroup(
        title: String(localized: "Part", table: "Dex"),
        kind: .checkboxes,
        options: PalicoArmorPart.allCases.map { FilterGroup.Option(value: $0.rawValue, title: $0.title, iconName: $0.iconName, isTitleHidden: true) },
        sortsByName: false
    )
    private let navigator: Navigator

    /// Form `u`'s grid: number, icon and name, rarity, defense, the five resistances on its
    /// color ramp, and price.
    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .palicoArmor,
            table: ListTable<PalicoArmor>(autosaveName: "PalicoArmorList", columns: Self.columns, id: \.id),
            load: { database, language throws(DatabaseError) in try await PalicoArmor.all(in: database, language: language) },
            matches: { [part] armor, state in part.matches(armor.part.rawValue) && state.matchesSearch(armor.name) },
            loadErrorTitle: String(localized: "Can’t Load Palico Armor"),
            noMatchesTitle: String(localized: "No Matching Palico Armor")
        ),
        navigator: navigator,
        state: listState!
    )
    var layout: DexModuleLayout { .masterDetail(list: listViewController, detail: detailViewController) }
    private(set) lazy var detailViewController: NSViewController = EntryDetailViewController(
        module: .palicoArmor, sections: PalicoArmor.sections, navigator: navigator, errorTitle: String(localized: "Can’t Load Palico Armor Piece")
    ) { database, language, id throws(DatabaseError) in
        try await PalicoArmor.detail(id, in: database, language: language)
    }

    init(navigator: Navigator) {
        self.navigator = navigator
        listState = ListState(filterGroups: [part])
    }

    private static var columns: [TableColumnSpec<PalicoArmor>] {
        var columns: [TableColumnSpec<PalicoArmor>] = [
            .identifier("Number", width: 44, \.id),
            .text("Name", title: String(localized: "FelyneArmor", table: "Dex"), width: 180, isHideable: false, icon: \.iconName, \.name),
            .number("Rare", title: String(localized: "Rare", table: "Dex"), width: 44, \.rarity),
            .number("Def", title: String(localized: "Defense", table: "Dex"), width: 44, \.defense),
        ]
        for (index, (title, icon)) in zip(ResistanceShade.titles, ResistanceShade.iconNames).enumerated() {
            columns.append(TableColumnSpec(
                id: "Res\(index)", title: title, width: 34, alignment: .right, isMonospacedDigits: true, headerIcon: icon,
                cell: { .text(NumberText.signedOrDash($0.resistances[index])) },
                areInIncreasingOrder: { $0.resistances[index] < $1.resistances[index] },
                style: { ResistanceShade.palicoStyle(for: $0.resistances[index]) }
            ))
        }
        // The exe's price format is `#,##0`, which shows 0 as "0".
        columns.append(.formattedNumber("Price", title: String(localized: "ProducePx", table: "Dex"), width: 70, value: { Double($0.price) }, text: { $0.price.formatted() }))
        return columns
    }
}
