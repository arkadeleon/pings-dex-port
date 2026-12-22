//
//  BuddyModuleControllers.swift
//  MHRS Dex
//
//  Created by Leon Li on 2026/12/22.
//

import AppKit
import DexAppKit
import MHDexKit

/// The Buddy Weapons module in one window.
final class PalicoWeaponModuleController: ModuleController {
    let listState: ListState?
    private let part = FilterGroup(
        title: String(localized: "Part", table: "Dex"),
        kind: .checkboxes,
        options: BuddyWeaponPart.allCases.map {
            FilterGroup.Option(value: $0.rawValue, title: $0.title, iconName: $0.iconName, isTitleHidden: true)
        },
        sortsByName: false
    )
    private let rarity = FilterGroup(
        title: String(localized: "Rare", table: "Dex"),
        kind: .checkboxes,
        options: PalicoWeaponQuery.rarities.map { FilterGroup.Option(value: $0, title: String($0)) },
        sortsByName: false
    )
    private let context: DexWindowContext

    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .palicoWeapon,
            table: ListTable<PalicoWeapon>(autosaveName: "PalicoWeaponList", columns: BuddyWeaponColumns.all, id: \.id),
            load: { database, language throws(DatabaseError) in
                try await PalicoWeaponQuery.all(in: database, language: language)
            },
            matches: { [part, rarity] weapon, state in
                part.matches(weapon.part.rawValue)
                    && rarity.matches(weapon.rarity)
                    && state.matchesSearch(weapon.name)
            },
            loadErrorTitle: String(localized: "Can’t Load Buddy Weapons"),
            noMatchesTitle: String(localized: "No Matching Buddy Weapons")
        ),
        context: context,
        state: listState!
    )

    private(set) lazy var detailViewController: NSViewController = EntryDetailViewController(
        module: .palicoWeapon,
        sections: PalicoWeaponQuery.sections,
        context: context,
        errorTitle: String(localized: "Can’t Load Buddy Weapon")
    ) { database, language, id throws(DatabaseError) in
        try await PalicoWeaponQuery.detail(id, in: database, language: language)
    }

    var layout: DexModuleLayout {
        .masterDetail(list: listViewController, detail: detailViewController)
    }

    init(context: DexWindowContext) {
        self.context = context
        listState = ListState(filterGroups: [part, rarity])
    }
}

private enum BuddyWeaponColumns {
    static var all: [TableColumnSpec<PalicoWeapon>] {
        [
            .identifier("Number", width: 44, \.id),
            .text("Name", title: String(localized: "FelyneWeapon", table: "Dex"), width: 180, isHideable: false, icon: \.iconName, \.name),
            .number("Rare", title: String(localized: "Rare", table: "Dex"), width: 44, \.rarity),
            .number("MeleeAtk", title: String(localized: "DirectAtk", table: "Dex"), width: 64, \.meleeAttack),
            .number("RangedAtk", title: String(localized: "IndirectAtk", table: "Dex"), width: 64, \.rangedAttack),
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
                width: 110,
                cell: { weapon in
                    weapon.specialAttackIconName.map { .icon($0, text: weapon.specialAttackText) } ?? .text(weapon.specialAttackText)
                },
                areInIncreasingOrder: {
                    $0.specialAttackText.localizedStandardCompare($1.specialAttackText) == .orderedAscending
                }
            ),
            .formattedNumber(
                "Def",
                title: String(localized: "Defense", table: "Dex"),
                width: 48,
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

/// The Buddy Armor module in one window.
final class PalicoArmorModuleController: ModuleController {
    let listState: ListState?
    private let part = FilterGroup(
        title: String(localized: "Part", table: "Dex"),
        kind: .checkboxes,
        options: BuddyArmorPart.allCases.map {
            FilterGroup.Option(value: $0.rawValue, title: $0.title, iconName: $0.iconName, isTitleHidden: true)
        },
        sortsByName: false
    )
    private let rarity = FilterGroup(
        title: String(localized: "Rare", table: "Dex"),
        kind: .checkboxes,
        options: PalicoArmorQuery.rarities.map { FilterGroup.Option(value: $0, title: String($0)) },
        sortsByName: false
    )
    private let context: DexWindowContext

    private(set) lazy var listViewController: NSViewController = EntryListViewController(
        .init(
            module: .palicoArmor,
            table: ListTable<PalicoArmor>(autosaveName: "PalicoArmorList", columns: BuddyArmorColumns.all, id: \.id),
            load: { database, language throws(DatabaseError) in
                try await PalicoArmorQuery.all(in: database, language: language)
            },
            matches: { [part, rarity] armor, state in
                part.matches(armor.part.rawValue)
                    && rarity.matches(armor.rarity)
                    && state.matchesSearch(armor.name)
            },
            loadErrorTitle: String(localized: "Can’t Load Buddy Armor"),
            noMatchesTitle: String(localized: "No Matching Buddy Armor")
        ),
        context: context,
        state: listState!
    )

    private(set) lazy var detailViewController: NSViewController = EntryDetailViewController(
        module: .palicoArmor,
        sections: PalicoArmorQuery.sections,
        context: context,
        errorTitle: String(localized: "Can’t Load Buddy Armor Piece")
    ) { database, language, id throws(DatabaseError) in
        try await PalicoArmorQuery.detail(id, in: database, language: language)
    }

    var layout: DexModuleLayout {
        .masterDetail(list: listViewController, detail: detailViewController)
    }

    init(context: DexWindowContext) {
        self.context = context
        listState = ListState(filterGroups: [part, rarity])
    }
}

private enum BuddyArmorColumns {
    static var all: [TableColumnSpec<PalicoArmor>] {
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
        columns.append(.formattedNumber(
            "Price",
            title: String(localized: "ProducePx", table: "Dex"),
            width: 70,
            value: { Double($0.price) },
            text: { $0.price.formatted() }
        ))
        return columns
    }
}
