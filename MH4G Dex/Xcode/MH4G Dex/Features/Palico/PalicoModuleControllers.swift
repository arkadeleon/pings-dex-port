//
//  PalicoModuleControllers.swift
//  MH4G Dex
//
//  Created by Leon Li on 2026/12/22.
//

import AppKit
import DexAppKit
import MHDexKit

/// The Palico Weapons module in one window.
final class PalicoWeaponModuleController: ModuleController {
    let listState: ListState?
    private let part = FilterGroup(
        title: String(localized: "Part", table: "Dex"),
        kind: .checkboxes,
        options: PalicoWeaponPart.allCases.map {
            FilterGroup.Option(value: $0.rawValue, title: $0.title, iconName: $0.iconName, isTitleHidden: true)
        },
        sortsByName: false
    )
    private let context: DexWindowContext

    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .palicoWeapon,
            table: ListTable<PalicoWeapon>(autosaveName: "PalicoWeaponList", columns: PalicoWeaponColumns.columns, id: \.id),
            load: { database, language throws(DatabaseError) in
                try await PalicoWeaponQueries.all(in: database, language: language)
            },
            matches: { [part] weapon, state in part.matches(weapon.part.rawValue) && state.matchesSearch(weapon.name) },
            loadErrorTitle: String(localized: "Can’t Load Palico Weapons"),
            noMatchesTitle: String(localized: "No Matching Palico Weapons")
        ),
        context: context,
        state: listState!
    )

    private(set) lazy var detailViewController: NSViewController = EntryDetailViewController(
        module: .palicoWeapon,
        sections: PalicoWeaponQueries.sections,
        context: context,
        errorTitle: String(localized: "Can’t Load Palico Weapon")
    ) { database, language, id throws(DatabaseError) in
        try await PalicoWeaponQueries.detail(id, in: database, language: language)
    }

    var layout: DexModuleLayout {
        .masterDetail(list: listViewController, detail: detailViewController)
    }

    init(context: DexWindowContext) {
        self.context = context
        listState = ListState(filterGroups: [part])
    }
}

private enum PalicoWeaponColumns {
    static var columns: [TableColumnSpec<PalicoWeapon>] {
        [
            .identifier("Number", width: 44, \.id),
            .text("Name", title: String(localized: "FelyneWeapon", table: "Dex"), width: 180, isHideable: false, icon: \.iconName, \.name),
            .number("Rare", title: String(localized: "Rare", table: "Dex"), width: 44, \.rarity),
            .number("MeleeAtk", title: String(localized: "DirectAtk", table: "Dex"), width: 60, \.meleeAttack),
            .number("RangedAtk", title: String(localized: "IndirectAtk", table: "Dex"), width: 60, \.rangedAttack),
            .formattedNumber(
                "Affinity",
                title: String(localized: "Affinity", table: "Dex"),
                width: 60,
                value: \.affinity,
                text: { NumberText.percentOrDash($0.affinity) }
            ),
            TableColumnSpec(
                id: "SpAtk",
                title: String(localized: "SpAtk", table: "Dex"),
                width: 100,
                cell: { weapon in
                    weapon.specialAttackIconName.map { .icon($0, text: weapon.specialAttackText) } ?? .text(weapon.specialAttackText)
                },
                areInIncreasingOrder: { $0.specialAttackText.localizedStandardCompare($1.specialAttackText) == .orderedAscending }
            ),
            .formattedNumber(
                "Def",
                title: String(localized: "Defense", table: "Dex"),
                width: 44,
                value: { Double($0.defense) },
                text: { NumberText.signedOrDash($0.defense) }
            ),
            .formattedNumber(
                "Price",
                title: String(localized: "ProducePx", table: "Dex"),
                width: 70,
                value: { Double($0.price) },
                text: { $0.price.formatted() }
            ),
        ]
    }
}

/// The Palico Armor module in one window.
final class PalicoArmorModuleController: ModuleController {
    let listState: ListState?
    private let part = FilterGroup(
        title: String(localized: "Part", table: "Dex"),
        kind: .checkboxes,
        options: PalicoArmorPart.allCases.map {
            FilterGroup.Option(value: $0.rawValue, title: $0.title, iconName: $0.iconName, isTitleHidden: true)
        },
        sortsByName: false
    )
    private let context: DexWindowContext

    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .palicoArmor,
            table: ListTable<PalicoArmor>(autosaveName: "PalicoArmorList", columns: PalicoArmorColumns.columns, id: \.id),
            load: { database, language throws(DatabaseError) in
                try await PalicoArmorQueries.all(in: database, language: language)
            },
            matches: { [part] armor, state in part.matches(armor.part.rawValue) && state.matchesSearch(armor.name) },
            loadErrorTitle: String(localized: "Can’t Load Palico Armor"),
            noMatchesTitle: String(localized: "No Matching Palico Armor")
        ),
        context: context,
        state: listState!
    )

    private(set) lazy var detailViewController: NSViewController = EntryDetailViewController(
        module: .palicoArmor,
        sections: PalicoArmorQueries.sections,
        context: context,
        errorTitle: String(localized: "Can’t Load Palico Armor Piece")
    ) { database, language, id throws(DatabaseError) in
        try await PalicoArmorQueries.detail(id, in: database, language: language)
    }

    var layout: DexModuleLayout {
        .masterDetail(list: listViewController, detail: detailViewController)
    }

    init(context: DexWindowContext) {
        self.context = context
        listState = ListState(filterGroups: [part])
    }
}

private enum PalicoArmorColumns {
    static var columns: [TableColumnSpec<PalicoArmor>] {
        var columns: [TableColumnSpec<PalicoArmor>] = [
            .identifier("Number", width: 44, \.id),
            .text("Name", title: String(localized: "FelyneArmor", table: "Dex"), width: 180, isHideable: false, icon: \.iconName, \.name),
            .number("Rare", title: String(localized: "Rare", table: "Dex"), width: 44, \.rarity),
            .number("Def", title: String(localized: "Defense", table: "Dex"), width: 44, \.defense),
        ]
        for (index, (title, icon)) in zip(ResistanceShade.titles, ResistanceShade.iconNames).enumerated() {
            columns.append(TableColumnSpec(
                id: "Res\(index)",
                title: title,
                width: 34,
                alignment: .right,
                isMonospacedDigits: true,
                headerIcon: icon,
                cell: { .text(NumberText.signedOrDash($0.resistances[index])) },
                areInIncreasingOrder: { $0.resistances[index] < $1.resistances[index] },
                style: { ResistanceShade.palicoStyle(for: $0.resistances[index]) }
            ))
        }
        columns += [
            .text("Target", title: String(localized: "Target", table: "Dex"), width: 96, \.targetText),
            .formattedNumber(
                "HP",
                title: String(localized: "HP"),
                width: 44,
                value: { Double($0.hp) },
                text: { NumberText.signedOrDash($0.hp) }
            ),
            .formattedNumber(
                "Price",
                title: String(localized: "ProducePx", table: "Dex"),
                width: 70,
                value: { Double($0.price) },
                text: { $0.price.formatted() }
            ),
        ]
        return columns
    }
}
